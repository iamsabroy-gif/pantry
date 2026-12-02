import assert from 'node:assert/strict';
import { test } from 'node:test';

import {
  MAX_EMAILS_PER_DAY,
  checkEmailLimits,
  codeMatches,
  generateCode,
  hashCode,
  maskEmail,
  normalizeEmail,
  signToken,
} from '../netlify/functions/_lib/otp.mjs';
import { requestOtp, verifyOtp } from '../netlify/functions/_lib/service.mjs';

const env = { OTP_PEPPER: 'pepper', JWT_SECRET: 'secret' };
const at = (iso) => new Date(iso);

function memoryStore() {
  const otps = new Map();
  const counters = new Map();
  const users = new Map();
  return {
    otps,
    users,
    getOtp: async (email) => (otps.has(email) ? { ...otps.get(email) } : null),
    saveOtp: async (doc) => void otps.set(doc.email, { ...doc }),
    deleteOtp: async (email) => void otps.delete(email),
    incrementAttempts: async (email) => {
      const doc = otps.get(email);
      doc.attempts += 1;
      return doc.attempts;
    },
    bumpCounter: async (id) => {
      counters.set(id, (counters.get(id) ?? 0) + 1);
      return counters.get(id);
    },
    upsertUser: async (email, now) => {
      if (!users.has(email)) users.set(email, { id: `u${users.size + 1}`, createdAt: now });
      users.get(email).lastLoginAt = now;
      return users.get(email).id;
    },
  };
}

function memoryMail() {
  const sent = [];
  return {
    sent,
    alerts: [],
    fail: false,
    async sendCode(email, code) {
      if (this.fail) throw new Error('smtp down');
      sent.push({ email, code });
    },
    async sendAlert(text) {
      this.alerts.push(text);
    },
  };
}

function setup() {
  const store = memoryStore();
  const mail = memoryMail();
  return { store, mail, deps: { store, mail, env } };
}

const decode = (token) => JSON.parse(Buffer.from(token.split('.')[1], 'base64url').toString());

// ---- pure helpers -------------------------------------------------------------

test('codes are always 6 digits, including leading zeros', () => {
  assert.equal(generateCode(() => 42), '000042');
  assert.equal(generateCode(() => 999_999), '999999');
  for (let i = 0; i < 200; i++) assert.match(generateCode(), /^\d{6}$/);
});

test('hash depends on email and pepper; match is exact', () => {
  const h = hashCode('pepper', 'a@b.com', '123456');
  assert.notEqual(h, hashCode('pepper', 'c@d.com', '123456'));
  assert.notEqual(h, hashCode('other', 'a@b.com', '123456'));
  assert.ok(codeMatches('pepper', 'a@b.com', '123456', h));
  assert.ok(!codeMatches('pepper', 'a@b.com', '123457', h));
  assert.ok(!codeMatches('pepper', 'a@b.com', '123456', 'not-hex'));
});

test('email normalisation and masking', () => {
  assert.equal(normalizeEmail('  IamSabRoy@Gmail.COM '), 'iamsabroy@gmail.com');
  assert.equal(maskEmail('iamsabroy@gmail.com'), 'i•••••••y@gmail.com');
  assert.equal(maskEmail('ab@x.io'), 'a•@x.io');
});

test('per-email limits: 60 s resend, 5 codes per hour, window resets', () => {
  const t0 = at('2026-12-01T10:00:00Z');
  const first = checkEmailLimits(null, t0);
  assert.deepEqual(first, { ok: true, sentCount: 1, windowStart: t0 });

  const doc = { updatedAt: t0, windowStart: t0, sentCount: 1 };
  assert.deepEqual(checkEmailLimits(doc, at('2026-12-01T10:00:30Z')), { ok: false, retryAfter: 30 });

  const full = { updatedAt: at('2026-12-01T10:30:00Z'), windowStart: t0, sentCount: 5 };
  assert.equal(checkEmailLimits(full, at('2026-12-01T10:40:00Z')).ok, false);
  assert.equal(checkEmailLimits(full, at('2026-12-01T11:00:00Z')).sentCount, 1);
});

test('token carries sub, email and a 30-day expiry', () => {
  const token = signToken({ sub: 'u1', email: 'a@b.com' }, 'secret', at('2026-12-01T00:00:00Z'));
  const p = decode(token);
  assert.equal(p.sub, 'u1');
  assert.equal(p.email, 'a@b.com');
  assert.equal(p.exp - p.iat, 30 * 24 * 3600);
});

// ---- request → verify flow -----------------------------------------------------

test('request then verify signs in and creates the user once', async () => {
  const { store, mail, deps } = setup();
  const now = at('2026-12-01T10:00:00Z');

  const r = await requestOtp({ email: ' New@User.com ', ip: '1.1.1.1', now }, deps);
  assert.equal(r.status, 200);
  assert.equal(mail.sent[0].email, 'new@user.com');
  assert.ok(!JSON.stringify([...store.otps.values()]).includes(mail.sent[0].code), 'code stored only as hash');

  const v = await verifyOtp({ email: 'new@user.com', code: mail.sent[0].code, now }, deps);
  assert.equal(v.status, 200);
  assert.equal(decode(v.body.token).email, 'new@user.com');
  assert.equal(store.users.size, 1);

  const again = await verifyOtp({ email: 'new@user.com', code: mail.sent[0].code, now }, deps);
  assert.deepEqual(again.body, { error: 'expired' }, 'a code works only once');
});

test('wrong codes count down, and the 5th wrong try deletes the code', async () => {
  const { store, mail, deps } = setup();
  const now = at('2026-12-01T10:00:00Z');
  await requestOtp({ email: 'a@b.com', now }, deps);
  const wrong = mail.sent[0].code === '000000' ? '111111' : '000000';

  for (let left = 4; left >= 1; left--) {
    const v = await verifyOtp({ email: 'a@b.com', code: wrong, now }, deps);
    assert.deepEqual(v.body, { error: 'wrong_code', attemptsLeft: left });
  }
  const fifth = await verifyOtp({ email: 'a@b.com', code: wrong, now }, deps);
  assert.equal(fifth.status, 429);
  assert.equal(store.otps.size, 0);

  const right = await verifyOtp({ email: 'a@b.com', code: mail.sent[0].code, now }, deps);
  assert.deepEqual(right.body, { error: 'expired' }, 'even the right code fails after lockout');
});

test('codes expire after 10 minutes', async () => {
  const { mail, deps } = setup();
  await requestOtp({ email: 'a@b.com', now: at('2026-12-01T10:00:00Z') }, deps);
  const v = await verifyOtp({ email: 'a@b.com', code: mail.sent[0].code, now: at('2026-12-01T10:10:00Z') }, deps);
  assert.deepEqual(v.body, { error: 'expired' });
});

test('a new code replaces the old one', async () => {
  const { mail, deps } = setup();
  await requestOtp({ email: 'a@b.com', now: at('2026-12-01T10:00:00Z') }, { ...deps, rand: () => 111111 });
  await requestOtp({ email: 'a@b.com', now: at('2026-12-01T10:01:00Z') }, { ...deps, rand: () => 222222 });
  const now = at('2026-12-01T10:02:00Z');
  assert.equal((await verifyOtp({ email: 'a@b.com', code: '111111', now }, deps)).body.error, 'wrong_code');
  assert.equal((await verifyOtp({ email: 'a@b.com', code: '222222', now }, deps)).status, 200);
  assert.equal(mail.sent.length, 2);
});

test('rate limits: resend wait, per-IP cap and invalid input', async () => {
  const { deps } = setup();
  const now = at('2026-12-01T10:00:00Z');
  assert.equal((await requestOtp({ email: 'nope', now }, deps)).status, 400);
  await requestOtp({ email: 'a@b.com', now }, deps);
  const resend = await requestOtp({ email: 'a@b.com', now: at('2026-12-01T10:00:20Z') }, deps);
  assert.deepEqual(resend.body, { error: 'rate_limited', retryAfter: 40 });

  let last;
  for (let i = 0; i < 11; i++) last = await requestOtp({ email: `u${i}@b.com`, ip: '9.9.9.9', now }, deps);
  assert.equal(last.status, 429);
});

test(`global cap: email ${MAX_EMAILS_PER_DAY + 1} of the day is refused and alerts once`, async () => {
  const { mail, deps } = setup();
  const now = at('2026-12-01T10:00:00Z');
  for (let i = 0; i < MAX_EMAILS_PER_DAY; i++) await requestOtp({ email: `u${i}@b.com`, now }, deps);
  const over = await requestOtp({ email: 'late@b.com', now }, deps);
  const over2 = await requestOtp({ email: 'later@b.com', now }, deps);
  assert.equal(over.status, 503);
  assert.equal(over2.status, 503);
  assert.equal(mail.sent.length, MAX_EMAILS_PER_DAY);
  assert.equal(mail.alerts.length, 1);
});

test('a failed email removes the stored code', async () => {
  const { store, mail, deps } = setup();
  mail.fail = true;
  const r = await requestOtp({ email: 'a@b.com', now: at('2026-12-01T10:00:00Z') }, deps);
  assert.deepEqual(r.body, { error: 'send_failed' });
  assert.equal(store.otps.size, 0);
});
