import crypto from 'node:crypto';

import { db, one, type Runner, type Row } from './db.js';
import { cleanPhone, ts } from './util.js';

const SESSION_DAYS = Number(process.env.RGT_SESSION_DAYS ?? 14);
export const OTP_MINUTES = Number(process.env.RGT_OTP_MINUTES ?? 10);
export const OTP_DEMO = (process.env.RGT_OTP_DEMO ?? '1') === '1';

/** Python backend jaisa hi format: "<salt>$<pbkdf2-sha256 hex>" */
export function hashPassword(password: string, salt?: string): string {
  const s = salt ?? crypto.randomBytes(8).toString('hex');
  const digest = crypto.pbkdf2Sync(password, s, 120_000, 32, 'sha256').toString('hex');
  return `${s}$${digest}`;
}

export function checkPassword(password: string, stored: string | null | undefined): boolean {
  if (!stored || !stored.includes('$')) return false;
  const [salt] = stored.split('$', 1);
  const candidate = hashPassword(password, salt);
  const a = Buffer.from(candidate);
  const b = Buffer.from(stored);
  return a.length === b.length && crypto.timingSafeEqual(a, b);
}

export async function createSession(userId: number, r: Runner = db): Promise<string> {
  const token = crypto.randomBytes(32).toString('base64url');
  const now = new Date();
  const expires = new Date(now.getTime() + SESSION_DAYS * 24 * 60 * 60 * 1000);
  await r.query('INSERT INTO sessions (token,user_id,created_at,expires_at) VALUES ($1,$2,$3,$4)', [
    token,
    userId,
    ts(now),
    ts(expires),
  ]);
  return token;
}

export type AuthUser = Row & { token: string };

export async function userFromToken(token: string): Promise<AuthUser | null> {
  if (!token) return null;
  const row = await one(
    `SELECT u.*, s.expires_at FROM sessions s
       JOIN users u ON u.id = s.user_id
      WHERE s.token = $1 AND u.active = 1`,
    [token],
  );
  if (!row) return null;
  if (String(row.expires_at) < ts()) {
    await db.query('DELETE FROM sessions WHERE token = $1', [token]);
    return null;
  }
  const { password_hash, expires_at, ...rest } = row as Row;
  return { ...rest, token } as AuthUser;
}

export async function dropSession(token: string): Promise<void> {
  await db.query('DELETE FROM sessions WHERE token = $1', [token]);
}

export function makeOtpCode(): string {
  return String(100000 + crypto.randomInt(900000));
}

export async function saveOtp(phone: string, code: string): Promise<void> {
  const now = new Date();
  const expires = new Date(now.getTime() + OTP_MINUTES * 60 * 1000);
  await db.query('UPDATE otps SET used = 1 WHERE phone = $1 AND used = 0', [phone]);
  await db.query('INSERT INTO otps (phone,code,expires_at,used,created_at) VALUES ($1,$2,$3,0,$4)', [
    phone,
    code,
    ts(expires),
    ts(now),
  ]);
}

export async function verifyOtp(phone: string, code: string): Promise<boolean> {
  const row = await one(
    'SELECT * FROM otps WHERE phone = $1 AND code = $2 AND used = 0 ORDER BY id DESC LIMIT 1',
    [phone, code.trim()],
  );
  if (!row) return false;
  if (String(row.expires_at) < ts()) return false;
  await db.query('UPDATE otps SET used = 1 WHERE id = $1', [row.id]);
  return true;
}

export { cleanPhone };
