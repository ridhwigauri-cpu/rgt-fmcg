"""Business logic: offers engine, order workflow, stock aur customer account (len-den)."""
from datetime import datetime

import db
import notify

MONEY = lambda x: round(float(x or 0) + 1e-9, 2)

FLOW = ["placed", "confirmed", "ready", "loaded", "delivered"]

NEXT_ALLOWED = {
    "placed": ["confirmed", "cancelled"],
    "confirmed": ["ready", "cancelled"],
    "ready": ["loaded", "cancelled"],
    "loaded": ["delivered", "cancelled"],
    "delivered": [],
    "cancelled": [],
}

STATUS_HINGLISH = {
    "placed": "Order mila",
    "confirmed": "Customer se confirm",
    "ready": "Order ready",
    "loaded": "Vehicle me load",
    "delivered": "Delivered",
    "cancelled": "Cancel",
}

OPEN_STATUSES = ("placed", "confirmed", "ready", "loaded")


def ts():
    return datetime.now().strftime("%Y-%m-%d %H:%M:%S")


# ------------------------------------------------------------- offers engine

def active_offers(conn):
    d = datetime.now().strftime("%Y-%m-%d")
    rows = conn.execute(
        """SELECT * FROM offers WHERE active = 1
           AND (start_date IS NULL OR start_date = '' OR start_date <= ?)
           AND (end_date IS NULL OR end_date = '' OR end_date >= ?)
           ORDER BY id""", (d, d)
    ).fetchall()
    return [dict(r) for r in rows]


def apply_offers(items, offers):
    """items: [{product_id, category, qty, price, line_total}]
    Rule: sabhi product/category offers lagte hain, aur order-level (percent/flat) me se
    sirf sabse bada wala ek lagta hai. Discount subtotal se zyada nahi ho sakta.
    """
    subtotal = MONEY(sum(i["line_total"] for i in items))
    applied = []

    for off in offers:
        if subtotal < float(off["min_order_value"] or 0):
            continue
        amount = 0.0
        if off["type"] == "product_percent" and off["product_id"]:
            base = sum(i["line_total"] for i in items if i["product_id"] == off["product_id"])
            amount = base * float(off["value"]) / 100
        elif off["type"] == "category_percent" and off["category"]:
            base = sum(i["line_total"] for i in items if i["category"] == off["category"])
            amount = base * float(off["value"]) / 100
        if amount > 0:
            applied.append({"id": off["id"], "title": off["title"], "type": off["type"], "amount": MONEY(amount)})

    best_order_level = None
    for off in offers:
        if subtotal < float(off["min_order_value"] or 0):
            continue
        amount = 0.0
        if off["type"] == "percent":
            amount = subtotal * float(off["value"]) / 100
        elif off["type"] == "flat":
            amount = float(off["value"])
        if amount > 0 and (best_order_level is None or amount > best_order_level["amount"]):
            best_order_level = {"id": off["id"], "title": off["title"], "type": off["type"], "amount": MONEY(amount)}
    if best_order_level:
        applied.append(best_order_level)

    total_discount = MONEY(min(sum(a["amount"] for a in applied), subtotal))
    if total_discount < sum(a["amount"] for a in applied):
        # cap lag gaya, to proportionally adjust
        factor = total_discount / sum(a["amount"] for a in applied) if applied else 1
        for a in applied:
            a["amount"] = MONEY(a["amount"] * factor)
    return subtotal, total_discount, applied


# ------------------------------------------------------------- stock

def reserved_map(conn, product_ids=None):
    """Kitna stock open orders me 'reserve' hai (placed/confirmed/ready/loaded)."""
    q = """SELECT oi.product_id, SUM(oi.qty) AS qty FROM order_items oi
           JOIN orders o ON o.id = oi.order_id
           WHERE o.status IN ('placed','confirmed','ready','loaded')"""
    args = []
    if product_ids:
        q += " AND oi.product_id IN (%s)" % ",".join("?" * len(product_ids))
        args = list(product_ids)
    q += " GROUP BY oi.product_id"
    return {r["product_id"]: r["qty"] for r in conn.execute(q, args).fetchall()}


def move_stock(conn, product_id, qty_change, reason, ref_type=None, ref_id=None, note=None, user=None):
    conn.execute(
        """INSERT INTO stock_movements (product_id,qty_change,reason,ref_type,ref_id,note,created_by,created_at)
           VALUES (?,?,?,?,?,?,?,?)""",
        (product_id, qty_change, reason, ref_type, ref_id, note, user, ts()),
    )
    conn.execute("UPDATE products SET stock_qty = stock_qty + ?, updated_at = ? WHERE id = ?",
                 (qty_change, ts(), product_id))


# ------------------------------------------------------------- customer account

def customer_balance(conn, customer_id):
    c = conn.execute("SELECT opening_balance FROM customers WHERE id = ?", (customer_id,)).fetchone()
    opening = float(c["opening_balance"]) if c else 0.0
    rows = conn.execute("SELECT direction, amount, status FROM ledger WHERE customer_id = ?", (customer_id,)).fetchall()
    debit = credit = 0.0
    pending_debit = pending_credit = 0.0
    for r in rows:
        amt = float(r["amount"])
        if r["status"] == "approved":
            if r["direction"] == "debit":
                debit += amt
            else:
                credit += amt
        elif r["status"] == "pending":
            if r["direction"] == "debit":
                pending_debit += amt
            else:
                pending_credit += amt
    balance = MONEY(opening + debit - credit)
    return {
        "opening": MONEY(opening),
        "total_sale": MONEY(debit),
        "total_paid": MONEY(credit),
        "balance": balance,
        "pending_debit": MONEY(pending_debit),
        "pending_credit": MONEY(pending_credit),
        "pending_net": MONEY(pending_debit - pending_credit),
    }


def add_ledger(conn, customer_id, direction, amount, type_="adjustment", mode="na", note=None,
               order_id=None, status="approved", user="system"):
    cur = conn.execute(
        """INSERT INTO ledger (customer_id,order_id,type,direction,amount,mode,note,status,created_by,created_at,approved_by,approved_at)
           VALUES (?,?,?,?,?,?,?,?,?,?,?,?)""",
        (customer_id, order_id, type_, direction, MONEY(amount), mode, note, status, user, ts(),
         user if status == "approved" else None, ts() if status == "approved" else None),
    )
    return cur.lastrowid


# ------------------------------------------------------------- orders

def next_order_no(conn):
    prefix = "RGT-" + datetime.now().strftime("%y%m%d")
    row = conn.execute("SELECT COUNT(*) AS c FROM orders WHERE order_no LIKE ?", (prefix + "%",)).fetchone()
    return f"{prefix}-{row['c'] + 1:04d}"


# ------------------------------------------------------------- GST

def financial_year(d=None):
    d = d or datetime.now()
    start = d.year if d.month >= 4 else d.year - 1
    return f"{str(start)[2:]}-{str(start + 1)[2:]}"


def next_invoice_no(conn):
    prefix = db.get_setting(conn, "invoice_prefix", "RGT") or "RGT"
    seq = int(float(db.get_setting(conn, "invoice_next", "1") or 1))
    db.set_setting(conn, "invoice_next", seq + 1)
    return f"{prefix}/{financial_year()}/{seq:04d}"


def compute_tax(conn, items, subtotal, total_discount, customer_state):
    """Rates MRP/rate GST-inclusive hain, to tax bill me se nikal kar dikhaya jata hai.
    Discount har line par proportionally lagta hai.
    """
    company = (db.get_setting(conn, "state", "Delhi") or "Delhi").strip().lower()
    buyer = (customer_state or company).strip().lower()
    intra = company == buyer
    ratio = (1 - float(total_discount) / float(subtotal)) if subtotal else 1.0
    lines = []
    taxable_total = 0.0
    tax_total = 0.0
    for it in items:
        net = float(it["line_total"]) * ratio
        rate = float(it.get("gst_rate") or 0)
        taxable = net / (1 + rate / 100) if rate else net
        tax = net - taxable
        lines.append({"taxable": MONEY(taxable), "tax": MONEY(tax), "rate": rate})
        taxable_total += taxable
        tax_total += tax
    return {
        "lines": lines,
        "taxable_value": MONEY(taxable_total),
        "tax_total": MONEY(tax_total),
        "cgst": MONEY(tax_total / 2) if intra else 0.0,
        "sgst": MONEY(tax_total / 2) if intra else 0.0,
        "igst": 0.0 if intra else MONEY(tax_total),
        "intra_state": intra,
    }


def order_with_items(conn, order_id):
    o = conn.execute(
        """SELECT o.*, c.name AS customer_name, c.shop_name, c.phone, c.area, c.route,
                  u.name AS executive_name
           FROM orders o JOIN customers c ON c.id = o.customer_id
           LEFT JOIN users u ON u.id = o.executive_id
           WHERE o.id = ?""", (order_id,)
    ).fetchone()
    if not o:
        return None
    data = dict(o)
    data["items"] = [dict(r) for r in conn.execute("SELECT * FROM order_items WHERE order_id = ?", (order_id,)).fetchall()]
    data["status_label"] = STATUS_HINGLISH.get(data["status"], data["status"])
    data["next_allowed"] = NEXT_ALLOWED.get(data["status"], [])
    data["payments"] = [dict(r) for r in conn.execute(
        "SELECT * FROM ledger WHERE order_id = ? AND type = 'payment' ORDER BY id DESC", (order_id,)).fetchall()]
    paid = sum(float(p["amount"]) for p in data["payments"] if p["status"] == "approved")
    data["paid"] = MONEY(paid)
    data["due"] = MONEY(max(float(data["total"]) - paid, 0))
    return data


def set_status(conn, order, new_status, user="system", note=None):
    """Order status badlo + side effects (stock deduct, sale ledger entry)."""
    if new_status not in NEXT_ALLOWED.get(order["status"], []):
        raise ValueError(f"'{order['status']}' se '{new_status}' allowed nahi hai")
    stamp = ts()
    field = {"confirmed": "confirmed_at", "ready": "ready_at", "loaded": "loaded_at", "delivered": "delivered_at"}.get(new_status)
    sets = "status = ?, updated_at = ?, updated_by = ?"
    args = [new_status, stamp, user]
    if field:
        sets += f", {field} = ?"
        args.append(stamp)
    if new_status == "cancelled":
        sets += ", cancel_reason = ?"
        args.append(note or "")
    args.append(order["id"])
    conn.execute(f"UPDATE orders SET {sets} WHERE id = ?", args)

    if new_status == "delivered":
        items = conn.execute("SELECT * FROM order_items WHERE order_id = ?", (order["id"],)).fetchall()
        for it in items:
            move_stock(conn, it["product_id"], -float(it["qty"]), "sale", "order", order["id"],
                       f"Sale {order['order_no']}", user)
        exists = conn.execute("SELECT 1 FROM ledger WHERE order_id = ? AND type = 'sale'", (order["id"],)).fetchone()
        if not exists:
            add_ledger(conn, order["customer_id"], "debit", order["total"], "sale", "na",
                       f"Sale bill {order['order_no']}", order_id=order["id"], status="approved", user=user)
        if not order.get("invoice_no"):
            inv_no = next_invoice_no(conn)
            conn.execute("UPDATE orders SET invoice_no = ?, invoice_date = ? WHERE id = ?",
                         (inv_no, datetime.now().strftime("%Y-%m-%d"), order["id"]))
    if new_status == "cancelled" and order["status"] in OPEN_STATUSES:
        conn.execute("UPDATE orders SET cancel_reason = ? WHERE id = ?", (note or "Cancelled", order["id"]))
    conn.commit()
    updated = order_with_items(conn, order["id"])
    # WhatsApp update — best effort, fail hone par order kaam nahi rukna chahiye
    if new_status in ("confirmed", "ready", "loaded", "delivered") and updated.get("phone"):
        try:
            cust = conn.execute("SELECT * FROM customers WHERE id = ?", (updated["customer_id"],)).fetchone()
            text = notify.build_message(conn, new_status, updated, dict(cust) if cust else None)
            notify.notify(conn, new_status, updated["phone"], text, order_id=updated["id"],
                          customer_id=updated["customer_id"], user=user)
        except Exception as exc:  # noqa: BLE001
            print("[notify] failed:", exc, flush=True)
    return updated
