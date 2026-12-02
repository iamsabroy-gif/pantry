// Daily ping so the free Atlas cluster never reaches 30 idle days and gets paused.
import { getDb } from './_lib/db.mjs';

export default async () => {
  await (await getDb()).command({ ping: 1 });
  console.log('keep-alive: MongoDB ping ok');
};

export const config = { schedule: '@daily' };
