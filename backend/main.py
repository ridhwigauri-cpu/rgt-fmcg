"""RGT The Smart Choice - REST API (FastAPI + SQLite).

Roles: admin | executive | customer
Run:  python -m uvicorn backend.main:app --reload --port 8000   (project root se)
"""
import os
import sys
import json
from datetime import datetime, timedelta
from typing import List, Optional

# Project root se `uvicorn backend.main:app` chalane par bhi local imports kaam karein
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from fastapi import FastAPI, Depends, HTTPException, Header, Body
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse, JSONResponse
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel

import db
import auth
import logic
import notify

FRONTEND_DIR = os.path.join(db.BASE_DIR, "frontend")

app = FastAPI(title="RGT The Smart Choice API", version="1.0.0")
app.add_middleware(
    CORSMiddleware, allow_origins=["*"], allow_methods=["*"], allow_headers=["*"],
)

db.init_db()


# ------------------------------------------------------------------ deps

def get_conn():
    conn = db.connect()
    try:
        yield conn
    finally:
        conn.close()


def public_user(conn, u):
    d = {k: u[k] for k in u.keys() if k not in ("password_hash", "expires_at")}
    if d.get("role") == "customer" and d.get("customer_id"):
        c = conn.execute("SELECT * FROM customers WHERE id = ?", (d["customer_id"],)).fetchone()
        if c:
            d["customer"] = dict(c)
            d["balance"] = logic.customer_balance(conn, d["customer_id"])
    return d


def auth_user(authorization: str = Header(None), conn=Depends(get_conn)):
    token = (authorization or "")
    if token.lower().startswith("bearer "):
        token = token[7:]
    u = auth.user_from_token(conn, token.strip())
    if not u:
        raise HTTPException(status_code=401, detail="Session khatam ho gaya. Dobara login karein.")
    d = {k: u[k] for k in u.keys() if k != "password_hash"}
    d["token"] = token.strip()
    return d


def need(user, *roles):
    if user["role"] not in roles:
        raise HTTPException(status_code=403, detail="Iska permission nahi hai")


def clean_phone(p: str) -> str:
    digits = "".join(ch for ch in (p or "") if ch.isdigit())
    return digits[-10:] if len(digits) >= 10 else digits


# ------------------------------------------------------------------ models

class LoginIn(BaseModel):
    role: str = "admin"
    username: str
    password: str


class OtpReq(BaseModel):
    phone: str


class OtpVerify(BaseModel):
    phone: str
    code: str


class PasswordIn(BaseModel):
    old_password: Optional[str] = None
    new_password: str


class OrderItemIn(BaseModel):
    product_id: int
    qty: float


class OrderIn(BaseModel):
    items: List[OrderItemIn]
    notes: str = ""
    address: str = ""
    customer_id: Optional[int] = None
    manual_discount: float = 0


class StatusIn(BaseModel):
    status: str
    note: str = ""


class PaymentIn(BaseModel):
    amount: float
    mode: str = "cash"
    note: str = ""


class CustomerIn(BaseModel):
    name: str
    shop_name: str = ""
    phone: str
    area: str = ""
    route: str = ""
    address: str = ""
    credit_limit: float = 0
    opening_balance: float = 0
    gstin: str = ""
    state: str = "Delhi"
    notes: str = ""


class LedgerIn(BaseModel):
    direction: str            # debit | credit
    amount: float
    mode: str = "cash"
    note: str = ""
    type: str = "adjustment"


class VerifyIn(BaseModel):
    product_id: int
    counted_qty: float
    note: str = ""


class TargetIn(BaseModel):
    executive_id: Optional[int] = None
    target_date: str
    target_amount: float


class UserIn(BaseModel):
    role: str
    name: str
    username: Optional[str] = None
    phone: Optional[str] = None
    password: Optional[str] = None
    customer_id: Optional[int] = None


# ------------------------------------------------------------------ auth routes

@app.get("/api/health")
def health():
    return {"ok": True, "app": "RGT The Smart Choice", "time": logic.ts()}


@app.post("/api/auth/login")
def login(p: LoginIn, conn=Depends(get_conn)):
    if p.role == "customer":
        raise HTTPException(400, "Customer mobile number + OTP se login karta hai")
    if p.role not in ("admin", "executive"):
        raise HTTPException(400, "Role galat hai")
    u = conn.execute(
        "SELECT * FROM users WHERE lower(username) = ? AND role = ? AND active = 1",
        (p.username.strip().lower(), p.role),
    ).fetchone()
    if not u or not db.check_password(p.password, u["password_hash"]):
        raise HTTPException(401, "Username ya password galat hai")
    token = auth.create_session(conn, u["id"])
    return {"token": token, "user": public_user(conn, u)}


@app.post("/api/auth/otp/request")
def otp_request(p: OtpReq, conn=Depends(get_conn)):
    phone = clean_phone(p.phone)
    u = conn.execute("SELECT * FROM users WHERE phone = ? AND role = 'customer' AND active = 1", (phone,)).fetchone()
    if not u:
        raise HTTPException(404, "Is mobile number ka customer account nahi mila. RGT office se sampark karein.")
    code = auth.make_otp(conn, phone)
    return {
        "ok": True,
        "message": f"OTP {auth.OTP_MINUTES} minute ke liye valid hai",
        "demo_otp": code if auth.OTP_DEMO else None,
    }


@app.post("/api/auth/otp/verify")
def otp_verify(p: OtpVerify, conn=Depends(get_conn)):
    phone = clean_phone(p.phone)
    if not auth.verify_otp(conn, phone, p.code):
        raise HTTPException(401, "OTP galat hai ya expire ho gaya")
    u = conn.execute("SELECT * FROM users WHERE phone = ? AND role = 'customer'", (phone,)).fetchone()
    if not u:
        raise HTTPException(404, "Customer account nahi mila")
    token = auth.create_session(conn, u["id"])
    return {"token": token, "user": public_user(conn, u)}


@app.post("/api/auth/logout")
def logout(user=Depends(auth_user), conn=Depends(get_conn)):
    auth.drop_session(conn, user["token"])
    return {"ok": True}


@app.get("/api/me")
def me(user=Depends(auth_user), conn=Depends(get_conn)):
    return public_user(conn, user)


@app.post("/api/me/password")
def change_password(p: PasswordIn, user=Depends(auth_user), conn=Depends(get_conn)):
    if len(p.new_password) < 6:
        raise HTTPException(400, "Password kam se kam 6 character ka hona chahiye")
    if user["role"] != "customer":
        row = conn.execute("SELECT password_hash FROM users WHERE id = ?", (user["id"],)).fetchone()
        if p.old_password and not db.check_password(p.old_password, row["password_hash"]):
            raise HTTPException(401, "Purana password galat hai")
    conn.execute("UPDATE users SET password_hash = ? WHERE id = ?", (db.hash_password(p.new_password), user["id"]))
    conn.commit()
    return {"ok": True}


# ------------------------------------------------------------------ products

@app.get("/api/products")
def list_products(q: str = "", category: str = "", include_inactive: int = 0,
                  user=Depends(auth_user), conn=Depends(get_conn)):
    sql = "SELECT * FROM products WHERE 1=1"
    args = []
    if user["role"] == "customer" or not include_inactive:
        sql += " AND active = 1"
    if q:
        sql += " AND (lower(name) LIKE ? OR lower(sku) LIKE ? OR lower(category) LIKE ?)"
        like = f"%{q.lower()}%"
        args += [like, like, like]
    if category:
        sql += " AND category = ?"
        args.append(category)
    sql += " ORDER BY category, name"
    rows = [dict(r) for r in conn.execute(sql, args).fetchall()]
    reserved = logic.reserved_map(conn, [r["id"] for r in rows])
    for r in rows:
        r["reserved"] = logic.MONEY(reserved.get(r["id"], 0))
        r["available"] = logic.MONEY(max(r["stock_qty"] - r["reserved"], 0))
        r["low_stock_flag"] = r["stock_qty"] <= r["low_stock"]
        if user["role"] == "customer":
            r.pop("purchase_rate", None)
    return rows


@app.get("/api/categories")
def categories(user=Depends(auth_user), conn=Depends(get_conn)):
    rows = conn.execute("SELECT DISTINCT category FROM products WHERE active = 1 ORDER BY category").fetchall()
    return [r["category"] for r in rows]


@app.post("/api/products")
def create_product(payload: dict = Body(...), user=Depends(auth_user), conn=Depends(get_conn)):
    need(user, "admin")
    for f in ("sku", "name", "category", "unit"):
        if not str(payload.get(f, "")).strip():
            raise HTTPException(400, f"{f} zaroori hai")
    if conn.execute("SELECT 1 FROM products WHERE sku = ?", (payload["sku"].strip().upper(),)).fetchone():
        raise HTTPException(400, "Ye SKU pehle se hai")
    t = logic.ts()
    cur = conn.execute(
        """INSERT INTO products (sku,name,category,brand,unit,mrp,price,purchase_rate,stock_qty,low_stock,hsn,gst_rate,active,created_at,updated_at)
           VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)""",
        (payload["sku"].strip().upper(), payload["name"].strip(), payload["category"].strip(),
         payload.get("brand", "RGT"), payload["unit"], float(payload.get("mrp") or 0),
         float(payload.get("price") or 0), float(payload.get("purchase_rate") or 0),
         float(payload.get("stock_qty") or 0), float(payload.get("low_stock") or 10),
         payload.get("hsn") or "", float(payload.get("gst_rate") or 5),
         1 if payload.get("active", 1) else 0, t, t),
    )
    pid = cur.lastrowid
    if float(payload.get("stock_qty") or 0):
        logic.move_stock(conn, pid, float(payload["stock_qty"]), "purchase", "product", pid,
                         "Opening stock", user["name"])
    conn.commit()
    return dict(conn.execute("SELECT * FROM products WHERE id = ?", (pid,)).fetchone())


EXEC_FIELDS = {"mrp", "price", "stock_qty", "low_stock", "active", "purchase_rate"}
ADMIN_FIELDS = EXEC_FIELDS | {"name", "category", "brand", "unit", "sku", "hsn", "gst_rate"}


@app.patch("/api/products/{pid}")
def update_product(pid: int, payload: dict = Body(...), user=Depends(auth_user), conn=Depends(get_conn)):
    need(user, "admin", "executive")
    row = conn.execute("SELECT * FROM products WHERE id = ?", (pid,)).fetchone()
    if not row:
        raise HTTPException(404, "Product nahi mila")
    allowed = ADMIN_FIELDS if user["role"] == "admin" else EXEC_FIELDS
    sets, args = [], []
    stock_set = None
    for k, v in payload.items():
        if k not in allowed:
            continue
        if k == "stock_qty":
            stock_set = float(v)
            continue
        sets.append(f"{k} = ?")
        args.append(v)
    if sets:
        sets.append("updated_at = ?")
        args.append(logic.ts())
        args.append(pid)
        conn.execute(f"UPDATE products SET {', '.join(sets)} WHERE id = ?", args)
    if stock_set is not None:
        delta = stock_set - float(row["stock_qty"])
        if abs(delta) > 1e-9:
            logic.move_stock(conn, pid, delta, "adjustment", "product", pid, "Manual stock edit", user["name"])
    conn.commit()
    return dict(conn.execute("SELECT * FROM products WHERE id = ?", (pid,)).fetchone())


@app.post("/api/products/{pid}/stock")
def stock_entry(pid: int, payload: dict = Body(...), user=Depends(auth_user), conn=Depends(get_conn)):
    need(user, "admin", "executive")
    row = conn.execute("SELECT * FROM products WHERE id = ?", (pid,)).fetchone()
    if not row:
        raise HTTPException(404, "Product nahi mila")
    qty = float(payload.get("qty_change") or 0)
    if not qty:
        raise HTTPException(400, "qty_change zaroori hai")
    logic.move_stock(conn, pid, qty, payload.get("reason", "purchase"), "manual", pid,
                     payload.get("note", ""), user["name"])
    conn.commit()
    return dict(conn.execute("SELECT * FROM products WHERE id = ?", (pid,)).fetchone())


# ------------------------------------------------------------------ offers

@app.get("/api/offers")
def list_offers(all: int = 0, user=Depends(auth_user), conn=Depends(get_conn)):
    if user["role"] == "customer" or not all:
        return logic.active_offers(conn)
    return [dict(r) for r in conn.execute("SELECT * FROM offers ORDER BY id DESC").fetchall()]


@app.post("/api/offers")
def create_offer(payload: dict = Body(...), user=Depends(auth_user), conn=Depends(get_conn)):
    need(user, "admin")
    typ = payload.get("type")
    if typ not in ("percent", "flat", "category_percent", "product_percent"):
        raise HTTPException(400, "Offer type galat hai")
    if typ in ("category_percent",) and not payload.get("category"):
        raise HTTPException(400, "Category zaroori hai")
    if typ == "product_percent" and not payload.get("product_id"):
        raise HTTPException(400, "Product zaroori hai")
    cur = conn.execute(
        """INSERT INTO offers (title,description,type,value,min_order_value,category,product_id,
                               start_date,end_date,active,created_by,created_at)
           VALUES (?,?,?,?,?,?,?,?,?,1,?,?)""",
        (payload.get("title", "Offer"), payload.get("description", ""), typ, float(payload.get("value") or 0),
         float(payload.get("min_order_value") or 0), payload.get("category"),
         payload.get("product_id"), payload.get("start_date") or None,
         payload.get("end_date") or None, user["name"], logic.ts()),
    )
    conn.commit()
    return dict(conn.execute("SELECT * FROM offers WHERE id = ?", (cur.lastrowid,)).fetchone())


@app.patch("/api/offers/{oid}")
def update_offer(oid: int, payload: dict = Body(...), user=Depends(auth_user), conn=Depends(get_conn)):
    need(user, "admin")
    row = conn.execute("SELECT * FROM offers WHERE id = ?", (oid,)).fetchone()
    if not row:
        raise HTTPException(404, "Offer nahi mila")
    fields = {"title", "description", "type", "value", "min_order_value", "category",
              "product_id", "start_date", "end_date", "active"}
    sets, args = [], []
    for k, v in payload.items():
        if k in fields:
            sets.append(f"{k} = ?")
            args.append(v)
    if sets:
        args.append(oid)
        conn.execute(f"UPDATE offers SET {', '.join(sets)} WHERE id = ?", args)
        conn.commit()
    return dict(conn.execute("SELECT * FROM offers WHERE id = ?", (oid,)).fetchone())


@app.delete("/api/offers/{oid}")
def delete_offer(oid: int, user=Depends(auth_user), conn=Depends(get_conn)):
    need(user, "admin")
    conn.execute("UPDATE offers SET active = 0 WHERE id = ?", (oid,))
    conn.commit()
    return {"ok": True}


@app.post("/api/offers/preview")
def preview_offers(payload: dict = Body(...), user=Depends(auth_user), conn=Depends(get_conn)):
    items = []
    for it in payload.get("items", []):
        p = conn.execute("SELECT * FROM products WHERE id = ?", (it["product_id"],)).fetchone()
        if not p:
            continue
        qty = float(it["qty"])
        items.append({"product_id": p["id"], "category": p["category"], "qty": qty,
                      "price": p["price"], "line_total": logic.MONEY(p["price"] * qty)})
    subtotal, discount, applied = logic.apply_offers(items, logic.active_offers(conn))
    return {"subtotal": subtotal, "discount": discount, "total": logic.MONEY(subtotal - discount),
            "applied": applied}


# ------------------------------------------------------------------ orders

@app.post("/api/orders")
def create_order(p: OrderIn, user=Depends(auth_user), conn=Depends(get_conn)):
    if user["role"] == "customer":
        customer_id = user["customer_id"]
        if not customer_id:
            raise HTTPException(400, "Customer profile nahi mila")
    else:
        if not p.customer_id:
            raise HTTPException(400, "customer_id zaroori hai")
        customer_id = p.customer_id
    cust = conn.execute("SELECT * FROM customers WHERE id = ? AND active = 1", (customer_id,)).fetchone()
    if not cust:
        raise HTTPException(404, "Customer nahi mila")
    if not p.items:
        raise HTTPException(400, "Order me kam se kam ek item chahiye")

    reserved = logic.reserved_map(conn)
    items, problems = [], []
    for it in p.items:
        prod = conn.execute("SELECT * FROM products WHERE id = ? AND active = 1", (it.product_id,)).fetchone()
        if not prod:
            problems.append(f"Product #{it.product_id} available nahi hai")
            continue
        if it.qty <= 0:
            problems.append(f"{prod['name']}: quantity galat hai")
            continue
        avail = float(prod["stock_qty"]) - float(reserved.get(prod["id"], 0))
        if it.qty > avail + 1e-9:
            problems.append(f"{prod['name']}: sirf {logic.MONEY(max(avail,0))} {prod['unit']} available hai")
            continue
        items.append({"product_id": prod["id"], "name": prod["name"], "unit": prod["unit"],
                      "category": prod["category"], "price": prod["price"], "qty": it.qty,
                      "gst_rate": float(prod["gst_rate"] or 0), "hsn": prod["hsn"] or "",
                      "line_total": logic.MONEY(prod["price"] * it.qty)})
    if problems:
        raise HTTPException(400, " | ".join(problems))

    subtotal, offer_discount, applied = logic.apply_offers(items, logic.active_offers(conn))
    manual = max(float(p.manual_discount or 0), 0)
    if user["role"] == "customer":
        manual = 0
    total = logic.MONEY(max(subtotal - offer_discount - manual, 0))
    tax = logic.compute_tax(conn, items, subtotal, logic.MONEY(subtotal - total), cust["state"])

    t = logic.ts()
    order_no = logic.next_order_no(conn)
    cur = conn.execute(
        """INSERT INTO orders (order_no,customer_id,executive_id,status,subtotal,offer_discount,manual_discount,total,
                               taxable_value,cgst,sgst,igst,tax_total,place_of_supply,
                               offers_json,notes,address,created_by,updated_by,created_at,updated_at)
           VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)""",
        (order_no, customer_id, None, "placed", subtotal, offer_discount, manual, total,
         tax["taxable_value"], tax["cgst"], tax["sgst"], tax["igst"], tax["tax_total"],
         cust["state"] or "Delhi",
         json.dumps(applied), p.notes, p.address or cust["address"], user["name"], user["name"], t, t),
    )
    oid = cur.lastrowid
    for idx, it in enumerate(items):
        line = tax["lines"][idx]
        conn.execute(
            """INSERT INTO order_items (order_id,product_id,name,unit,price,qty,line_total,gst_rate,taxable,tax)
               VALUES (?,?,?,?,?,?,?,?,?,?)""",
            (oid, it["product_id"], it["name"], it["unit"], it["price"], it["qty"], it["line_total"],
             line["rate"], line["taxable"], line["tax"]),
        )
    conn.commit()
    placed = logic.order_with_items(conn, oid)
    try:
        text = notify.build_message(conn, "placed", placed, dict(cust))
        notify.notify(conn, "placed", cust["phone"], text, order_id=oid,
                      customer_id=customer_id, user=user["name"])
    except Exception as exc:  # noqa: BLE001
        print("[notify] failed:", exc, flush=True)
    return placed


@app.get("/api/orders")
def list_orders(status: str = "", customer_id: int = 0, mine: int = 0, from_date: str = "", to_date: str = "",
                limit: int = 200, user=Depends(auth_user), conn=Depends(get_conn)):
    sql = """SELECT o.*, c.name AS customer_name, c.shop_name, c.phone, c.area, c.route,
                    u.name AS executive_name
             FROM orders o JOIN customers c ON c.id = o.customer_id
             LEFT JOIN users u ON u.id = o.executive_id WHERE 1=1"""
    args = []
    if user["role"] == "customer":
        sql += " AND o.customer_id = ?"
        args.append(user["customer_id"])
    elif customer_id:
        sql += " AND o.customer_id = ?"
        args.append(customer_id)
    if status:
        sql += " AND o.status = ?"
        args.append(status)
    if mine:
        sql += " AND o.executive_id = ?"
        args.append(user["id"])
    if from_date:
        sql += " AND substr(o.created_at,1,10) >= ?"
        args.append(from_date)
    if to_date:
        sql += " AND substr(o.created_at,1,10) <= ?"
        args.append(to_date)
    sql += " ORDER BY o.id DESC LIMIT ?"
    args.append(limit)
    out = []
    for r in conn.execute(sql, args).fetchall():
        d = dict(r)
        d["status_label"] = logic.STATUS_HINGLISH.get(d["status"], d["status"])
        d["next_allowed"] = logic.NEXT_ALLOWED.get(d["status"], [])
        d["item_count"] = conn.execute("SELECT COUNT(*) c FROM order_items WHERE order_id = ?", (d["id"],)).fetchone()["c"]
        d["paid"] = logic.MONEY(conn.execute(
            "SELECT COALESCE(SUM(amount),0) s FROM ledger WHERE order_id = ? AND type='payment' AND status='approved'",
            (d["id"],)).fetchone()["s"])
        out.append(d)
    return out


@app.get("/api/orders/{oid}")
def get_order(oid: int, user=Depends(auth_user), conn=Depends(get_conn)):
    o = logic.order_with_items(conn, oid)
    if not o:
        raise HTTPException(404, "Order nahi mila")
    if user["role"] == "customer" and o["customer_id"] != user["customer_id"]:
        raise HTTPException(403, "Ye order aapka nahi hai")
    o["offers"] = json.loads(o["offers_json"]) if o.get("offers_json") else []
    return o


@app.post("/api/orders/{oid}/status")
def change_status(oid: int, p: StatusIn, user=Depends(auth_user), conn=Depends(get_conn)):
    o = logic.order_with_items(conn, oid)
    if not o:
        raise HTTPException(404, "Order nahi mila")
    if user["role"] == "customer":
        if o["customer_id"] != user["customer_id"]:
            raise HTTPException(403, "Ye order aapka nahi hai")
        if p.status != "cancelled" or o["status"] != "placed":
            raise HTTPException(403, "Customer sirf naya order cancel kar sakta hai")
    if user["role"] == "executive" and p.status not in ("confirmed", "ready", "loaded", "delivered", "cancelled"):
        raise HTTPException(403, "Ye status executive ke liye nahi hai")
    try:
        updated = logic.set_status(conn, o, p.status, user["name"], p.note)
    except ValueError as e:
        raise HTTPException(400, str(e))
    if user["role"] == "executive" and not updated["executive_id"]:
        conn.execute("UPDATE orders SET executive_id = ? WHERE id = ?", (user["id"], oid))
        conn.commit()
        updated = logic.order_with_items(conn, oid)
    return updated


@app.post("/api/orders/{oid}/assign")
def assign_executive(oid: int, payload: dict = Body(...), user=Depends(auth_user), conn=Depends(get_conn)):
    need(user, "admin")
    exec_id = payload.get("executive_id")
    conn.execute("UPDATE orders SET executive_id = ?, updated_at = ? WHERE id = ?", (exec_id, logic.ts(), oid))
    conn.commit()
    return logic.order_with_items(conn, oid)


@app.post("/api/orders/{oid}/payment")
def collect_payment(oid: int, p: PaymentIn, user=Depends(auth_user), conn=Depends(get_conn)):
    need(user, "admin", "executive")
    o = logic.order_with_items(conn, oid)
    if not o:
        raise HTTPException(404, "Order nahi mila")
    if p.amount <= 0:
        raise HTTPException(400, "Amount 0 se bada hona chahiye")
    status = "approved" if user["role"] == "admin" else "pending"
    lid = logic.add_ledger(conn, o["customer_id"], "credit", p.amount, "payment", p.mode,
                           p.note or f"Payment for {o['order_no']}", order_id=oid,
                           status=status, user=user["name"])
    conn.commit()
    return {"ok": True, "ledger_id": lid, "status": status,
            "message": "Payment admin approval ke liye bheja gaya" if status == "pending" else "Payment approve ho gaya"}


# ------------------------------------------------------------------ customers

@app.get("/api/customers")
def list_customers(q: str = "", user=Depends(auth_user), conn=Depends(get_conn)):
    need(user, "admin", "executive")
    sql = "SELECT * FROM customers WHERE 1=1"
    args = []
    if q:
        sql += " AND (lower(name) LIKE ? OR lower(shop_name) LIKE ? OR phone LIKE ? OR lower(area) LIKE ?)"
        like = f"%{q.lower()}%"
        args += [like, like, f"%{q}%", like]
    sql += " ORDER BY name"
    out = []
    for r in conn.execute(sql, args).fetchall():
        d = dict(r)
        d["balance"] = logic.customer_balance(conn, d["id"])
        d["orders"] = conn.execute("SELECT COUNT(*) c FROM orders WHERE customer_id = ?", (d["id"],)).fetchone()["c"]
        out.append(d)
    return out


@app.post("/api/customers")
def create_customer(p: CustomerIn, user=Depends(auth_user), conn=Depends(get_conn)):
    need(user, "admin", "executive")
    phone = clean_phone(p.phone)
    if len(phone) != 10:
        raise HTTPException(400, "10 digit ka mobile number daalein")
    if conn.execute("SELECT 1 FROM customers WHERE phone = ?", (phone,)).fetchone():
        raise HTTPException(400, "Ye mobile number pehle se registered hai")
    t = logic.ts()
    cur = conn.execute(
        """INSERT INTO customers (name,shop_name,phone,area,route,address,credit_limit,opening_balance,gstin,state,notes,active,created_at)
           VALUES (?,?,?,?,?,?,?,?,?,?,?,1,?)""",
        (p.name, p.shop_name, phone, p.area, p.route, p.address, p.credit_limit, p.opening_balance,
         p.gstin, p.state or "Delhi", p.notes, t),
    )
    cid = cur.lastrowid
    conn.execute("INSERT INTO users (role,name,phone,customer_id,active,created_at) VALUES ('customer',?,?,?,1,?)",
                 (p.name, phone, cid, t))
    if p.opening_balance:
        logic.add_ledger(conn, cid, "debit", p.opening_balance, "opening", "na",
                         "Opening balance", user=user["name"])
    conn.commit()
    return dict(conn.execute("SELECT * FROM customers WHERE id = ?", (cid,)).fetchone())


@app.get("/api/customers/{cid}")
def get_customer(cid: int, user=Depends(auth_user), conn=Depends(get_conn)):
    need(user, "admin", "executive", "customer")
    if user["role"] == "customer" and user["customer_id"] != cid:
        raise HTTPException(403, "Sirf apna account dekh sakte hain")
    row = conn.execute("SELECT * FROM customers WHERE id = ?", (cid,)).fetchone()
    if not row:
        raise HTTPException(404, "Customer nahi mila")
    d = dict(row)
    d["balance"] = logic.customer_balance(conn, cid)
    d["ledger"] = [dict(r) for r in conn.execute(
        "SELECT * FROM ledger WHERE customer_id = ? ORDER BY id DESC LIMIT 300", (cid,)).fetchall()]
    d["orders"] = [dict(r) for r in conn.execute(
        "SELECT id,order_no,status,total,created_at,delivered_at FROM orders WHERE customer_id = ? ORDER BY id DESC LIMIT 50",
        (cid,)).fetchall()]
    return d


@app.patch("/api/customers/{cid}")
def update_customer(cid: int, payload: dict = Body(...), user=Depends(auth_user), conn=Depends(get_conn)):
    need(user, "admin", "executive")
    fields = {"name", "shop_name", "phone", "area", "route", "address", "credit_limit",
              "opening_balance", "gstin", "state", "notes", "active"}
    sets, args = [], []
    for k, v in payload.items():
        if k in fields:
            if k == "phone":
                v = clean_phone(v)
            sets.append(f"{k} = ?")
            args.append(v)
    if not sets:
        raise HTTPException(400, "Kuch bhi update karne ko nahi mila")
    args.append(cid)
    conn.execute(f"UPDATE customers SET {', '.join(sets)} WHERE id = ?", args)
    conn.commit()
    return dict(conn.execute("SELECT * FROM customers WHERE id = ?", (cid,)).fetchone())


@app.get("/api/customers/{cid}/ledger")
def customer_ledger(cid: int, user=Depends(auth_user), conn=Depends(get_conn)):
    need(user, "admin", "executive", "customer")
    if user["role"] == "customer" and user["customer_id"] != cid:
        raise HTTPException(403, "Sirf apna account dekh sakte hain")
    entries = [dict(r) for r in conn.execute(
        """SELECT l.*, o.order_no FROM ledger l LEFT JOIN orders o ON o.id = l.order_id
           WHERE l.customer_id = ? ORDER BY l.id DESC LIMIT 500""", (cid,)).fetchall()]
    return {"summary": logic.customer_balance(conn, cid), "entries": entries}


@app.post("/api/customers/{cid}/ledger")
def add_customer_entry(cid: int, p: LedgerIn, user=Depends(auth_user), conn=Depends(get_conn)):
    need(user, "admin", "executive")
    if p.direction not in ("debit", "credit"):
        raise HTTPException(400, "direction debit ya credit hona chahiye")
    if p.amount <= 0:
        raise HTTPException(400, "Amount 0 se bada hona chahiye")
    status = "approved" if user["role"] == "admin" else "pending"
    lid = logic.add_ledger(conn, cid, p.direction, p.amount, p.type, p.mode, p.note,
                           status=status, user=user["name"])
    conn.commit()
    return {"ok": True, "id": lid, "status": status}


# ------------------------------------------------------------------ payments approval

@app.get("/api/payments")
def list_payments(status: str = "pending", user=Depends(auth_user), conn=Depends(get_conn)):
    need(user, "admin", "executive")
    sql = """SELECT l.*, c.name AS customer_name, c.shop_name, c.phone, o.order_no
             FROM ledger l JOIN customers c ON c.id = l.customer_id
             LEFT JOIN orders o ON o.id = l.order_id
             WHERE l.type IN ('payment','adjustment')"""
    args = []
    if status and status != "all":
        sql += " AND l.status = ?"
        args.append(status)
    sql += " ORDER BY l.id DESC LIMIT 300"
    return [dict(r) for r in conn.execute(sql, args).fetchall()]


@app.post("/api/payments/{lid}/approve")
def approve_payment(lid: int, user=Depends(auth_user), conn=Depends(get_conn)):
    need(user, "admin")
    row = conn.execute("SELECT * FROM ledger WHERE id = ?", (lid,)).fetchone()
    if not row:
        raise HTTPException(404, "Entry nahi mili")
    if row["status"] != "pending":
        raise HTTPException(400, "Ye entry already " + row["status"] + " hai")
    conn.execute("UPDATE ledger SET status='approved', approved_by=?, approved_at=? WHERE id=?",
                 (user["name"], logic.ts(), lid))
    conn.commit()
    return {"ok": True}


@app.post("/api/payments/{lid}/reject")
def reject_payment(lid: int, payload: dict = Body(default={}), user=Depends(auth_user), conn=Depends(get_conn)):
    need(user, "admin")
    row = conn.execute("SELECT * FROM ledger WHERE id = ?", (lid,)).fetchone()
    if not row:
        raise HTTPException(404, "Entry nahi mili")
    conn.execute("UPDATE ledger SET status='rejected', approved_by=?, approved_at=?, reject_reason=? WHERE id=?",
                 (user["name"], logic.ts(), payload.get("reason", ""), lid))
    conn.commit()
    return {"ok": True}


# ------------------------------------------------------------------ reports

@app.get("/api/reports/daily")
def daily_report(date: str = "", user=Depends(auth_user), conn=Depends(get_conn)):
    need(user, "admin", "executive")
    d = date or db.today()
    orders = [dict(r) for r in conn.execute(
        """SELECT o.*, c.name AS customer_name, c.shop_name, u.name AS executive_name
           FROM orders o JOIN customers c ON c.id=o.customer_id
           LEFT JOIN users u ON u.id=o.executive_id
           WHERE substr(o.created_at,1,10)=? ORDER BY o.id DESC""", (d,)).fetchall()]
    delivered = [o for o in orders if o["status"] == "delivered"]
    collections = conn.execute(
        """SELECT COALESCE(SUM(amount),0) s FROM ledger
           WHERE type='payment' AND status='approved' AND substr(approved_at,1,10)=?""", (d,)).fetchone()["s"]
    pending = conn.execute(
        "SELECT COUNT(*) c, COALESCE(SUM(amount),0) s FROM ledger WHERE status='pending'").fetchone()
    by_exec = {}
    for o in delivered:
        key = o["executive_name"] or "Unassigned"
        by_exec.setdefault(key, {"orders": 0, "amount": 0.0})
        by_exec[key]["orders"] += 1
        by_exec[key]["amount"] = logic.MONEY(by_exec[key]["amount"] + o["total"])
    top = [dict(r) for r in conn.execute(
        """SELECT oi.name, SUM(oi.qty) qty, SUM(oi.line_total) amount
           FROM order_items oi JOIN orders o ON o.id=oi.order_id
           WHERE o.status='delivered' AND substr(o.delivered_at,1,10)=?
           GROUP BY oi.name ORDER BY amount DESC LIMIT 10""", (d,)).fetchall()]
    status_counts = {}
    for o in orders:
        status_counts[o["status"]] = status_counts.get(o["status"], 0) + 1
    target = conn.execute("SELECT COALESCE(SUM(target_amount),0) s FROM targets WHERE target_date=?", (d,)).fetchone()["s"]
    sales = logic.MONEY(sum(o["total"] for o in delivered))
    return {
        "date": d,
        "orders_placed": len(orders),
        "orders_delivered": len(delivered),
        "sales_amount": sales,
        "collections": logic.MONEY(collections),
        "pending_approvals": {"count": pending["c"], "amount": logic.MONEY(pending["s"])},
        "target": logic.MONEY(target),
        "target_achieved_pct": round(sales / float(target) * 100, 1) if target else 0,
        "status_counts": status_counts,
        "by_executive": [{"name": k, **v} for k, v in by_exec.items()],
        "top_products": top,
        "orders": orders,
    }


@app.get("/api/reports/sale-register")
def sale_register(from_date: str = "", to_date: str = "", status: str = "delivered",
                  user=Depends(auth_user), conn=Depends(get_conn)):
    need(user, "admin")
    fd = from_date or db.today()
    td = to_date or fd
    sql = """SELECT o.*, c.name AS customer_name, c.shop_name, u.name AS executive_name
             FROM orders o JOIN customers c ON c.id=o.customer_id
             LEFT JOIN users u ON u.id=o.executive_id
             WHERE substr(o.created_at,1,10) BETWEEN ? AND ?"""
    args = [fd, td]
    if status and status != "all":
        sql += " AND o.status = ?"
        args.append(status)
    sql += " ORDER BY o.id"
    rows = [dict(r) for r in conn.execute(sql, args).fetchall()]
    total = logic.MONEY(sum(r["total"] for r in rows if r["status"] == "delivered"))
    return {"from": fd, "to": td, "rows": rows, "total_sale": total, "count": len(rows)}


@app.get("/api/reports/stock")
def stock_report(user=Depends(auth_user), conn=Depends(get_conn)):
    need(user, "admin", "executive")
    rows = [dict(r) for r in conn.execute("SELECT * FROM products ORDER BY category, name").fetchall()]
    reserved = logic.reserved_map(conn)
    total_value = 0.0
    low = []
    for r in rows:
        r["reserved"] = logic.MONEY(reserved.get(r["id"], 0))
        r["available"] = logic.MONEY(max(r["stock_qty"] - r["reserved"], 0))
        r["stock_value"] = logic.MONEY(float(r["stock_qty"]) * float(r["purchase_rate"]))
        total_value += r["stock_value"]
        if r["stock_qty"] <= r["low_stock"]:
            low.append({"id": r["id"], "name": r["name"], "stock_qty": r["stock_qty"], "low_stock": r["low_stock"]})
    last_ver = [dict(r) for r in conn.execute(
        """SELECT v.*, p.name FROM stock_verifications v JOIN products p ON p.id=v.product_id
           ORDER BY v.id DESC LIMIT 20""").fetchall()]
    return {"products": rows, "total_stock_value": logic.MONEY(total_value),
            "low_stock": low, "recent_verifications": last_ver}


@app.post("/api/reports/stock-verify")
def stock_verify(p: VerifyIn, user=Depends(auth_user), conn=Depends(get_conn)):
    need(user, "admin", "executive")
    row = conn.execute("SELECT * FROM products WHERE id = ?", (p.product_id,)).fetchone()
    if not row:
        raise HTTPException(404, "Product nahi mila")
    system_qty = float(row["stock_qty"])
    diff = logic.MONEY(p.counted_qty - system_qty)
    conn.execute(
        """INSERT INTO stock_verifications (product_id,system_qty,counted_qty,diff,note,verified_by,created_at)
           VALUES (?,?,?,?,?,?,?)""",
        (p.product_id, system_qty, p.counted_qty, diff, p.note, user["name"], logic.ts()),
    )
    if abs(diff) > 1e-9:
        logic.move_stock(conn, p.product_id, diff, "verification", "verify", p.product_id,
                         p.note or "Physical stock verification", user["name"])
    conn.commit()
    return {"ok": True, "system_qty": system_qty, "counted_qty": p.counted_qty, "diff": diff}


@app.get("/api/reports/targets")
def list_targets(date: str = "", user=Depends(auth_user), conn=Depends(get_conn)):
    need(user, "admin", "executive")
    d = date or db.today()
    rows = [dict(r) for r in conn.execute(
        """SELECT t.*, u.name AS executive_name FROM targets t LEFT JOIN users u ON u.id=t.executive_id
           WHERE t.target_date = ? ORDER BY t.id""", (d,)).fetchall()]
    achieved = {}
    for r in conn.execute(
        """SELECT COALESCE(o.executive_id,0) eid, COALESCE(SUM(o.total),0) s FROM orders o
           WHERE o.status='delivered' AND substr(o.delivered_at,1,10)=? GROUP BY o.executive_id""", (d,)).fetchall():
        achieved[r["eid"]] = logic.MONEY(r["s"])
    for r in rows:
        r["achieved"] = achieved.get(r["executive_id"] or 0, 0.0) if r["executive_id"] is None else achieved.get(r["executive_id"], 0.0)
    return {"date": d, "targets": rows, "achieved_total": achieved.get(0, 0.0)}


@app.post("/api/reports/targets")
def set_target(p: TargetIn, user=Depends(auth_user), conn=Depends(get_conn)):
    need(user, "admin")
    conn.execute("DELETE FROM targets WHERE target_date = ? AND COALESCE(executive_id,0) = ?",
                 (p.target_date, p.executive_id or 0))
    conn.execute("INSERT INTO targets (executive_id,target_date,target_amount,created_by,created_at) VALUES (?,?,?,?,?)",
                 (p.executive_id, p.target_date, p.target_amount, user["name"], logic.ts()))
    conn.commit()
    return {"ok": True}


# ------------------------------------------------------------------ users (admin)

@app.get("/api/users")
def list_users(user=Depends(auth_user), conn=Depends(get_conn)):
    need(user, "admin")
    rows = conn.execute("SELECT id,role,name,username,phone,customer_id,active,created_at FROM users ORDER BY role,name").fetchall()
    return [dict(r) for r in rows]


@app.post("/api/users")
def create_user(p: UserIn, user=Depends(auth_user), conn=Depends(get_conn)):
    need(user, "admin")
    t = logic.ts()
    if p.role == "customer":
        raise HTTPException(400, "Customer account /api/customers se banayein")
    if p.role not in ("admin", "executive"):
        raise HTTPException(400, "Role galat hai")
    if not p.username or not p.password:
        raise HTTPException(400, "username aur password zaroori hai")
    if conn.execute("SELECT 1 FROM users WHERE lower(username)=?", (p.username.lower(),)).fetchone():
        raise HTTPException(400, "Ye username pehle se hai")
    cur = conn.execute(
        """INSERT INTO users (role,name,username,phone,password_hash,active,created_at)
           VALUES (?,?,?,?,?,1,?)""",
        (p.role, p.name, p.username.lower(), p.phone, db.hash_password(p.password), t),
    )
    conn.commit()
    return {"ok": True, "id": cur.lastrowid}


@app.patch("/api/users/{uid}")
def update_user(uid: int, payload: dict = Body(...), user=Depends(auth_user), conn=Depends(get_conn)):
    need(user, "admin")
    sets, args = [], []
    if "active" in payload:
        sets.append("active = ?")
        args.append(1 if payload["active"] else 0)
    if "name" in payload:
        sets.append("name = ?")
        args.append(payload["name"])
    if payload.get("password"):
        sets.append("password_hash = ?")
        args.append(db.hash_password(payload["password"]))
    if not sets:
        raise HTTPException(400, "Kuch bhi update karne ko nahi mila")
    args.append(uid)
    conn.execute(f"UPDATE users SET {', '.join(sets)} WHERE id = ?", args)
    conn.commit()
    return {"ok": True}


# ------------------------------------------------------------------ dashboard

@app.get("/api/dashboard")
def dashboard(user=Depends(auth_user), conn=Depends(get_conn)):
    d = db.today()
    if user["role"] == "customer":
        cid = user["customer_id"]
        return {
            "role": "customer",
            "balance": logic.customer_balance(conn, cid),
            "orders": [dict(r) for r in conn.execute(
                "SELECT id,order_no,status,total,created_at FROM orders WHERE customer_id=? ORDER BY id DESC LIMIT 5",
                (cid,)).fetchall()],
            "offers": logic.active_offers(conn),
            "products": conn.execute("SELECT COUNT(*) c FROM products WHERE active=1").fetchone()["c"],
        }
    if user["role"] == "executive":
        counts = {r["status"]: r["c"] for r in conn.execute(
            "SELECT status, COUNT(*) c FROM orders GROUP BY status").fetchall()}
        my_sales = conn.execute(
            """SELECT COALESCE(SUM(total),0) s FROM orders WHERE executive_id=? AND status='delivered'
               AND substr(delivered_at,1,10)=?""", (user["id"], d)).fetchone()["s"]
        pending = conn.execute("SELECT COUNT(*) c, COALESCE(SUM(amount),0) s FROM ledger WHERE status='pending'").fetchone()
        target = conn.execute("SELECT COALESCE(SUM(target_amount),0) s FROM targets WHERE target_date=? AND (executive_id=? OR executive_id IS NULL)",
                              (d, user["id"])).fetchone()["s"]
        return {"role": "executive", "status_counts": counts, "my_sales_today": logic.MONEY(my_sales),
                "target_today": logic.MONEY(target),
                "pending_payments": {"count": pending["c"], "amount": logic.MONEY(pending["s"])},
                "low_stock": [dict(r) for r in conn.execute(
                    "SELECT id,name,stock_qty,low_stock FROM products WHERE active=1 AND stock_qty<=low_stock LIMIT 10").fetchall()]}
    counts = {r["status"]: r["c"] for r in conn.execute("SELECT status, COUNT(*) c FROM orders GROUP BY status").fetchall()}
    sales_today = conn.execute(
        "SELECT COALESCE(SUM(total),0) s FROM orders WHERE status='delivered' AND substr(delivered_at,1,10)=?", (d,)).fetchone()["s"]
    collections_today = conn.execute(
        "SELECT COALESCE(SUM(amount),0) s FROM ledger WHERE type='payment' AND status='approved' AND substr(approved_at,1,10)=?",
        (d,)).fetchone()["s"]
    pending = conn.execute("SELECT COUNT(*) c, COALESCE(SUM(amount),0) s FROM ledger WHERE status='pending'").fetchone()
    outstanding = 0.0
    for r in conn.execute("SELECT id FROM customers WHERE active=1").fetchall():
        outstanding += logic.customer_balance(conn, r["id"])["balance"]
    low = [dict(r) for r in conn.execute(
        "SELECT id,name,stock_qty,low_stock FROM products WHERE active=1 AND stock_qty<=low_stock LIMIT 10").fetchall()]
    target = conn.execute("SELECT COALESCE(SUM(target_amount),0) s FROM targets WHERE target_date=?", (d,)).fetchone()["s"]
    return {
        "role": "admin", "status_counts": counts,
        "sales_today": logic.MONEY(sales_today), "collections_today": logic.MONEY(collections_today),
        "target_today": logic.MONEY(target),
        "target_pct": round(float(sales_today) / float(target) * 100, 1) if target else 0,
        "pending_payments": {"count": pending["c"], "amount": logic.MONEY(pending["s"])},
        "outstanding_total": logic.MONEY(outstanding),
        "low_stock": low,
        "recent_orders": [dict(r) for r in conn.execute(
            """SELECT o.id,o.order_no,o.status,o.total,c.name customer_name FROM orders o
               JOIN customers c ON c.id=o.customer_id ORDER BY o.id DESC LIMIT 8""").fetchall()],
    }


# ------------------------------------------------------------------ company settings

@app.get("/api/settings")
def get_settings(user=Depends(auth_user), conn=Depends(get_conn)):
    need(user, "admin", "executive")
    data = db.all_settings(conn)
    data["whatsapp_ready"] = notify.provider_ready()
    return data


@app.patch("/api/settings")
def update_settings(payload: dict = Body(...), user=Depends(auth_user), conn=Depends(get_conn)):
    need(user, "admin")
    allowed = set(db.DEFAULT_SETTINGS.keys())
    for k, v in payload.items():
        if k in allowed:
            db.set_setting(conn, k, "" if v is None else v)
    conn.commit()
    return db.all_settings(conn)


# ------------------------------------------------------------------ GST invoice

@app.get("/api/orders/{oid}/invoice")
def order_invoice(oid: int, user=Depends(auth_user), conn=Depends(get_conn)):
    o = logic.order_with_items(conn, oid)
    if not o:
        raise HTTPException(404, "Order nahi mila")
    if user["role"] == "customer" and o["customer_id"] != user["customer_id"]:
        raise HTTPException(403, "Ye order aapka nahi hai")
    cust = dict(conn.execute("SELECT * FROM customers WHERE id = ?", (o["customer_id"],)).fetchone())
    items = [dict(i) for i in o["items"]]
    for i in items:
        row = conn.execute("SELECT hsn FROM products WHERE id = ?", (i["product_id"],)).fetchone()
        i["hsn"] = row["hsn"] if row and row["hsn"] else ""
    if not o["tax_total"] and o["subtotal"]:
        # purane order ke liye tax on-the-fly
        tax = logic.compute_tax(conn, items, o["subtotal"], logic.MONEY(o["subtotal"] - o["total"]), cust.get("state"))
        for i, line in zip(items, tax["lines"]):
            i["taxable"], i["tax"], i["gst_rate"] = line["taxable"], line["tax"], line["rate"]
        for k in ("taxable_value", "tax_total", "cgst", "sgst", "igst"):
            o[k] = tax[k]
        o["place_of_supply"] = cust.get("state") or "Delhi"
    o["offers"] = json.loads(o["offers_json"]) if o.get("offers_json") else []
    return {"order": o, "items": items, "customer": cust, "company": db.all_settings(conn)}


# ------------------------------------------------------------------ route wise loading sheet

@app.get("/api/reports/loading-sheet")
def loading_sheet(date: str = "", route: str = "", status: str = "ready,loaded",
                  user=Depends(auth_user), conn=Depends(get_conn)):
    need(user, "admin", "executive")
    statuses = [s.strip() for s in (status or "ready,loaded").split(",") if s.strip()]
    if not statuses:
        statuses = ["ready", "loaded"]
    sql = """SELECT o.*, c.name AS customer_name, c.shop_name, c.phone, c.area, c.route,
                    u.name AS executive_name
             FROM orders o JOIN customers c ON c.id = o.customer_id
             LEFT JOIN users u ON u.id = o.executive_id
             WHERE o.status IN (%s)""" % ",".join("?" * len(statuses))
    args = list(statuses)
    if date:
        sql += " AND substr(o.created_at,1,10) = ?"
        args.append(date)
    if route:
        sql += " AND c.route = ?"
        args.append(route)
    if user["role"] == "executive":
        sql += " AND (o.executive_id = ? OR o.executive_id IS NULL)"
        args.append(user["id"])
    sql += " ORDER BY c.route, o.id"
    rows = [dict(r) for r in conn.execute(sql, args).fetchall()]

    groups = {}
    for r in rows:
        key = r["route"] or "No route"
        g = groups.setdefault(key, {"route": key, "orders": [], "total_amount": 0.0, "item_totals": {}})
        items = [dict(i) for i in conn.execute("SELECT * FROM order_items WHERE order_id = ?", (r["id"],)).fetchall()]
        r["items"] = items
        g["orders"].append(r)
        g["total_amount"] = logic.MONEY(g["total_amount"] + float(r["total"]))
        for it in items:
            t = g["item_totals"].setdefault(it["name"], {"name": it["name"], "unit": it["unit"], "qty": 0})
            t["qty"] += float(it["qty"])

    out = []
    for key in sorted(groups.keys()):
        g = groups[key]
        g["item_totals"] = sorted(g["item_totals"].values(), key=lambda x: x["name"])
        g["order_count"] = len(g["orders"])
        out.append(g)
    company = db.all_settings(conn)
    return {"date": date or db.today(), "statuses": statuses, "groups": out,
            "order_count": len(rows), "company": company,
            "routes": [r["route"] for r in conn.execute(
                "SELECT DISTINCT route FROM customers WHERE route IS NOT NULL AND route != '' ORDER BY route").fetchall()]}


# ------------------------------------------------------------------ WhatsApp updates

@app.post("/api/orders/{oid}/notify")
def send_update(oid: int, payload: dict = Body(default={}), user=Depends(auth_user), conn=Depends(get_conn)):
    need(user, "admin", "executive")
    o = logic.order_with_items(conn, oid)
    if not o:
        raise HTTPException(404, "Order nahi mila")
    cust = dict(conn.execute("SELECT * FROM customers WHERE id = ?", (o["customer_id"],)).fetchone())
    template = payload.get("template") or o["status"]
    if template not in notify.TEMPLATES:
        template = "custom"
    extra = {"amount": payload.get("amount") or o["total"], "mode": payload.get("mode", ""),
             "message": payload.get("message", ""),
             "balance": logic.customer_balance(conn, o["customer_id"])["balance"]}
    text = notify.build_message(conn, template, o, cust, extra)
    return notify.notify(conn, template, cust["phone"], text, order_id=oid,
                         customer_id=o["customer_id"], user=user["name"])


@app.get("/api/notifications")
def list_notifications(order_id: int = 0, limit: int = 100, user=Depends(auth_user), conn=Depends(get_conn)):
    sql = """SELECT n.*, c.shop_name, c.name AS customer_name, o.order_no
             FROM notifications n LEFT JOIN customers c ON c.id = n.customer_id
             LEFT JOIN orders o ON o.id = n.order_id WHERE 1=1"""
    args = []
    if user["role"] == "customer":
        sql += " AND n.customer_id = ?"
        args.append(user["customer_id"])
    if order_id:
        sql += " AND n.order_id = ?"
        args.append(order_id)
    sql += " ORDER BY n.id DESC LIMIT ?"
    args.append(limit)
    return [dict(r) for r in conn.execute(sql, args).fetchall()]


# ------------------------------------------------------------------ static frontend

@app.get("/")
def index():
    path = os.path.join(FRONTEND_DIR, "index.html")
    if os.path.exists(path):
        return FileResponse(path)
    # Lambda / API-only deployment (mobile app backend)
    return JSONResponse({"app": "RGT The Smart Choice API", "status": "ok", "docs": "/docs"})


if os.path.isdir(FRONTEND_DIR):
    app.mount("/static", StaticFiles(directory=FRONTEND_DIR), name="static")
