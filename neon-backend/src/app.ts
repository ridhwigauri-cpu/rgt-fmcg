import { Hono, type Context } from 'hono';
import { cors } from 'hono/cors';

import {
  checkPassword, createSession, dropSession, hashPassword, makeOtpCode, OTP_DEMO,
  OTP_MINUTES, saveOtp, userFromToken, verifyOtp, type AuthUser,
} from './auth.js';
import { db, one, q, withTx, type Row } from './db.js';
import {
  activeOffers, addLedger, allSettings, applyOffers, computeTax, customerBalance,
  DEFAULT_SETTINGS, getSetting, nextInvoiceNo, nextOrderNo, orderWithItems, reservedMap,
  setSetting, setStatus, STATUS_LABEL, NEXT_ALLOWED, type OrderLine,
} from './logic.js';
import {
  addPing, beatCustomers, beatVisitsToday, closeBeatVisit, currentBeatVisit, currentDuty,
  dutySummary, listBeats, startBeatVisit, startDuty, stopDuty, todayPings, trackingOverview,
} from './fieldops.js';
import { buildMessage, notify, providerReady, TEMPLATES } from './notify.js';
import { cleanPhone, int, money, num, today, ts } from './util.js';

class HttpError extends Error {
  constructor(public status: number, message: string) {
    super(message);
  }
}

const body = async (c: Context): Promise<Row> => {
  try {
    const raw = await c.req.json();
    return raw && typeof raw === 'object' ? (raw as Row) : {};
  } catch {
    return {};
  }
};

function need(user: Row, ...roles: string[]): void {
  if (!roles.includes(String(user.role))) throw new HttpError(403, 'Iska permission nahi hai');
}

async function authUser(c: Context): Promise<AuthUser> {
  const header = c.req.header('authorization') ?? '';
  const token = header.replace(/^bearer\s+/i, '').trim();
  const user = await userFromToken(token);
  if (!user) throw new HttpError(401, 'Session khatam ho gaya. Dobara login karein.');
  return user;
}

async function publicUser(user: Row): Promise<Row> {
  const out: Row = { ...user };
  delete out.password_hash;
  delete out.expires_at;
  delete out.token;
  if (out.role === 'customer' && out.customer_id) {
    const cust = await one('SELECT * FROM customers WHERE id = $1', [out.customer_id]);
    if (cust) {
      out.customer = cust;
      out.balance = await customerBalance(Number(out.customer_id));
    }
  }
  return out;
}

export const app = new Hono();

app.use('*', cors({ origin: '*', allowHeaders: ['*'], allowMethods: ['GET', 'POST', 'PATCH', 'DELETE', 'OPTIONS'] }));

/** Neon Function ka URL seedha host hota hai - `/api` prefix optional rakh dete hain. */
app.use('*', async (c, next) => {
  const path = c.req.path;
  if (path !== '/' && !path.startsWith('/api')) {
    const url = new URL(c.req.url);
    url.pathname = `/api${path}`;
    return app.fetch(new Request(url.toString(), c.req.raw));
  }
  return next();
});

app.onError((err, c) => {
  if (err instanceof HttpError) return c.json({ detail: err.message }, err.status as 400);
  console.error('[error]', err);
  return c.json({ detail: String(err?.message ?? err) }, 500);
});

app.get('/', (c) => c.json({ app: 'RGT The Smart Choice API', status: 'ok', runtime: 'neon-function' }));
app.get('/api/health', (c) => c.json({ ok: true, app: 'RGT The Smart Choice', time: ts() }));

// ---------------------------------------------------------------- auth

app.post('/api/auth/login', async (c) => {
  const b = await body(c);
  const role = String(b.role ?? 'admin');
  if (role === 'customer') throw new HttpError(400, 'Customer mobile number + OTP se login karta hai');
  if (!['admin', 'executive'].includes(role)) throw new HttpError(400, 'Role galat hai');
  const user = await one(
    'SELECT * FROM users WHERE lower(username) = $1 AND role = $2 AND active = 1',
    [String(b.username ?? '').trim().toLowerCase(), role],
  );
  if (!user || !checkPassword(String(b.password ?? ''), user.password_hash)) {
    throw new HttpError(401, 'Username ya password galat hai');
  }
  const token = await createSession(Number(user.id));
  return c.json({ token, user: await publicUser(user) });
});

app.post('/api/auth/otp/request', async (c) => {
  const b = await body(c);
  const phone = cleanPhone(b.phone);
  const user = await one(
    "SELECT * FROM users WHERE phone = $1 AND role = 'customer' AND active = 1",
    [phone],
  );
  if (!user) throw new HttpError(404, 'Is mobile number ka customer account nahi mila. RGT office se sampark karein.');
  const code = makeOtpCode();
  await saveOtp(phone, code);
  console.log(`[OTP] ${phone} -> ${code}`);
  return c.json({
    ok: true,
    message: `OTP ${OTP_MINUTES} minute ke liye valid hai`,
    demo_otp: OTP_DEMO ? code : null,
  });
});

app.post('/api/auth/otp/verify', async (c) => {
  const b = await body(c);
  const phone = cleanPhone(b.phone);
  if (!(await verifyOtp(phone, String(b.code ?? '')))) {
    throw new HttpError(401, 'OTP galat hai ya expire ho gaya');
  }
  const user = await one("SELECT * FROM users WHERE phone = $1 AND role = 'customer'", [phone]);
  if (!user) throw new HttpError(404, 'Customer account nahi mila');
  const token = await createSession(Number(user.id));
  return c.json({ token, user: await publicUser(user) });
});

app.post('/api/auth/logout', async (c) => {
  const user = await authUser(c);
  await dropSession(user.token);
  return c.json({ ok: true });
});

app.get('/api/me', async (c) => {
  const user = await authUser(c);
  return c.json(await publicUser(user));
});

app.post('/api/me/password', async (c) => {
  const user = await authUser(c);
  const b = await body(c);
  const next = String(b.new_password ?? '');
  if (next.length < 6) throw new HttpError(400, 'Password kam se kam 6 character ka hona chahiye');
  if (user.role !== 'customer' && b.old_password) {
    const row = await one('SELECT password_hash FROM users WHERE id = $1', [user.id]);
    if (!checkPassword(String(b.old_password), row?.password_hash)) {
      throw new HttpError(401, 'Purana password galat hai');
    }
  }
  await db.query('UPDATE users SET password_hash = $1 WHERE id = $2', [hashPassword(next), user.id]);
  return c.json({ ok: true });
});

// ---------------------------------------------------------------- products

app.get('/api/products', async (c) => {
  const user = await authUser(c);
  const qText = (c.req.query('q') ?? '').trim();
  const category = (c.req.query('category') ?? '').trim();
  const includeInactive = c.req.query('include_inactive') === '1';
  const params: unknown[] = [];
  let sql = 'SELECT * FROM products WHERE 1=1';
  if (user.role === 'customer' || !includeInactive) sql += ' AND active = 1';
  if (qText) {
    params.push(`%${qText.toLowerCase()}%`);
    sql += ` AND (lower(name) LIKE $${params.length} OR lower(sku) LIKE $${params.length} OR lower(category) LIKE $${params.length})`;
  }
  if (category) {
    params.push(category);
    sql += ` AND category = $${params.length}`;
  }
  sql += ' ORDER BY category, name';
  const rows = await q(sql, params);
  const reserved = await reservedMap(db, rows.map((r) => Number(r.id)));
  return c.json(rows.map((r) => {
    const out: Row = { ...r };
    const res = reserved[Number(r.id)] ?? 0;
    out.reserved = money(res);
    out.available = money(Math.max(num(r.stock_qty) - res, 0));
    out.low_stock_flag = num(r.stock_qty) <= num(r.low_stock);
    if (user.role === 'customer') delete out.purchase_rate;
    return out;
  }));
});

app.get('/api/categories', async (c) => {
  await authUser(c);
  const rows = await q<{ category: string }>('SELECT DISTINCT category FROM products WHERE active = 1 ORDER BY category');
  return c.json(rows.map((r) => r.category));
});

app.post('/api/products', async (c) => {
  const user = await authUser(c);
  need(user, 'admin', 'executive');
  const b = await body(c);
  for (const f of ['sku', 'name', 'category', 'unit']) {
    if (!String(b[f] ?? '').trim()) throw new HttpError(400, `${f} zaroori hai`);
  }
  // Executive naya product add kare to admin ki approval chahiye
  if (user.role === 'executive') {
    const req = await one(
      `INSERT INTO product_requests (action, product_name, payload, requested_by, requested_by_name, reason, status, created_at)
       VALUES ('add',$1,$2,$3,$4,$5,'pending',$6) RETURNING *`,
      [String(b.name).trim(), JSON.stringify(b), user.id, user.name, String(b.reason ?? ''), ts()],
    );
    return c.json({ pending: true, request: req });
  }
  const sku = String(b.sku).trim().toUpperCase();
  if (await one('SELECT 1 AS x FROM products WHERE sku = $1', [sku])) {
    throw new HttpError(400, 'Ye SKU pehle se hai');
  }
  const stamp = ts();
  const created = await one(
    `INSERT INTO products (sku,name,category,brand,unit,mrp,price,purchase_rate,stock_qty,low_stock,hsn,gst_rate,active,created_at,updated_at)
     VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15) RETURNING *`,
    [sku, String(b.name).trim(), String(b.category).trim(), b.brand ?? 'RGT', String(b.unit),
      num(b.mrp), num(b.price), num(b.purchase_rate), num(b.stock_qty), num(b.low_stock) || 10,
      b.hsn ?? '', b.gst_rate === undefined ? 5 : num(b.gst_rate), b.active === 0 ? 0 : 1, stamp, stamp],
  );
  if (num(b.stock_qty) > 0) {
    await db.query(
      `INSERT INTO stock_movements (product_id,qty_change,reason,ref_type,ref_id,note,created_by,created_at)
       VALUES ($1,$2,'purchase','product',$1,'Opening stock',$3,$4)`,
      [created!.id, num(b.stock_qty), user.name, stamp],
    );
  }
  return c.json(created);
});

const EXEC_FIELDS = ['mrp', 'price', 'stock_qty', 'low_stock', 'active', 'purchase_rate', 'image_url'];
const ADMIN_FIELDS = [...EXEC_FIELDS, 'name', 'category', 'brand', 'unit', 'sku', 'hsn', 'gst_rate'];

app.patch('/api/products/:pid', async (c) => {
  const user = await authUser(c);
  need(user, 'admin', 'executive');
  const pid = int(c.req.param('pid'));
  const product = await one('SELECT * FROM products WHERE id = $1', [pid]);
  if (!product) throw new HttpError(404, 'Product nahi mila');
  const allowed = user.role === 'admin' ? ADMIN_FIELDS : EXEC_FIELDS;
  const b = await body(c);
  const sets: string[] = [];
  const params: unknown[] = [];
  let stockSet: number | null = null;
  for (const [k, v] of Object.entries(b)) {
    if (!allowed.includes(k)) continue;
    if (k === 'stock_qty') {
      stockSet = num(v);
      continue;
    }
    params.push(v);
    sets.push(`${k} = $${params.length}`);
  }
  if (sets.length) {
    params.push(ts(), pid);
    sets.push(`updated_at = $${params.length - 1}`);
    await db.query(`UPDATE products SET ${sets.join(', ')} WHERE id = $${params.length}`, params);
  }
  if (stockSet !== null) {
    const delta = stockSet - num(product.stock_qty);
    if (Math.abs(delta) > 1e-9) {
      await db.query(
        `INSERT INTO stock_movements (product_id,qty_change,reason,ref_type,ref_id,note,created_by,created_at)
         VALUES ($1,$2,'adjustment','product',$1,'Manual stock edit',$3,$4)`,
        [pid, delta, user.name, ts()],
      );
      await db.query('UPDATE products SET stock_qty = stock_qty + $1, updated_at = $2 WHERE id = $3', [delta, ts(), pid]);
    }
  }
  return c.json(await one('SELECT * FROM products WHERE id = $1', [pid]));
});

app.post('/api/products/:pid/stock', async (c) => {
  const user = await authUser(c);
  need(user, 'admin', 'executive');
  const pid = int(c.req.param('pid'));
  const b = await body(c);
  const product = await one('SELECT * FROM products WHERE id = $1', [pid]);
  if (!product) throw new HttpError(404, 'Product nahi mila');
  const qty = num(b.qty_change);
  if (!qty) throw new HttpError(400, 'qty_change zaroori hai');
  await db.query(
    `INSERT INTO stock_movements (product_id,qty_change,reason,ref_type,ref_id,note,created_by,created_at)
     VALUES ($1,$2,$3,'manual',$1,$4,$5,$6)`,
    [pid, qty, String(b.reason ?? 'purchase'), String(b.note ?? ''), user.name, ts()],
  );
  await db.query('UPDATE products SET stock_qty = stock_qty + $1, updated_at = $2 WHERE id = $3', [qty, ts(), pid]);
  return c.json(await one('SELECT * FROM products WHERE id = $1', [pid]));
});

// ---------------------------------------------------------------- offers

app.get('/api/offers', async (c) => {
  const user = await authUser(c);
  const all = c.req.query('all') === '1';
  if (user.role === 'customer' || !all) return c.json(await activeOffers());
  return c.json(await q('SELECT * FROM offers ORDER BY id DESC'));
});

app.post('/api/offers', async (c) => {
  const user = await authUser(c);
  need(user, 'admin');
  const b = await body(c);
  const type = String(b.type ?? '');
  if (!['percent', 'flat', 'category_percent', 'product_percent'].includes(type)) {
    throw new HttpError(400, 'Offer type galat hai');
  }
  if (type === 'category_percent' && !b.category) throw new HttpError(400, 'Category zaroori hai');
  if (type === 'product_percent' && !b.product_id) throw new HttpError(400, 'Product zaroori hai');
  const created = await one(
    `INSERT INTO offers (title,description,type,value,min_order_value,category,product_id,start_date,end_date,active,created_by,created_at)
     VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,1,$10,$11) RETURNING *`,
    [b.title ?? 'Offer', b.description ?? '', type, num(b.value), num(b.min_order_value),
      b.category ?? null, b.product_id ?? null, b.start_date || null, b.end_date || null, user.name, ts()],
  );
  return c.json(created);
});

app.patch('/api/offers/:oid', async (c) => {
  const user = await authUser(c);
  need(user, 'admin');
  const oid = int(c.req.param('oid'));
  if (!(await one('SELECT 1 AS x FROM offers WHERE id = $1', [oid]))) throw new HttpError(404, 'Offer nahi mila');
  const allowed = ['title', 'description', 'type', 'value', 'min_order_value', 'category', 'product_id',
    'start_date', 'end_date', 'active'];
  const b = await body(c);
  const sets: string[] = [];
  const params: unknown[] = [];
  for (const [k, v] of Object.entries(b)) {
    if (!allowed.includes(k)) continue;
    params.push(v);
    sets.push(`${k} = $${params.length}`);
  }
  if (sets.length) {
    params.push(oid);
    await db.query(`UPDATE offers SET ${sets.join(', ')} WHERE id = $${params.length}`, params);
  }
  return c.json(await one('SELECT * FROM offers WHERE id = $1', [oid]));
});

app.delete('/api/offers/:oid', async (c) => {
  const user = await authUser(c);
  need(user, 'admin');
  await db.query('UPDATE offers SET active = 0 WHERE id = $1', [int(c.req.param('oid'))]);
  return c.json({ ok: true });
});

app.post('/api/offers/preview', async (c) => {
  await authUser(c);
  const b = await body(c);
  const items: OrderLine[] = [];
  for (const raw of Array.isArray(b.items) ? b.items : []) {
    const p = await one('SELECT * FROM products WHERE id = $1', [int(raw.product_id)]);
    if (!p) continue;
    const qty = num(raw.qty);
    items.push({
      product_id: Number(p.id),
      category: String(p.category),
      qty,
      price: num(p.price),
      line_total: money(num(p.price) * qty),
    });
  }
  const { subtotal, discount, applied } = applyOffers(items, await activeOffers());
  return c.json({ subtotal, discount, total: money(subtotal - discount), applied });
});

// ---------------------------------------------------------------- orders

app.post('/api/orders', async (c) => {
  const user = await authUser(c);
  const b = await body(c);
  let customerId = int(b.customer_id);
  if (user.role === 'customer') {
    customerId = Number(user.customer_id ?? 0);
    if (!customerId) throw new HttpError(400, 'Customer profile nahi mila');
  } else if (!customerId) {
    throw new HttpError(400, 'customer_id zaroori hai');
  }
  const cust = await one('SELECT * FROM customers WHERE id = $1 AND active = 1', [customerId]);
  if (!cust) throw new HttpError(404, 'Customer nahi mila');
  const rawItems = Array.isArray(b.items) ? b.items : [];
  if (!rawItems.length) throw new HttpError(400, 'Order me kam se kam ek item chahiye');

  const reserved = await reservedMap(db);
  const items: (OrderLine & { name: string; unit: string; gst_rate: number })[] = [];
  const problems: string[] = [];
  for (const raw of rawItems) {
    const product = await one('SELECT * FROM products WHERE id = $1 AND active = 1', [int(raw.product_id)]);
    if (!product) {
      problems.push(`Product #${raw.product_id} available nahi hai`);
      continue;
    }
    const qty = num(raw.qty);
    if (qty <= 0) {
      problems.push(`${product.name}: quantity galat hai`);
      continue;
    }
    const avail = num(product.stock_qty) - (reserved[Number(product.id)] ?? 0);
    if (qty > avail + 1e-9) {
      problems.push(`${product.name}: sirf ${money(Math.max(avail, 0))} ${product.unit} available hai`);
      continue;
    }
    items.push({
      product_id: Number(product.id),
      name: String(product.name),
      unit: String(product.unit),
      category: String(product.category),
      price: num(product.price),
      qty,
      gst_rate: num(product.gst_rate),
      line_total: money(num(product.price) * qty),
    });
  }
  if (problems.length) throw new HttpError(400, problems.join(' | '));

  const { subtotal, discount: offerDiscount, applied } = applyOffers(items, await activeOffers());
  let manual = Math.max(num(b.manual_discount), 0);
  if (user.role === 'customer') manual = 0;
  const total = money(Math.max(subtotal - offerDiscount - manual, 0));
  const tax = await computeTax(items, subtotal, money(subtotal - total), cust.state);
  const stamp = ts();
  const orderNo = await nextOrderNo();

  let beat: Row | null = null;
  if (user.role === 'executive') {
    beat = await currentBeatVisit(Number(user.id));
  }
  const orderId = await withTx(async (r) => {
    const created = await one<{ id: number }>(
      `INSERT INTO orders (order_no,customer_id,executive_id,status,subtotal,offer_discount,manual_discount,total,
                           taxable_value,cgst,sgst,igst,tax_total,place_of_supply,
                           offers_json,notes,address,created_by,updated_by,created_at,updated_at,
                           beat_id,beat_name)
       VALUES ($1,$2,NULL,'placed',$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$16,$17,$17,$18,$19) RETURNING id`,
      [orderNo, customerId, subtotal, offerDiscount, manual, total,
        tax.taxable_value, tax.cgst, tax.sgst, tax.igst, tax.tax_total, cust.state ?? 'Delhi',
        JSON.stringify(applied), String(b.notes ?? ''), String(b.address || cust.address || ''),
        user.name, stamp, beat?.beat_id ?? null, beat?.beat_name ?? null],
      r,
    );
    const id = Number(created!.id);
    for (let i = 0; i < items.length; i += 1) {
      const it = items[i];
      const line = tax.lines[i];
      await r.query(
        `INSERT INTO order_items (order_id,product_id,name,unit,price,qty,line_total,gst_rate,taxable,tax)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10)`,
        [id, it.product_id, it.name, it.unit, it.price, it.qty, it.line_total, line.rate, line.taxable, line.tax],
      );
    }
    return id;
  });

  const placed = await orderWithItems(orderId);
  try {
    const text = buildMessage('placed', placed, cust);
    await notify('placed', String(cust.phone), text, { orderId, customerId, user: user.name });
  } catch (err) {
    console.error('[notify] failed', err);
  }
  return c.json(placed);
});

app.get('/api/orders', async (c) => {
  const user = await authUser(c);
  const params: unknown[] = [];
  let sql = `SELECT o.*, c.name AS customer_name, c.shop_name, c.phone, c.area, c.route,
                    u.name AS executive_name
               FROM orders o
               JOIN customers c ON c.id = o.customer_id
               LEFT JOIN users u ON u.id = o.executive_id
              WHERE 1=1`;
  if (user.role === 'customer') {
    params.push(user.customer_id);
    sql += ` AND o.customer_id = $${params.length}`;
  } else if (int(c.req.query('customer_id'))) {
    params.push(int(c.req.query('customer_id')));
    sql += ` AND o.customer_id = $${params.length}`;
  }
  const status = c.req.query('status') ?? '';
  if (status) {
    params.push(status);
    sql += ` AND o.status = $${params.length}`;
  }
  if (c.req.query('mine') === '1') {
    params.push(user.id);
    sql += ` AND o.executive_id = $${params.length}`;
  }
  const fromDate = c.req.query('from_date') ?? '';
  if (fromDate) {
    params.push(fromDate);
    sql += ` AND substr(o.created_at,1,10) >= $${params.length}`;
  }
  const toDate = c.req.query('to_date') ?? '';
  if (toDate) {
    params.push(toDate);
    sql += ` AND substr(o.created_at,1,10) <= $${params.length}`;
  }
  params.push(int(c.req.query('limit')) || 200);
  sql += ` ORDER BY o.id DESC LIMIT $${params.length}`;

  const rows = await q(sql, params);
  const out: Row[] = [];
  for (const r of rows) {
    const counts = await one<{ c: string }>('SELECT COUNT(*) AS c FROM order_items WHERE order_id = $1', [r.id]);
    const paidRow = await one<{ s: string }>(
      "SELECT COALESCE(SUM(amount),0) AS s FROM ledger WHERE order_id = $1 AND type='payment' AND status='approved'",
      [r.id],
    );
    out.push({
      ...r,
      status_label: STATUS_LABEL[String(r.status)] ?? r.status,
      next_allowed: NEXT_ALLOWED[String(r.status)] ?? [],
      item_count: Number(counts?.c ?? 0),
      paid: money(paidRow?.s),
    });
  }
  return c.json(out);
});

app.get('/api/orders/:oid', async (c) => {
  const user = await authUser(c);
  const order = await orderWithItems(int(c.req.param('oid')));
  if (!order) throw new HttpError(404, 'Order nahi mila');
  if (user.role === 'customer' && Number(order.customer_id) !== Number(user.customer_id)) {
    throw new HttpError(403, 'Ye order aapka nahi hai');
  }
  return c.json(order);
});

app.post('/api/orders/:oid/status', async (c) => {
  const user = await authUser(c);
  const oid = int(c.req.param('oid'));
  const b = await body(c);
  const status = String(b.status ?? '');
  const order = await orderWithItems(oid);
  if (!order) throw new HttpError(404, 'Order nahi mila');
  if (user.role === 'customer') {
    if (Number(order.customer_id) !== Number(user.customer_id)) throw new HttpError(403, 'Ye order aapka nahi hai');
    if (status !== 'cancelled' || order.status !== 'placed') {
      throw new HttpError(403, 'Customer sirf naya order cancel kar sakta hai');
    }
  }
  if (user.role === 'executive' && !['confirmed', 'ready', 'loaded', 'delivered', 'cancelled'].includes(status)) {
    throw new HttpError(403, 'Ye status executive ke liye nahi hai');
  }

  const updated = await withTx(async (r) => setStatus(r, order, status, user.name, String(b.note ?? '')));
  let result = updated;
  if (user.role === 'executive' && !result?.executive_id) {
    await db.query('UPDATE orders SET executive_id = $1 WHERE id = $2', [user.id, oid]);
    result = await orderWithItems(oid);
  }
  if (['confirmed', 'ready', 'loaded', 'delivered'].includes(status)) {
    try {
      const cust = await one('SELECT * FROM customers WHERE id = $1', [result!.customer_id]);
      const text = buildMessage(status, result, cust);
      await notify(status, String(cust?.phone ?? ''), text, {
        orderId: oid, customerId: Number(result!.customer_id), user: user.name,
      });
    } catch (err) {
      console.error('[notify] failed', err);
    }
  }
  return c.json(result);
});

app.post('/api/orders/:oid/assign', async (c) => {
  const user = await authUser(c);
  need(user, 'admin');
  const b = await body(c);
  const oid = int(c.req.param('oid'));
  await db.query('UPDATE orders SET executive_id = $1, updated_at = $2 WHERE id = $3', [
    b.executive_id ?? null, ts(), oid,
  ]);
  return c.json(await orderWithItems(oid));
});

app.post('/api/orders/:oid/payment', async (c) => {
  const user = await authUser(c);
  need(user, 'admin', 'executive');
  const oid = int(c.req.param('oid'));
  const b = await body(c);
  const order = await orderWithItems(oid);
  if (!order) throw new HttpError(404, 'Order nahi mila');
  const amount = num(b.amount);
  if (amount <= 0) throw new HttpError(400, 'Amount 0 se bada hona chahiye');
  const status = user.role === 'admin' ? 'approved' : 'pending';
  const ledgerId = await addLedger(db, Number(order.customer_id), 'credit', amount, 'payment',
    String(b.mode ?? 'cash'), String(b.note || `Payment for ${order.order_no}`), oid, status, String(user.name));
  return c.json({
    ok: true,
    ledger_id: ledgerId,
    status,
    message: status === 'pending' ? 'Payment admin approval ke liye bheja gaya' : 'Payment approve ho gaya',
  });
});

app.get('/api/orders/:oid/invoice', async (c) => {
  const user = await authUser(c);
  const oid = int(c.req.param('oid'));
  const order = await orderWithItems(oid);
  if (!order) throw new HttpError(404, 'Order nahi mila');
  if (user.role === 'customer' && Number(order.customer_id) !== Number(user.customer_id)) {
    throw new HttpError(403, 'Ye order aapka nahi hai');
  }
  const cust = await one('SELECT * FROM customers WHERE id = $1', [order.customer_id]);
  const items = (order.items as Row[]).map((i) => ({ ...i }));
  for (const i of items) {
    const p = await one<{ hsn: string }>('SELECT hsn FROM products WHERE id = $1', [i.product_id]);
    i.hsn = p?.hsn ?? '';
  }
  const out = { ...order };
  if (!num(order.tax_total) && num(order.subtotal)) {
    const lines: OrderLine[] = items.map((i) => ({
      product_id: Number(i.product_id), category: '', qty: num(i.qty), price: num(i.price), line_total: num(i.line_total),
    }));
    const tax = await computeTax(lines, num(order.subtotal), money(num(order.subtotal) - num(order.total)), cust?.state);
    items.forEach((i, idx) => {
      i.taxable = tax.lines[idx].taxable;
      i.tax = tax.lines[idx].tax;
      i.gst_rate = tax.lines[idx].rate;
    });
    out.taxable_value = tax.taxable_value;
    out.tax_total = tax.tax_total;
    out.cgst = tax.cgst;
    out.sgst = tax.sgst;
    out.igst = tax.igst;
    out.place_of_supply = cust?.state ?? 'Delhi';
  }
  return c.json({ order: out, items, customer: cust, company: await allSettings() });
});

app.post('/api/orders/:oid/notify', async (c) => {
  const user = await authUser(c);
  need(user, 'admin', 'executive');
  const oid = int(c.req.param('oid'));
  const b = await body(c);
  const order = await orderWithItems(oid);
  if (!order) throw new HttpError(404, 'Order nahi mila');
  const cust = await one('SELECT * FROM customers WHERE id = $1', [order.customer_id]);
  let template = String(b.template || order.status);
  if (!(template in TEMPLATES)) template = 'custom';
  const balance = (await customerBalance(Number(order.customer_id))).balance;
  const text = buildMessage(template, order, cust, {
    amount: b.amount ?? order.total,
    mode: b.mode ?? '',
    message: b.message ?? '',
    balance,
  });
  const result = await notify(template, String(cust?.phone ?? ''), text, {
    orderId: oid, customerId: Number(order.customer_id), user: user.name,
  });
  return c.json(result);
});

// ---------------------------------------------------------------- customers

app.get('/api/customers', async (c) => {
  const user = await authUser(c);
  need(user, 'admin', 'executive');
  const search = (c.req.query('q') ?? '').trim();
  const params: unknown[] = [];
  let sql = 'SELECT * FROM customers WHERE active = 1';
  if (search) {
    params.push(`%${search.toLowerCase()}%`, `%${search}%`);
    sql += ` AND (lower(name) LIKE $1 OR lower(shop_name) LIKE $1 OR phone LIKE $2 OR lower(area) LIKE $1)`;
  }
  sql += ' ORDER BY name';
  const rows = await q(sql, params);
  const out: Row[] = [];
  for (const r of rows) {
    const countRow = await one<{ c: string }>('SELECT COUNT(*) AS c FROM orders WHERE customer_id = $1', [r.id]);
    out.push({ ...r, balance: await customerBalance(Number(r.id)), orders: Number(countRow?.c ?? 0) });
  }
  return c.json(out);
});

app.post('/api/customers', async (c) => {
  const user = await authUser(c);
  need(user, 'admin', 'executive');
  const b = await body(c);
  const phone = cleanPhone(b.phone);
  if (phone.length !== 10) throw new HttpError(400, '10 digit ka mobile number daalein');
  if (await one('SELECT 1 AS x FROM customers WHERE phone = $1', [phone])) {
    throw new HttpError(400, 'Ye mobile number pehle se registered hai');
  }
  const stamp = ts();
  const created = await withTx(async (r) => {
    const cust = await one(
      `INSERT INTO customers (name,shop_name,phone,area,route,address,credit_limit,opening_balance,gstin,state,notes,
                              photo_url,lat,lng,geo_address,captured_at,assigned_executive_id,active,created_at)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,1,$18) RETURNING *`,
      [b.name ?? '', b.shop_name ?? '', phone, b.area ?? '', b.route ?? '', b.address ?? '',
        num(b.credit_limit), num(b.opening_balance), b.gstin ?? '', b.state || 'Delhi', b.notes ?? '',
        b.photo_url ?? null, b.lat ?? null, b.lng ?? null, b.geo_address ?? null,
        b.captured_at ?? (b.photo_url ? stamp : null),
        b.assigned_executive_id ?? (user.role === 'executive' ? user.id : null), stamp],
      r,
    );
    await r.query(
      "INSERT INTO users (role,name,phone,customer_id,active,created_at) VALUES ('customer',$1,$2,$3,1,$4)",
      [b.name ?? '', phone, cust!.id, stamp],
    );
    if (num(b.opening_balance)) {
      await addLedger(r, Number(cust!.id), 'debit', num(b.opening_balance), 'opening', 'na',
        'Opening balance', null, 'approved', String(user.name));
    }
    return cust;
  });
  return c.json(created);
});

app.get('/api/customers/:cid', async (c) => {
  const user = await authUser(c);
  need(user, 'admin', 'executive', 'customer');
  const cid = int(c.req.param('cid'));
  if (user.role === 'customer' && Number(user.customer_id) !== cid) {
    throw new HttpError(403, 'Sirf apna account dekh sakte hain');
  }
  const cust = await one(
    `SELECT c.*, u.name AS executive_name FROM customers c
       LEFT JOIN users u ON u.id = c.assigned_executive_id
      WHERE c.id = $1`,
    [cid],
  );
  if (!cust) throw new HttpError(404, 'Customer nahi mila');
  return c.json({
    ...cust,
    balance: await customerBalance(cid),
    ledger: await q('SELECT * FROM ledger WHERE customer_id = $1 ORDER BY id DESC LIMIT 300', [cid]),
    orders: await q(
      'SELECT id,order_no,status,total,created_at,delivered_at FROM orders WHERE customer_id = $1 ORDER BY id DESC LIMIT 50',
      [cid],
    ),
  });
});

app.patch('/api/customers/:cid', async (c) => {
  const user = await authUser(c);
  need(user, 'admin', 'executive');
  const cid = int(c.req.param('cid'));
  const allowed = ['name', 'shop_name', 'phone', 'area', 'route', 'address', 'credit_limit',
    'opening_balance', 'gstin', 'state', 'notes', 'active',
    'photo_url', 'lat', 'lng', 'geo_address', 'captured_at', 'assigned_executive_id'];
  const b = await body(c);
  const sets: string[] = [];
  const params: unknown[] = [];
  for (const [k, v] of Object.entries(b)) {
    if (!allowed.includes(k)) continue;
    params.push(k === 'phone' ? cleanPhone(v) : v);
    sets.push(`${k} = $${params.length}`);
  }
  if (!sets.length) throw new HttpError(400, 'Kuch bhi update karne ko nahi mila');
  params.push(cid);
  await db.query(`UPDATE customers SET ${sets.join(', ')} WHERE id = $${params.length}`, params);
  return c.json(await one('SELECT * FROM customers WHERE id = $1', [cid]));
});

app.get('/api/customers/:cid/ledger', async (c) => {
  const user = await authUser(c);
  need(user, 'admin', 'executive', 'customer');
  const cid = int(c.req.param('cid'));
  if (user.role === 'customer' && Number(user.customer_id) !== cid) {
    throw new HttpError(403, 'Sirf apna account dekh sakte hain');
  }
  const entries = await q(
    `SELECT l.*, o.order_no FROM ledger l LEFT JOIN orders o ON o.id = l.order_id
      WHERE l.customer_id = $1 ORDER BY l.id DESC LIMIT 500`,
    [cid],
  );
  return c.json({ summary: await customerBalance(cid), entries });
});

app.post('/api/customers/:cid/ledger', async (c) => {
  const user = await authUser(c);
  need(user, 'admin', 'executive');
  const cid = int(c.req.param('cid'));
  const b = await body(c);
  const direction = String(b.direction ?? '');
  if (!['debit', 'credit'].includes(direction)) throw new HttpError(400, 'direction debit ya credit hona chahiye');
  const amount = num(b.amount);
  if (amount <= 0) throw new HttpError(400, 'Amount 0 se bada hona chahiye');
  const status = user.role === 'admin' ? 'approved' : 'pending';
  const id = await addLedger(db, cid, direction as 'debit' | 'credit', amount,
    String(b.type ?? 'adjustment'), String(b.mode ?? 'cash'), String(b.note ?? ''), null, status, String(user.name));
  return c.json({ ok: true, id, status });
});

// ---------------------------------------------------------------- payments

app.get('/api/payments', async (c) => {
  const user = await authUser(c);
  need(user, 'admin', 'executive');
  const status = c.req.query('status') ?? 'pending';
  const params: unknown[] = [];
  let sql = `SELECT l.*, c.name AS customer_name, c.shop_name, c.phone, o.order_no
               FROM ledger l
               JOIN customers c ON c.id = l.customer_id
               LEFT JOIN orders o ON o.id = l.order_id
              WHERE l.type IN ('payment','adjustment')`;
  if (status && status !== 'all') {
    params.push(status);
    sql += ` AND l.status = $${params.length}`;
  }
  params.push(300);
  sql += ` ORDER BY l.id DESC LIMIT $${params.length}`;
  return c.json(await q(sql, params));
});

app.post('/api/payments/:lid/approve', async (c) => {
  const user = await authUser(c);
  need(user, 'admin');
  const lid = int(c.req.param('lid'));
  const row = await one('SELECT * FROM ledger WHERE id = $1', [lid]);
  if (!row) throw new HttpError(404, 'Entry nahi mili');
  if (row.status !== 'pending') throw new HttpError(400, `Ye entry already ${row.status} hai`);
  await db.query("UPDATE ledger SET status='approved', approved_by=$1, approved_at=$2 WHERE id=$3", [
    user.name, ts(), lid,
  ]);
  return c.json({ ok: true });
});

app.post('/api/payments/:lid/reject', async (c) => {
  const user = await authUser(c);
  need(user, 'admin');
  const lid = int(c.req.param('lid'));
  const b = await body(c);
  if (!(await one('SELECT 1 AS x FROM ledger WHERE id = $1', [lid]))) throw new HttpError(404, 'Entry nahi mili');
  await db.query("UPDATE ledger SET status='rejected', approved_by=$1, approved_at=$2, reject_reason=$3 WHERE id=$4", [
    user.name, ts(), String(b.reason ?? ''), lid,
  ]);
  return c.json({ ok: true });
});

// ---------------------------------------------------------------- reports

app.get('/api/reports/daily', async (c) => {
  const user = await authUser(c);
  need(user, 'admin', 'executive');
  const date = c.req.query('date') || today();
  const orders = await q(
    `SELECT o.*, c.name AS customer_name, c.shop_name, u.name AS executive_name
       FROM orders o
       JOIN customers c ON c.id = o.customer_id
       LEFT JOIN users u ON u.id = o.executive_id
      WHERE substr(o.created_at,1,10) = $1 ORDER BY o.id DESC`,
    [date],
  );
  const delivered = orders.filter((o) => o.status === 'delivered');
  const collections = await one<{ s: string }>(
    "SELECT COALESCE(SUM(amount),0) AS s FROM ledger WHERE type='payment' AND status='approved' AND substr(approved_at,1,10)=$1",
    [date],
  );
  const pending = await one<{ c: string; s: string }>(
    "SELECT COUNT(*) AS c, COALESCE(SUM(amount),0) AS s FROM ledger WHERE status='pending'",
  );
  const byExec: Record<string, { orders: number; amount: number }> = {};
  for (const o of delivered) {
    const key = String(o.executive_name ?? 'Unassigned');
    byExec[key] ??= { orders: 0, amount: 0 };
    byExec[key].orders += 1;
    byExec[key].amount = money(byExec[key].amount + num(o.total));
  }
  const top = await q(
    `SELECT oi.name, SUM(oi.qty) AS qty, SUM(oi.line_total) AS amount
       FROM order_items oi JOIN orders o ON o.id = oi.order_id
      WHERE o.status='delivered' AND substr(o.delivered_at,1,10) = $1
      GROUP BY oi.name ORDER BY amount DESC LIMIT 10`,
    [date],
  );
  const statusCounts: Record<string, number> = {};
  for (const o of orders) statusCounts[String(o.status)] = (statusCounts[String(o.status)] ?? 0) + 1;
  const targetRow = await one<{ s: string }>('SELECT COALESCE(SUM(target_amount),0) AS s FROM targets WHERE target_date = $1', [date]);
  const sales = money(delivered.reduce((a, o) => a + num(o.total), 0));
  const target = money(targetRow?.s);
  return c.json({
    date,
    orders_placed: orders.length,
    orders_delivered: delivered.length,
    sales_amount: sales,
    collections: money(collections?.s),
    pending_approvals: { count: Number(pending?.c ?? 0), amount: money(pending?.s) },
    target,
    target_achieved_pct: target ? Math.round((sales / target) * 1000) / 10 : 0,
    status_counts: statusCounts,
    by_executive: Object.entries(byExec).map(([name, v]) => ({ name, ...v })),
    top_products: top.map((t) => ({ name: t.name, qty: num(t.qty), amount: money(t.amount) })),
    orders,
  });
});

app.get('/api/reports/sale-register', async (c) => {
  const user = await authUser(c);
  need(user, 'admin');
  const from = c.req.query('from_date') || today();
  const to = c.req.query('to_date') || from;
  const status = c.req.query('status') ?? 'delivered';
  const params: unknown[] = [from, to];
  let sql = `SELECT o.*, c.name AS customer_name, c.shop_name, u.name AS executive_name
               FROM orders o
               JOIN customers c ON c.id = o.customer_id
               LEFT JOIN users u ON u.id = o.executive_id
              WHERE substr(o.created_at,1,10) BETWEEN $1 AND $2`;
  if (status && status !== 'all') {
    params.push(status);
    sql += ` AND o.status = $${params.length}`;
  }
  sql += ' ORDER BY o.id';
  const rows = await q(sql, params);
  const total = money(rows.filter((r) => r.status === 'delivered').reduce((a, r) => a + num(r.total), 0));
  return c.json({ from, to, rows, total_sale: total, count: rows.length });
});

app.get('/api/reports/stock', async (c) => {
  const user = await authUser(c);
  need(user, 'admin', 'executive');
  const rows = await q('SELECT * FROM products ORDER BY category, name');
  const reserved = await reservedMap(db);
  let totalValue = 0;
  const low: Row[] = [];
  const products = rows.map((r) => {
    const res = reserved[Number(r.id)] ?? 0;
    const value = money(num(r.stock_qty) * num(r.purchase_rate));
    totalValue += value;
    if (num(r.stock_qty) <= num(r.low_stock)) {
      low.push({ id: r.id, name: r.name, stock_qty: num(r.stock_qty), low_stock: num(r.low_stock) });
    }
    return {
      ...r,
      reserved: money(res),
      available: money(Math.max(num(r.stock_qty) - res, 0)),
      stock_value: value,
    };
  });
  const recent = await q(
    `SELECT v.*, p.name FROM stock_verifications v JOIN products p ON p.id = v.product_id
      ORDER BY v.id DESC LIMIT 20`,
  );
  return c.json({ products, total_stock_value: money(totalValue), low_stock: low, recent_verifications: recent });
});

app.post('/api/reports/stock-verify', async (c) => {
  const user = await authUser(c);
  need(user, 'admin', 'executive');
  const b = await body(c);
  const product = await one('SELECT * FROM products WHERE id = $1', [int(b.product_id)]);
  if (!product) throw new HttpError(404, 'Product nahi mila');
  const systemQty = num(product.stock_qty);
  const counted = num(b.counted_qty);
  const diff = money(counted - systemQty);
  await withTx(async (r) => {
    await r.query(
      `INSERT INTO stock_verifications (product_id,system_qty,counted_qty,diff,note,verified_by,created_at)
       VALUES ($1,$2,$3,$4,$5,$6,$7)`,
      [product.id, systemQty, counted, diff, String(b.note ?? ''), user.name, ts()],
    );
    if (Math.abs(diff) > 1e-9) {
      await r.query(
        `INSERT INTO stock_movements (product_id,qty_change,reason,ref_type,ref_id,note,created_by,created_at)
         VALUES ($1,$2,'verification','verify',$1,$3,$4,$5)`,
        [product.id, diff, String(b.note || 'Physical stock verification'), user.name, ts()],
      );
      await r.query('UPDATE products SET stock_qty = stock_qty + $1, updated_at = $2 WHERE id = $3', [
        diff, ts(), product.id,
      ]);
    }
  });
  return c.json({ ok: true, system_qty: systemQty, counted_qty: counted, diff });
});

app.get('/api/reports/targets', async (c) => {
  const user = await authUser(c);
  need(user, 'admin', 'executive');
  const date = c.req.query('date') || today();
  const rows = await q(
    `SELECT t.*, u.name AS executive_name FROM targets t LEFT JOIN users u ON u.id = t.executive_id
      WHERE t.target_date = $1 ORDER BY t.id`,
    [date],
  );
  const achieved = await q<{ eid: number; s: string }>(
    `SELECT COALESCE(o.executive_id,0) AS eid, COALESCE(SUM(o.total),0) AS s
       FROM orders o WHERE o.status='delivered' AND substr(o.delivered_at,1,10) = $1
      GROUP BY o.executive_id`,
    [date],
  );
  const map: Record<number, number> = {};
  for (const a of achieved) map[Number(a.eid)] = money(a.s);
  return c.json({
    date,
    targets: rows.map((t) => ({
      ...t,
      achieved: t.executive_id === null ? map[0] ?? 0 : map[Number(t.executive_id)] ?? 0,
    })),
    achieved_total: map[0] ?? 0,
  });
});

app.post('/api/reports/targets', async (c) => {
  const user = await authUser(c);
  need(user, 'admin');
  const b = await body(c);
  const date = String(b.target_date ?? today());
  const execId = b.executive_id ?? null;
  await db.query('DELETE FROM targets WHERE target_date = $1 AND COALESCE(executive_id,0) = $2', [date, int(execId)]);
  await db.query(
    'INSERT INTO targets (executive_id,target_date,target_amount,created_by,created_at) VALUES ($1,$2,$3,$4,$5)',
    [execId, date, num(b.target_amount), user.name, ts()],
  );
  return c.json({ ok: true });
});

app.get('/api/reports/loading-sheet', async (c) => {
  const user = await authUser(c);
  need(user, 'admin', 'executive');
  const date = c.req.query('date') ?? '';
  const route = c.req.query('route') ?? '';
  let statuses = String(c.req.query('status') || 'ready,loaded').split(',').map((s) => s.trim()).filter(Boolean);
  if (!statuses.length) statuses = ['ready', 'loaded'];

  const params: unknown[] = [statuses];
  let sql = `SELECT o.*, c.name AS customer_name, c.shop_name, c.phone, c.area, c.route,
                    u.name AS executive_name
               FROM orders o
               JOIN customers c ON c.id = o.customer_id
               LEFT JOIN users u ON u.id = o.executive_id
              WHERE o.status = ANY($1::text[])`;
  if (date) {
    params.push(date);
    sql += ` AND substr(o.created_at,1,10) = $${params.length}`;
  }
  if (route) {
    params.push(route);
    sql += ` AND c.route = $${params.length}`;
  }
  if (user.role === 'executive') {
    params.push(user.id);
    sql += ` AND (o.executive_id = $${params.length} OR o.executive_id IS NULL)`;
  }
  sql += ' ORDER BY c.route, o.id';
  const rows = await q(sql, params);

  const groups: Record<string, Row> = {};
  for (const r of rows) {
    const key = String(r.route || 'No route');
    groups[key] ??= { route: key, orders: [], total_amount: 0, item_totals: {} as Record<string, Row> };
    const g = groups[key];
    const items = await q('SELECT * FROM order_items WHERE order_id = $1', [r.id]);
    g.orders.push({ ...r, items });
    g.total_amount = money(num(g.total_amount) + num(r.total));
    for (const it of items) {
      const t = (g.item_totals[String(it.name)] ??= { name: it.name, unit: it.unit, qty: 0 });
      t.qty = num(t.qty) + num(it.qty);
    }
  }
  const out = Object.keys(groups).sort().map((key) => {
    const g = groups[key];
    g.item_totals = (Object.values(g.item_totals) as Row[]).sort((a, b) => String(a.name).localeCompare(String(b.name)));
    g.order_count = g.orders.length;
    return g;
  });
  const routes = await q<{ route: string }>(
    "SELECT DISTINCT route FROM customers WHERE route IS NOT NULL AND route <> '' ORDER BY route",
  );
  return c.json({
    date: date || today(),
    statuses,
    groups: out,
    order_count: rows.length,
    company: await allSettings(),
    routes: routes.map((r) => r.route),
  });
});

// ---------------------------------------------------------------- dashboard

app.get('/api/dashboard', async (c) => {
  const user = await authUser(c);
  const date = today();
  if (user.role === 'customer') {
    const cid = Number(user.customer_id ?? 0);
    return c.json({
      role: 'customer',
      balance: await customerBalance(cid),
      orders: await q(
        'SELECT id,order_no,status,total,created_at FROM orders WHERE customer_id = $1 ORDER BY id DESC LIMIT 5',
        [cid],
      ),
      offers: await activeOffers(),
      products: Number((await one<{ c: string }>('SELECT COUNT(*) AS c FROM products WHERE active = 1'))?.c ?? 0),
    });
  }
  const counts: Record<string, number> = {};
  for (const row of await q<{ status: string; c: string }>('SELECT status, COUNT(*) AS c FROM orders GROUP BY status')) {
    counts[row.status] = Number(row.c);
  }
  const pending = await one<{ c: string; s: string }>(
    "SELECT COUNT(*) AS c, COALESCE(SUM(amount),0) AS s FROM ledger WHERE status='pending'",
  );
  const low = await q(
    'SELECT id,name,stock_qty,low_stock FROM products WHERE active = 1 AND stock_qty <= low_stock LIMIT 10',
  );

  if (user.role === 'executive') {
    const mySales = await one<{ s: string }>(
      "SELECT COALESCE(SUM(total),0) AS s FROM orders WHERE executive_id=$1 AND status='delivered' AND substr(delivered_at,1,10)=$2",
      [user.id, date],
    );
    const targetRow = await one<{ s: string }>(
      'SELECT COALESCE(SUM(target_amount),0) AS s FROM targets WHERE target_date=$1 AND (executive_id=$2 OR executive_id IS NULL)',
      [date, user.id],
    );
    return c.json({
      role: 'executive',
      status_counts: counts,
      my_sales_today: money(mySales?.s),
      target_today: money(targetRow?.s),
      pending_payments: { count: Number(pending?.c ?? 0), amount: money(pending?.s) },
      low_stock: low,
    });
  }

  const salesToday = await one<{ s: string }>(
    "SELECT COALESCE(SUM(total),0) AS s FROM orders WHERE status='delivered' AND substr(delivered_at,1,10)=$1",
    [date],
  );
  const collectionsToday = await one<{ s: string }>(
    "SELECT COALESCE(SUM(amount),0) AS s FROM ledger WHERE type='payment' AND status='approved' AND substr(approved_at,1,10)=$1",
    [date],
  );
  let outstanding = 0;
  for (const row of await q<{ id: number }>('SELECT id FROM customers WHERE active = 1')) {
    outstanding += (await customerBalance(Number(row.id))).balance;
  }
  const targetRow = await one<{ s: string }>('SELECT COALESCE(SUM(target_amount),0) AS s FROM targets WHERE target_date=$1', [date]);
  const sales = num(salesToday?.s);
  const target = num(targetRow?.s);
  const recent = await q(
    `SELECT o.id,o.order_no,o.status,o.total,c.name AS customer_name
       FROM orders o JOIN customers c ON c.id = o.customer_id ORDER BY o.id DESC LIMIT 8`,
  );
  return c.json({
    role: 'admin',
    status_counts: counts,
    sales_today: money(sales),
    collections_today: money(collectionsToday?.s),
    target_today: money(target),
    target_pct: target ? Math.round((sales / target) * 1000) / 10 : 0,
    pending_payments: { count: Number(pending?.c ?? 0), amount: money(pending?.s) },
    outstanding_total: money(outstanding),
    low_stock: low,
    recent_orders: recent,
    exec_tracking: await trackingOverview(),
  });
});


app.post('/api/me/photo', async (c) => {
  const user = await authUser(c);
  const b = await body(c);
  const photo = String(b.photo_url ?? '').trim();
  if (photo.length < 20) throw new HttpError(400, 'Photo data khali hai');
  if (photo.length > 900000) throw new HttpError(400, 'Photo bahut badi hai (compress karein)');
  await db.query('UPDATE users SET photo_url = $1 WHERE id = $2', [photo, user.id]);
  return c.json({ ok: true, photo_url: photo });
});

// ---------------------------------------------------------------- field ops (duty, GPS, beats)

app.post('/api/exec/duty', async (c) => {
  const user = await authUser(c);
  need(user, 'executive');
  const b = await body(c);
  if (String(b.action ?? 'start') === 'stop') return c.json(await stopDuty(Number(user.id)));
  const row = await startDuty(Number(user.id));
  return c.json({ ok: true, duty: row });
});

app.get('/api/exec/duty', async (c) => {
  const user = await authUser(c);
  need(user, 'executive', 'admin');
  const execId = user.role === 'executive' ? Number(user.id) : int(c.req.query('executive_id'));
  if (!execId) throw new HttpError(400, 'executive_id zaroori hai');
  return c.json(await dutySummary(execId));
});

app.post('/api/exec/location', async (c) => {
  const user = await authUser(c);
  need(user, 'executive');
  const b = await body(c);
  const row = await addPing(Number(user.id), b);
  return c.json({ ok: true, ping: row });
});

app.get('/api/exec/locations', async (c) => {
  const user = await authUser(c);
  need(user, 'admin', 'executive');
  const execId = user.role === 'executive' ? Number(user.id) : int(c.req.query('executive_id'));
  if (!execId) throw new HttpError(400, 'executive_id zaroori hai');
  return c.json(await todayPings(execId, c.req.query('date') ?? ''));
});

app.get('/api/exec/tracking', async (c) => {
  const user = await authUser(c);
  need(user, 'admin');
  return c.json(await trackingOverview());
});

app.get('/api/beats', async (c) => {
  await authUser(c);
  return c.json(await listBeats(c.req.query('active') === '1'));
});

app.post('/api/beats', async (c) => {
  const user = await authUser(c);
  need(user, 'admin');
  const b = await body(c);
  if (!String(b.name ?? '').trim()) throw new HttpError(400, 'Beat ka naam zaroori hai');
  const row = await one(
    `INSERT INTO beats (name,area,route,day_of_week,note,active,created_at)
     VALUES ($1,$2,$3,$4,$5,1,$6) RETURNING *`,
    [String(b.name).trim(), b.area ?? '', b.route ?? '', b.day_of_week ?? 'all', b.note ?? '', ts()],
  );
  return c.json(row);
});

app.patch('/api/beats/:id', async (c) => {
  const user = await authUser(c);
  need(user, 'admin');
  const id = int(c.req.param('id'));
  const allowed = ['name', 'area', 'route', 'day_of_week', 'note', 'active'];
  const b = await body(c);
  const sets: string[] = [];
  const params: unknown[] = [];
  for (const [k, v] of Object.entries(b)) {
    if (!allowed.includes(k)) continue;
    params.push(v);
    sets.push(`${k} = $${params.length}`);
  }
  if (!sets.length) throw new HttpError(400, 'Kuch bhi update karne ko nahi mila');
  params.push(id);
  await db.query(`UPDATE beats SET ${sets.join(', ')} WHERE id = $${params.length}`, params);
  return c.json(await one('SELECT * FROM beats WHERE id = $1', [id]));
});

app.delete('/api/beats/:id', async (c) => {
  const user = await authUser(c);
  need(user, 'admin');
  await db.query('UPDATE beats SET active = 0 WHERE id = $1', [int(c.req.param('id'))]);
  return c.json({ ok: true });
});

app.get('/api/beats/:id/customers', async (c) => {
  await authUser(c);
  return c.json(await beatCustomers(int(c.req.param('id'))));
});

app.get('/api/exec/beat', async (c) => {
  const user = await authUser(c);
  need(user, 'executive', 'admin');
  const execId = user.role === 'executive' ? Number(user.id) : int(c.req.query('executive_id'));
  return c.json({ beat: execId ? await currentBeatVisit(execId) : null });
});

app.post('/api/exec/beat', async (c) => {
  const user = await authUser(c);
  need(user, 'executive');
  const b = await body(c);
  const beatId = int(b.beat_id);
  if (!beatId) throw new HttpError(400, 'beat_id zaroori hai');
  return c.json({ ok: true, beat: await startBeatVisit(Number(user.id), beatId) });
});

app.post('/api/exec/beat/close', async (c) => {
  const user = await authUser(c);
  need(user, 'executive');
  return c.json(await closeBeatVisit(Number(user.id)));
});

app.get('/api/reports/beat-visits', async (c) => {
  const user = await authUser(c);
  need(user, 'admin');
  return c.json(await beatVisitsToday());
});


// ---------------------------------------------------------------- product approvals (exec -> admin)

app.delete('/api/products/:pid', async (c) => {
  const user = await authUser(c);
  need(user, 'admin', 'executive');
  const pid = int(c.req.param('pid'));
  const prod = await one('SELECT * FROM products WHERE id = $1', [pid]);
  if (!prod) throw new HttpError(404, 'Product nahi mila');
  if (user.role === 'executive') {
    const pending = await one(
      "SELECT 1 AS x FROM product_requests WHERE action='delete' AND product_id=$1 AND status='pending'",
      [pid],
    );
    if (pending) throw new HttpError(400, 'Is product ka delete request pehle se pending hai');
    const req = await one(
      `INSERT INTO product_requests (action, product_id, product_name, requested_by, requested_by_name, reason, status, created_at)
       VALUES ('delete',$1,$2,$3,$4,$5,'pending',$6) RETURNING *`,
      [pid, prod.name, user.id, user.name, String((await body(c)).reason ?? ''), ts()],
    );
    return c.json({ pending: true, request: req });
  }
  await db.query('UPDATE products SET active = 0, deleted_at = $1, deleted_by = $2 WHERE id = $3',
    [ts(), user.name, pid]);
  return c.json({ ok: true });
});

app.get('/api/product-requests', async (c) => {
  const user = await authUser(c);
  need(user, 'admin', 'executive');
  const status = c.req.query('status') ?? '';
  const params: unknown[] = [];
  let sql = 'SELECT * FROM product_requests';
  const where: string[] = [];
  if (status) {
    params.push(status);
    where.push(`status = $${params.length}`);
  }
  if (user.role === 'executive') {
    params.push(user.id);
    where.push(`requested_by = $${params.length}`);
  }
  if (where.length) sql += ` WHERE ${where.join(' AND ')}`;
  sql += ' ORDER BY id DESC LIMIT 200';
  return c.json(await q(sql, params));
});

app.post('/api/product-requests/:id/approve', async (c) => {
  const user = await authUser(c);
  need(user, 'admin');
  const id = int(c.req.param('id'));
  const req = await one('SELECT * FROM product_requests WHERE id = $1', [id]);
  if (!req) throw new HttpError(404, 'Request nahi mili');
  if (req.status !== 'pending') throw new HttpError(400, 'Ye request pehle hi decide ho chuki hai');
  const stamp = ts();
  if (req.action === 'add') {
    const b = JSON.parse(String(req.payload ?? '{}'));
    const sku = String(b.sku ?? '').trim().toUpperCase();
    if (await one('SELECT 1 AS x FROM products WHERE sku = $1', [sku])) {
      throw new HttpError(400, 'Ye SKU pehle se hai — request reject karein');
    }
    const created = await one(
      `INSERT INTO products (sku,name,category,brand,unit,mrp,price,purchase_rate,stock_qty,low_stock,hsn,gst_rate,active,created_at,updated_at,image_url)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,1,$13,$13,$14) RETURNING *`,
      [sku, String(b.name ?? '').trim(), String(b.category ?? '').trim(), b.brand ?? 'RGT', String(b.unit ?? ''),
        num(b.mrp), num(b.price), num(b.purchase_rate), num(b.stock_qty), num(b.low_stock) || 10,
        b.hsn ?? '', b.gst_rate === undefined ? 5 : num(b.gst_rate), stamp, b.image_url ?? null],
    );
    if (num(b.stock_qty) > 0) {
      await db.query(
        `INSERT INTO stock_movements (product_id,qty_change,reason,ref_type,ref_id,note,created_by,created_at)
         VALUES ($1,$2,'purchase','product',$1,'Opening stock',$3,$4)`,
        [created!.id, num(b.stock_qty), user.name, stamp],
      );
    }
  } else {
    await db.query('UPDATE products SET active = 0, deleted_at = $1, deleted_by = $2 WHERE id = $3',
      [stamp, user.name, req.product_id]);
  }
  await db.query(
    "UPDATE product_requests SET status='approved', decided_by=$1, decided_at=$2, decision_note=$3 WHERE id=$4",
    [user.name, stamp, String((await body(c)).note ?? ''), id],
  );
  return c.json({ ok: true });
});

app.post('/api/product-requests/:id/reject', async (c) => {
  const user = await authUser(c);
  need(user, 'admin');
  const id = int(c.req.param('id'));
  const req = await one('SELECT * FROM product_requests WHERE id = $1', [id]);
  if (!req) throw new HttpError(404, 'Request nahi mili');
  if (req.status !== 'pending') throw new HttpError(400, 'Ye request pehle hi decide ho chuki hai');
  await db.query(
    "UPDATE product_requests SET status='rejected', decided_by=$1, decided_at=$2, decision_note=$3 WHERE id=$4",
    [user.name, ts(), String((await body(c)).note ?? ''), id],
  );
  return c.json({ ok: true });
});

app.get('/api/archive/products', async (c) => {
  const user = await authUser(c);
  need(user, 'admin');
  return c.json(await q(
    `SELECT id, sku, name, category, unit, price, stock_qty, image_url, deleted_at, deleted_by
       FROM products WHERE active = 0 ORDER BY deleted_at DESC NULLS LAST, id DESC`,
  ));
});

app.post('/api/products/:pid/restore', async (c) => {
  const user = await authUser(c);
  need(user, 'admin');
  await db.query('UPDATE products SET active = 1, deleted_at = NULL, deleted_by = NULL WHERE id = $1',
    [int(c.req.param('pid'))]);
  return c.json({ ok: true });
});

// ---------------------------------------------------------------- delete / archive / restore

async function softDeleteCustomer(cid: number, byUser: string) {
  const stamp = ts();
  await db.query(
    'UPDATE customers SET active = 0, deleted_at = $1, deleted_by = $2 WHERE id = $3',
    [stamp, byUser, cid],
  );
  await db.query(
    "UPDATE users SET active = 0, deleted_at = $1, deleted_by = $2 WHERE customer_id = $3",
    [stamp, byUser, cid],
  );
}

async function softDeleteUser(uid: number, byUser: string) {
  await db.query(
    'UPDATE users SET active = 0, deleted_at = $1, deleted_by = $2 WHERE id = $3',
    [ts(), byUser, uid],
  );
}

app.post('/api/deletion-requests', async (c) => {
  const user = await authUser(c);
  need(user, 'admin', 'executive');
  const b = await body(c);
  const type = String(b.entity_type ?? 'customer');
  const id = int(b.entity_id);
  if (!id) throw new HttpError(400, 'entity_id zaroori hai');
  if (type === 'executive' && user.role !== 'admin') {
    throw new HttpError(403, 'Executive ko hatane ka adhikaar sirf admin ke paas hai');
  }
  const table = type === 'executive' ? 'users' : 'customers';
  const row = await one(`SELECT * FROM ${table} WHERE id = $1`, [id]);
  if (!row) throw new HttpError(404, 'Record nahi mila');
  const name = type === 'executive' ? row.name : (row.shop_name || row.name);
  const existing = await one(
    "SELECT * FROM deletion_requests WHERE entity_type = $1 AND entity_id = $2 AND status = 'pending'",
    [type, id],
  );
  if (existing) throw new HttpError(400, 'Iske liye pehle se ek request pending hai');
  const created = await one(
    `INSERT INTO deletion_requests (entity_type, entity_id, entity_name, requested_by, requested_by_name,
                                    reason, status, created_at)
     VALUES ($1,$2,$3,$4,$5,$6,'pending',$7) RETURNING *`,
    [type, id, name, user.id, user.name, String(b.reason ?? ''), ts()],
  );
  return c.json(created);
});

app.get('/api/deletion-requests', async (c) => {
  const user = await authUser(c);
  need(user, 'admin', 'executive');
  const status = c.req.query('status') ?? '';
  const params: unknown[] = [];
  let sql = 'SELECT * FROM deletion_requests';
  const where: string[] = [];
  if (status) {
    params.push(status);
    where.push(`status = $${params.length}`);
  }
  if (user.role === 'executive') {
    params.push(user.id);
    where.push(`requested_by = $${params.length}`);
  }
  if (where.length) sql += ` WHERE ${where.join(' AND ')}`;
  sql += ' ORDER BY id DESC LIMIT 200';
  return c.json(await q(sql, params));
});

app.post('/api/deletion-requests/:id/approve', async (c) => {
  const user = await authUser(c);
  need(user, 'admin');
  const id = int(c.req.param('id'));
  const req = await one('SELECT * FROM deletion_requests WHERE id = $1', [id]);
  if (!req) throw new HttpError(404, 'Request nahi mili');
  if (req.status !== 'pending') throw new HttpError(400, 'Ye request pehle hi decide ho chuki hai');
  if (req.entity_type === 'executive') {
    await softDeleteUser(Number(req.entity_id), user.name);
  } else {
    await softDeleteCustomer(Number(req.entity_id), user.name);
  }
  await db.query(
    "UPDATE deletion_requests SET status='approved', decided_by=$1, decided_at=$2, decision_note=$3 WHERE id=$4",
    [user.name, ts(), String((await body(c)).note ?? ''), id],
  );
  return c.json({ ok: true });
});

app.post('/api/deletion-requests/:id/reject', async (c) => {
  const user = await authUser(c);
  need(user, 'admin');
  const id = int(c.req.param('id'));
  const req = await one('SELECT * FROM deletion_requests WHERE id = $1', [id]);
  if (!req) throw new HttpError(404, 'Request nahi mili');
  if (req.status !== 'pending') throw new HttpError(400, 'Ye request pehle hi decide ho chuki hai');
  const b = await body(c);
  await db.query(
    "UPDATE deletion_requests SET status='rejected', decided_by=$1, decided_at=$2, decision_note=$3 WHERE id=$4",
    [user.name, ts(), String(b.note ?? ''), id],
  );
  return c.json({ ok: true });
});

// admin direct delete (bina request)
app.delete('/api/customers/:cid', async (c) => {
  const user = await authUser(c);
  need(user, 'admin');
  const cid = int(c.req.param('cid'));
  await softDeleteCustomer(cid, user.name);
  return c.json({ ok: true });
});

app.delete('/api/users/:uid', async (c) => {
  const user = await authUser(c);
  need(user, 'admin');
  const uid = int(c.req.param('uid'));
  if (uid === Number(user.id)) throw new HttpError(400, 'Apna hi account delete nahi kar sakte');
  await softDeleteUser(uid, user.name);
  return c.json({ ok: true });
});

app.post('/api/customers/:cid/restore', async (c) => {
  const user = await authUser(c);
  need(user, 'admin');
  const cid = int(c.req.param('cid'));
  await db.query('UPDATE customers SET active = 1, deleted_at = NULL, deleted_by = NULL WHERE id = $1', [cid]);
  await db.query('UPDATE users SET active = 1, deleted_at = NULL, deleted_by = NULL WHERE customer_id = $1', [cid]);
  return c.json({ ok: true });
});

app.post('/api/users/:uid/restore', async (c) => {
  const user = await authUser(c);
  need(user, 'admin');
  const uid = int(c.req.param('uid'));
  const b = await body(c);
  const password = String(b.password ?? '').trim();
  if (password.length < 6) throw new HttpError(400, 'Naya password kam se kam 6 character ka ho');
  await db.query(
    'UPDATE users SET active = 1, deleted_at = NULL, deleted_by = NULL, password_hash = $1 WHERE id = $2',
    [hashPassword(password), uid],
  );
  return c.json({ ok: true });
});

app.get('/api/archive/customers', async (c) => {
  const user = await authUser(c);
  need(user, 'admin');
  return c.json(
    await q(
      `SELECT c.*,
              (SELECT count(*) FROM orders o WHERE o.customer_id = c.id) AS order_count,
              (SELECT coalesce(sum(l.amount),0) FROM ledger l
                WHERE l.customer_id = c.id AND l.direction='debit' AND l.status='approved') AS total_sale
         FROM customers c WHERE c.active = 0 ORDER BY c.deleted_at DESC NULLS LAST, c.id DESC`,
    ),
  );
});

app.get('/api/archive/users', async (c) => {
  const user = await authUser(c);
  need(user, 'admin');
  return c.json(
    await q(
      `SELECT id, role, name, username, phone, active, deleted_at, deleted_by, created_at
         FROM users WHERE active = 0 AND role IN ('executive','customer')
        ORDER BY deleted_at DESC NULLS LAST, id DESC`,
    ),
  );
});

// ---------------------------------------------------------------- settings / users / notifications

app.get('/api/settings', async (c) => {
  const user = await authUser(c);
  need(user, 'admin', 'executive');
  return c.json({ ...(await allSettings()), whatsapp_ready: providerReady() });
});

app.patch('/api/settings', async (c) => {
  const user = await authUser(c);
  need(user, 'admin');
  const b = await body(c);
  for (const [k, v] of Object.entries(b)) {
    if (k in DEFAULT_SETTINGS) await setSetting(k, v ?? '');
  }
  return c.json(await allSettings());
});

app.get('/api/users', async (c) => {
  const user = await authUser(c);
  need(user, 'admin');
  return c.json(await q(
    'SELECT id,role,name,username,phone,customer_id,active,created_at FROM users WHERE active = 1 ORDER BY role,name',
  ));
});

app.post('/api/users', async (c) => {
  const user = await authUser(c);
  need(user, 'admin');
  const b = await body(c);
  const role = String(b.role ?? '');
  if (role === 'customer') throw new HttpError(400, 'Customer account /customers se banayein');
  if (!['admin', 'executive'].includes(role)) throw new HttpError(400, 'Role galat hai');
  if (!b.username || !b.password) throw new HttpError(400, 'username aur password zaroori hai');
  const username = String(b.username).toLowerCase();
  if (await one('SELECT 1 AS x FROM users WHERE lower(username) = $1', [username])) {
    throw new HttpError(400, 'Ye username pehle se hai');
  }
  const created = await one<{ id: number }>(
    `INSERT INTO users (role,name,username,phone,password_hash,active,created_at)
     VALUES ($1,$2,$3,$4,$5,1,$6) RETURNING id`,
    [role, b.name ?? '', username, b.phone ?? '', hashPassword(String(b.password)), ts()],
  );
  return c.json({ ok: true, id: created?.id });
});

app.patch('/api/users/:uid', async (c) => {
  const user = await authUser(c);
  need(user, 'admin');
  const uid = int(c.req.param('uid'));
  const b = await body(c);
  const sets: string[] = [];
  const params: unknown[] = [];
  if ('active' in b) {
    params.push(b.active ? 1 : 0);
    sets.push(`active = $${params.length}`);
  }
  if ('name' in b) {
    params.push(b.name);
    sets.push(`name = $${params.length}`);
  }
  if (b.password) {
    params.push(hashPassword(String(b.password)));
    sets.push(`password_hash = $${params.length}`);
  }
  if (!sets.length) throw new HttpError(400, 'Kuch bhi update karne ko nahi mila');
  params.push(uid);
  await db.query(`UPDATE users SET ${sets.join(', ')} WHERE id = $${params.length}`, params);
  return c.json({ ok: true });
});

app.get('/api/notifications', async (c) => {
  const user = await authUser(c);
  const params: unknown[] = [];
  let sql = `SELECT n.*, c.shop_name, c.name AS customer_name, o.order_no
               FROM notifications n
               LEFT JOIN customers c ON c.id = n.customer_id
               LEFT JOIN orders o ON o.id = n.order_id
              WHERE 1=1`;
  if (user.role === 'customer') {
    params.push(user.customer_id);
    sql += ` AND n.customer_id = $${params.length}`;
  }
  if (int(c.req.query('order_id'))) {
    params.push(int(c.req.query('order_id')));
    sql += ` AND n.order_id = $${params.length}`;
  }
  params.push(int(c.req.query('limit')) || 100);
  sql += ` ORDER BY n.id DESC LIMIT $${params.length}`;
  return c.json(await q(sql, params));
});

export { HttpError };
