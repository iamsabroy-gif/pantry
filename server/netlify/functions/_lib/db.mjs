// MongoDB-backed store for service.mjs. The client is cached across warm invocations.
import { MongoClient } from 'mongodb';

let clientPromise;
let clientCache;
let indexesReady;

export async function getDb() {
  if (!process.env.MONGODB_URI) throw new Error('MONGODB_URI is not set');
  clientPromise ??= new MongoClient(process.env.MONGODB_URI, { maxPoolSize: 5 }).connect();
  clientCache = await clientPromise;
  const db = clientCache.db(process.env.MONGODB_DB ?? 'pantry');
  indexesReady ??= Promise.all([
    db.collection('users').createIndex({ email: 1 }, { unique: true }),
    db.collection('otps').createIndex({ email: 1 }, { unique: true }),
    // TTL cleanup can lag about a minute; service.mjs always checks expiresAt itself.
    db.collection('otps').createIndex({ expiresAt: 1 }, { expireAfterSeconds: 3600 }),
    db.collection('limits').createIndex({ expiresAt: 1 }, { expireAfterSeconds: 0 }),
    // Family sharing (family.mjs). A person is in at most one family.
    db.collection('families').createIndex({ members: 1 }, { unique: true }),
    db.collection('devices').createIndex({ familyId: 1 }),
    db.collection('invites').createIndex({ familyId: 1 }),
    db.collection('invites').createIndex({ expiresAt: 1 }, { expireAfterSeconds: 0 }),
    db.collection('changes').createIndex({ familyId: 1, seq: 1 }, { unique: true }),
    // Backstop: change sets go once every phone has them, and after 30 days regardless.
    db.collection('changes').createIndex({ createdAt: 1 }, { expireAfterSeconds: 30 * 24 * 3600 }),
  ]).catch((err) => {
    indexesReady = undefined; // retry on the next call
    throw err;
  });
  await indexesReady;
  return db;
}

export async function mongoStore() {
  const db = await getDb();
  const otps = db.collection('otps');
  const limits = db.collection('limits');
  const users = db.collection('users');

  return {
    getOtp: (email) => otps.findOne({ email }),
    saveOtp: (doc) => otps.replaceOne({ email: doc.email }, doc, { upsert: true }),
    deleteOtp: (email) => otps.deleteOne({ email }),
    async incrementAttempts(email) {
      const doc = await otps.findOneAndUpdate(
        { email },
        { $inc: { attempts: 1 } },
        { returnDocument: 'after' },
      );
      return doc?.attempts ?? Number.MAX_SAFE_INTEGER;
    },
    async bumpCounter(id, expiresAt) {
      const doc = await limits.findOneAndUpdate(
        { _id: id },
        { $inc: { count: 1 }, $setOnInsert: { expiresAt } },
        { upsert: true, returnDocument: 'after' },
      );
      return doc.count;
    },
    async upsertUser(email, now) {
      const doc = await users.findOneAndUpdate(
        { email },
        { $setOnInsert: { email, createdAt: now }, $set: { verified: true, lastLoginAt: now } },
        { upsert: true, returnDocument: 'after' },
      );
      return doc._id.toString();
    },
  };
}

export async function mongoFamilyStore() {
  const db = await getDb();
  const families = db.collection('families');
  const devices = db.collection('devices');
  const invites = db.collection('invites');
  const changes = db.collection('changes');
  const limits = db.collection('limits');

  return {
    getFamily: (id) => families.findOne({ _id: id }),
    getFamilyOf: (email) => families.findOne({ members: email }),
    createFamily: (doc) => families.insertOne(doc),
    async deleteFamily(id) {
      await Promise.all([
        changes.deleteMany({ familyId: id }),
        invites.deleteMany({ familyId: id }),
        devices.deleteMany({ familyId: id }),
      ]);
      await families.deleteOne({ _id: id });
    },
    async addMember(id, email, max) {
      const r = await families.updateOne(
        { _id: id, $expr: { $lt: [{ $size: '$members' }, max] } },
        { $addToSet: { members: email } },
      );
      return r.modifiedCount === 1;
    },
    removeMember: (id, email) => families.updateOne({ _id: id }, { $pull: { members: email } }),
    setOwner: (id, email) => families.updateOne({ _id: id }, { $set: { ownerEmail: email } }),

    getDevice: (id) => devices.findOne({ _id: id }),
    saveDevice: (doc) => devices.replaceOne({ _id: doc._id }, doc, { upsert: true }),
    deleteDevice: (id) => devices.deleteOne({ _id: id }),
    deleteDevicesOf: (familyId, email) => devices.deleteMany({ familyId, email }),
    listDevices: (familyId) => devices.find({ familyId }).toArray(),
    setCursor: (id, cursor, now) => devices.updateOne({ _id: id }, { $set: { cursor, lastSeenAt: now } }),

    saveInvite: (doc) => invites.insertOne(doc),
    getInvite: (code) => invites.findOne({ _id: code }, { projection: { snapshot: 0 } }),
    takeInvite: (code, now) => invites.findOneAndDelete({ _id: code, expiresAt: { $gt: now } }),
    listInvites: (familyId) =>
      invites.find({ familyId }, { projection: { snapshot: 0 } }).toArray(),
    deleteInvite: (code) => invites.deleteOne({ _id: code }),

    // The seq bump and the insert commit together, and concurrent pushes conflict on the
    // family document, so seqs become visible in order with no gaps.
    async appendChanges(familyId, deviceId, items, now) {
      const session = clientCache.startSession();
      try {
        let seq;
        await session.withTransaction(async () => {
          const family = await families.findOneAndUpdate(
            { _id: familyId },
            { $inc: { seq: 1 } },
            { returnDocument: 'after', session },
          );
          seq = family.seq;
          await changes.insertOne({ familyId, seq, deviceId, items, createdAt: now }, { session });
        });
        return seq;
      } finally {
        await session.endSession();
      }
    },
    getChanges: (familyId, afterSeq, limit) =>
      changes
        .find({ familyId, seq: { $gt: afterSeq } }, { projection: { _id: 0, seq: 1, deviceId: 1, items: 1 } })
        .sort({ seq: 1 })
        .limit(limit)
        .toArray(),
    async oldestChangeSeq(familyId) {
      const doc = await changes.find({ familyId }, { projection: { seq: 1 } }).sort({ seq: 1 }).limit(1).next();
      return doc?.seq ?? null;
    },
    deleteChangesThrough: (familyId, seq) => changes.deleteMany({ familyId, seq: { $lte: seq } }),

    async bumpCounter(id, expiresAt) {
      const doc = await limits.findOneAndUpdate(
        { _id: id },
        { $inc: { count: 1 }, $setOnInsert: { expiresAt } },
        { upsert: true, returnDocument: 'after' },
      );
      return doc.count;
    },
  };
}
