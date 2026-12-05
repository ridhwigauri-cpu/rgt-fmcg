/**
 * Database tayyar karta hai: schema + demo data.
 *
 *   DATABASE_URL='postgresql://...neon.tech/rgt?sslmode=require' npm run db:init
 *
 * Pehle se data hai to seed skip ho jata hai. Dobara seed karna ho to FORCE=1 lagayein.
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { closePool, getPool } from './db.js';

const here = path.dirname(fileURLToPath(import.meta.url));
const sqlDir = path.resolve(here, '../../sql');

async function runFile(file: string): Promise<void> {
  const full = path.join(sqlDir, file);
  const sql = fs.readFileSync(full, 'utf8');
  const pool = getPool();
  await pool.query(sql);
  await pool.query('SET search_path TO public');
  console.log(`  ✔ ${file}`);
}

async function main(): Promise<void> {
  if (!process.env.DATABASE_URL) {
    console.error('DATABASE_URL set karein (Neon dashboard → Connect → connection string)');
    process.exit(1);
  }
  console.log('Schema bana rahe hain…');
  await runFile('00-schema.sql');
  await runFile('02-field-ops.sql');
  await runFile('03-profile.sql');
  await runFile('04-deletion.sql');
  await runFile('05-product-requests.sql');

  const pool = getPool();
  const { rows } = await pool.query('SELECT COUNT(*)::int AS c FROM products');
  const existing = rows[0]?.c ?? 0;
  if (existing > 0 && process.env.FORCE !== '1') {
    console.log(`  ↷ ${existing} products pehle se hain — seed skip (FORCE=1 se dobara bhar sakte hain)`);
  } else {
    console.log('Demo data daal rahe hain…');
    await runFile('01-seed.sql');
  }

  const summary = await pool.query(
    'SELECT (SELECT COUNT(*)::int FROM products) AS products, (SELECT COUNT(*)::int FROM users) AS users, (SELECT COUNT(*)::int FROM customers) AS customers',
  );
  console.log('Database ready:', summary.rows[0]);
  await closePool();
}

main().catch(async (err) => {
  console.error('FAILED:', err);
  await closePool();
  process.exit(1);
});
