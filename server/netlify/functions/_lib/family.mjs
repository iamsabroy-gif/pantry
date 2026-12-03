// Family sharing rules (see ../../../../family_sharing.md), written against a small store
// interface so tests can run them in memory instead of MongoDB.
//
// The server keeps no pantry. Each phone has the full pantry in its own database and sends
// the rows it changed. A change set stays here only until every phone in the family has
// fetched it (or for 30 days at most). A new phone gets a one-time snapshot through an
// invite, which is deleted when used or after 7 days.
//
// store:
//   getFamily(id), getFamilyOf(email), createFamily(doc), deleteFamily(id)  (with its data)
//   addMember(id, email, max) -> bool, removeMember(id, email), setOwner(id, email)
//   getDevice(id), saveDevice(doc), deleteDevice(id), deleteDevicesOf(familyId, email),
//   listDevices(familyId), setCursor(deviceId, cursor, now)
//   saveInvite(doc), getInvite(code), takeInvite(code, now) -> doc|null,
//   listInvites(familyId), deleteInvite(code)
//   appendChanges(familyId, deviceId, items, now) -> seq   (seqs are gap-free, in commit order)
//   getChanges(familyId, afterSeq, limit) -> [{ seq, deviceId, items }]
//   oldestChangeSeq(familyId) -> seq|null, deleteChangesThrough(familyId, seq)
//   bumpCounter(id, expiresAt) -> count
import { randomBytes, randomInt } from 'node:crypto';

import { hourKey } from './otp.mjs';

export const MAX_MEMBERS = 8;
export const MAX_ACTIVE_INVITES = 3;
export const INVITE_TTL_MS = 7 * 24 * 60 * 60 * 1000;
export const CHANGE_TTL_MS = 30 * 24 * 60 * 60 * 1000;
export const MAX_PUSH_ITEMS = 500;
export const MAX_SNAPSHOT_CHARS = 4_000_000; // base64; Netlify caps request bodies at 6 MB
export const PULL_PAGE = 50;
export const MAX_JOIN_TRIES_PER_HOUR = 10;

export const SYNC_TABLES = ['orders', 'products', 'stock_batches', 'consumption_events'];
const CODE_ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; // no 0/O, 1/I

const reply = (status, body) => ({ status, body });

export function generateInviteCode(rand = randomInt) {
  let code = '';
  for (let i = 0; i < 8; i++) code += CODE_ALPHABET[rand(0, CODE_ALPHABET.length)];
  return code;
}

/** "abcd-2345 " -> "ABCD2345"; null when it can't be a code. */
export function normalizeInviteCode(raw) {
  if (typeof raw !== 'string') return null;
  const code = raw.toUpperCase().replace(/[^A-Z0-9]/g, '');
  return code.length === 8 && [...code].every((c) => CODE_ALPHABET.includes(c)) ? code : null;
}

const isDeviceId = (v) => typeof v === 'string' && /^[A-Za-z0-9_-]{8,64}$/.test(v);
const isSeq = (v) => Number.isInteger(v) && v >= 0;

/** Checks one pushed change: { t, id, op: 'u'|'d', row, prev, ms }. */
export function isValidItem(item) {
  if (!item || typeof item !== 'object') return false;
  if (!SYNC_TABLES.includes(item.t)) return false;
  if (typeof item.id !== 'string' || item.id.length === 0 || item.id.length > 64) return false;
  if (!Number.isFinite(item.ms)) return false;
  if (item.prev != null && !Number.isFinite(item.prev)) return false;
  if (item.op === 'd') return item.row == null;
  return item.op === 'u' && item.row && typeof item.row === 'object' && !Array.isArray(item.row);
}

function familyView(family, email) {
  return {
    id: family._id,
    owner: family.ownerEmail,
    members: family.members,
    isOwner: family.ownerEmail === email,
  };
}

/** The caller's device, if it is registered in the caller's family. */
async function memberDevice(store, user, deviceId) {
  if (!isDeviceId(deviceId)) return { error: reply(400, { error: 'bad_device' }) };
  const family = await store.getFamilyOf(user.email);
  const device = family ? await store.getDevice(deviceId) : null;
  if (!family || !device || device.familyId !== family._id || device.email !== user.email) {
    return { error: reply(403, { error: 'not_in_family' }) };
  }
  return { family, device };
}

/** True when changes after [seq] are all still on the server. */
async function hasChangesAfter(store, family, seq) {
  if (seq >= family.seq) return true;
  const oldest = await store.oldestChangeSeq(family._id);
  return oldest != null && oldest <= seq + 1;
}

export async function familyInfo({ user }, { store }) {
  const family = await store.getFamilyOf(user.email);
  return reply(200, { family: family ? familyView(family, user.email) : null });
}

export async function createFamily({ user, body, now = new Date() }, { store }) {
  if (!isDeviceId(body.deviceId)) return reply(400, { error: 'bad_device' });
  if (await store.getFamilyOf(user.email)) return reply(409, { error: 'already_in_family' });

  const family = {
    _id: randomBytes(12).toString('hex'),
    ownerEmail: user.email,
    members: [user.email],
    seq: 0,
    createdAt: now,
  };
  await store.createFamily(family);
  await store.saveDevice({ _id: body.deviceId, familyId: family._id, email: user.email, cursor: 0, lastSeenAt: now });
  return reply(200, { family: familyView(family, user.email), cursor: 0 });
}

export async function createInvite({ user, body, now = new Date() }, { store, rand }) {
  const { family, error } = await memberDevice(store, user, body.deviceId);
  if (error) return error;
  if (!isSeq(body.baseSeq) || body.baseSeq > family.seq) return reply(400, { error: 'bad_seq' });
  if (typeof body.snapshot !== 'string' || body.snapshot.length === 0) {
    return reply(400, { error: 'bad_snapshot' });
  }
  if (body.snapshot.length > MAX_SNAPSHOT_CHARS) return reply(413, { error: 'snapshot_too_large' });
  if (!(await hasChangesAfter(store, family, body.baseSeq))) return reply(409, { error: 'sync_first' });

  // Each invite holds a snapshot, so keep only the newest few.
  const invites = (await store.listInvites(family._id)).sort((a, b) => a.createdAt - b.createdAt);
  for (const old of invites.slice(0, Math.max(0, invites.length - MAX_ACTIVE_INVITES + 1))) {
    await store.deleteInvite(old._id);
  }

  const code = generateInviteCode(rand);
  const expiresAt = new Date(now.getTime() + INVITE_TTL_MS);
  await store.saveInvite({
    _id: code,
    familyId: family._id,
    invitedBy: user.email,
    snapshot: body.snapshot,
    baseSeq: body.baseSeq,
    createdAt: now,
    expiresAt,
  });
  return reply(200, { code, expiresAt: expiresAt.toISOString() });
}

export async function joinFamily({ user, body, now = new Date() }, { store }) {
  if (!isDeviceId(body.deviceId)) return reply(400, { error: 'bad_device' });
  const tries = await store.bumpCounter(
    `join:${user.email}:${hourKey(now)}`,
    new Date(now.getTime() + 60 * 60 * 1000),
  );
  if (tries > MAX_JOIN_TRIES_PER_HOUR) return reply(429, { error: 'rate_limited', retryAfter: 3600 });

  const code = normalizeInviteCode(body.code);
  const invite = code ? await store.getInvite(code) : null;
  if (!invite || invite.expiresAt <= now) return reply(404, { error: 'invalid_code' });

  const current = await store.getFamilyOf(user.email);
  if (current && current._id !== invite.familyId) return reply(409, { error: 'already_in_family' });
  const family = current ?? (await store.getFamily(invite.familyId));
  if (!family) return reply(404, { error: 'invalid_code' });
  if (!current && family.members.length >= MAX_MEMBERS) return reply(409, { error: 'family_full' });

  const taken = await store.takeInvite(code, now); // one use only
  if (!taken) return reply(404, { error: 'invalid_code' });
  if (!current && !(await store.addMember(family._id, user.email, MAX_MEMBERS))) {
    return reply(409, { error: 'family_full' });
  }
  await store.saveDevice({
    _id: body.deviceId,
    familyId: family._id,
    email: user.email,
    cursor: taken.baseSeq,
    lastSeenAt: now,
  });

  const joined = await store.getFamily(family._id);
  return reply(200, {
    family: familyView(joined, user.email),
    snapshot: taken.snapshot,
    cursor: taken.baseSeq,
  });
}

/**
 * Push this phone's changes and pull everyone else's.
 * body: { deviceId, cursor, push: [items] }. `cursor` is the last seq this phone has applied;
 * it acknowledges everything up to it, so the server can delete what all phones have.
 */
export async function sync({ user, body, now = new Date() }, { store }) {
  const { family, error } = await memberDevice(store, user, body.deviceId);
  if (error) return error;
  const cursor = body.cursor;
  if (!isSeq(cursor) || cursor > family.seq) return reply(400, { error: 'bad_cursor' });
  const push = body.push ?? [];
  if (!Array.isArray(push) || push.length > MAX_PUSH_ITEMS || !push.every(isValidItem)) {
    return reply(400, { error: 'bad_push' });
  }
  if (!(await hasChangesAfter(store, family, cursor))) {
    // Offline longer than changes are kept: this phone needs a fresh copy.
    return reply(410, { error: 'resync_needed' });
  }

  await store.setCursor(body.deviceId, cursor, now);
  const pushedSeq = push.length ? await store.appendChanges(family._id, body.deviceId, push, now) : null;

  const page = await store.getChanges(family._id, cursor, PULL_PAGE);
  const upTo = page.length ? page.at(-1).seq : cursor;
  const changes = page
    .filter((c) => c.deviceId !== body.deviceId)
    .map((c) => ({ seq: c.seq, items: c.items }));

  await cleanUp(store, family._id, now);
  return reply(200, {
    family: familyView(family, user.email),
    changes,
    upTo,
    more: page.length === PULL_PAGE,
    pushedSeq,
  });
}

/** Deletes change sets every active phone (and every open invite) already has. */
async function cleanUp(store, familyId, now) {
  const activeSince = now.getTime() - CHANGE_TTL_MS;
  const cursors = (await store.listDevices(familyId))
    .filter((d) => d.lastSeenAt.getTime() >= activeSince)
    .map((d) => d.cursor);
  const pins = (await store.listInvites(familyId))
    .filter((i) => i.expiresAt > now)
    .map((i) => i.baseSeq);
  const all = [...cursors, ...pins];
  if (all.length) await store.deleteChangesThrough(familyId, Math.min(...all));
}

export async function leaveFamily({ user, body }, { store }) {
  if (!isDeviceId(body.deviceId)) return reply(400, { error: 'bad_device' });
  const family = await store.getFamilyOf(user.email);
  if (!family) return reply(200, { left: true });

  const device = await store.getDevice(body.deviceId);
  if (device && device.familyId === family._id && device.email === user.email) {
    await store.deleteDevice(body.deviceId);
  }
  // The person stays a member while another of their phones is still in.
  const stillIn = (await store.listDevices(family._id)).some((d) => d.email === user.email);
  if (stillIn) return reply(200, { left: true });

  const others = family.members.filter((m) => m !== user.email);
  if (others.length === 0) {
    await store.deleteFamily(family._id);
  } else {
    await store.removeMember(family._id, user.email);
    if (family.ownerEmail === user.email) await store.setOwner(family._id, others[0]);
  }
  return reply(200, { left: true });
}

/** Owner only: removes [body.email] and all their phones. */
export async function removeMember({ user, body }, { store }) {
  const family = await store.getFamilyOf(user.email);
  if (!family) return reply(403, { error: 'not_in_family' });
  if (family.ownerEmail !== user.email) return reply(403, { error: 'not_owner' });
  const email = typeof body.email === 'string' ? body.email.trim().toLowerCase() : '';
  if (email === user.email) return reply(400, { error: 'cannot_remove_self' });
  if (!family.members.includes(email)) return reply(404, { error: 'not_a_member' });

  await store.removeMember(family._id, email);
  await store.deleteDevicesOf(family._id, email);
  const updated = await store.getFamily(family._id);
  return reply(200, { family: familyView(updated, user.email) });
}
