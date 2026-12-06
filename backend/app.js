import { createApp } from './src/app.js';
import { pool } from './src/database/pool.js';

export default createApp(pool, {
  secret: process.env.JWT_SECRET,
  sessionHours: Number(process.env.SESSION_HOURS ?? 72),
  behindHostingProxy: process.env.VERCEL === '1',
});
