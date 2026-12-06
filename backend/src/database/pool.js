import pg from 'pg';
import { attachDatabasePool } from '@vercel/functions';

const cloud = process.env.APP_ENV === 'production';
const onVercel = process.env.VERCEL === '1';
const connectionString = process.env.DATABASE_URL;
let remote = {};
if (connectionString) {
  let url;
  try {
    url = new URL(connectionString);
  } catch {
    throw new Error('DATABASE_URL must be a PostgreSQL connection URL.');
  }
  if (!['postgres:', 'postgresql:'].includes(url.protocol) || !url.hostname
      || !url.username || !url.password || url.pathname.length < 2) {
    throw new Error('DATABASE_URL must identify a PostgreSQL database and database user.');
  }
  // Set TLS here so URL options cannot override certificate verification.
  url.search = '';
  remote = {
    connectionString: url.href,
    ssl: { rejectUnauthorized: true },
    enableChannelBinding: true,
  };
} else if (cloud) {
  throw new Error('Set DATABASE_URL for the deployed backend.');
}

export const pool = new pg.Pool({
  ...remote,
  connectionTimeoutMillis: connectionString ? 12_000 : 3_000,
  statement_timeout: connectionString ? 10_000 : 6_000,
  idleTimeoutMillis: 10000,
  max: onVercel ? 3 : cloud ? 5 : 10
});
pool.on('error', error => console.error('Idle database connection failed:', error.code));
if (onVercel) attachDatabasePool(pool);

export async function transaction(database, operation) {
  const client = await database.connect();
  try {
    await client.query('BEGIN');
    const result = await operation(client);
    await client.query('COMMIT');
    return result;
  } catch (error) {
    await client.query('ROLLBACK').catch(() => {});
    throw error;
  } finally {
    client.release();
  }
}
