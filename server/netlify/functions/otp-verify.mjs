import { mongoStore } from './_lib/db.mjs';
import { checkEnv, json, readJson, run } from './_lib/http.mjs';
import { verifyOtp } from './_lib/service.mjs';

export default (req) =>
  run(async () => {
    const { body, error } = await readJson(req);
    if (error) return error;
    const misconfigured = checkEnv();
    if (misconfigured) return misconfigured;

    const result = await verifyOtp(
      { email: body.email, code: typeof body.code === 'string' ? body.code : String(body.code ?? '') },
      { store: await mongoStore(), env: process.env },
    );
    return json(result.status, result.body);
  });

export const config = { path: '/api/otp/verify' };
