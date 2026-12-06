import { randomBytes } from 'node:crypto';
import { readFile, writeFile } from 'node:fs/promises';

const target = new URL('../../.env', import.meta.url);
const template = (await readFile(new URL('../../.env.example', import.meta.url), 'utf8'))
  .replaceAll('\r\n', '\n');
const settings = template
  .replace('PGPASSWORD=\n', 'PGPASSWORD=' + randomBytes(24).toString('hex') + '\n')
  .replace('JWT_SECRET=\n', 'JWT_SECRET=' + randomBytes(32).toString('hex') + '\n')
  .replace('DEMO_PASSWORD=\n', 'DEMO_PASSWORD=' + randomBytes(16).toString('hex') + '\n');
try {
  await writeFile(target, settings, { flag: 'wx', mode: 0o600 });
  console.log('Created backend/.env for local development.');
} catch (error) {
  if (error.code !== 'EEXIST') throw error;
  console.log('Existing backend/.env retained.');
}
