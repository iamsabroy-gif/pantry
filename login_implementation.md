# Pantry: email OTP login (implementation plan)

Status: draft for review. Revised 2026-12-01: our own OTP logic on MongoDB Atlas plus Gmail,
replacing Supabase Auth.
Target: Android first, same Flutter app as [implementation.md](implementation.md)

## 1. Goal

**Anyone** can sign in with their email:
1. Enter an email. The server generates a 6-digit code, stores its hash, and emails the code from
   **iamsabroy@gmail.com**.
2. Enter the code. The server checks it against that email and returns a session token.
3. You stay signed in until you sign out.

The first successful sign-in creates the user record.

### In scope
- Email → code → verify → session, resend after 60 s, sign out.
- Our own code generation, storage, expiry, attempt limits and rate limits.
- Open sign-up (any email), protected against abuse (§6).

### Out of scope
- Passwords, social login, SMS.
- Syncing the pantry to the cloud. **The inventory stays local**; login only gates opening the app.
  (Since 2026-12-03, signing in also enables family sharing, which passes changes between phones:
  see [family_sharing.md](family_sharing.md).)
- Several users on one phone (one local DB; a different account on the same phone sees the same data).

## 2. Why there is a server function

The phone can't do this alone:
- To send mail, it would need the Gmail App Password inside the APK. Anyone could extract it and send mail as you.
- To check codes, it would need the MongoDB credentials inside the APK, so anyone could read or edit every user.
- A code checked on the phone can be skipped by editing the app.

MongoDB Atlas used to host functions and an HTTP "Data API", but both reached **end of life on 30 Sep 2025**.
So a small HTTPS function holds the secrets and does the work. The app only talks to that function.

```
Flutter app ──HTTPS──► Netlify Function (Node) ──► MongoDB Atlas (users, otps)
                                 └──SMTP (Gmail App Password)──► user's inbox
```

### Hosting choices (none pause after 7 days)
| Part | Choice | Free tier behaviour |
|---|---|---|
| Function | **Netlify Functions** (Node, `netlify/functions/`) | Doesn't pause; a cold start adds about 1 s after idle. New accounts get 300 credits a month, far more than login needs. Exceeding the free limit suspends the site until the month resets |
| Database | **MongoDB Atlas Free cluster (M0)**, region Mumbai | **Paused after 30 days with no connections** (an email warns you 7 days before). Any sign-in connects, and a daily keep-alive (§7) guarantees it |
| Email | **Gmail SMTP** as iamsabroy@gmail.com with an App Password | About 500 emails a day. The server caps at 100 a day (§6) to protect the account |

Alternatives: Vercel Functions work the same way. Cloudflare Workers never cold-start, but the MongoDB Node
driver and SMTP are awkward there. Render's free tier sleeps after 15 minutes, so avoid it.

## 3. API (two endpoints, JSON over HTTPS)

**`POST /api/otp/request`** `{ "email": "a@b.com" }`
1. Normalise: trim and lowercase. Reject a bad format with `400`.
2. Rate limits (§6). When a limit is hit, return `429` with `retryAfter` seconds.
3. Generate the code with `crypto.randomInt(0, 1_000_000)` and zero-pad it to 6 digits. Never use `Math.random`.
4. Store `codeHash = HMAC-SHA256(OTP_PEPPER, email + ":" + code)`, `expiresAt = now + 10 min`, `attempts = 0`
   in `otps`, replacing any earlier code for that email (the newest code wins).
5. Send the email (§5). If sending fails, delete the `otps` row and return `503` ("Couldn't send the email. Try again.").
6. Return `200 { "sent": true, "resendAfter": 60 }`.

**`POST /api/otp/verify`** `{ "email": "a@b.com", "code": "123456" }`
1. Normalise the email. The code must be exactly 6 digits.
2. Load the `otps` row for the email. Missing or expired → `400 { "error": "expired" }`.
3. If `attempts >= 5` → delete the row, `429 { "error": "too_many_attempts" }`.
4. Compare `HMAC(code)` with `codeHash` using `crypto.timingSafeEqual`. On a mismatch, increment `attempts` →
   `400 { "error": "wrong_code", "attemptsLeft": n }`.
5. On a match: **delete the row** (one use only), and upsert the user
   (`$setOnInsert: createdAt`, `$set: lastLoginAt`, `verified: true`).
6. Return `200 { "token": "<JWT>", "email": "a@b.com" }`. The JWT is HS256 signed with `JWT_SECRET`,
   `sub = user _id`, `email`, and it expires in 30 days.

`GET /api/health` runs `db.command({ ping: 1 })` and returns `200`. The keep-alive job (§7) uses it.

All responses go out with `Cache-Control: no-store`. Errors never echo the code.

## 4. MongoDB (database `pantry`)

**users**
```js
{ _id: ObjectId, email: "a@b.com", verified: true, createdAt: Date, lastLoginAt: Date }
// index: { email: 1 } unique
```

**otps** (one active code per email)
```js
{ _id: ObjectId, email: "a@b.com", codeHash: "hex", expiresAt: Date, attempts: 0,
  sentCount: 1, windowStart: Date, updatedAt: Date, ip: "1.2.3.4" }
// index: { email: 1 } unique
// index: { expiresAt: 1 }, { expireAfterSeconds: 3600 }   // Mongo cleans up an hour after expiry
```
The TTL cleanup runs about once a minute and can lag, so **always check `expiresAt` in code too**.
Per-email rate-limit counters live on this row (`sentCount`, `windowStart`).

**limits** (global and per-IP counters)
```js
{ _id: "day:2026-12-01", count: 37, expiresAt: Date }          // global daily email count
{ _id: "ip:1.2.3.4:2026-12-01T10", count: 4, expiresAt: Date } // per-IP per hour
// index: { expiresAt: 1 }, { expireAfterSeconds: 0 }
```
Increment with `findOneAndUpdate({ _id }, { $inc: { count: 1 }, $setOnInsert: { expiresAt } }, { upsert: true })`.

Atlas setup:
- Create a database user `pantry-fn` with `readWrite` on `pantry` only.
- **Network access:** Netlify functions have no fixed IP, so the allowlist has to be `0.0.0.0/0`.
  Use a long random password, and keep the connection string only in Netlify's environment variables.
- Reuse the `MongoClient` across warm calls (create it outside the handler) so each call doesn't open a new connection.

## 5. Email (Gmail SMTP)

- Google Account (iamsabroy@gmail.com) → turn on 2-Step Verification → App passwords → create one for "Pantry".
- `nodemailer` transport: `smtp.gmail.com`, port 465, `secure: true`, `user: iamsabroy@gmail.com`, `pass: GMAIL_APP_PASSWORD`.
- From: `"Pantry" <iamsabroy@gmail.com>`. Subject: `Your Pantry code: 123456` (lets the phone suggest the code).
- Body (plain text):
  ```
  Your Pantry sign-in code is 123456. It expires in 10 minutes.
  If you didn't ask for it, ignore this email.
  ```
- Mail from a personal Gmail to other people can land in Spam at first. The text tells new users to check Spam (§8).

## 6. Abuse protection (needed because sign-up is open)

With no limits, anyone could make your Gmail send codes to thousands of addresses. Gmail would then lock or
suspend iamsabroy@gmail.com.

| Limit | Value | Where |
|---|---|---|
| Resend to the same email | once per 60 s | `otps.updatedAt` |
| Codes per email | 5 per hour | `otps.sentCount` / `windowStart` |
| Requests per IP | 10 per hour | `limits` `ip:…` (from the `x-nf-client-connection-ip` header) |
| **Global emails per day** | **100** (Gmail allows ~500) | `limits` `day:…`; when reached, return `503` "Sign-in is busy, try again tomorrow" and email yourself one alert a day |
| Verify attempts per code | 5, then the code is deleted | `otps.attempts` |
| Code lifetime | 10 min | `expiresAt` |

If abuse shows up anyway, add Cloudflare Turnstile (a free CAPTCHA) to the request step: the app shows the widget,
and the function checks the token. It isn't in v1.

Other rules:
- **Secrets** live only in Netlify environment variables: `MONGODB_URI`, `GMAIL_APP_PASSWORD`, `OTP_PEPPER`
  (32 random bytes), `JWT_SECRET` (32 random bytes). None of them goes in the app, this repo or chat.
- Only HMACs of codes are stored, so a database leak doesn't reveal live codes.
- Don't log codes, tokens or full emails. Log a masked email (`i••••••y@gmail.com`) at most.
- `JWT_SECRET` rotation signs everyone out, which is the emergency "log out all devices".

## 7. Server project and keep-alive

Implemented 2026-12-01:
```
server/
  netlify.toml               # functions directory; each function declares its own /api/... path
  package.json               # mongodb, nodemailer (the JWT is signed with node:crypto, no jsonwebtoken)
  .env.example               # the env vars to set in Netlify
  public/index.html          # placeholder page Netlify requires for a site
  netlify/functions/
    otp-request.mjs          # POST /api/otp/request
    otp-verify.mjs           # POST /api/otp/verify
    health.mjs               # GET  /api/health
    family.mjs               # POST /api/family/<action>: family sharing (family_sharing.md)
    keep-alive.mjs           # scheduled @daily: pings MongoDB
    _lib/otp.mjs             # generate, hmac, compare, limits, token (pure)
    _lib/service.mjs         # the §3/§6 rules against a small store interface
    _lib/db.mjs              # MongoDB store, cached client, indexes
    _lib/mail.mjs            # Gmail SMTP (MAIL_TRANSPORT=json logs instead of sending)
    _lib/family.mjs          # family sharing rules against a small store interface
    _lib/http.mjs            # JSON responses, env check, bearer token, error wrapper
  test/otp.test.mjs          # node:test, in-memory store: `npm test`
  test/family.test.mjs       # family sharing rules, in-memory store
```
Env vars: `MONGODB_URI`, `MONGODB_DB` (default `pantry`), `GMAIL_USER`, `GMAIL_APP_PASSWORD`, `OTP_PEPPER`, `JWT_SECRET`.
A missing one returns `500 server_misconfigured`. Wrong codes: the 5th wrong try deletes the code (5 tries in total).

**Keep-alive:** a separate Netlify **scheduled function** (`keep-alive.mjs`, `schedule: "@daily"`) pings MongoDB
once a day. The Atlas cluster then never reaches 30 idle days, and the job costs almost nothing.

## 8. App changes

### Packages
| Purpose | Package |
|---|---|
| Calling the two endpoints | `http` |
| Storing the token securely (Android Keystore) | `flutter_secure_storage` |

The app does **not** need to verify the JWT: it only gates a local app. It stores the token and email, and
treats "token present and not past its `exp`" as signed in. The `exp` is read from the token payload with no
crypto. A server-checked token matters only when a future synced API exists.

### Config
- `AUTH_BASE_URL` (e.g. `https://pantry-auth.netlify.app/api`) via `--dart-define-from-file=env.json`.
  Optional: the server address can also be typed in the app (Settings → Sign-in & family sharing → Server
  address), which overrides the build value.
- Sign-in is **off by default** and switched on in the app: Settings → **Sign-in & family sharing**, then
  **Require sign-in to open the app** (allowed only once signed in). `AUTH_ENABLED=true` in the build forces
  it on and locks the switch.
  `env.json` is git-ignored, and `env.example.json` is committed. No secrets are in the app.
- Android: `INTERNET` in the release manifest.

### Code (fits the main plan's layers)
- `services/auth_service.dart`: `requestCode(email)`, `verify(email, code)`, `signOut()`, `Stream<bool> signedIn`.
  Screens use it through a Riverpod provider, so widget tests can use a fake.
- Implemented as one `features/auth/sign_in_screen.dart` with two steps (email, then code), so a successful
  sign-in never leaves a pushed route on top of home. `features/auth/auth_controller.dart` holds the session;
  pure rules are in `domain/auth_rules.dart`. The app root (`app.dart`) shows the sign-in screen or the tabs.

### Screens
1. **EmailScreen**: email field (email keyboard, autofill hint email), trimmed and lowercased, a basic format check,
   and a "Send code" button with a spinner.
2. **OtpScreen**: "Code sent to i••••••y@gmail.com. Check Spam if it isn't there in a minute."
   A 6-digit field with `AutofillHints.oneTimeCode` that verifies on the 6th digit. "Resend code" after the 60 s
   countdown, and "Change email".
   - Messages by error:
     - `wrong_code`: "That code isn't right (n tries left)."
     - `expired`: "That code has expired. Send a new one."
     - `too_many_attempts` / `429`: "Too many tries. Wait a minute."
     - `503`: "Couldn't send the email. Try again."
     - network error: "You're offline."
3. **Settings → Sign-in & family sharing** (only while that switch is on): the signed-in email and **Sign out**
   (deletes the stored token; pantry data is kept).

Offline: a stored, unexpired token opens the app with no network. After 30 days the user signs in again.

## 9. Milestones

| # | Milestone | Done when |
|---|---|---|
| L0 | Accounts and secrets | Atlas M0 (Mumbai) with the `pantry-fn` user; Gmail App Password; Netlify site with the 4 env vars |
| L1 | Server | `otp.test.mjs` passes; `curl` request → email arrives from iamsabroy@gmail.com; verify → token; wrong, expired, reused and rate-limited cases return the right errors; the daily keep-alive shows in Netlify logs |
| L2 | App screens | Sign-in works end to end on a device with your email and with a second, new email (creates a user) |
| L3 | Session and sign out | The app stays signed in after a restart and in airplane mode; Sign out returns to EmailScreen with the pantry data intact |

Login doesn't touch the inventory code, so it can be built before M3 of the main plan or after M7.

## 10. Testing
- **Server unit** (`node:test`): the code is always 6 digits, including leading zeros; the same code with a
  different email gives a different HMAC; `timingSafeEqual` is used; expiry check; attempt counting; rate-limit
  windows (inject the clock).
- **Server integration** (an in-memory or test Atlas DB, nodemailer's `jsonTransport` instead of Gmail):
  request → verify → user created; verifying twice fails; 6th wrong attempt deletes the code; the 101st email of
  the day returns `503`.
- **App unit**: email normalisation and masking; response → message mapping; reading `exp` from a token.
- **App widget** (fake AuthService): send → OTP screen; auto-verify on the 6th digit; resend countdown; each error message.
- **Manual**: delivery time and Spam placement in Gmail and in one non-Gmail inbox; autofill from the notification.

## 11. Risks and open questions

| Risk / question | Mitigation / decision |
|---|---|
| Your Gmail gets locked for sending too much or looking like spam | Global cap of 100 a day, per-email and per-IP limits (§6). If it grows, move to a sending service (Brevo or Resend) with your own domain. Only `mail.mjs` changes |
| Codes from a personal Gmail land in Spam for other users | The OTP screen tells them to check Spam. A sending service with your own domain fixes it properly |
| Atlas pauses after 30 idle days | The daily keep-alive function (§7) |
| The Atlas allowlist is `0.0.0.0/0` | A dedicated DB user limited to `pantry`, a long random password, the URI only in Netlify env vars |
| Netlify free credits run out (the site is suspended until the month resets) | Login uses a tiny share. Watch usage in the dashboard |
| We now own security code (hashing, limits, tokens) | Kept small (≈150 lines), with unit tests for every rule in §3 and §6 |
| Stolen phone | Tokens last 30 days. Rotating `JWT_SECRET` signs out everyone |
