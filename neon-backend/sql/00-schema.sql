-- RGT The Smart Choice - Postgres schema (Neon)

CREATE TABLE IF NOT EXISTS users (
    id SERIAL PRIMARY KEY,
    role TEXT NOT NULL,                    -- admin | executive | customer
    name TEXT NOT NULL,
    username TEXT UNIQUE,                  -- admin / executive login
    phone TEXT,                            -- customer login (OTP)
    password_hash TEXT,
    customer_id INTEGER,                   -- customer role ke liye
    active INTEGER NOT NULL DEFAULT 1,
    created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS customers (
    id SERIAL PRIMARY KEY,
    name TEXT NOT NULL,
    shop_name TEXT,
    phone TEXT UNIQUE NOT NULL,
    area TEXT,
    route TEXT,
    address TEXT,
    credit_limit DOUBLE PRECISION NOT NULL DEFAULT 0,
    opening_balance DOUBLE PRECISION NOT NULL DEFAULT 0,
    gstin TEXT,
    state TEXT DEFAULT 'Delhi',
    notes TEXT,
    active INTEGER NOT NULL DEFAULT 1,
    created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS products (
    id SERIAL PRIMARY KEY,
    sku TEXT UNIQUE NOT NULL,
    name TEXT NOT NULL,
    category TEXT NOT NULL,
    brand TEXT,
    unit TEXT NOT NULL,
    mrp DOUBLE PRECISION NOT NULL DEFAULT 0,
    price DOUBLE PRECISION NOT NULL DEFAULT 0,
    purchase_rate DOUBLE PRECISION NOT NULL DEFAULT 0,
    stock_qty DOUBLE PRECISION NOT NULL DEFAULT 0,
    low_stock DOUBLE PRECISION NOT NULL DEFAULT 10,
    hsn TEXT,
    gst_rate DOUBLE PRECISION NOT NULL DEFAULT 5,
    active INTEGER NOT NULL DEFAULT 1,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS offers (
    id SERIAL PRIMARY KEY,
    title TEXT NOT NULL,
    description TEXT,
    type TEXT NOT NULL,                    -- percent | flat | category_percent | product_percent
    value DOUBLE PRECISION NOT NULL DEFAULT 0,
    min_order_value DOUBLE PRECISION NOT NULL DEFAULT 0,
    category TEXT,
    product_id INTEGER,
    start_date TEXT,
    end_date TEXT,
    active INTEGER NOT NULL DEFAULT 1,
    created_by TEXT,
    created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS orders (
    id SERIAL PRIMARY KEY,
    order_no TEXT UNIQUE NOT NULL,
    customer_id INTEGER NOT NULL,
    executive_id INTEGER,
    status TEXT NOT NULL,                  -- placed | confirmed | ready | loaded | delivered | cancelled
    subtotal DOUBLE PRECISION NOT NULL DEFAULT 0,
    offer_discount DOUBLE PRECISION NOT NULL DEFAULT 0,
    manual_discount DOUBLE PRECISION NOT NULL DEFAULT 0,
    total DOUBLE PRECISION NOT NULL DEFAULT 0,
    taxable_value DOUBLE PRECISION NOT NULL DEFAULT 0,
    cgst DOUBLE PRECISION NOT NULL DEFAULT 0,
    sgst DOUBLE PRECISION NOT NULL DEFAULT 0,
    igst DOUBLE PRECISION NOT NULL DEFAULT 0,
    tax_total DOUBLE PRECISION NOT NULL DEFAULT 0,
    place_of_supply TEXT,
    invoice_no TEXT,
    invoice_date TEXT,
    offers_json TEXT,
    notes TEXT,
    address TEXT,
    cancel_reason TEXT,
    created_by TEXT,
    updated_by TEXT,
    created_at TEXT NOT NULL,
    confirmed_at TEXT,
    ready_at TEXT,
    loaded_at TEXT,
    delivered_at TEXT,
    updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS order_items (
    id SERIAL PRIMARY KEY,
    order_id INTEGER NOT NULL,
    product_id INTEGER NOT NULL,
    name TEXT NOT NULL,
    unit TEXT,
    price DOUBLE PRECISION NOT NULL,
    qty DOUBLE PRECISION NOT NULL,
    line_total DOUBLE PRECISION NOT NULL,
    gst_rate DOUBLE PRECISION NOT NULL DEFAULT 0,
    taxable DOUBLE PRECISION NOT NULL DEFAULT 0,
    tax DOUBLE PRECISION NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS ledger (
    id SERIAL PRIMARY KEY,
    customer_id INTEGER NOT NULL,
    order_id INTEGER,
    type TEXT NOT NULL,                    -- sale | payment | adjustment | opening
    direction TEXT NOT NULL,               -- debit (udhaar badha) | credit (paisa mila)
    amount DOUBLE PRECISION NOT NULL,
    mode TEXT,                             -- cash | upi | bank | cheque | na
    note TEXT,
    status TEXT NOT NULL DEFAULT 'approved',   -- pending | approved | rejected
    created_by TEXT,
    created_at TEXT NOT NULL,
    approved_by TEXT,
    approved_at TEXT,
    reject_reason TEXT
);

CREATE TABLE IF NOT EXISTS stock_movements (
    id SERIAL PRIMARY KEY,
    product_id INTEGER NOT NULL,
    qty_change DOUBLE PRECISION NOT NULL,
    reason TEXT NOT NULL,                  -- purchase | sale | adjustment | verification | return
    ref_type TEXT,
    ref_id INTEGER,
    note TEXT,
    created_by TEXT,
    created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS stock_verifications (
    id SERIAL PRIMARY KEY,
    product_id INTEGER NOT NULL,
    system_qty DOUBLE PRECISION NOT NULL,
    counted_qty DOUBLE PRECISION NOT NULL,
    diff DOUBLE PRECISION NOT NULL,
    note TEXT,
    verified_by TEXT,
    created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS targets (
    id SERIAL PRIMARY KEY,
    executive_id INTEGER,                  -- NULL = sabke liye
    target_date TEXT NOT NULL,
    target_amount DOUBLE PRECISION NOT NULL,
    created_by TEXT,
    created_at TEXT
);

CREATE TABLE IF NOT EXISTS sessions (
    token TEXT PRIMARY KEY,
    user_id INTEGER NOT NULL,
    created_at TEXT NOT NULL,
    expires_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS otps (
    id SERIAL PRIMARY KEY,
    phone TEXT NOT NULL,
    code TEXT NOT NULL,
    expires_at TEXT NOT NULL,
    used INTEGER NOT NULL DEFAULT 0,
    created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS settings (
    key TEXT PRIMARY KEY,
    value TEXT
);

CREATE TABLE IF NOT EXISTS notifications (
    id SERIAL PRIMARY KEY,
    order_id INTEGER,
    customer_id INTEGER,
    phone TEXT,
    template TEXT,
    message TEXT,
    status TEXT NOT NULL DEFAULT 'link',   -- sent | link | failed
    provider TEXT,
    error TEXT,
    created_by TEXT,
    created_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_notify_order ON notifications(order_id);
CREATE INDEX IF NOT EXISTS idx_orders_customer ON orders(customer_id);
CREATE INDEX IF NOT EXISTS idx_orders_status ON orders(status);
CREATE INDEX IF NOT EXISTS idx_items_order ON order_items(order_id);
CREATE INDEX IF NOT EXISTS idx_ledger_customer ON ledger(customer_id);
CREATE INDEX IF NOT EXISTS idx_moves_product ON stock_movements(product_id);
