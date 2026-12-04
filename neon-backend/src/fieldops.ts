/** Field operations: duty, GPS tracking, beat plan. */
import { db, one, q, type Row, type Runner } from './db.js';
import { num, today, ts } from './util.js';

export function haversineKm(aLat: number, aLng: number, bLat: number, bLng: number): number {
  const R = 6371;
  const dLat = ((bLat - aLat) * Math.PI) / 180;
  const dLng = ((bLng - aLng) * Math.PI) / 180;
  const la1 = (aLat * Math.PI) / 180;
  const la2 = (bLat * Math.PI) / 180;
  const h = Math.sin(dLat / 2) ** 2 + Math.cos(la1) * Math.cos(la2) * Math.sin(dLng / 2) ** 2;
  return 2 * R * Math.asin(Math.sqrt(h));
}

export function mapsUrl(lat: unknown, lng: unknown): string {
  const a = num(lat);
  const b = num(lng);
  if (!a && !b) return '';
  return `https://www.google.com/maps?q=${a.toFixed(6)},${b.toFixed(6)}`;
}

// ------------------------------------------------------------- duty

export async function currentDuty(execId: number, r: Runner = db): Promise<Row | null> {
  return one(
    "SELECT * FROM duty_sessions WHERE executive_id = $1 AND status = 'active' ORDER BY id DESC LIMIT 1",
    [execId],
    r,
  );
}

export async function startDuty(execId: number): Promise<Row> {
  const existing = await currentDuty(execId);
  if (existing) return existing;
  const row = await one(
    "INSERT INTO duty_sessions (executive_id, started_at, status) VALUES ($1,$2,'active') RETURNING *",
    [execId, ts()],
  );
  return row!;
}

export async function stopDuty(execId: number): Promise<{ ok: true }> {
  await db.query(
    "UPDATE duty_sessions SET status='closed', ended_at=$1 WHERE executive_id=$2 AND status='active'",
    [ts(), execId],
  );
  await db.query(
    "UPDATE beat_visits SET status='closed', ended_at=$1 WHERE executive_id=$2 AND status='active'",
    [ts(), execId],
  );
  return { ok: true };
}

export async function dutySummary(execId: number): Promise<Row> {
  const duty = await currentDuty(execId);
  const todayRow = await one<{ s: string }>(
    "SELECT started_at AS s FROM duty_sessions WHERE executive_id=$1 AND substr(started_at,1,10)=$2 ORDER BY id LIMIT 1",
    [execId, today()],
  );
  const beat = await currentBeatVisit(execId);
  const last = await one(
    'SELECT * FROM exec_locations WHERE executive_id=$1 ORDER BY id DESC LIMIT 1',
    [execId],
  );
  return {
    on_duty: Boolean(duty),
    duty_since: duty?.started_at ?? null,
    day_start: todayRow?.s ?? null,
    beat: beat ?? null,
    last_location: last ?? null,
  };
}

// ------------------------------------------------------------- locations

export async function addPing(execId: number, body: Row): Promise<Row> {
  const lat = num(body.lat);
  const lng = num(body.lng);
  if (!lat || !lng) throw new Error('lat/lng zaroori hai');
  const beat = await currentBeatVisit(execId);
  const row = await one(
    `INSERT INTO exec_locations (executive_id, lat, lng, accuracy, speed, battery, beat_visit_id, recorded_at)
     VALUES ($1,$2,$3,$4,$5,$6,$7,$8) RETURNING *`,
    [execId, lat, lng, num(body.accuracy), num(body.speed), body.battery ?? null, beat?.id ?? null, ts()],
  );
  return row!;
}

export async function todayPings(execId: number, date = ''): Promise<Row[]> {
  const d = date || today();
  return q(
    'SELECT * FROM exec_locations WHERE executive_id=$1 AND substr(recorded_at,1,10)=$2 ORDER BY id',
    [execId, d],
  );
}

/** Admin dashboard: har executive ka latest location + aaj ka distance. */
export async function trackingOverview(): Promise<Row[]> {
  const execs = await q<Row>("SELECT id, name, phone FROM users WHERE role='executive' AND active=1 ORDER BY name");
  const out: Row[] = [];
  for (const e of execs) {
    const duty = await currentDuty(Number(e.id));
    const last = await one('SELECT * FROM exec_locations WHERE executive_id=$1 ORDER BY id DESC LIMIT 1', [e.id]);
    const pings = await todayPings(Number(e.id));
    let km = 0;
    for (let i = 1; i < pings.length; i += 1) {
      km += haversineKm(
        num(pings[i - 1].lat), num(pings[i - 1].lng),
        num(pings[i].lat), num(pings[i].lng),
      );
    }
    const beat = await currentBeatVisit(Number(e.id));
    out.push({
      executive_id: Number(e.id),
      name: e.name,
      phone: e.phone,
      on_duty: Boolean(duty),
      duty_since: duty?.started_at ?? null,
      beat_name: beat?.beat_name ?? null,
      beat_since: beat?.started_at ?? null,
      lat: last ? num(last.lat) : null,
      lng: last ? num(last.lng) : null,
      accuracy: last ? num(last.accuracy) : null,
      last_seen: last?.recorded_at ?? null,
      ping_count: pings.length,
      km_today: Math.round(km * 100) / 100,
      maps_url: last ? mapsUrl(last.lat, last.lng) : '',
    });
  }
  return out;
}

// ------------------------------------------------------------- beats

export async function listBeats(activeOnly = false): Promise<Row[]> {
  const sql = activeOnly
    ? 'SELECT * FROM beats WHERE active = 1 ORDER BY name'
    : 'SELECT * FROM beats ORDER BY active DESC, name';
  return q(sql);
}

export async function currentBeatVisit(execId: number, r: Runner = db): Promise<Row | null> {
  return one(
    "SELECT * FROM beat_visits WHERE executive_id=$1 AND status='active' ORDER BY id DESC LIMIT 1",
    [execId],
    r,
  );
}

export async function startBeatVisit(execId: number, beatId: number): Promise<Row> {
  const beat = await one('SELECT * FROM beats WHERE id=$1', [beatId]);
  if (!beat) throw new Error('Beat nahi mila');
  await db.query(
    "UPDATE beat_visits SET status='closed', ended_at=$1 WHERE executive_id=$2 AND status='active'",
    [ts(), execId],
  );
  const row = await one(
    `INSERT INTO beat_visits (executive_id, beat_id, beat_name, started_at, status)
     VALUES ($1,$2,$3,$4,'active') RETURNING *`,
    [execId, beatId, beat.name, ts()],
  );
  return row!;
}

export async function closeBeatVisit(execId: number): Promise<{ ok: true }> {
  await db.query(
    "UPDATE beat_visits SET status='closed', ended_at=$1 WHERE executive_id=$2 AND status='active'",
    [ts(), execId],
  );
  return { ok: true };
}

/** Beat ke hisaab se customers (route/area match) */
export async function beatCustomers(beatId: number): Promise<Row[]> {
  const beat = await one('SELECT * FROM beats WHERE id=$1', [beatId]);
  if (!beat) return [];
  const route = String(beat.route ?? '').trim();
  const area = String(beat.area ?? '').trim();
  if (route) {
    return q('SELECT * FROM customers WHERE active=1 AND route = $1 ORDER BY name', [route]);
  }
  if (area) {
    return q('SELECT * FROM customers WHERE active=1 AND lower(area) = lower($1) ORDER BY name', [area]);
  }
  return q('SELECT * FROM customers WHERE active=1 ORDER BY name LIMIT 100');
}

/** Aaj ke saare beat visits (admin ke liye) */
export async function beatVisitsToday(): Promise<Row[]> {
  return q(
    `SELECT v.*, u.name AS executive_name
       FROM beat_visits v LEFT JOIN users u ON u.id = v.executive_id
      WHERE substr(v.started_at,1,10) = $1
      ORDER BY v.id DESC`,
    [today()],
  );
}
