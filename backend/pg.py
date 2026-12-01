"""PostgreSQL adapter.

Poora backend SQLite-style `?` placeholders aur `cursor.lastrowid` use karta hai.
Ye adapter wahi SQL PostgreSQL par chalata hai:
  - `?`  ->  `%s`
  - INSERT ke baad `RETURNING id` khud lagta hai (lastrowid ke liye)
  - `AUTOINCREMENT` / `REAL` schema ko Postgres types me badla jata hai
Isliye local (SQLite) aur AWS (Postgres) dono par same code chalta hai.
"""
import os
import re

import psycopg
from psycopg.rows import dict_row
from psycopg_pool import ConnectionPool

_pool = None

ID_TABLES = {
    "users", "customers", "products", "offers", "orders", "order_items",
    "ledger", "stock_movements", "stock_verifications", "targets", "notifications",
}


def pool():
    global _pool
    if _pool is None:
        dsn = os.environ.get("DATABASE_URL", "").strip()
        if not dsn:
            raise RuntimeError("DATABASE_URL set nahi hai")
        _pool = ConnectionPool(
            dsn,
            min_size=0,
            max_size=int(os.environ.get("PG_POOL_MAX", "4")),
            kwargs={"row_factory": dict_row, "autocommit": False},
            open=True,
            timeout=15,
        )
    return _pool


def translate(sql: str) -> str:
    q = sql.replace("?", "%s")
    upper = q.lstrip().upper()
    if upper.startswith("INSERT") and "RETURNING" not in upper:
        m = re.match(r"\s*INSERT\s+INTO\s+([A-Za-z_][\w]*)", q, re.I)
        table = (m.group(1).lower() if m else "")
        if table in ID_TABLES:
            q = q.rstrip().rstrip(";") + " RETURNING id"
    return q


def pg_schema(schema: str) -> str:
    s = schema.replace("INTEGER PRIMARY KEY AUTOINCREMENT", "SERIAL PRIMARY KEY")
    s = re.sub(r"\bREAL\b", "DOUBLE PRECISION", s)
    return s


class PgCursor:
    """sqlite3.Cursor jaisa chhota wrapper."""

    def __init__(self, conn):
        self._conn = conn
        self._cur = conn.cursor()
        self.lastrowid = None
        self.rowcount = -1

    def execute(self, sql, params=()):
        q = translate(sql)
        self._cur.execute(q, tuple(params) if params else None)
        self.rowcount = self._cur.rowcount
        if "RETURNING" in q.upper():
            try:
                row = self._cur.fetchone()
                if isinstance(row, dict):
                    self.lastrowid = row.get("id")
            except Exception:  # noqa: BLE001
                pass
        return self

    def executemany(self, sql, seq):
        self._cur.executemany(translate(sql), seq)
        return self

    def fetchone(self):
        return self._cur.fetchone()

    def fetchall(self):
        return self._cur.fetchall()

    def close(self):
        try:
            self._cur.close()
        except Exception:  # noqa: BLE001
            pass

    def __iter__(self):
        return iter(self._cur)


class PgConnection:
    """sqlite3.Connection jaisa wrapper (connection pool ke saath)."""

    def __init__(self):
        self._cm = pool().connection()
        self._conn = self._cm.__enter__()

    def cursor(self):
        return PgCursor(self._conn)

    def execute(self, sql, params=()):
        return PgCursor(self._conn).execute(sql, params)

    def executescript(self, script):
        with self._conn.cursor() as cur:
            cur.execute(script)
        self._conn.commit()

    def commit(self):
        self._conn.commit()

    def rollback(self):
        self._conn.rollback()

    def close(self):
        try:
            self._cm.__exit__(None, None, None)
        except Exception:  # noqa: BLE001
            pass


def connect():
    return PgConnection()
