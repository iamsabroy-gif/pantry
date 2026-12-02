// Sign-in rules (§3 and §6 of login_implementation.md), written against a small store interface
// so tests can run them with an in-memory store instead of MongoDB.
//
// store: getOtp(email), saveOtp(doc), deleteOtp(email), incrementAttempts(email),
//        bumpCounter(id, expiresAt) -> new count, upsertUser(email, now) -> user id (string)
// mail:  sendCode(email, code), sendAlert(text)
import {
  CODE_TTL_MS,
  MAX_EMAILS_PER_DAY,
  MAX_REQUESTS_PER_IP_HOUR,
  MAX_VERIFY_ATTEMPTS,
  RESEND_AFTER_MS,
  checkEmailLimits,
  codeMatches,
  dayKey,
  generateCode,
  hashCode,
  hourKey,
  isValidCode,
  isValidEmail,
  maskEmail,
  normalizeEmail,
  signToken,
} from './otp.mjs';

const HOUR_MS = 60 * 60 * 1000;
const DAY_MS = 24 * HOUR_MS;

const reply = (status, body) => ({ status, body });

export async function requestOtp({ email: rawEmail, ip, now = new Date() }, { store, mail, env, rand }) {
  const email = normalizeEmail(rawEmail);
  if (!isValidEmail(email)) return reply(400, { error: 'invalid_email' });

  if (ip) {
    const ipCount = await store.bumpCounter(`ip:${ip}:${hourKey(now)}`, new Date(now.getTime() + HOUR_MS));
    if (ipCount > MAX_REQUESTS_PER_IP_HOUR) return reply(429, { error: 'rate_limited', retryAfter: 3600 });
  }

  const existing = await store.getOtp(email);
  const limits = checkEmailLimits(existing, now);
  if (!limits.ok) return reply(429, { error: 'rate_limited', retryAfter: limits.retryAfter });

  // Global cap protects the Gmail account; alert the owner once, on the first email over the cap.
  const dayCount = await store.bumpCounter(`day:${dayKey(now)}`, new Date(now.getTime() + 2 * DAY_MS));
  if (dayCount > MAX_EMAILS_PER_DAY) {
    if (dayCount === MAX_EMAILS_PER_DAY + 1) {
      await mail.sendAlert(`Pantry sign-in hit the daily cap of ${MAX_EMAILS_PER_DAY} emails on ${dayKey(now)}.`).catch(() => {});
    }
    return reply(503, { error: 'busy' });
  }

  const code = generateCode(rand);
  await store.saveOtp({
    email,
    codeHash: hashCode(env.OTP_PEPPER, email, code),
    expiresAt: new Date(now.getTime() + CODE_TTL_MS),
    attempts: 0,
    sentCount: limits.sentCount,
    windowStart: limits.windowStart,
    updatedAt: now,
    ip: ip ?? null,
  });

  try {
    await mail.sendCode(email, code);
  } catch (err) {
    await store.deleteOtp(email);
    console.error(`OTP email to ${maskEmail(email)} failed: ${err?.message}`);
    return reply(503, { error: 'send_failed' });
  }

  return reply(200, { sent: true, resendAfter: RESEND_AFTER_MS / 1000 });
}

export async function verifyOtp({ email: rawEmail, code, now = new Date() }, { store, env }) {
  const email = normalizeEmail(rawEmail);
  if (!isValidEmail(email)) return reply(400, { error: 'invalid_email' });
  if (!isValidCode(code)) return reply(400, { error: 'wrong_code', attemptsLeft: null });

  const otp = await store.getOtp(email);
  if (!otp || otp.expiresAt <= now) return reply(400, { error: 'expired' });

  if (otp.attempts >= MAX_VERIFY_ATTEMPTS) {
    await store.deleteOtp(email);
    return reply(429, { error: 'too_many_attempts' });
  }

  if (!codeMatches(env.OTP_PEPPER, email, code, otp.codeHash)) {
    const attempts = await store.incrementAttempts(email);
    if (attempts >= MAX_VERIFY_ATTEMPTS) {
      await store.deleteOtp(email);
      return reply(429, { error: 'too_many_attempts' });
    }
    return reply(400, { error: 'wrong_code', attemptsLeft: MAX_VERIFY_ATTEMPTS - attempts });
  }

  await store.deleteOtp(email); // one use only
  const userId = await store.upsertUser(email, now);
  return reply(200, { token: signToken({ sub: userId, email }, env.JWT_SECRET, now), email });
}
