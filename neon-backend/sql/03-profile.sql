-- RGT The Smart Choice - profile photo + customer-executive link
-- Idempotent: Neon SQL Editor me ek baar chalayein.

-- 1) har user (customer / executive / admin) ki profile photo
ALTER TABLE users ADD COLUMN IF NOT EXISTS photo_url TEXT;

-- 2) customer kis executive ke saath juda hai
ALTER TABLE customers ADD COLUMN IF NOT EXISTS assigned_executive_id INTEGER;
