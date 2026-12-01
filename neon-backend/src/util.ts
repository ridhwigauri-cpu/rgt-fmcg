export const round2 = (n: number): number => Math.round((Number(n) + Number.EPSILON) * 100) / 100;

export const money = (n: unknown): number => round2(Number(n ?? 0));

/** 'YYYY-MM-DD HH:MM:SS' (server local time) */
export function ts(d = new Date()): string {
  const p = (x: number) => String(x).padStart(2, '0');
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())} ${p(d.getHours())}:${p(d.getMinutes())}:${p(d.getSeconds())}`;
}

export function today(): string {
  return ts().slice(0, 10);
}

/** Financial year (April-March), jaise '26-27' */
export function financialYear(d = new Date()): string {
  const start = d.getMonth() >= 3 ? d.getFullYear() : d.getFullYear() - 1;
  const a = String(start).slice(2);
  const b = String(start + 1).slice(2);
  return `${a}-${b}`;
}

export function cleanPhone(p: unknown): string {
  const digits = String(p ?? '').replace(/\D/g, '');
  return digits.length >= 10 ? digits.slice(-10) : digits;
}

export function num(v: unknown): number {
  const n = Number(v);
  return Number.isFinite(n) ? n : 0;
}

export function int(v: unknown): number {
  return Math.trunc(num(v));
}
