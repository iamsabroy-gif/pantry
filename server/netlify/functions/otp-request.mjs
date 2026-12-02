import { mongoStore } from './_lib/db.mjs';
import { checkEnv, json, readJson, run } from './_lib/http.mjs';
import { gmailMailer } from './_lib/mail.mjs';
import { requestOtp } from './_lib/service.mjs';

export default (req, context) =>
  run(async () => {
    const { body, error } = await readJson(req);
    if (error) return error;
    const misconfigured = checkEnv();
    if (misconfigured) return misconfigured;

    const result = await requestOtp(
      { email: body.email, ip: context.ip },
      { store: await mongoStore(), mail: gmailMailer, env: process.env },
    );
    return json(result.status, result.body);
  });

export const config = { path: '/api/otp/request' };
