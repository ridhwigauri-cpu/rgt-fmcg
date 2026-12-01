import { Pool } from 'pg';

export type Row = Record<string, any>;

export interface Runner {
  query<R extends Row = Row>(sql: string, params?: unknown[]): Promise<R[]>;
}

let pool: Pool | null = null;

function sslFor(url: string) {
  // Neon / RDS = TLS zaroori. Local socket / localhost = plain.
  if (/localhost|127\.0\.0\.1|host=\//.test(url)) return undefined;
  return { rejectUnauthorized: false };
}

export function getPool(): Pool {
  if (!pool) {
    const url = process.env.DATABASE_URL;
    if (!url) throw new Error('DATABASE_URL set nahi hai (Neon branch se automatically milta hai)');
    pool = new Pool({
      connectionString: url,
      max: Number(process.env.PG_POOL_MAX ?? 4),
      idleTimeoutMillis: 10_000,
      connectionTimeoutMillis: 10_000,
      ssl: sslFor(url),
    });
  }
  return pool;
}

/** Default runner (pool se ek connection per query). */
export const db: Runner = {
  async query<R extends Row = Row>(sql: string, params: unknown[] = []): Promise<R[]> {
    const res = await getPool().query(sql, params as any[]);
    return res.rows as R[];
  },
};

export async function q<R extends Row = Row>(
  sql: string,
  params: unknown[] = [],
  r: Runner = db,
): Promise<R[]> {
  return r.query<R>(sql, params);
}

export async function one<R extends Row = Row>(
  sql: string,
  params: unknown[] = [],
  r: Runner = db,
): Promise<R | null> {
  const rows = await q<R>(sql, params, r);
  return rows[0] ?? null;
}

/** Transaction - BEGIN / COMMIT / ROLLBACK ke saath. */
export async function withTx<T>(fn: (r: Runner) => Promise<T>): Promise<T> {
  const client = await getPool().connect();
  const runner: Runner = {
    async query<R extends Row = Row>(sql: string, params: unknown[] = []): Promise<R[]> {
      const res = await client.query(sql, params as any[]);
      return res.rows as R[];
    },
  };
  try {
    await client.query('BEGIN');
    const out = await fn(runner);
    await client.query('COMMIT');
    return out;
  } catch (err) {
    try {
      await client.query('ROLLBACK');
    } catch {
      /* ignore */
    }
    throw err;
  } finally {
    client.release();
  }
}

export async function closePool(): Promise<void> {
  if (pool) {
    await pool.end();
    pool = null;
  }
}
