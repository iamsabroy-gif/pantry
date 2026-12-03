// Family sharing endpoints: POST /api/family/<action>, signed in (Authorization: Bearer <token>).
import { mongoFamilyStore } from './_lib/db.mjs';
import {
  createFamily,
  createInvite,
  familyInfo,
  joinFamily,
  leaveFamily,
  removeMember,
  sync,
} from './_lib/family.mjs';
import { bearerToken, checkEnv, json, readJson, run } from './_lib/http.mjs';
import { verifyToken } from './_lib/otp.mjs';

const ACTIONS = {
  info: familyInfo,
  create: createFamily,
  invite: createInvite,
  join: joinFamily,
  sync,
  leave: leaveFamily,
  remove: removeMember,
};

export default (req, context) =>
  run(async () => {
    const action = ACTIONS[context.params?.action];
    if (!action) return json(404, { error: 'not_found' });
    const { body, error } = await readJson(req);
    if (error) return error;
    const misconfigured = checkEnv(['MONGODB_URI', 'JWT_SECRET']);
    if (misconfigured) return misconfigured;

    const user = verifyToken(bearerToken(req), process.env.JWT_SECRET, new Date());
    if (!user) return json(401, { error: 'signed_out' });

    const result = await action({ user, body }, { store: await mongoFamilyStore() });
    return json(result.status, result.body);
  });

export const config = { path: '/api/family/:action' };
