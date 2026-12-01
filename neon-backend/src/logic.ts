import { db, one, q, type Runner, type Row } from './db.js';
import { money, round2, ts, today, financialYear, num } from './util.js';

export const FLOW = ['placed', 'confirmed', 'ready', 'loaded', 'delivered'] as const;

export const NEXT_ALLOWED: Record<string, string[]> = {
  placed: ['confirmed', 'cancelled'],
  confirmed: ['ready', 'cancelled'],
  ready: ['loaded', 'cancelled'],
  loaded: ['delivered', 'cancelled'],
  delivered: [],
  cancelled: [],
};

export const STATUS_LABEL: Record<string, string> = {
  placed: 'Order mila',
  confirmed: 'Customer se confirm',
  ready: 'Order ready',
  loaded: 'Vehicle me load',
  delivered: 'Delivered',
  cancelled: 'Cancel',
};

export const OPEN_STATUSES = ['placed', 'confirmed', 'ready', 'loaded'];

// ------------------------------------------------------------- settings

export const DEFAULT_SETTINGS: Record<string, string> = {
  company_name: 'RGT Consumer Products (OPC) Pvt Ltd',
  brand_name: 'RGT The Smart Choice',
  gstin: '',
  pan: '',
  address: '',
  state: 'Delhi',
  phone: '',
  email: '',
  invoice_prefix: 'RGT',
  invoice_next: '1',
  bank_name: '',
  bank_account: '',
  bank_ifsc: '',
  upi_id: '',
  terms: 'Goods ek baar bikne ke baad wapas nahi honge. Payment 15 din me karein.',
  whatsapp_number: '',
};

export async function allSettings(r: Runner = db): Promise<Record<string, string>> {
  const data: Record<string, string> = { ...DEFAULT_SETTINGS };
  for (const row of await r.query<{ key: string; value: string }>('SELECT key,value FROM settings')) {
    data[row.key] = row.value;
  }
  return data;
}

export async function getSetting(key: string, r: Runner = db): Promise<string> {
  const row = await one<{ value: string }>('SELECT value FROM settings WHERE key = $1', [key]);
  return row?.value ?? DEFAULT_SETTINGS[key] ?? '';
}

export async function setSetting(key: string, value: unknown, r: Runner = db): Promise<void> {
  await r.query(
    `INSERT INTO settings (key,value) VALUES ($1,$2)
     ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value`,
    [key, String(value ?? '')],
  );
}

// ------------------------------------------------------------- offers

export type Offer = Row & {
  id: number;
  title: string;
  type: string;
  value: string | number;
  min_order_value: string | number;
  category: string | null;
  product_id: number | null;
};

export async function activeOffers(r: Runner = db): Promise<Offer[]> {
  const d = today();
  return r.query<Offer>(
    `SELECT * FROM offers
      WHERE active = 1
        AND (start_date IS NULL OR start_date = '' OR start_date <= $1)
        AND (end_date IS NULL OR end_date = '' OR end_date >= $2)
      ORDER BY id`,
    [d, d],
  );
}

export interface OrderLine {
  product_id: number;
  category: string;
  qty: number;
  price: number;
  line_total: number;
  gst_rate?: number;
}

export interface AppliedOffer {
  id: number;
  title: string;
  type: string;
  amount: number;
}

export function applyOffers(
  items: OrderLine[],
  offers: Offer[],
): { subtotal: number; discount: number; applied: AppliedOffer[] } {
  const subtotal = money(items.reduce((a, i) => a + i.line_total, 0));
  const applied: AppliedOffer[] = [];

  for (const off of offers) {
    if (subtotal < num(off.min_order_value)) continue;
    let amount = 0;
    if (off.type === 'product_percent' && off.product_id) {
      const base = items.filter((i) => i.product_id === Number(off.product_id)).reduce((a, i) => a + i.line_total, 0);
      amount = (base * num(off.value)) / 100;
    } else if (off.type === 'category_percent' && off.category) {
      const base = items.filter((i) => i.category === off.category).reduce((a, i) => a + i.line_total, 0);
      amount = (base * num(off.value)) / 100;
    }
    if (amount > 0) applied.push({ id: off.id, title: off.title, type: off.type, amount: money(amount) });
  }

  let best: AppliedOffer | null = null;
  for (const off of offers) {
    if (subtotal < num(off.min_order_value)) continue;
    let amount = 0;
    if (off.type === 'percent') amount = (subtotal * num(off.value)) / 100;
    else if (off.type === 'flat') amount = num(off.value);
    if (amount > 0 && (!best || amount > best.amount)) {
      best = { id: off.id, title: off.title, type: off.type, amount: money(amount) };
    }
  }
  if (best) applied.push(best);

  const raw = applied.reduce((a, o) => a + o.amount, 0);
  const discount = money(Math.min(raw, subtotal));
  if (raw > 0 && discount < raw) {
    const factor = discount / raw;
    for (const a of applied) a.amount = money(a.amount * factor);
  }
  return { subtotal, discount, applied };
}

// ------------------------------------------------------------- stock

export async function reservedMap(r: Runner = db, productIds?: number[]): Promise<Record<number, number>> {
  const params: unknown[] = [];
  let sql = `SELECT oi.product_id, SUM(oi.qty) AS qty
               FROM order_items oi JOIN orders o ON o.id = oi.order_id
              WHERE o.status IN ('placed','confirmed','ready','loaded')`;
  if (productIds && productIds.length) {
    params.push(productIds);
    sql += ` AND oi.product_id = ANY($1::int[])`;
  }
  sql += ' GROUP BY oi.product_id';
  const rows = await r.query<{ product_id: number; qty: string }>(sql, params);
  const out: Record<number, number> = {};
  for (const row of rows) out[Number(row.product_id)] = num(row.qty);
  return out;
}

export async function moveStock(
  r: Runner,
  productId: number,
  qtyChange: number,
  reason: string,
  refType: string | null = null,
  refId: number | null = null,
  note = '',
  user = 'system',
): Promise<void> {
  await r.query(
    `INSERT INTO stock_movements (product_id,qty_change,reason,ref_type,ref_id,note,created_by,created_at)
     VALUES ($1,$2,$3,$4,$5,$6,$7,$8)`,
    [productId, qtyChange, reason, refType, refId, note, user, ts()],
  );
  await r.query('UPDATE products SET stock_qty = stock_qty + $1, updated_at = $2 WHERE id = $3', [
    qtyChange,
    ts(),
    productId,
  ]);
}

// ------------------------------------------------------------- customer account

export interface Balance {
  opening: number;
  total_sale: number;
  total_paid: number;
  balance: number;
  pending_debit: number;
  pending_credit: number;
  pending_net: number;
}

export async function customerBalance(customerId: number, r: Runner = db): Promise<Balance> {
  const cust = await one<{ opening_balance: string }>('SELECT opening_balance FROM customers WHERE id = $1', [customerId]);
  const opening = num(cust?.opening_balance);
  const rows = await r.query<{ direction: string; amount: string; status: string }>(
    'SELECT direction, amount, status FROM ledger WHERE customer_id = $1',
    [customerId],
  );
  let debit = 0, credit = 0, pendingDebit = 0, pendingCredit = 0;
  for (const row of rows) {
    const amt = num(row.amount);
    if (row.status === 'approved') {
      if (row.direction === 'debit') debit += amt;
      else credit += amt;
    } else if (row.status === 'pending') {
      if (row.direction === 'debit') pendingDebit += amt;
      else pendingCredit += amt;
    }
  }
  return {
    opening: money(opening),
    total_sale: money(debit),
    total_paid: money(credit),
    balance: money(opening + debit - credit),
    pending_debit: money(pendingDebit),
    pending_credit: money(pendingCredit),
    pending_net: money(pendingDebit - pendingCredit),
  };
}

export async function addLedger(
  r: Runner,
  customerId: number,
  direction: 'debit' | 'credit',
  amount: number,
  type = 'adjustment',
  mode = 'na',
  note = '',
  orderId: number | null = null,
  status: 'approved' | 'pending' = 'approved',
  user = 'system',
): Promise<number> {
  const row = await one<{ id: number }>(
    `INSERT INTO ledger (customer_id,order_id,type,direction,amount,mode,note,status,created_by,created_at,approved_by,approved_at)
     VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12) RETURNING id`,
    [
      customerId, orderId, type, direction, money(amount), mode, note, status, user, ts(),
      status === 'approved' ? user : null, status === 'approved' ? ts() : null,
    ],
  );
  return Number(row?.id ?? 0);
}

// ------------------------------------------------------------- GST

export async function nextInvoiceNo(r: Runner = db): Promise<string> {
  const prefix = (await getSetting('invoice_prefix', r)) || 'RGT';
  const seq = Math.trunc(num(await getSetting('invoice_next', r) || 1));
  await setSetting('invoice_next', seq + 1, r);
  return `${prefix}/${financialYear()}/${String(seq).padStart(4, '0')}`;
}

export interface TaxLine {
  taxable: number;
  tax: number;
  rate: number;
}

export interface TaxBreakup {
  lines: TaxLine[];
  taxable_value: number;
  tax_total: number;
  cgst: number;
  sgst: number;
  igst: number;
  intra_state: boolean;
}

export async function computeTax(
  items: OrderLine[],
  subtotal: number,
  totalDiscount: number,
  customerState: string | null,
  r: Runner = db,
): Promise<TaxBreakup> {
  const company = (await getSetting('state', r) || 'Delhi').trim().toLowerCase();
  const buyer = (customerState || company).trim().toLowerCase();
  const intra = company === buyer;
  const ratio = subtotal ? 1 - totalDiscount / subtotal : 1;
  const lines: TaxLine[] = [];
  let taxableTotal = 0;
  let taxTotal = 0;
  for (const it of items) {
    const net = it.line_total * ratio;
    const rate = num(it.gst_rate);
    const taxable = rate ? net / (1 + rate / 100) : net;
    const tax = net - taxable;
    lines.push({ taxable: money(taxable), tax: money(tax), rate });
    taxableTotal += taxable;
    taxTotal += tax;
  }
  return {
    lines,
    taxable_value: money(taxableTotal),
    tax_total: money(taxTotal),
    cgst: intra ? money(taxTotal / 2) : 0,
    sgst: intra ? money(taxTotal / 2) : 0,
    igst: intra ? 0 : money(taxTotal),
    intra_state: intra,
  };
}

// ------------------------------------------------------------- orders

export async function nextOrderNo(r: Runner = db): Promise<string> {
  const prefix = `RGT-${ts().slice(2, 10).replace(/-/g, '')}`;
  const row = await one<{ c: string }>('SELECT COUNT(*) AS c FROM orders WHERE order_no LIKE $1', [`${prefix}%`]);
  const n = Number(row?.c ?? 0) + 1;
  return `${prefix}-${String(n).padStart(4, '0')}`;
}

export async function orderWithItems(orderId: number, r: Runner = db): Promise<Row | null> {
  const o = await one(
    `SELECT o.*, c.name AS customer_name, c.shop_name, c.phone, c.area, c.route,
            u.name AS executive_name
       FROM orders o
       JOIN customers c ON c.id = o.customer_id
       LEFT JOIN users u ON u.id = o.executive_id
      WHERE o.id = $1`,
    [orderId],
    r,
  );
  if (!o) return null;
  const items = await r.query('SELECT * FROM order_items WHERE order_id = $1', [orderId]);
  const payments = await r.query(
    "SELECT * FROM ledger WHERE order_id = $1 AND type = 'payment' ORDER BY id DESC",
    [orderId],
  );
  const paid = money(payments.filter((p) => p.status === 'approved').reduce((a, p) => a + num(p.amount), 0));
  const total = num(o.total);
  return {
    ...o,
    items,
    payments,
    status_label: STATUS_LABEL[String(o.status)] ?? o.status,
    next_allowed: NEXT_ALLOWED[String(o.status)] ?? [],
    paid,
    due: money(Math.max(total - paid, 0)),
    offers: o.offers_json ? JSON.parse(String(o.offers_json)) : [],
  };
}

export async function setStatus(
  r: Runner,
  order: Row,
  newStatus: string,
  user = 'system',
  note = '',
): Promise<Row | null> {
  const allowed = NEXT_ALLOWED[String(order.status)] ?? [];
  if (!allowed.includes(newStatus)) {
    throw new Error(`'${order.status}' se '${newStatus}' allowed nahi hai`);
  }
  const stamp = ts();
  const field = { confirmed: 'confirmed_at', ready: 'ready_at', loaded: 'loaded_at', delivered: 'delivered_at' }[newStatus];
  const sets = ['status = $1', 'updated_at = $2', 'updated_by = $3'];
  const params: unknown[] = [newStatus, stamp, user];
  if (field) {
    params.push(stamp);
    sets.push(`${field} = $${params.length}`);
  }
  if (newStatus === 'cancelled') {
    params.push(note || 'Cancelled');
    sets.push(`cancel_reason = $${params.length}`);
  }
  params.push(order.id);
  await r.query(`UPDATE orders SET ${sets.join(', ')} WHERE id = $${params.length}`, params);

  if (newStatus === 'delivered') {
    const items = await r.query<{ product_id: number; qty: string }>(
      'SELECT product_id, qty FROM order_items WHERE order_id = $1',
      [order.id],
    );
    for (const it of items) {
      await moveStock(r, Number(it.product_id), -num(it.qty), 'sale', 'order', Number(order.id),
        `Sale ${order.order_no}`, user);
    }
    const exists = await one("SELECT 1 AS x FROM ledger WHERE order_id = $1 AND type = 'sale'", [order.id]);
    if (!exists) {
      await addLedger(r, Number(order.customer_id), 'debit', num(order.total), 'sale', 'na',
        `Sale bill ${order.order_no}`, Number(order.id), 'approved', user);
    }
    if (!order.invoice_no) {
      const inv = await nextInvoiceNo(r);
      await r.query('UPDATE orders SET invoice_no = $1, invoice_date = $2 WHERE id = $3', [
        inv,
        today(),
        order.id,
      ]);
    }
  }
  return orderWithItems(Number(order.id), r);
}

export async function updateStockAndProduct(
  r: Runner,
  productId: number,
  qtyChange: number,
  reason: string,
  user: string,
  note = '',
): Promise<void> {
  await moveStock(r, productId, qtyChange, reason, 'manual', productId, note, user);
}

export async function productReservedMap(): Promise<Record<number, number>> {
  return reservedMap(db);
}

export { q };
