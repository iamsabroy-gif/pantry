// Shared request/response plumbing for the Netlify Functions (v2 handler format).
const REQUIRED_ENV = ['MONGODB_URI', 'GMAIL_USER', 'GMAIL_APP_PASSWORD', 'OTP_PEPPER', 'JWT_SECRET'];

export function json(status, body) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'content-type': 'application/json', 'cache-control': 'no-store' },
  });
}

export async function readJson(req) {
  if (req.method !== 'POST') return { error: json(405, { error: 'method_not_allowed' }) };
  try {
    const body = await req.json();
    return { body: body && typeof body === 'object' ? body : {} };
  } catch {
    return { error: json(400, { error: 'bad_json' }) };
  }
}

export function checkEnv() {
  const missing = REQUIRED_ENV.filter((k) => !process.env[k]);
  if (missing.length) {
    console.error(`Missing env vars: ${missing.join(', ')}`);
    return json(500, { error: 'server_misconfigured' });
  }
  return null;
}

export async function run(handler) {
  try {
    return await handler();
  } catch (err) {
    console.error(`Unhandled error: ${err?.message}`);
    return json(500, { error: 'server_error' });
  }
}
