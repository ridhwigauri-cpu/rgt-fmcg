-- RGT The Smart Choice - account delete / archive / restore
-- Idempotent: Neon SQL Editor me ek baar chalayein.

ALTER TABLE customers ADD COLUMN IF NOT EXISTS deleted_at TEXT;
ALTER TABLE customers ADD COLUMN IF NOT EXISTS deleted_by TEXT;
ALTER TABLE users ADD COLUMN IF NOT EXISTS deleted_at TEXT;
ALTER TABLE users ADD COLUMN IF NOT EXISTS deleted_by TEXT;

CREATE TABLE IF NOT EXISTS deletion_requests (
    id SERIAL PRIMARY KEY,
    entity_type TEXT NOT NULL,              -- customer | executive
    entity_id INTEGER NOT NULL,
    entity_name TEXT,
    requested_by INTEGER,
    requested_by_name TEXT,
    reason TEXT,
    status TEXT NOT NULL DEFAULT 'pending', -- pending | approved | rejected
    created_at TEXT NOT NULL,
    decided_by TEXT,
    decided_at TEXT,
    decision_note TEXT
);

CREATE INDEX IF NOT EXISTS idx_del_req_status ON deletion_requests(status);
CREATE INDEX IF NOT EXISTS idx_del_req_entity ON deletion_requests(entity_type, entity_id);
