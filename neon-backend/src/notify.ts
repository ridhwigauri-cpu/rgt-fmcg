import { db, type Runner, type Row } from './db.js';
import { money, ts } from './util.js';

const API_VERSION = process.env.WHATSAPP_API_VERSION ?? 'v19.0';

export const TEMPLATES: Record<string, string> = {
  placed: 'Namaste {shop}!\nAapka order {order_no} mil gaya hai.\nAmount: {total}\nHum jaldi call karke confirm karenge.\n\n— RGT The Smart Choice',
  confirmed: 'Namaste {shop}!\nOrder {order_no} confirm ho gaya hai.\nAmount: {total}\nDelivery jaldi hogi.\n\n— RGT The Smart Choice',
  ready: 'Namaste {shop}!\nAapka order {order_no} pack ho gaya hai aur vehicle me load hone ke liye ready hai.\nAmount: {total}\n\n— RGT The Smart Choice',
  loaded: 'Namaste {shop}!\nOrder {order_no} delivery ke liye nikal gaya hai. Aaj hi pahunch jayega.\nAmount: {total}\n\n— RGT The Smart Choice',
  delivered: 'Namaste {shop}!\nOrder {order_no} delivered ho gaya.\nBill: {total}\nInvoice: {invoice_no}\n\nDhanyavaad — RGT The Smart Choice',
  payment: 'Namaste {shop}!\nAapka payment {amount} mil gaya ({mode}).\nBaki: {balance}\n\nDhanyavaad — RGT The Smart Choice',
  due: 'Namaste {shop}!\nAapke khate me baki: {balance}\nKripya payment karein.\n\n— RGT The Smart Choice',
  custom: '{message}',
};

export function buildMessage(
  template: string,
  order: Row | null,
  customer: Row | null,
  extra: Record<string, unknown> = {},
): string {
  const text = TEMPLATES[template] ?? TEMPLATES.custom;
  const values: Record<string, string> = {
    shop: String(customer?.shop_name || customer?.name || 'ji'),
    order_no: String(order?.order_no ?? ''),
    total: '₹' + money(order?.total).toFixed(2),
    invoice_no: String(order?.invoice_no || '-'),
    amount: '₹' + money(extra.amount).toFixed(2),
    mode: String(extra.mode ?? ''),
    balance: '₹' + money(extra.balance).toFixed(2),
    message: String(extra.message ?? ''),
  };
  return text.replace(/\{(\w+)\}/g, (m, key) => (key in values ? values[key] : m));
}

export function providerReady(): boolean {
  return Boolean(process.env.WHATSAPP_TOKEN && process.env.WHATSAPP_PHONE_ID);
}

export function waLink(phone: string, text: string): string {
  let digits = String(phone ?? '').replace(/\D/g, '');
  if (digits.length === 10) digits = '91' + digits;
  return `https://wa.me/${digits}?text=${encodeURIComponent(text)}`;
}

async function sendMeta(phone: string, text: string): Promise<void> {
  let digits = String(phone ?? '').replace(/\D/g, '');
  if (digits.length === 10) digits = '91' + digits;
  const res = await fetch(
    `https://graph.facebook.com/${API_VERSION}/${process.env.WHATSAPP_PHONE_ID}/messages`,
    {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${process.env.WHATSAPP_TOKEN}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        messaging_product: 'whatsapp',
        to: digits,
        type: 'text',
        text: { preview_url: false, body: text },
      }),
    },
  );
  if (!res.ok) throw new Error(`WhatsApp API ${res.status}: ${(await res.text()).slice(0, 200)}`);
}

export interface NotifyResult {
  status: 'sent' | 'link' | 'failed';
  provider: string;
  error: string | null;
  link: string | null;
  message: string;
}

/** Message bhejo (ya link banao) aur log karo. Kabhi throw nahi karta. */
export async function notify(
  template: string,
  phone: string,
  text: string,
  opts: { orderId?: number | null; customerId?: number | null; user?: string } = {},
  r: Runner = db,
): Promise<NotifyResult> {
  let status: NotifyResult['status'] = 'link';
  let provider = 'wa.me';
  let error: string | null = null;
  if (providerReady()) {
    try {
      await sendMeta(phone, text);
      status = 'sent';
      provider = 'meta';
    } catch (err) {
      status = 'failed';
      provider = 'meta';
      error = String(err).slice(0, 300);
    }
  }
  await r.query(
    `INSERT INTO notifications (order_id,customer_id,phone,template,message,status,provider,error,created_by,created_at)
     VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10)`,
    [opts.orderId ?? null, opts.customerId ?? null, phone, template, text, status, provider, error,
      opts.user ?? 'system', ts()],
  );
  return {
    status,
    provider,
    error,
    link: status === 'sent' ? null : waLink(phone, text),
    message: text,
  };
}
