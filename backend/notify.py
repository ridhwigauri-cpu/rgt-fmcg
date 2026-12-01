"""WhatsApp order updates.

Do mode support karte hain:
1) Meta WhatsApp Cloud API (auto send) — env me WHATSAPP_TOKEN + WHATSAPP_PHONE_ID set karein.
2) Click-to-chat link — token na ho to wa.me link banta hai, executive ek tap me bhej deta hai.

Har message notifications table me log hota hai (audit ke liye).
"""
import json
import os
import urllib.parse
import urllib.request
from datetime import datetime

import db

API_VERSION = os.environ.get("WHATSAPP_API_VERSION", "v19.0")


def _ts():
    return datetime.now().strftime("%Y-%m-%d %H:%M:%S")


def money(x):
    return "₹" + f"{float(x or 0):,.2f}".replace(",", ",")


TEMPLATES = {
    "placed": "Namaste {shop}!\nAapka order {order_no} mil gaya hai.\nAmount: {total}\nHum jaldi call karke confirm karenge.\n\n— RGT The Smart Choice",
    "confirmed": "Namaste {shop}!\nOrder {order_no} confirm ho gaya hai.\nAmount: {total}\nDelivery jaldi hogi.\n\n— RGT The Smart Choice",
    "ready": "Namaste {shop}!\nAapka order {order_no} pack ho gaya hai aur vehicle me load hone ke liye ready hai.\nAmount: {total}\n\n— RGT The Smart Choice",
    "loaded": "Namaste {shop}!\nOrder {order_no} delivery ke liye nikal gaya hai. Aaj hi pahunch jayega.\nAmount: {total}\n\n— RGT The Smart Choice",
    "delivered": "Namaste {shop}!\nOrder {order_no} delivered ho gaya.\nBill: {total}\nInvoice: {invoice_no}\n\nDhanyavaad — RGT The Smart Choice",
    "payment": "Namaste {shop}!\nAapka payment {amount} mil gaya ({mode}).\nBaki: {balance}\n\nDhanyavaad — RGT The Smart Choice",
    "due": "Namaste {shop}!\nAapke khate me baki: {balance}\nKripya payment karein.\n\n— RGT The Smart Choice",
    "custom": "{message}",
}


def build_message(conn, template, order=None, customer=None, extra=None):
    extra = extra or {}
    text = TEMPLATES.get(template, TEMPLATES["custom"])
    values = {
        "shop": (customer or {}).get("shop_name") or (customer or {}).get("name") or "ji",
        "order_no": (order or {}).get("order_no", ""),
        "total": money((order or {}).get("total", 0)),
        "invoice_no": (order or {}).get("invoice_no") or "-",
        "amount": money(extra.get("amount", 0)),
        "mode": extra.get("mode", ""),
        "balance": money(extra.get("balance", 0)),
        "message": extra.get("message", ""),
    }
    try:
        return text.format(**values)
    except KeyError:
        return text


def provider_ready():
    return bool(os.environ.get("WHATSAPP_TOKEN") and os.environ.get("WHATSAPP_PHONE_ID"))


def wa_link(phone, text):
    digits = "".join(ch for ch in str(phone or "") if ch.isdigit())
    if len(digits) == 10:
        digits = "91" + digits
    return "https://wa.me/" + digits + "?text=" + urllib.parse.quote(text)


def _send_meta(phone, text):
    token = os.environ["WHATSAPP_TOKEN"]
    phone_id = os.environ["WHATSAPP_PHONE_ID"]
    digits = "".join(ch for ch in str(phone or "") if ch.isdigit())
    if len(digits) == 10:
        digits = "91" + digits
    payload = json.dumps({
        "messaging_product": "whatsapp",
        "to": digits,
        "type": "text",
        "text": {"preview_url": False, "body": text},
    }).encode()
    req = urllib.request.Request(
        f"https://graph.facebook.com/{API_VERSION}/{phone_id}/messages",
        data=payload,
        headers={"Authorization": f"Bearer {token}", "Content-Type": "application/json"},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=20) as resp:
        return resp.status, resp.read().decode()[:500]


def notify(conn, template, phone, text, order_id=None, customer_id=None, user="system"):
    """Message bhejo (ya link banao) aur log karo. Kabhi exception nahi deta."""
    status, provider, error = "link", "wa.me", None
    if provider_ready():
        try:
            code, body = _send_meta(phone, text)
            status = "sent" if 200 <= code < 300 else "failed"
            provider = "meta"
            if status == "failed":
                error = body
        except Exception as exc:  # network / token issue
            status, provider, error = "failed", "meta", str(exc)[:300]
    conn.execute(
        """INSERT INTO notifications (order_id,customer_id,phone,template,message,status,provider,error,created_by,created_at)
           VALUES (?,?,?,?,?,?,?,?,?,?)""",
        (order_id, customer_id, phone, template, text, status, provider, error, user, _ts()),
    )
    conn.commit()
    return {
        "status": status,
        "provider": provider,
        "error": error,
        "link": wa_link(phone, text) if status != "sent" else None,
        "message": text,
    }
