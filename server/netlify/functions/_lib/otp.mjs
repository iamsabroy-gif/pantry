// Pure OTP helpers: no I/O, unit-tested in test/otp.test.mjs.
import { createHmac, randomInt, timingSafeEqual } from 'node:crypto';

export const CODE_TTL_MS = 10 * 60 * 1000;
export const RESEND_AFTER_MS = 60 * 1000;
export const EMAIL_WINDOW_MS = 60 * 60 * 1000;
export const MAX_CODES_PER_EMAIL_WINDOW = 5;
export const MAX_REQUESTS_PER_IP_HOUR = 10;
export const MAX_EMAILS_PER_DAY = 100;
export const MAX_VERIFY_ATTEMPTS = 5;
export const TOKEN_TTL_SECONDS = 30 * 24 * 60 * 60;

const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/;

export function normalizeEmail(raw) {
  return typeof raw === 'string' ? raw.trim().toLowerCase() : '';
}

export function isValidEmail(email) {
  return email.length <= 254 && EMAIL_RE.test(email);
}

export function isValidCode(code) {
  return typeof code === 'string' && /^\d{6}$/.test(code);
}

/** 6 digits from a CSPRNG, zero-padded ("004211"). */
export function generateCode(rand = randomInt) {
  return String(rand(0, 1_000_000)).padStart(6, '0');
}

/** HMAC of email+code, so the stored value is useless without the server pepper. */
export function hashCode(pepper, email, code) {
  return createHmac('sha256', pepper).update(`${email}:${code}`).digest('hex');
}

export function codeMatches(pepper, email, code, storedHash) {
  const a = Buffer.from(hashCode(pepper, email, code), 'hex');
  const b = Buffer.from(storedHash ?? '', 'hex');
  return a.length === b.length && timingSafeEqual(a, b);
}

export function maskEmail(email) {
  const [user, domain] = email.split('@');
  if (!domain) return '•••';
  if (user.length <= 2) return `${user[0] ?? ''}•@${domain}`;
  return `${user[0]}${'•'.repeat(user.length - 2)}${user.at(-1)}@${domain}`;
}

/** UTC keys for the counters in the `limits` collection. */
export function dayKey(now) {
  return now.toISOString().slice(0, 10);
}

export function hourKey(now) {
  return now.toISOString().slice(0, 13);
}

/**
 * Per-email resend and window rules.
 * Returns { ok: true, sentCount, windowStart } or { ok: false, retryAfter } (seconds).
 */
export function checkEmailLimits(existing, now) {
  if (!existing) return { ok: true, sentCount: 1, windowStart: now };

  const sinceLast = now - existing.updatedAt;
  if (sinceLast < RESEND_AFTER_MS) {
    return { ok: false, retryAfter: Math.ceil((RESEND_AFTER_MS - sinceLast) / 1000) };
  }

  const windowAge = now - existing.windowStart;
  if (windowAge >= EMAIL_WINDOW_MS) {
    return { ok: true, sentCount: 1, windowStart: now };
  }
  if (existing.sentCount >= MAX_CODES_PER_EMAIL_WINDOW) {
    return { ok: false, retryAfter: Math.ceil((EMAIL_WINDOW_MS - windowAge) / 1000) };
  }
  return { ok: true, sentCount: existing.sentCount + 1, windowStart: existing.windowStart };
}

/** Minimal HS256 JWT. The server only issues tokens in v1; nothing verifies them yet. */
export function signToken({ sub, email }, secret, now) {
  const iat = Math.floor(now.getTime() / 1000);
  const enc = (obj) => Buffer.from(JSON.stringify(obj)).toString('base64url');
  const body = `${enc({ alg: 'HS256', typ: 'JWT' })}.${enc({ sub, email, iat, exp: iat + TOKEN_TTL_SECONDS })}`;
  const sig = createHmac('sha256', secret).update(body).digest('base64url');
  return `${body}.${sig}`;
}
