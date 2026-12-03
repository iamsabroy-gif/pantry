import assert from 'node:assert/strict';
import { test } from 'node:test';

import {
  CHANGE_TTL_MS,
  MAX_MEMBERS,
  PULL_PAGE,
  createFamily,
  createInvite,
  familyInfo,
  generateInviteCode,
  joinFamily,
  leaveFamily,
  normalizeInviteCode,
  removeMember,
  sync,
} from '../netlify/functions/_lib/family.mjs';
import { signToken, verifyToken } from '../netlify/functions/_lib/otp.mjs';

const at = (iso) => new Date(iso);
const T0 = at('2026-12-03T10:00:00Z');

function memoryFamilyStore() {
  const families = new Map();
  const devices = new Map();
  const invites = new Map();
  const changes = []; // { familyId, seq, deviceId, items, createdAt }
  const counters = new Map();
  const clone = (v) => (v == null ? null : structuredClone(v));

  return {
    families,
    devices,
    invites,
    changes,
    getFamily: async (id) => clone(families.get(id)),
    getFamilyOf: async (email) => clone([...families.values()].find((f) => f.members.includes(email))),
    createFamily: async (doc) => {
      for (const m of doc.members) {
        if ([...families.values()].some((f) => f.members.includes(m))) throw new Error('dup member');
      }
      families.set(doc._id, clone(doc));
    },
    deleteFamily: async (id) => {
      families.delete(id);
      for (const [k, d] of devices) if (d.familyId === id) devices.delete(k);
      for (const [k, i] of invites) if (i.familyId === id) invites.delete(k);
      for (let i = changes.length - 1; i >= 0; i--) if (changes[i].familyId === id) changes.splice(i, 1);
    },
    addMember: async (id, email, max) => {
      const f = families.get(id);
      if (!f || f.members.length >= max) return false;
      if (!f.members.includes(email)) f.members.push(email);
      return true;
    },
    removeMember: async (id, email) => {
      const f = families.get(id);
      f.members = f.members.filter((m) => m !== email);
    },
    setOwner: async (id, email) => void (families.get(id).ownerEmail = email),
    getDevice: async (id) => clone(devices.get(id)),
    saveDevice: async (doc) => void devices.set(doc._id, clone(doc)),
    deleteDevice: async (id) => void devices.delete(id),
    deleteDevicesOf: async (familyId, email) => {
      for (const [k, d] of devices) if (d.familyId === familyId && d.email === email) devices.delete(k);
    },
    listDevices: async (familyId) => [...devices.values()].filter((d) => d.familyId === familyId).map(clone),
    setCursor: async (id, cursor, now) => {
      const d = devices.get(id);
      d.cursor = cursor;
      d.lastSeenAt = now;
    },
    saveInvite: async (doc) => void invites.set(doc._id, clone(doc)),
    getInvite: async (code) => clone(invites.get(code)),
    takeInvite: async (code, now) => {
      const i = invites.get(code);
      if (!i || i.expiresAt <= now) return null;
      invites.delete(code);
      return i;
    },
    listInvites: async (familyId) => [...invites.values()].filter((i) => i.familyId === familyId).map(clone),
    deleteInvite: async (code) => void invites.delete(code),
    appendChanges: async (familyId, deviceId, items, now) => {
      const f = families.get(familyId);
      f.seq += 1;
      changes.push({ familyId, seq: f.seq, deviceId, items: clone(items), createdAt: now });
      return f.seq;
    },
    getChanges: async (familyId, afterSeq, limit) =>
      changes
        .filter((c) => c.familyId === familyId && c.seq > afterSeq)
        .sort((a, b) => a.seq - b.seq)
        .slice(0, limit)
        .map(({ seq, deviceId, items }) => clone({ seq, deviceId, items })),
    oldestChangeSeq: async (familyId) => {
      const seqs = changes.filter((c) => c.familyId === familyId).map((c) => c.seq);
      return seqs.length ? Math.min(...seqs) : null;
    },
    deleteChangesThrough: async (familyId, seq) => {
      for (let i = changes.length - 1; i >= 0; i--) {
        if (changes[i].familyId === familyId && changes[i].seq <= seq) changes.splice(i, 1);
      }
    },
    bumpCounter: async (id) => {
      counters.set(id, (counters.get(id) ?? 0) + 1);
      return counters.get(id);
    },
  };
}

const owner = { sub: 'u1', email: 'owner@x.com' };
const kid = { sub: 'u2', email: 'kid@x.com' };
const gran = { sub: 'u3', email: 'gran@x.com' };
const DEV_A = 'deviceAAAA';
const DEV_B = 'deviceBBBB';
const DEV_C = 'deviceCCCC';

const item = (id, extra = {}) => ({
  t: 'stock_batches',
  id,
  op: 'u',
  row: { id, remaining: 1 },
  prev: null,
  ms: 1,
  ...extra,
});

async function familyWithKid() {
  const store = memoryFamilyStore();
  const deps = { store };
  const created = await createFamily({ user: owner, body: { deviceId: DEV_A }, now: T0 }, deps);
  assert.equal(created.status, 200);
  const inv = await createInvite(
    { user: owner, body: { deviceId: DEV_A, snapshot: 'SNAP', baseSeq: 0 }, now: T0 },
    deps,
  );
  assert.equal(inv.status, 200);
  const joined = await joinFamily({ user: kid, body: { code: inv.body.code, deviceId: DEV_B }, now: T0 }, deps);
  assert.equal(joined.status, 200);
  return { store, deps };
}

// ---- tokens and codes ------------------------------------------------------------

test('verifyToken accepts its own tokens and rejects forged or expired ones', () => {
  const token = signToken({ sub: 'u1', email: 'a@b.com' }, 'secret', T0);
  assert.deepEqual(verifyToken(token, 'secret', T0), { sub: 'u1', email: 'a@b.com' });
  assert.equal(verifyToken(token, 'other', T0), null);
  assert.equal(verifyToken(`${token}x`, 'secret', T0), null);
  assert.equal(verifyToken(token, 'secret', at('2027-02-01T00:00:00Z')), null);
  assert.equal(verifyToken('a.b', 'secret', T0), null);
  assert.equal(verifyToken(null, 'secret', T0), null);

  // A payload edit breaks the signature.
  const [h, , s] = token.split('.');
  const forged = Buffer.from(JSON.stringify({ sub: 'u9', email: 'x@y.com', exp: 9e9 })).toString('base64url');
  assert.equal(verifyToken(`${h}.${forged}.${s}`, 'secret', T0), null);
});

test('invite codes: 8 unambiguous characters, typed loosely', () => {
  for (let i = 0; i < 100; i++) assert.match(generateInviteCode(), /^[A-HJ-NP-Z2-9]{8}$/);
  assert.equal(normalizeInviteCode(' abcd-2345 '), 'ABCD2345');
  assert.equal(normalizeInviteCode('ABCD234'), null);
  assert.equal(normalizeInviteCode('ABCD2340'), null); // 0 is never used
  assert.equal(normalizeInviteCode(42), null);
});

// ---- create, invite, join ------------------------------------------------------------

test('create, invite and join: the snapshot goes to the new phone once', async () => {
  const store = memoryFamilyStore();
  const deps = { store };
  assert.deepEqual((await familyInfo({ user: owner }, deps)).body, { family: null });

  const created = await createFamily({ user: owner, body: { deviceId: DEV_A }, now: T0 }, deps);
  assert.deepEqual(created.body.family.members, ['owner@x.com']);
  assert.equal(created.body.family.isOwner, true);
  assert.equal((await createFamily({ user: owner, body: { deviceId: DEV_A }, now: T0 }, deps)).status, 409);

  const inv = await createInvite(
    { user: owner, body: { deviceId: DEV_A, snapshot: 'SNAP', baseSeq: 0 }, now: T0 },
    deps,
  );
  assert.equal(inv.status, 200);
  assert.match(inv.body.code, /^[A-HJ-NP-Z2-9]{8}$/);

  const typed = `${inv.body.code.slice(0, 4).toLowerCase()}-${inv.body.code.slice(4)}`;
  const joined = await joinFamily({ user: kid, body: { code: typed, deviceId: DEV_B }, now: T0 }, deps);
  assert.equal(joined.status, 200);
  assert.equal(joined.body.snapshot, 'SNAP');
  assert.equal(joined.body.cursor, 0);
  assert.deepEqual(joined.body.family.members, ['owner@x.com', 'kid@x.com']);
  assert.equal(joined.body.family.isOwner, false);
  assert.equal(store.invites.size, 0, 'invite and its snapshot are deleted');

  const again = await joinFamily({ user: gran, body: { code: inv.body.code, deviceId: DEV_C }, now: T0 }, deps);
  assert.equal(again.status, 404);
});

test('join refusals: expired code, other family, full family, too many tries', async () => {
  const { store, deps } = await familyWithKid();
  const invite = async (now = T0) =>
    (await createInvite({ user: owner, body: { deviceId: DEV_A, snapshot: 'S', baseSeq: 0 }, now }, deps)).body.code;

  const old = await invite();
  const late = await joinFamily({ user: gran, body: { code: old, deviceId: DEV_C }, now: at('2026-12-11T10:00:00Z') }, deps);
  assert.equal(late.body.error, 'invalid_code');

  // gran owns another family.
  await createFamily({ user: gran, body: { deviceId: DEV_C }, now: T0 }, deps);
  const other = await joinFamily({ user: gran, body: { code: await invite(), deviceId: DEV_C }, now: T0 }, deps);
  assert.equal(other.body.error, 'already_in_family');

  const fam = [...store.families.values()].find((f) => f.ownerEmail === owner.email);
  fam.members = [owner.email, ...Array.from({ length: MAX_MEMBERS - 1 }, (_, i) => `m${i}@x.com`)];
  const full = await joinFamily({ user: { sub: 'u9', email: 'new@x.com' }, body: { code: await invite(), deviceId: 'deviceNEW1' }, now: T0 }, deps);
  assert.equal(full.body.error, 'family_full');

  const spammer = { sub: 'u8', email: 'spam@x.com' };
  let last;
  for (let i = 0; i < 11; i++) {
    last = await joinFamily({ user: spammer, body: { code: 'AAAA-AAAA', deviceId: 'deviceSPAM' }, now: T0 }, deps);
  }
  assert.equal(last.status, 429);
});

test('only the newest 3 invites are kept (each holds a snapshot)', async () => {
  const store = memoryFamilyStore();
  const deps = { store };
  await createFamily({ user: owner, body: { deviceId: DEV_A }, now: T0 }, deps);
  for (let i = 0; i < 5; i++) {
    const now = new Date(T0.getTime() + i * 1000);
    await createInvite({ user: owner, body: { deviceId: DEV_A, snapshot: `S${i}`, baseSeq: 0 }, now }, deps);
  }
  assert.deepEqual([...store.invites.values()].map((i) => i.snapshot).sort(), ['S2', 'S3', 'S4']);
});

test('invite and sync need a registered device in the caller\'s family', async () => {
  const { deps } = await familyWithKid();
  const stranger = { sub: 'u7', email: 'x@y.com' };
  assert.equal((await sync({ user: stranger, body: { deviceId: DEV_A, cursor: 0 }, now: T0 }, deps)).status, 403);
  assert.equal((await sync({ user: kid, body: { deviceId: DEV_A, cursor: 0 }, now: T0 }, deps)).status, 403);
  const inv = await createInvite({ user: kid, body: { deviceId: 'deviceZZZZ', snapshot: 'S', baseSeq: 0 }, now: T0 }, deps);
  assert.equal(inv.status, 403);
});

// ---- sync ------------------------------------------------------------------------------

test('a change reaches the other phone and is deleted once both have it', async () => {
  const { store, deps } = await familyWithKid();

  const pushed = await sync({ user: owner, body: { deviceId: DEV_A, cursor: 0, push: [item('b1')] }, now: T0 }, deps);
  assert.equal(pushed.status, 200);
  assert.equal(pushed.body.pushedSeq, 1);
  assert.deepEqual(pushed.body.changes, [], 'own changes are not sent back');
  assert.equal(pushed.body.upTo, 1);
  assert.equal(store.changes.length, 1);

  const pulled = await sync({ user: kid, body: { deviceId: DEV_B, cursor: 0 }, now: T0 }, deps);
  assert.deepEqual(pulled.body.changes.map((c) => c.seq), [1]);
  assert.equal(pulled.body.changes[0].items[0].id, 'b1');
  assert.equal(store.changes.length, 1, 'kept until the kid acknowledges');

  // Owner acknowledged 1 by passing upTo; the kid acknowledges now.
  await sync({ user: owner, body: { deviceId: DEV_A, cursor: 1 }, now: T0 }, deps);
  assert.equal(store.changes.length, 1);
  await sync({ user: kid, body: { deviceId: DEV_B, cursor: 1 }, now: T0 }, deps);
  assert.equal(store.changes.length, 0, 'everyone has it: gone from the server');
});

test('pulls are paged; bad input is refused', async () => {
  const { deps } = await familyWithKid();
  for (let i = 0; i < PULL_PAGE + 5; i++) {
    await sync({ user: owner, body: { deviceId: DEV_A, cursor: i, push: [item(`b${i}`)] }, now: T0 }, deps);
  }
  const first = await sync({ user: kid, body: { deviceId: DEV_B, cursor: 0 }, now: T0 }, deps);
  assert.equal(first.body.changes.length, PULL_PAGE);
  assert.equal(first.body.more, true);
  const second = await sync({ user: kid, body: { deviceId: DEV_B, cursor: first.body.upTo }, now: T0 }, deps);
  assert.equal(second.body.changes.length, 5);
  assert.equal(second.body.more, false);

  const head = PULL_PAGE + 5;
  const bad = (push) => sync({ user: owner, body: { deviceId: DEV_A, cursor: head, push }, now: T0 }, deps);
  assert.equal((await bad([{ ...item('x'), t: 'users' }])).status, 400);
  assert.equal((await bad([{ ...item('x'), op: 'd' }])).status, 400, 'a delete carries no row');
  assert.equal((await bad([{ t: 'products', id: 'p', op: 'd', row: null, ms: 1 }])).status, 200);
  assert.equal((await sync({ user: owner, body: { deviceId: DEV_A, cursor: 999 }, now: T0 }, deps)).status, 400);
});

test('an open invite keeps the changes its snapshot will need', async () => {
  const { store, deps } = await familyWithKid();
  const inv = await createInvite({ user: owner, body: { deviceId: DEV_A, snapshot: 'S', baseSeq: 0 }, now: T0 }, deps);
  await sync({ user: owner, body: { deviceId: DEV_A, cursor: 0, push: [item('b1')] }, now: T0 }, deps);
  await sync({ user: owner, body: { deviceId: DEV_A, cursor: 1 }, now: T0 }, deps);
  await sync({ user: kid, body: { deviceId: DEV_B, cursor: 1 }, now: T0 }, deps);
  assert.equal(store.changes.length, 1, 'pinned by the invite at seq 0');

  const joined = await joinFamily({ user: gran, body: { code: inv.body.code, deviceId: DEV_C }, now: T0 }, deps);
  assert.equal(joined.body.cursor, 0);
  const pulled = await sync({ user: gran, body: { deviceId: DEV_C, cursor: 0 }, now: T0 }, deps);
  assert.deepEqual(pulled.body.changes.map((c) => c.seq), [1]);
  await sync({ user: gran, body: { deviceId: DEV_C, cursor: 1 }, now: T0 }, deps);
  assert.equal(store.changes.length, 0);
});

test('a phone offline past the 30-day expiry must get a fresh copy', async () => {
  const { store, deps } = await familyWithKid();
  await sync({ user: owner, body: { deviceId: DEV_A, cursor: 0, push: [item('b1')] }, now: T0 }, deps);
  // The 30-day expiry index deletes it while the kid is away.
  store.changes.length = 0;
  const later = new Date(T0.getTime() + CHANGE_TTL_MS + 1000);
  const r = await sync({ user: kid, body: { deviceId: DEV_B, cursor: 0 }, now: later }, deps);
  assert.equal(r.status, 410);
  assert.equal(r.body.error, 'resync_needed');

  // An invite can't be built on a snapshot the server can't top up either.
  const inv = await createInvite({ user: kid, body: { deviceId: DEV_B, snapshot: 'S', baseSeq: 0 }, now: later }, deps);
  assert.equal(inv.body.error, 'sync_first');
});

test('a phone idle for 30 days no longer holds changes back', async () => {
  const { store, deps } = await familyWithKid();
  const later = new Date(T0.getTime() + CHANGE_TTL_MS + 1000);
  await sync({ user: owner, body: { deviceId: DEV_A, cursor: 0, push: [item('b1')] }, now: later }, deps);
  await sync({ user: owner, body: { deviceId: DEV_A, cursor: 1 }, now: later }, deps);
  assert.equal(store.changes.length, 0, 'the kid last synced at T0');
});

// ---- leave and remove ---------------------------------------------------------------------

test('leaving: ownership passes on; the last one out deletes everything', async () => {
  const { store, deps } = await familyWithKid();
  await sync({ user: owner, body: { deviceId: DEV_A, cursor: 0, push: [item('b1')] }, now: T0 }, deps);

  assert.equal((await leaveFamily({ user: owner, body: { deviceId: DEV_A } }, deps)).status, 200);
  const info = await familyInfo({ user: kid }, deps);
  assert.deepEqual(info.body.family.members, ['kid@x.com']);
  assert.equal(info.body.family.isOwner, true);
  assert.equal((await familyInfo({ user: owner }, deps)).body.family, null);

  await leaveFamily({ user: kid, body: { deviceId: DEV_B } }, deps);
  assert.equal(store.families.size, 0);
  assert.equal(store.changes.length, 0);
  assert.equal(store.devices.size, 0);
});

test('a person with two phones stays a member until both leave', async () => {
  const { deps } = await familyWithKid();
  const inv = await createInvite({ user: kid, body: { deviceId: DEV_B, snapshot: 'S', baseSeq: 0 }, now: T0 }, deps);
  const second = await joinFamily({ user: kid, body: { code: inv.body.code, deviceId: 'deviceKID2' }, now: T0 }, deps);
  assert.equal(second.status, 200);
  assert.deepEqual(second.body.family.members, ['owner@x.com', 'kid@x.com']);

  await leaveFamily({ user: kid, body: { deviceId: DEV_B } }, deps);
  assert.ok((await familyInfo({ user: kid }, deps)).body.family);
  await leaveFamily({ user: kid, body: { deviceId: 'deviceKID2' } }, deps);
  assert.equal((await familyInfo({ user: kid }, deps)).body.family, null);
});

test('the owner can remove a member, whose phones then stop syncing', async () => {
  const { deps } = await familyWithKid();
  assert.equal((await removeMember({ user: kid, body: { email: owner.email } }, deps)).body.error, 'not_owner');
  assert.equal((await removeMember({ user: owner, body: { email: owner.email } }, deps)).status, 400);

  const r = await removeMember({ user: owner, body: { email: 'KID@x.com' } }, deps);
  assert.deepEqual(r.body.family.members, ['owner@x.com']);
  const s = await sync({ user: kid, body: { deviceId: DEV_B, cursor: 0 }, now: T0 }, deps);
  assert.equal(s.body.error, 'not_in_family');
});
