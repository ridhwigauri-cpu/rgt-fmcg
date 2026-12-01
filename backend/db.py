"""RGT The Smart Choice - database layer (SQLite).

Sab kuch ek hi file me define hai: schema, connection helper aur demo seed data.
DB file by default ../data/rgt.db me banti hai (RGT_DATA_DIR env se badal sakte hain).
"""
import os
import sqlite3
import hashlib
import secrets
from datetime import datetime

BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA_DIR = os.environ.get("RGT_DATA_DIR", os.path.join(BASE_DIR, "data"))
DB_PATH = os.path.join(DATA_DIR, "rgt.db")
# AWS / cloud par Postgres: DATABASE_URL set karte hi wahi use hota hai.
DATABASE_URL = os.environ.get("DATABASE_URL", "").strip()

SCHEMA = """
CREATE TABLE IF NOT EXISTS users (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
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
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL,
    shop_name TEXT,
    phone TEXT UNIQUE NOT NULL,
    area TEXT,
    route TEXT,
    address TEXT,
    credit_limit REAL NOT NULL DEFAULT 0,
    opening_balance REAL NOT NULL DEFAULT 0,
    gstin TEXT,
    state TEXT DEFAULT 'Delhi',
    notes TEXT,
    active INTEGER NOT NULL DEFAULT 1,
    created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS products (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    sku TEXT UNIQUE NOT NULL,
    name TEXT NOT NULL,
    category TEXT NOT NULL,
    brand TEXT,
    unit TEXT NOT NULL,
    mrp REAL NOT NULL DEFAULT 0,
    price REAL NOT NULL DEFAULT 0,
    purchase_rate REAL NOT NULL DEFAULT 0,
    stock_qty REAL NOT NULL DEFAULT 0,
    low_stock REAL NOT NULL DEFAULT 10,
    hsn TEXT,
    gst_rate REAL NOT NULL DEFAULT 5,
    active INTEGER NOT NULL DEFAULT 1,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS offers (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    title TEXT NOT NULL,
    description TEXT,
    type TEXT NOT NULL,                    -- percent | flat | category_percent | product_percent
    value REAL NOT NULL DEFAULT 0,
    min_order_value REAL NOT NULL DEFAULT 0,
    category TEXT,
    product_id INTEGER,
    start_date TEXT,
    end_date TEXT,
    active INTEGER NOT NULL DEFAULT 1,
    created_by TEXT,
    created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS orders (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    order_no TEXT UNIQUE NOT NULL,
    customer_id INTEGER NOT NULL,
    executive_id INTEGER,
    status TEXT NOT NULL,                  -- placed | confirmed | ready | loaded | delivered | cancelled
    subtotal REAL NOT NULL DEFAULT 0,
    offer_discount REAL NOT NULL DEFAULT 0,
    manual_discount REAL NOT NULL DEFAULT 0,
    total REAL NOT NULL DEFAULT 0,
    taxable_value REAL NOT NULL DEFAULT 0,
    cgst REAL NOT NULL DEFAULT 0,
    sgst REAL NOT NULL DEFAULT 0,
    igst REAL NOT NULL DEFAULT 0,
    tax_total REAL NOT NULL DEFAULT 0,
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
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    order_id INTEGER NOT NULL,
    product_id INTEGER NOT NULL,
    name TEXT NOT NULL,
    unit TEXT,
    price REAL NOT NULL,
    qty REAL NOT NULL,
    line_total REAL NOT NULL,
    gst_rate REAL NOT NULL DEFAULT 0,
    taxable REAL NOT NULL DEFAULT 0,
    tax REAL NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS ledger (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    customer_id INTEGER NOT NULL,
    order_id INTEGER,
    type TEXT NOT NULL,                    -- sale | payment | adjustment | opening
    direction TEXT NOT NULL,               -- debit (udhaar badha) | credit (paisa mila)
    amount REAL NOT NULL,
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
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    product_id INTEGER NOT NULL,
    qty_change REAL NOT NULL,
    reason TEXT NOT NULL,                  -- purchase | sale | adjustment | verification | return
    ref_type TEXT,
    ref_id INTEGER,
    note TEXT,
    created_by TEXT,
    created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS stock_verifications (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    product_id INTEGER NOT NULL,
    system_qty REAL NOT NULL,
    counted_qty REAL NOT NULL,
    diff REAL NOT NULL,
    note TEXT,
    verified_by TEXT,
    created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS targets (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    executive_id INTEGER,                  -- NULL = sabke liye
    target_date TEXT NOT NULL,
    target_amount REAL NOT NULL,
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
    id INTEGER PRIMARY KEY AUTOINCREMENT,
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
    id INTEGER PRIMARY KEY AUTOINCREMENT,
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
"""


def now():
    return datetime.now().strftime("%Y-%m-%d %H:%M:%S")


def today():
    return datetime.now().strftime("%Y-%m-%d")


def connect():
    if DATABASE_URL:
        import pg  # Postgres adapter (same SQL, alag driver)
        return pg.connect()
    os.makedirs(DATA_DIR, exist_ok=True)
    conn = sqlite3.connect(DB_PATH, timeout=15)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA journal_mode=WAL")
    conn.execute("PRAGMA foreign_keys=ON")
    return conn


def hash_password(password: str, salt: str = None) -> str:
    salt = salt or secrets.token_hex(8)
    digest = hashlib.pbkdf2_hmac("sha256", password.encode(), salt.encode(), 120000).hex()
    return f"{salt}${digest}"


def check_password(password: str, stored: str) -> bool:
    if not stored or "$" not in stored:
        return False
    salt, digest = stored.split("$", 1)
    return secrets.compare_digest(hash_password(password, salt), stored)


# ---------------------------------------------------------------- seed data

PRODUCTS = [
    # sku, name, category, brand, unit, mrp, price, purchase, stock, low_stock
    ("RICE-SM-1KG", "Sona Masoori Rice", "Rice", "RGT", "1 kg", 78, 72, 66, 250, 40),
    ("RICE-BAS-1KG", "Basmati Rice Classic", "Rice", "RGT", "1 kg", 120, 110, 98, 180, 30),
    ("RICE-BAS-5KG", "Basmati Rice Classic 5kg", "Rice", "RGT", "5 kg", 580, 545, 490, 60, 10),
    ("RICE-KOL-1KG", "Kolam Rice", "Rice", "RGT", "1 kg", 68, 62, 56, 200, 30),
    ("ATTA-CHK-5KG", "Chakki Fresh Atta 5kg", "Atta & Flour", "RGT", "5 kg", 270, 249, 225, 120, 20),
    ("ATTA-CHK-10KG", "Chakki Fresh Atta 10kg", "Atta & Flour", "RGT", "10 kg", 530, 489, 450, 50, 10),
    ("MAIDA-1KG", "Maida (Refined Flour)", "Atta & Flour", "RGT", "1 kg", 48, 44, 38, 150, 25),
    ("MAIDA-5KG", "Maida 5kg", "Atta & Flour", "RGT", "5 kg", 230, 215, 190, 60, 10),
    ("SUJI-1KG", "Suji / Rava", "Suji & Besan", "RGT", "1 kg", 55, 50, 44, 150, 25),
    ("SUJI-500G", "Suji / Rava 500g", "Suji & Besan", "RGT", "500 g", 30, 28, 24, 100, 20),
    ("BESAN-1KG", "Besan", "Suji & Besan", "RGT", "1 kg", 95, 88, 78, 90, 15),
    ("SOYA-200G", "Soya Badi 200g", "Soya Badi", "RGT", "200 g", 40, 36, 30, 120, 20),
    ("SOYA-1KG", "Soya Badi 1kg", "Soya Badi", "RGT", "1 kg", 175, 160, 140, 60, 10),
    ("GM-100G", "Garam Masala 100g", "Garam Masala & Spices", "RGT", "100 g", 75, 68, 55, 100, 20),
    ("GM-500G", "Garam Masala 500g", "Garam Masala & Spices", "RGT", "500 g", 340, 310, 260, 40, 10),
    ("HALDI-200G", "Haldi Powder 200g", "Garam Masala & Spices", "RGT", "200 g", 45, 40, 32, 100, 20),
    ("MIRCH-200G", "Lal Mirch Powder 200g", "Garam Masala & Spices", "RGT", "200 g", 85, 78, 64, 90, 20),
    ("DHANIA-200G", "Dhania Powder 200g", "Garam Masala & Spices", "RGT", "200 g", 40, 36, 28, 90, 20),
    ("KAJU-250G", "Kaju (Cashew) 250g", "Dry Fruits", "RGT", "250 g", 290, 265, 230, 40, 8),
    ("BADAM-250G", "Badam (Almond) 250g", "Dry Fruits", "RGT", "250 g", 240, 219, 190, 40, 8),
    ("KISHMISH-250G", "Kishmish (Raisin) 250g", "Dry Fruits", "RGT", "250 g", 100, 90, 75, 50, 10),
    ("AKHROT-250G", "Akhrot (Walnut) 250g", "Dry Fruits", "RGT", "250 g", 320, 295, 260, 25, 5),
    ("OIL-MUST-1L", "Mustard Oil 1L", "FMCG", "RGT", "1 L", 180, 169, 152, 80, 15),
    ("OIL-SUN-1L", "Sunflower Oil 1L", "FMCG", "RGT", "1 L", 165, 155, 140, 80, 15),
    ("SUGAR-1KG", "Sugar 1kg", "FMCG", "RGT", "1 kg", 50, 46, 41, 200, 30),
    ("SALT-1KG", "Iodised Salt 1kg", "FMCG", "RGT", "1 kg", 25, 22, 18, 150, 25),
    ("TEA-250G", "Premium Tea 250g", "FMCG", "RGT", "250 g", 150, 135, 118, 70, 15),
    ("DETERGENT-1KG", "Detergent Powder 1kg", "FMCG", "RGT", "1 kg", 125, 110, 92, 60, 12),
    ("SOAP-4", "Bathing Soap (Pack of 4)", "FMCG", "RGT", "4 pcs", 140, 125, 105, 50, 10),
    ("BISCUIT-FP", "Glucose Biscuit Family Pack", "FMCG", "RGT", "1 pkt", 60, 55, 46, 100, 20),
    ("CF-PELLET-50KG", "Cattle Feed Pellet 50kg", "Cattle Feed", "RGT", "50 kg", 1350, 1250, 1120, 40, 8),
    ("CF-MASH-50KG", "Cattle Feed Mash 50kg", "Cattle Feed", "RGT", "50 kg", 1300, 1200, 1080, 35, 8),
    ("CF-MIN-5KG", "Mineral Mixture 5kg", "Cattle Feed", "RGT", "5 kg", 460, 420, 370, 30, 6),
    ("CF-CALF-25KG", "Calf Starter Feed 25kg", "Cattle Feed", "RGT", "25 kg", 900, 830, 740, 20, 5),
]

CUSTOMERS = [
    ("Rajesh Sharma", "Sharma Kirana Store", "9810012345", "Karol Bagh", "R1", "Shop 12, Ajmal Khan Road, Karol Bagh, Delhi", 50000, 0),
    ("Anil Gupta", "Gupta General Store", "9810012346", "Rohini", "R2", "C-45, Sector 7, Rohini, Delhi", 40000, 1250),
    ("Suresh Verma", "Verma Dairy & Feed", "9810012347", "Narela", "R3", "Main Bawana Road, Narela, Delhi", 80000, 0),
    ("Harpreet Singh", "Singh Provision Store", "9810012348", "Pitampura", "R2", "B-9, Kohat Enclave, Pitampura, Delhi", 30000, 640),
    ("Sunita Meena", "Meena Mini Mart", "9810012349", "Dwarka", "R4", "Plot 22, Sector 12, Dwarka, Delhi", 25000, 0),
]


# GST + HSN defaults (category wise). Rate 0 = exempt.
CATEGORY_GST = {
    "Rice": 5, "Atta & Flour": 5, "Suji & Besan": 5, "Soya Badi": 5,
    "Garam Masala & Spices": 5, "Dry Fruits": 5, "FMCG": 18, "Cattle Feed": 0,
}
CATEGORY_HSN = {
    "Rice": "1006", "Atta & Flour": "1101", "Suji & Besan": "1103", "Soya Badi": "1904",
    "Garam Masala & Spices": "0910", "Dry Fruits": "0813", "FMCG": "2106", "Cattle Feed": "2309",
}
SKU_GST = {"OIL-MUST-1L": 5, "OIL-SUN-1L": 5, "SUGAR-1KG": 5, "SALT-1KG": 0, "TEA-250G": 5,
           "DETERGENT-1KG": 18, "SOAP-4": 18, "BISCUIT-FP": 18}
SKU_HSN = {"OIL-MUST-1L": "1514", "OIL-SUN-1L": "1512", "SUGAR-1KG": "1701", "SALT-1KG": "2501",
           "TEA-250G": "0902", "DETERGENT-1KG": "3402", "SOAP-4": "3401", "BISCUIT-FP": "1905"}

DEFAULT_SETTINGS = {
    "company_name": "RGT Consumer Products (OPC) Pvt Ltd",
    "brand_name": "RGT The Smart Choice",
    "gstin": "",
    "pan": "",
    "address": "",
    "state": "Delhi",
    "phone": "",
    "email": "",
    "invoice_prefix": "RGT",
    "invoice_next": "1",
    "bank_name": "",
    "bank_account": "",
    "bank_ifsc": "",
    "upi_id": "",
    "terms": "Goods ek baar bikne ke baad wapas nahi honge. Payment 15 din me karein.",
    "whatsapp_number": "",
}


def get_setting(conn, key, default=None):
    row = conn.execute("SELECT value FROM settings WHERE key = ?", (key,)).fetchone()
    if row and row["value"] is not None:
        return row["value"]
    return DEFAULT_SETTINGS.get(key, default)


def set_setting(conn, key, value):
    conn.execute("INSERT INTO settings (key,value) VALUES (?,?) ON CONFLICT(key) DO UPDATE SET value=excluded.value",
                 (key, str(value)))


def all_settings(conn):
    data = dict(DEFAULT_SETTINGS)
    for row in conn.execute("SELECT key,value FROM settings").fetchall():
        data[row["key"]] = row["value"]
    return data


# Purani database me naye column khud add ho jayein (upgrade safe)
MIGRATIONS = [
    ("products", "hsn", "TEXT"),
    ("products", "gst_rate", "REAL NOT NULL DEFAULT 5"),
    ("customers", "gstin", "TEXT"),
    ("customers", "state", "TEXT DEFAULT 'Delhi'"),
    ("orders", "taxable_value", "REAL NOT NULL DEFAULT 0"),
    ("orders", "cgst", "REAL NOT NULL DEFAULT 0"),
    ("orders", "sgst", "REAL NOT NULL DEFAULT 0"),
    ("orders", "igst", "REAL NOT NULL DEFAULT 0"),
    ("orders", "tax_total", "REAL NOT NULL DEFAULT 0"),
    ("orders", "place_of_supply", "TEXT"),
    ("orders", "invoice_no", "TEXT"),
    ("orders", "invoice_date", "TEXT"),
    ("order_items", "gst_rate", "REAL NOT NULL DEFAULT 0"),
    ("order_items", "taxable", "REAL NOT NULL DEFAULT 0"),
    ("order_items", "tax", "REAL NOT NULL DEFAULT 0"),
]


def migrate(conn):
    for table, column, ddl in MIGRATIONS:
        if DATABASE_URL:
            row = conn.execute(
                "SELECT 1 AS x FROM information_schema.columns WHERE table_name = ? AND column_name = ?",
                (table, column)).fetchone()
            exists = bool(row)
            ddl_pg = ddl.replace("REAL", "DOUBLE PRECISION")
        else:
            cols = [r["name"] for r in conn.execute(f"PRAGMA table_info({table})").fetchall()]
            exists = column in cols
            ddl_pg = ddl
        if not exists:
            conn.execute(f"ALTER TABLE {table} ADD COLUMN {column} {ddl_pg}")
    conn.commit()


def seed(conn):
    cur = conn.cursor()
    ts = now()

    # admin
    if not cur.execute("SELECT 1 FROM users WHERE role='admin'").fetchone():
        cur.execute(
            "INSERT INTO users (role,name,username,phone,password_hash,active,created_at) VALUES (?,?,?,?,?,1,?)",
            ("admin", "RGT Admin", os.environ.get("RGT_ADMIN_USER", "admin"),
             os.environ.get("RGT_ADMIN_PHONE", "9000000000"),
             hash_password(os.environ.get("RGT_ADMIN_PASS", "admin@123")), ts),
        )

    # executives
    for uname, name, phone in (("ravi", "Ravi Kumar", "9000000001"), ("sunil", "Sunil Yadav", "9000000002")):
        if not cur.execute("SELECT 1 FROM users WHERE username=?", (uname,)).fetchone():
            cur.execute(
                "INSERT INTO users (role,name,username,phone,password_hash,active,created_at) VALUES ('executive',?,?,?,?,1,?)",
                (name, uname, phone, hash_password(os.environ.get("RGT_EXEC_PASS", "exec@123")), ts),
            )

    # customers + customer login users
    for (name, shop, phone, area, route, addr, credit, opening) in CUSTOMERS:
        row = cur.execute("SELECT id FROM customers WHERE phone=?", (phone,)).fetchone()
        if not row:
            cur.execute(
                """INSERT INTO customers (name,shop_name,phone,area,route,address,credit_limit,opening_balance,active,created_at)
                   VALUES (?,?,?,?,?,?,?,?,1,?)""",
                (name, shop, phone, area, route, addr, credit, opening, ts),
            )
            cid = cur.lastrowid
            if opening:
                cur.execute(
                    """INSERT INTO ledger (customer_id,type,direction,amount,mode,note,status,created_by,created_at,approved_by,approved_at)
                       VALUES (?,'opening','debit',?,'na','Opening balance','approved','system',?,?,?)""",
                    (cid, opening, ts, "system", ts),
                )
        else:
            cid = row["id"]
        if not cur.execute("SELECT 1 FROM users WHERE phone=? AND role='customer'", (phone,)).fetchone():
            cur.execute(
                "INSERT INTO users (role,name,phone,customer_id,active,created_at) VALUES ('customer',?,?,?,1,?)",
                (name, phone, cid, ts),
            )

    # products
    for (sku, name, cat, brand, unit, mrp, price, purchase, stock, low) in PRODUCTS:
        gst_rate = SKU_GST.get(sku, CATEGORY_GST.get(cat, 5))
        hsn = SKU_HSN.get(sku, CATEGORY_HSN.get(cat, ""))
        if not cur.execute("SELECT 1 FROM products WHERE sku=?", (sku,)).fetchone():
            cur.execute(
                """INSERT INTO products (sku,name,category,brand,unit,mrp,price,purchase_rate,stock_qty,low_stock,hsn,gst_rate,active,created_at,updated_at)
                   VALUES (?,?,?,?,?,?,?,?,?,?,?,?,1,?,?)""",
                (sku, name, cat, brand, unit, mrp, price, purchase, stock, low, hsn, gst_rate, ts, ts),
            )
            pid = cur.lastrowid
            cur.execute(
                """INSERT INTO stock_movements (product_id,qty_change,reason,note,created_by,created_at)
                   VALUES (?,?,'purchase','Opening stock','system',?)""",
                (pid, stock, ts),
            )

    # offers (admin pre-approved)
    if not cur.execute("SELECT 1 FROM offers").fetchone():
        soya = cur.execute("SELECT id FROM products WHERE sku='SOYA-1KG'").fetchone()
        seed_offers = [
            ("₹100 off ₹2000+ order", "Ek hi order me ₹2000 ya usse zyada par seedha ₹100 ki bachat.", "flat", 100, 2000, None, None),
            ("Dry Fruits par 5% off", "Kaju, badam, kishmish aur akhrot par 5% instant discount.", "category_percent", 5, 0, "Dry Fruits", None),
            ("Cattle Feed par 3% off", "Dairy aur feed customers ke liye 3% discount.", "category_percent", 3, 0, "Cattle Feed", None),
            ("₹5000+ order par 10% off", "Bade kirana order par 10% discount.", "percent", 10, 5000, None, None),
            ("Soya Badi 1kg par 5% off", "Soya badi 1kg pack par extra 5% off.", "product_percent", 5, 0, None, soya["id"] if soya else None),
        ]
        for (title, desc, typ, val, minv, cat, pid) in seed_offers:
            cur.execute(
                """INSERT INTO offers (title,description,type,value,min_order_value,category,product_id,active,created_by,created_at)
                   VALUES (?,?,?,?,?,?,?,1,'admin',?)""",
                (title, desc, typ, val, minv, cat, pid, ts),
            )

    # company settings (GST invoice header)
    for k, v in DEFAULT_SETTINGS.items():
        if not cur.execute("SELECT 1 FROM settings WHERE key = ?", (k,)).fetchone():
            cur.execute("INSERT INTO settings (key,value) VALUES (?,?)", (k, str(v)))

    # aaj ka target
    if not cur.execute("SELECT 1 FROM targets").fetchone():
        cur.execute("INSERT INTO targets (executive_id,target_date,target_amount,created_by,created_at) VALUES (NULL,?,?,?,?)",
                    (today(), 50000, "admin", ts))

    conn.commit()


def init_db():
    conn = connect()
    if DATABASE_URL:
        import pg
        conn.executescript(pg.pg_schema(SCHEMA))
    else:
        conn.executescript(SCHEMA)
    conn.commit()
    migrate(conn)
    seed(conn)
    conn.close()


if __name__ == "__main__":
    init_db()
    print("Database ready at", DB_PATH)
