"""Remote database (Postgres) par schema + demo data banane ke liye.

Usage:  DATABASE_URL='postgresql://user:pass@host:5432/rgt' python backend/init_db.py
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import db  # noqa: E402

if __name__ == "__main__":
    if not os.environ.get("DATABASE_URL"):
        print("DATABASE_URL set karein (Postgres connection string)")
        sys.exit(1)
    db.init_db()
    conn = db.connect()
    products = conn.execute("SELECT COUNT(*) AS c FROM products").fetchone()["c"]
    users = conn.execute("SELECT COUNT(*) AS c FROM users").fetchone()["c"]
    conn.close()
    print(f"Database ready — {products} products, {users} users")
