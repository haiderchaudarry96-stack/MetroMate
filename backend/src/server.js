import { createApp } from './create-app.js';
import { pool } from './database/pool.js';

await pool.query('SELECT 1');
const cloud = process.env.APP_ENV === 'production';
const app = createApp(pool, {
  secret: process.env.JWT_SECRET,
  sessionHours: Number(process.env.SESSION_HOURS ?? 72),
  behindHostingProxy: cloud && process.env.RENDER === 'true',
});
const host = process.env.HOST ?? (cloud ? '0.0.0.0' : '127.0.0.1');
const port = Number(process.env.PORT ?? 8787);
const server = app.listen(port,host,() => console.log('MetroMate API listening on ' + host + ':' + port));
server.requestTimeout = 15_000;
server.headersTimeout = 10_000;
for (const signal of ['SIGINT','SIGTERM']) {
  process.once(signal,() => server.close(() => pool.end()));
}
