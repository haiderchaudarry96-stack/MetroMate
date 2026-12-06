import { readFile, readdir } from 'node:fs/promises';
import { pathToFileURL } from 'node:url';
import { pool, transaction } from './pool.js';

export async function migrate(database) {
  const directory = new URL('../../migrations/', import.meta.url);
  const files = (await readdir(directory)).filter(file => file.endsWith('.sql')).sort();
  await transaction(database, async client => {
    await client.query('SELECT pg_advisory_xact_lock(474921)');
    await client.query('CREATE TABLE IF NOT EXISTS schema_migrations (name text PRIMARY KEY, applied_at timestamptz NOT NULL DEFAULT now())');
    for (const file of files) {
      const recorded = await client.query('SELECT name FROM schema_migrations WHERE name=$1', [file]);
      if (recorded.rowCount) continue;
      await client.query(await readFile(new URL(file, directory), 'utf8'));
      await client.query('INSERT INTO schema_migrations(name) VALUES ($1)', [file]);
      console.log('Applied', file);
    }
  });
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  try { await migrate(pool); } finally { await pool.end(); }
}
