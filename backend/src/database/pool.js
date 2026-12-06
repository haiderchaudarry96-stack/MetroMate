import pg from 'pg';

export const pool = new pg.Pool({
  connectionTimeoutMillis: 3000,
  statement_timeout: 6000,
  idleTimeoutMillis: 10000,
  max: 10
});
pool.on('error', error => console.error('Idle database connection failed:', error.code));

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
