import { getDb } from './_lib/db.mjs';
import { json, run } from './_lib/http.mjs';

export default () =>
  run(async () => {
    await (await getDb()).command({ ping: 1 });
    return json(200, { ok: true });
  });

export const config = { path: '/api/health' };
