import express from 'express';
import { createApp } from './create-app.js';
import { pool } from './database/pool.js';

const app = express();
createApp(pool, {
  secret: process.env.JWT_SECRET,
  sessionHours: Number(process.env.SESSION_HOURS ?? 72),
  behindHostingProxy: process.env.VERCEL === '1',
}, app);

export default app;
