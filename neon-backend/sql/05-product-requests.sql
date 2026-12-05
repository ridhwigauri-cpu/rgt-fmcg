-- RGT The Smart Choice - product add/delete ke liye admin approval
-- Idempotent: Neon SQL Editor me ek baar chalayein.

CREATE TABLE IF NOT EXISTS product_requests (
    id SERIAL PRIMARY KEY,
    action TEXT NOT NULL,                    -- add | delete
    product_id INTEGER,
    product_name TEXT,
    payload TEXT,                            -- naya product ka JSON (add ke liye)
    requested_by INTEGER,
    requested_by_name TEXT,
    reason TEXT,
    status TEXT NOT NULL DEFAULT 'pending',  -- pending | approved | rejected
    created_at TEXT NOT NULL,
    decided_by TEXT,
    decided_at TEXT,
    decision_note TEXT
);

CREATE INDEX IF NOT EXISTS idx_prod_req_status ON product_requests(status);
ALTER TABLE products ADD COLUMN IF NOT EXISTS deleted_at TEXT;
ALTER TABLE products ADD COLUMN IF NOT EXISTS deleted_by TEXT;
