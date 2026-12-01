"""Auth helpers: session tokens + customer OTP login."""
import os
import secrets
from datetime import datetime, timedelta

import db

SESSION_DAYS = int(os.environ.get("RGT_SESSION_DAYS", "14"))
OTP_MINUTES = int(os.environ.get("RGT_OTP_MINUTES", "10"))
# Demo mode: OTP screen par hi dikh jata hai (SMS gateway ke bina testing ke liye).
OTP_DEMO = os.environ.get("RGT_OTP_DEMO", "1") == "1"


def create_session(conn, user_id: int) -> str:
    token = secrets.token_urlsafe(32)
    created = datetime.now()
    conn.execute(
        "INSERT INTO sessions (token,user_id,created_at,expires_at) VALUES (?,?,?,?)",
        (token, user_id, created.strftime("%Y-%m-%d %H:%M:%S"),
         (created + timedelta(days=SESSION_DAYS)).strftime("%Y-%m-%d %H:%M:%S")),
    )
    conn.commit()
    return token


def user_from_token(conn, token: str):
    if not token:
        return None
    row = conn.execute(
        """SELECT u.*, s.expires_at FROM sessions s JOIN users u ON u.id = s.user_id
           WHERE s.token = ? AND u.active = 1""", (token,)
    ).fetchone()
    if not row:
        return None
    if row["expires_at"] < datetime.now().strftime("%Y-%m-%d %H:%M:%S"):
        conn.execute("DELETE FROM sessions WHERE token = ?", (token,))
        conn.commit()
        return None
    return row


def drop_session(conn, token: str):
    conn.execute("DELETE FROM sessions WHERE token = ?", (token,))
    conn.commit()


def make_otp(conn, phone: str):
    code = f"{secrets.randbelow(900000) + 100000}"
    created = datetime.now()
    expires = (created + timedelta(minutes=OTP_MINUTES)).strftime("%Y-%m-%d %H:%M:%S")
    conn.execute("UPDATE otps SET used = 1 WHERE phone = ? AND used = 0", (phone,))
    conn.execute(
        "INSERT INTO otps (phone,code,expires_at,used,created_at) VALUES (?,?,?,0,?)",
        (phone, code, expires, created.strftime("%Y-%m-%d %H:%M:%S")),
    )
    conn.commit()
    # Yahan asli SMS gateway lagana hai (MSG91 / Fast2SMS / Gupshup).
    print(f"[OTP] {phone} -> {code}", flush=True)
    return code


def verify_otp(conn, phone: str, code: str) -> bool:
    row = conn.execute(
        "SELECT * FROM otps WHERE phone = ? AND code = ? AND used = 0 ORDER BY id DESC LIMIT 1",
        (phone, code.strip()),
    ).fetchone()
    if not row:
        return False
    if row["expires_at"] < datetime.now().strftime("%Y-%m-%d %H:%M:%S"):
        return False
    conn.execute("UPDATE otps SET used = 1 WHERE id = ?", (row["id"],))
    conn.commit()
    return True
