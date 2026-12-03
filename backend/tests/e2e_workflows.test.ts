import http from 'http';
import { createApp } from '../src/app';
import { pool } from '../src/config/database';

let passed = 0;
let failed = 0;

function assert(condition: boolean, label: string, detail?: string) {
  if (condition) {
    console.log(`  ✓ PASS - ${label}`);
    passed++;
  } else {
    console.error(`  ✗ FAIL - ${label}${detail ? ` (${detail})` : ''}`);
    failed++;
  }
}

async function api(baseUrl: string, path: string, options: RequestInit & { token?: string } = {}) {
  const headers: Record<string, string> = {
    'Content-Type': 'application/json',
    ...((options.headers as Record<string, string>) || {}),
  };
  if (options.token) {
    headers['Authorization'] = `Bearer ${options.token}`;
  }
  const res = await fetch(`${baseUrl}${path}`, { ...options, headers });
  const text = await res.text();
  let json: any = null;
  try {
    json = JSON.parse(text);
  } catch {
    json = text;
  }
  return { status: res.status, json, text };
}

async function runE2E() {
  console.log('\n============================================================');
  console.log('AVR GREEN ENTERPRISE E2E WORKFLOW & SECURITY SUITE');
  console.log('============================================================\n');

  const app = createApp();
  const server = http.createServer(app);
  await new Promise<void>((resolve) => server.listen(0, '127.0.0.1', () => resolve()));
  const addr = server.address() as any;
  const baseUrl = `http://127.0.0.1:${addr.port}`;

  const createdProductIds: string[] = [];
  const createdCategoryIds: string[] = [];
  const createdOrderIds: string[] = [];
  const createdExpenseIds: string[] = [];
  const createdUserIds: string[] = [];
  const createdNotificationIds: string[] = [];

  try {
    // 1. Health, Readiness & Swagger Docs
    console.log('1. Health, Readiness & Swagger Endpoints...');
    const health = await api(baseUrl, '/health');
    assert(health.status === 200 && health.json?.status === 'ok', 'GET /health returns ok');

    const ready = await api(baseUrl, '/ready');
    assert(ready.status === 200 && ready.json?.ready === true && ready.json?.database === 'connected', 'GET /ready checks real PostgreSQL');

    const swaggerSpec = await api(baseUrl, '/api-docs.json');
    assert(swaggerSpec.status === 200 && Boolean(swaggerSpec.json?.openapi), 'GET /api-docs.json serves OpenAPI 3.0 spec');

    // 2. Authentication & Security Backdoor Prevention
    console.log('\n2. Authentication, Invalid Creds & Backdoor Elimination...');
    const badOwner = await api(baseUrl, '/api/v1/auth/login', {
      method: 'POST',
      body: JSON.stringify({ email: 'owner@avrnursery.com', password: '123456' }),
    });
    assert(badOwner.status === 401, 'Universal backdoor 123456 rejected on owner account (401)');

    const ownerLogin = await api(baseUrl, '/api/v1/auth/login', {
      method: 'POST',
      body: JSON.stringify({ email: 'owner@avrnursery.com', password: 'Admin@123456' }),
    });
    assert(ownerLogin.status === 200 && Boolean(ownerLogin.json?.data?.accessToken), 'Owner login succeeds with real bcrypt');
    const ownerToken: string = ownerLogin.json.data.accessToken;
    const ownerUserId: string = ownerLogin.json.data.user.id;

    const custLogin = await api(baseUrl, '/api/v1/auth/login', {
      method: 'POST',
      body: JSON.stringify({ phone: '9900000005', pin: '123456' }),
    });
    assert(custLogin.status === 200 && Boolean(custLogin.json?.data?.accessToken), 'Customer login succeeds with real bcrypt PIN');
    const custToken: string = custLogin.json.data.accessToken;

    const staffLogin = await api(baseUrl, '/api/v1/auth/login', {
      method: 'POST',
      body: JSON.stringify({ email: 'staff@avrnursery.com', password: 'Admin@123456' }),
    });
    assert(staffLogin.status === 200 && Boolean(staffLogin.json?.data?.accessToken), 'Staff login succeeds');
    const staffToken: string = staffLogin.json.data.accessToken;

    const meRes = await api(baseUrl, '/api/v1/auth/me', { token: ownerToken });
    assert(meRes.status === 200 && meRes.json?.data?.email === 'owner@avrnursery.com', 'GET /auth/me returns real user');

    // 3. Role-Based Access Control (RBAC)
    console.log('\n3. Authorization & RBAC Boundaries...');
    const custSettings = await api(baseUrl, '/api/v1/management/settings', { token: custToken });
    assert(custSettings.status === 403, 'Customer blocked from tenant settings (403)');

    const custCustomers = await api(baseUrl, '/api/v1/management/customers', { token: custToken });
    assert(custCustomers.status === 403, 'Customer blocked from customer directory (403)');

    const custReports = await api(baseUrl, '/api/v1/reports/dashboard', { token: custToken });
    assert(custReports.status === 403, 'Customer blocked from financial dashboard (403)');

    const staffSettingsUpdate = await api(baseUrl, '/api/v1/management/settings', {
      method: 'PUT',
      token: staffToken,
      body: JSON.stringify({ gstRate: 5 }),
    });
    assert(staffSettingsUpdate.status === 403, 'Staff blocked from modifying company tax settings (403)');

    const ownerAdmin = await api(baseUrl, '/api/v1/management/admin/tenants', { token: ownerToken });
    assert(ownerAdmin.status === 403, 'Tenant owner blocked from super_admin tenants list (403)');

    // 4. Workflow 1: Owner creates plant -> Customer views it
    console.log('\n4. Workflow 1: Admin/Owner creates plant -> Customer views it...');
    const locs = await api(baseUrl, '/api/v1/management/locations', { token: ownerToken });
    assert(locs.status === 200 && Array.isArray(locs.json?.data) && locs.json.data.length > 0, 'Locations fetched');
    const locationId: string = locs.json.data[0].id;

    const cats = await api(baseUrl, '/api/v1/products/categories/all', { token: ownerToken });
    const categoryId: string | null = cats.json?.data?.[0]?.id ?? null;

    const uniqueSku = `E2E-PLT-${Date.now()}`;
    const createdPlant = await api(baseUrl, '/api/v1/products', {
      method: 'POST',
      token: ownerToken,
      body: JSON.stringify({
        sku: uniqueSku,
        categoryId,
        commonName: 'E2E Grafted Kesar Mango',
        scientificName: 'Mangifera indica',
        description: 'Automated E2E verification seedling',
        price: 500,
        costPrice: 250,
        initialStock: 12,
        locationId,
      }),
    });
    assert(createdPlant.status === 201 && Boolean(createdPlant.json?.data?.id), 'Owner created new plant with initial stock');
    const plantId: string = createdPlant.json.data.id;
    createdProductIds.push(plantId);

    const custCatalog = await api(baseUrl, `/api/v1/products?search=${encodeURIComponent(uniqueSku)}`, { token: custToken });
    assert(
      custCatalog.status === 200 && custCatalog.json?.data?.some((p: any) => p.id === plantId),
      'Customer sees newly created plant in live catalog'
    );

    // 5. Workflow 2: Customer places order -> Stock validation & update -> Owner manages order
    console.log('\n5. Workflow 2: Customer order, atomic stock update & over-order guard...');
    const overOrder = await api(baseUrl, '/api/v1/orders', {
      method: 'POST',
      token: custToken,
      body: JSON.stringify({
        locationId,
        paymentMethod: 'upi',
        shippingAddress: { street: 'Plot 7', city: 'Yeola', state: 'MH', pincode: '423401' },
        items: [{ productId: plantId, quantity: 999 }],
      }),
    });
    assert(overOrder.status >= 400, 'Backend rejects order exceeding available stock');

    const validOrder = await api(baseUrl, '/api/v1/orders', {
      method: 'POST',
      token: custToken,
      body: JSON.stringify({
        locationId,
        paymentMethod: 'upi',
        shippingAddress: { street: 'Plot 7', city: 'Yeola', state: 'MH', pincode: '423401' },
        items: [{ productId: plantId, quantity: 4 }],
      }),
    });
    assert(validOrder.status === 201 && Boolean(validOrder.json?.data?.id), 'Customer order saved in PostgreSQL');
    const orderId: string = validOrder.json.data.id;
    createdOrderIds.push(orderId);

    const invAfterOrder = await pool.query(
      `SELECT quantity_available, quantity_reserved FROM inventory WHERE product_id = $1 AND location_id = $2`,
      [plantId, locationId]
    );
    assert(Number(invAfterOrder.rows[0]?.quantity_available) === 8, 'Available stock safely decremented from 12 to 8');

    // 6. Workflow 3: Payment verification -> Order completed -> Invoice PDF -> Reports updated
    console.log('\n6. Workflow 3: Payment, Invoice PDF & Sales/Profit Reports...');
    const initPay = await api(baseUrl, '/api/v1/management/payments/initiate', {
      method: 'POST',
      token: custToken,
      body: JSON.stringify({
        orderId,
        method: 'upi',
        idempotencyKey: `e2e_idem_${Date.now()}`,
      }),
    });
    assert(initPay.status === 201 && Boolean(initPay.json?.data?.checkout?.paymentId), 'Payment initiated');

    const verifyPay = await api(baseUrl, '/api/v1/management/payments/verify', {
      method: 'POST',
      token: custToken,
      body: JSON.stringify({
        orderId,
        paymentId: initPay.json.data.checkout.paymentId,
        signature: initPay.json.data.checkout.signature,
        method: 'upi',
      }),
    });
    assert(verifyPay.status === 200 && verifyPay.json?.data?.verified === true, 'Payment verified & recorded');

    const deliverOrder = await api(baseUrl, `/api/v1/orders/${orderId}/status`, {
      method: 'PATCH',
      token: ownerToken,
      body: JSON.stringify({ status: 'delivered' }),
    });
    assert(deliverOrder.status === 200, 'Owner transitioned order to delivered');

    const pdfRes = await fetch(`${baseUrl}/api/v1/invoices/${orderId}/pdf`, {
      headers: { Authorization: `Bearer ${custToken}` },
    });
    const pdfBuf = Buffer.from(await pdfRes.arrayBuffer());
    assert(pdfRes.status === 200 && pdfBuf.subarray(0, 5).toString('utf8') === '%PDF-', 'Customer downloads valid GST PDF invoice');

    const salesReport = await api(baseUrl, '/api/v1/reports/dashboard?range=today', { token: ownerToken });
    assert(salesReport.status === 200 && Number(salesReport.json?.data?.totalOrders) >= 1, 'Sales dashboard reflects new order');

    // 7. Workflow 4 & 5: Stock adjustment -> Low stock notification generated
    console.log('\n7. Workflow 4 & 5: Stock history & low-stock alert notifications...');
    const adjDown = await api(baseUrl, '/api/v1/inventory/adjust', {
      method: 'POST',
      token: ownerToken,
      body: JSON.stringify({
        productId: plantId,
        locationId,
        batchNumber: 'DEFAULT_BATCH',
        quantity: -4,
        type: 'adjustment',
        notes: 'E2E low-stock threshold test',
      }),
    });
    assert(adjDown.status === 200 && adjDown.json?.data?.quantityAvailable === 4, 'Stock adjusted down cleanly to 4');

    // Give fire-and-forget checkAndNotifyLowStock a short moment to insert alert
    await new Promise((r) => setTimeout(r, 350));
    const notifs = await api(baseUrl, '/api/v1/management/notifications', { token: ownerToken });
    const lowStockAlert = (notifs.json?.data || []).find(
      (n: any) =>
        (n.event_type === 'low_stock_alert' || n.type === 'low_stock') &&
        JSON.stringify(n.payload || n.data || {}).includes(plantId)
    );
    assert(Boolean(lowStockAlert), 'Low stock notification automatically generated for owner');
    if (lowStockAlert?.id) createdNotificationIds.push(lowStockAlert.id);

    const movements = await api(baseUrl, `/api/v1/inventory/movements/${plantId}`, { token: ownerToken });
    assert(
      movements.status === 200 && Array.isArray(movements.json?.data) && movements.json.data.length >= 2,
      'Inventory movements audit trail recorded stock adjustments'
    );

    // 8. Workflow 6 & Enterprise Modules: Attendance, Expenses, CSV Export, Settings, Audit Log
    console.log('\n8. Workflow 6 & Enterprise Modules (Attendance, Expenses, CSV, Settings, Audit)...');
    const attRes = await api(baseUrl, '/api/v1/management/attendance', {
      method: 'POST',
      token: ownerToken,
      body: JSON.stringify({ userId: ownerUserId, action: 'check_in', status: 'present' }),
    });
    assert(attRes.status === 201, 'Employee attendance check-in saved');

    const expRes = await api(baseUrl, '/api/v1/reports/expenses', {
      method: 'POST',
      token: ownerToken,
      body: JSON.stringify({ category: 'operations', description: 'E2E Test Compost Bag', amount: 150 }),
    });
    assert(expRes.status === 201 && Boolean(expRes.json?.data?.id), 'Expense record created');
    if (expRes.json?.data?.id) createdExpenseIds.push(expRes.json.data.id);

    const profitExp = await api(baseUrl, '/api/v1/reports/profit-expense?range=today', { token: ownerToken });
    assert(
      profitExp.status === 200 && Number(profitExp.json?.data?.operatingExpenses) >= 150,
      'Profit & expense calculation includes expense'
    );

    const csvRes = await api(baseUrl, '/api/v1/reports/export?type=sales&range=today', { token: ownerToken });
    assert(csvRes.status === 200 && csvRes.text.includes('Order Number'), 'CSV export returns tabular data');

    const settingsGet = await api(baseUrl, '/api/v1/management/settings', { token: ownerToken });
    assert(settingsGet.status === 200 && Boolean(settingsGet.json?.data?.company_name), 'Settings endpoint loads company profile');

    const audits = await api(baseUrl, '/api/v1/management/audit-logs', { token: ownerToken });
    assert(
      audits.status === 200 && Array.isArray(audits.json?.data) && audits.json.data.some((a: any) => a.action === 'inventory.adjustment'),
      'Audit logs captured authorized operational mutations'
    );
  } finally {
    // Cleanup temporary E2E test rows so DB remains tidy
    for (const id of createdOrderIds) {
      await pool.query(`DELETE FROM invoices WHERE order_id = $1`, [id]).catch(() => {});
      await pool.query(`DELETE FROM payments WHERE order_id = $1`, [id]).catch(() => {});
      await pool.query(`DELETE FROM order_items WHERE order_id = $1`, [id]).catch(() => {});
      await pool.query(`DELETE FROM orders WHERE id = $1`, [id]).catch(() => {});
    }
    for (const pid of createdProductIds) {
      await pool.query(`DELETE FROM inventory_movements WHERE inventory_id IN (SELECT id FROM inventory WHERE product_id = $1)`, [pid]).catch(() => {});
      await pool.query(`DELETE FROM inventory WHERE product_id = $1`, [pid]).catch(() => {});
      await pool.query(`DELETE FROM products WHERE id = $1`, [pid]).catch(() => {});
    }
    for (const cid of createdCategoryIds) {
      await pool.query(`DELETE FROM categories WHERE id = $1`, [cid]).catch(() => {});
    }
    for (const eid of createdExpenseIds) {
      await pool.query(`DELETE FROM expenses WHERE id = $1`, [eid]).catch(() => {});
    }
    for (const nid of createdNotificationIds) {
      await pool.query(`DELETE FROM notifications WHERE id = $1`, [nid]).catch(() => {});
    }
    for (const uid of createdUserIds) {
      await pool.query(`DELETE FROM users WHERE id = $1`, [uid]).catch(() => {});
    }
    await pool.query(`DELETE FROM audit_logs WHERE details::text LIKE '%E2E%'`).catch(() => {});

    await new Promise<void>((resolve) => server.close(() => resolve()));
    await pool.end();
  }

  console.log('\n============================================================');
  console.log(`E2E TEST SUMMARY: ${passed} passed, ${failed} failed`);
  console.log('============================================================\n');
  if (failed > 0) process.exit(1);
}

runE2E().catch((err) => {
  console.error('Fatal E2E error:', err);
  process.exit(1);
});
