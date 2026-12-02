// MongoDB-backed store for service.mjs. The client is cached across warm invocations.
import { MongoClient } from 'mongodb';

let clientPromise;
let indexesReady;

export async function getDb() {
  if (!process.env.MONGODB_URI) throw new Error('MONGODB_URI is not set');
  clientPromise ??= new MongoClient(process.env.MONGODB_URI, { maxPoolSize: 5 }).connect();
  const db = (await clientPromise).db(process.env.MONGODB_DB ?? 'pantry');
  indexesReady ??= Promise.all([
    db.collection('users').createIndex({ email: 1 }, { unique: true }),
    db.collection('otps').createIndex({ email: 1 }, { unique: true }),
    // TTL cleanup can lag about a minute; service.mjs always checks expiresAt itself.
    db.collection('otps').createIndex({ expiresAt: 1 }, { expireAfterSeconds: 3600 }),
    db.collection('limits').createIndex({ expiresAt: 1 }, { expireAfterSeconds: 0 }),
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
