-- RGT The Smart Choice - field operations (GPS tracking + beat plan + photos)
-- Idempotent: Neon SQL Editor me ek baar chalayein (dobara chalane par bhi error nahi).

-- 1) product photo (base64 data URL ya http link)
ALTER TABLE products ADD COLUMN IF NOT EXISTS image_url TEXT;

-- 2) customer ke photo + GPS proof (executive jab site par customer add kare)
ALTER TABLE customers ADD COLUMN IF NOT EXISTS photo_url TEXT;
ALTER TABLE customers ADD COLUMN IF NOT EXISTS lat DOUBLE PRECISION;
ALTER TABLE customers ADD COLUMN IF NOT EXISTS lng DOUBLE PRECISION;
ALTER TABLE customers ADD COLUMN IF NOT EXISTS geo_address TEXT;
ALTER TABLE customers ADD COLUMN IF NOT EXISTS captured_at TEXT;

-- 3) order par beat
ALTER TABLE orders ADD COLUMN IF NOT EXISTS beat_id INTEGER;
ALTER TABLE orders ADD COLUMN IF NOT EXISTS beat_name TEXT;

-- 4) beat plan (admin banata hai)
CREATE TABLE IF NOT EXISTS beats (
    id SERIAL PRIMARY KEY,
    name TEXT NOT NULL,
    area TEXT,
    route TEXT,
    day_of_week TEXT DEFAULT 'all',
    note TEXT,
    active INTEGER NOT NULL DEFAULT 1,
    created_at TEXT NOT NULL
);

-- 5) executive ka beat session (din me kai beat switch kar sakta hai)
CREATE TABLE IF NOT EXISTS beat_visits (
    id SERIAL PRIMARY KEY,
    executive_id INTEGER NOT NULL,
    beat_id INTEGER NOT NULL,
    beat_name TEXT,
    started_at TEXT NOT NULL,
    ended_at TEXT,
    status TEXT NOT NULL DEFAULT 'active'
);

-- 6) duty (working hours) session
CREATE TABLE IF NOT EXISTS duty_sessions (
    id SERIAL PRIMARY KEY,
    executive_id INTEGER NOT NULL,
    started_at TEXT NOT NULL,
    ended_at TEXT,
    status TEXT NOT NULL DEFAULT 'active'
);

-- 7) GPS pings
CREATE TABLE IF NOT EXISTS exec_locations (
    id SERIAL PRIMARY KEY,
    executive_id INTEGER NOT NULL,
    lat DOUBLE PRECISION NOT NULL,
    lng DOUBLE PRECISION NOT NULL,
    accuracy DOUBLE PRECISION,
    speed DOUBLE PRECISION,
    battery INTEGER,
    beat_visit_id INTEGER,
    recorded_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_exec_loc_exec_time ON exec_locations(executive_id, recorded_at);
CREATE INDEX IF NOT EXISTS idx_beat_visits_exec ON beat_visits(executive_id, status);
CREATE INDEX IF NOT EXISTS idx_duty_exec ON duty_sessions(executive_id, status);
