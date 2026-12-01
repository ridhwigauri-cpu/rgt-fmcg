/**
 * End-to-end smoke test — app.fetch ko seedha call karta hai (koi server nahi chahiye).
 *
 *   DATABASE_URL='postgresql://...' npm test
 */
import { app } from '../src/app.js';
import { closePool } from '../src/db.js';
import { today } from '../src/util.js';

type Json = any;

let failures = 0;

async function call(method: string, path: string, body?: unknown, token = ''): Promise<Json> {
  const headers: Record<string, string> = { 'content-type': 'application/json' };
  if (token) headers.authorization = `Bearer ${token}`;
  const res = await app.fetch(
    new Request(`http://localhost${path}`, {
      method,
      headers,
      body: body === undefined ? undefined : JSON.stringify(body),
    }),
  );
  const text = await res.text();
  let data: Json = null;
  try {
    data = text ? JSON.parse(text) : null;
  } catch {
    data = text;
  }
  if (res.status >= 400) {
    throw new Error(`${method} ${path} → ${res.status}: ${JSON.stringify(data).slice(0, 300)}`);
  }
  return data;
}

function ok(label: string): void {
  console.log('  ok:', label);
}

function expect(cond: unknown, label: string): void {
  if (!cond) {
    failures += 1;
    console.error('  FAIL:', label);
    throw new Error(label);
  }
}

async function main(): Promise<void> {
  const health = await call('GET', '/api/health');
  expect(health.ok === true, 'health');
  ok('health endpoint');

  // ---- admin
  const admin = await call('POST', '/api/auth/login', { role: 'admin', username: 'admin', password: 'admin@123' });
  const AH = admin.token as string;
  expect(AH, 'admin token');
  ok('admin login');

  const products = await call('GET', '/api/products', undefined, AH);
  expect(products.length === 34, `34 products (got ${products.length})`);
  ok('34 products');

  // ---- customer OTP
  const otpRes = await call('POST', '/api/auth/otp/request', { phone: '9810012345' });
  const cust = await call('POST', '/api/auth/otp/verify', { phone: '9810012345', code: otpRes.demo_otp });
  const CH = cust.token as string;
  expect(cust.user.role === 'customer', 'customer role');
  ok('customer OTP login');

  const cp = await call('GET', '/api/products', undefined, CH);
  expect(cp[0].purchase_rate === undefined, 'purchase_rate hidden');
  ok('purchase rate hidden for customer');

  // ---- offers preview
  const rice = cp.find((p: Json) => p.sku === 'RICE-BAS-5KG');
  const kaju = cp.find((p: Json) => p.sku === 'KAJU-250G');
  const preview = await call('POST', '/api/offers/preview', {
    items: [{ product_id: rice.id, qty: 4 }, { product_id: kaju.id, qty: 4 }],
  }, CH);
  expect(preview.discount > 0, 'preview discount');
  ok(`offer preview discount ₹${preview.discount}`);

  // ---- order
  const order = await call('POST', '/api/orders', {
    items: [{ product_id: rice.id, qty: 4 }, { product_id: kaju.id, qty: 4 }],
    notes: 'subah delivery',
  }, CH);
  expect(order.status === 'placed', 'order placed');
  expect(Math.abs(order.taxable_value + order.tax_total - order.total) < 0.05, 'tax math');
  ok(`order ${order.order_no} total ${order.total} (tax ${order.tax_total})`);

  const over = await app.fetch(new Request('http://localhost/api/orders', {
    method: 'POST',
    headers: { 'content-type': 'application/json', authorization: `Bearer ${CH}` },
    body: JSON.stringify({ items: [{ product_id: rice.id, qty: 99999 }] }),
  }));
  expect(over.status === 400, 'over-stock blocked');
  ok('over-stock order blocked');

  // ---- executive workflow
  const exec = await call('POST', '/api/auth/login', { role: 'executive', username: 'ravi', password: 'exec@123' });
  const EH = exec.token as string;
  let current = order;
  for (const status of ['confirmed', 'ready', 'loaded', 'delivered']) {
    current = await call('POST', `/api/orders/${order.id}/status`, { status }, EH);
    expect(current.status === status, `status ${status}`);
  }
  ok('workflow placed → delivered');
  expect(current.executive_name === 'Ravi Kumar', 'executive assigned');
  ok('executive auto-assigned');
  expect(String(current.invoice_no).startsWith('RGT/'), 'invoice number');
  ok(`invoice ${current.invoice_no}`);

  const afterStock = await call('GET', '/api/products', undefined, AH);
  const riceAfter = afterStock.find((p: Json) => p.id === rice.id);
  expect(Number(riceAfter.stock_qty) === Number(rice.stock_qty) - 4, 'stock deducted');
  ok('stock auto-deducted on sale');

  // ---- invoice
  const invoice = await call('GET', `/api/orders/${order.id}/invoice`, undefined, CH);
  expect(invoice.items[0].hsn === '1006', 'hsn on invoice');
  ok('GST invoice (HSN + tax breakup)');

  // ---- payment + approval
  const payment = await call('POST', `/api/orders/${order.id}/payment`, { amount: order.total, mode: 'cash' }, EH);
  expect(payment.status === 'pending', 'payment pending');
  const pendings = await call('GET', '/api/payments?status=pending', undefined, AH);
  expect(pendings.length >= 1, 'pending payments list');
  await call('POST', `/api/payments/${pendings[0].id}/approve`, {}, AH);
  const ledger = await call('GET', `/api/customers/${cust.user.customer_id}/ledger`, undefined, CH);
  expect(Number(ledger.summary.balance) === 0, `balance 0 (got ${ledger.summary.balance})`);
  ok('payment approved → balance 0');

  // ---- reports
  const daily = await call('GET', `/api/reports/daily?date=${today()}`, undefined, AH);
  expect(Number(daily.sales_amount) === Number(order.total), 'daily sales');
  ok(`daily report sale ₹${daily.sales_amount}`);
  const register = await call('GET', '/api/reports/sale-register', undefined, AH);
  expect(register.rows.length >= 1, 'sale register rows');
  ok('sale register');
  const stock = await call('GET', '/api/reports/stock', undefined, AH);
  expect(Number(stock.total_stock_value) > 0, 'stock value');
  ok(`stock value ₹${stock.total_stock_value}`);

  const verify = await call('POST', '/api/reports/stock-verify', {
    product_id: rice.id, counted_qty: Number(riceAfter.stock_qty) - 1, note: '1 packet damaged',
  }, AH);
  expect(Number(verify.diff) === -1, 'stock verify diff');
  ok('stock verification adjusts');

  // ---- settings / targets / users / customer create
  await call('PATCH', '/api/settings', { gstin: '07ABCDE1234F1Z5', state: 'Delhi' }, AH);
  ok('settings saved');
  await call('POST', '/api/reports/targets', { target_date: today(), target_amount: 100000 }, AH);
  ok('target set');
  await call('POST', '/api/users', {
    role: 'executive', name: 'Mohan Lal', username: 'mohan', password: 'exec@123', phone: '9000000003',
  }, AH);
  ok('executive created');
  const newCust = await call('POST', '/api/customers', {
    name: 'Test Shop', shop_name: 'Test Kirana', phone: '9811111111', area: 'Lajpat Nagar',
    route: 'R5', opening_balance: 500,
  }, EH);
  expect(newCust.id > 0, 'customer created');
  ok('customer created (OTP login ready)');

  // ---- loading sheet + whatsapp
  const order2 = await call('POST', '/api/orders', {
    items: [{ product_id: kaju.id, qty: 2 }],
  }, CH);
  await call('POST', `/api/orders/${order2.id}/status`, { status: 'confirmed' }, EH);
  await call('POST', `/api/orders/${order2.id}/status`, { status: 'ready' }, EH);
  const sheet = await call('GET', '/api/reports/loading-sheet', undefined, EH);
  expect(sheet.groups.length >= 1, 'loading sheet groups');
  ok(`loading sheet: ${sheet.groups.length} route(s), ${sheet.order_count} order(s)`);

  const wa = await call('POST', `/api/orders/${order2.id}/notify`, { template: 'ready' }, EH);
  expect(['link', 'sent'].includes(wa.status), 'whatsapp status');
  ok(`whatsapp message built (${wa.status})`);

  // ---- dashboards + guards
  const dashAdmin = await call('GET', '/api/dashboard', undefined, AH);
  const dashExec = await call('GET', '/api/dashboard', undefined, EH);
  const dashCust = await call('GET', '/api/dashboard', undefined, CH);
  expect(dashAdmin.role === 'admin' && dashExec.role === 'executive' && dashCust.role === 'customer', 'dashboards');
  ok('all three dashboards');

  const noAuth = await app.fetch(new Request('http://localhost/api/customers'));
  expect(noAuth.status === 401, 'auth required');
  const wrongRole = await app.fetch(new Request('http://localhost/api/customers', {
    headers: { authorization: `Bearer ${CH}` },
  }));
  expect(wrongRole.status === 403, 'role guard');
  ok('auth + role guards');

  console.log('\nALL TESTS PASSED');
}

main()
  .catch((err) => {
    console.error('\nTEST FAILED:', err.message);
    failures += 1;
  })
  .finally(async () => {
    await closePool();
    process.exit(failures ? 1 : 0);
  });
