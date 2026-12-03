import { Router } from 'express';
import { z } from 'zod';
import bcrypt from 'bcryptjs';
import { authenticate } from '../../middlewares/auth.middleware';
import { requireRoles } from '../../middlewares/rbac.middleware';
import { checkSubscriptionLimit } from '../../middlewares/subscription.middleware';
import {
  asyncHandler,
  ConflictError,
  ForbiddenError,
  NotFoundError,
  ValidationError,
} from '../../middlewares/error.middleware';
import { validate, paginationQuery, uuidParam } from '../../middlewares/validate.middleware';
import { pool } from '../../config/database';
import { paginationMeta, successResponse } from '../../shared/response';
import { InvoiceService } from '../invoice/invoice.service';
import { getPaymentProvider } from '../../shared/providers/payment.provider';
import { auditService } from '../../shared/audit.service';

const router = Router();
router.use(authenticate);

const tenant = (id: string | undefined) => {
  if (!id) throw new ValidationError('A tenant account is required');
  return id;
};
const page = (query: any) => ({
  limit: Number(query.limit ?? 20),
  offset: (Number(query.page ?? 1) - 1) * Number(query.limit ?? 20),
});

// ── DTOs ──────────────────────────────────────────────────────────────────────
const supplierDto = z.object({
  name: z.string().min(2),
  contactName: z.string().optional(),
  email: z.string().email().optional().nullable(),
  phone: z.string().optional().nullable(),
  address: z.record(z.unknown()).optional(),
  rating: z.number().min(0).max(5).optional(),
});

const purchaseDto = z.object({
  supplierId: z.string().uuid(),
  locationId: z.string().uuid(),
  items: z
    .array(
      z.object({
        productId: z.string().uuid(),
        quantity: z.number().int().positive(),
        unitPrice: z.number().positive(),
      })
    )
    .min(1),
});

const paymentInitiateDto = z.object({
  orderId: z.string().uuid(),
  method: z.enum(['upi', 'card', 'net_banking', 'cash']),
  idempotencyKey: z.string().min(8),
});

const paymentVerifyDto = z.object({
  orderId: z.string().uuid(),
  paymentId: z.string().min(4),
  signature: z.string().optional(),
  method: z.enum(['upi', 'card', 'net_banking', 'cash']).default('upi'),
});

const paymentRecordDto = z.object({
  orderId: z.string().uuid(),
  method: z.enum(['upi', 'card', 'net_banking', 'cash']),
  amount: z.number().positive(),
  status: z.enum(['initiated', 'success', 'failed', 'refunded']).default('success'),
  idempotencyKey: z.string().min(8),
});

const customerCreateDto = z.object({
  firstName: z.string().min(1).max(100),
  lastName: z.string().max(100).optional().default(''),
  phone: z.string().min(10),
  email: z.string().email().optional(),
  address: z.record(z.unknown()).optional(),
  notes: z.string().optional(),
});

const customerUpdateDto = z.object({
  firstName: z.string().min(1).max(100).optional(),
  lastName: z.string().max(100).optional(),
  phone: z.string().min(10).optional(),
  email: z.string().email().optional(),
  loyaltyPoints: z.number().int().min(0).optional(),
  address: z.record(z.unknown()).optional(),
  notes: z.string().optional(),
});

const staffCreateDto = z.object({
  firstName: z.string().min(1).max(100),
  lastName: z.string().max(100).optional().default(''),
  email: z.string().email(),
  phone: z.string().min(10),
  password: z.string().min(6),
  role: z.enum(['manager', 'staff', 'delivery_agent']),
});

const staffUpdateDto = z.object({
  firstName: z.string().min(1).max(100).optional(),
  lastName: z.string().max(100).optional(),
  phone: z.string().min(10).optional(),
  role: z.enum(['manager', 'staff', 'delivery_agent']).optional(),
  status: z.enum(['active', 'invited', 'disabled']).optional(),
});

const attendanceDto = z.object({
  userId: z.string().uuid(),
  attendanceDate: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).optional(),
  status: z.enum(['present', 'absent', 'half_day', 'leave']).default('present'),
  action: z.enum(['check_in', 'check_out', 'mark']).default('mark'),
  notes: z.string().optional(),
});

const settingsDto = z.object({
  companyName: z.string().min(2).optional(),
  nurseryName: z.string().min(2).optional(),
  description: z.string().optional(),
  phone: z.string().optional(),
  email: z.string().email().optional(),
  address: z.string().optional(),
  gstin: z.string().optional(),
  gstRate: z.number().min(0).max(28).optional(),
  gstEnabled: z.boolean().optional(),
  invoicePrefix: z.string().min(1).max(10).optional(),
  openingTime: z.string().optional(),
  closingTime: z.string().optional(),
  deliveryAvailable: z.boolean().optional(),
  pickupAvailable: z.boolean().optional(),
});

const locationDto = z.object({
  name: z.string().min(2),
  type: z.enum(['branch', 'warehouse', 'greenhouse']).default('branch'),
  address_line: z.string().optional().default(''),
  area: z.string().optional().default(''),
  taluka: z.string().optional().default(''),
  city: z.string().optional().default(''),
  district: z.string().optional().default(''),
  state: z.string().optional().default(''),
  pincode: z.string().optional().default(''),
  geo_lat: z.number().optional().nullable(),
  geo_lng: z.number().optional().nullable(),
  contact_phone: z.string().optional(),
  is_published: z.boolean().default(false),
});

// ── Dashboard snapshot ────────────────────────────────────────────────────────
router.get(
  '/dashboard',
  requireRoles('owner', 'manager', 'staff'),
  asyncHandler(async (req, res) => {
    const t = tenant(req.tenantId);
    const result = await pool.query(
      `SELECT
        (SELECT COUNT(*)::int FROM orders WHERE tenant_id=$1 AND created_at::date=CURRENT_DATE) AS orders_today,
        (SELECT COALESCE(SUM(total_amount),0)::numeric FROM orders WHERE tenant_id=$1 AND status NOT IN ('cancelled','failed') AND created_at::date=CURRENT_DATE) AS sales_today,
        (SELECT COUNT(*)::int FROM products WHERE tenant_id=$1 AND deleted_at IS NULL) AS products,
        (SELECT COUNT(*)::int FROM inventory WHERE tenant_id=$1 AND quantity_available <= low_stock_threshold) AS low_stock,
        (SELECT COUNT(*)::int FROM deliveries WHERE tenant_id=$1 AND status IN ('assigned','picked_up','in_transit')) AS active_deliveries,
        (SELECT COUNT(*)::int FROM customers WHERE tenant_id=$1) AS total_customers`,
      [t]
    );
    res.json(successResponse(result.rows[0]));
  })
);

// ── Customers CRUD ────────────────────────────────────────────────────────────
router.get(
  '/customers',
  requireRoles('owner', 'manager', 'staff'),
  validate({ query: paginationQuery }),
  asyncHandler(async (req, res) => {
    const { limit, offset } = page(req.query);
    const t = tenant(req.tenantId);
    const search = req.query.search ? `%${req.query.search}%` : null;

    const params: unknown[] = [t, limit, offset];
    let searchFilter = '';
    if (search) {
      params.push(search);
      searchFilter = `AND (u.first_name ILIKE $4 OR u.last_name ILIKE $4 OR u.phone ILIKE $4 OR u.email ILIKE $4)`;
    }

    const result = await pool.query(
      `SELECT c.*, u.first_name, u.last_name, u.email, u.phone,
              (SELECT COUNT(*)::int FROM orders o WHERE o.customer_id = c.id AND o.tenant_id = $1) AS order_count,
              COUNT(*) OVER() AS total
       FROM customers c
       JOIN users u ON u.id = c.user_id
       WHERE c.tenant_id = $1 AND u.deleted_at IS NULL
       ${searchFilter}
       ORDER BY c.created_at DESC
       LIMIT $2 OFFSET $3`,
      params
    );
    res.json(
      successResponse(
        result.rows,
        'Customers retrieved',
        paginationMeta(Number(result.rows[0]?.total ?? 0), Number(req.query.page ?? 1), limit)
      )
    );
  })
);

router.get(
  '/customers/:id',
  requireRoles('owner', 'manager', 'staff'),
  validate({ params: uuidParam }),
  asyncHandler(async (req, res) => {
    const t = tenant(req.tenantId);
    const custRes = await pool.query(
      `SELECT c.*, u.first_name, u.last_name, u.email, u.phone
       FROM customers c
       JOIN users u ON u.id = c.user_id
       WHERE c.id = $1 AND c.tenant_id = $2`,
      [req.params.id, t]
    );
    if (!custRes.rows[0]) throw new NotFoundError('Customer');

    const ordersRes = await pool.query(
      `SELECT id, order_number, status, total_amount, payment_status, created_at
       FROM orders
       WHERE customer_id = $1 AND tenant_id = $2
       ORDER BY created_at DESC LIMIT 50`,
      [req.params.id, t]
    );

    res.json(successResponse({ ...custRes.rows[0], orders: ordersRes.rows }));
  })
);

router.post(
  '/customers',
  requireRoles('owner', 'manager', 'staff'),
  validate({ body: customerCreateDto }),
  asyncHandler(async (req, res) => {
    const t = tenant(req.tenantId);
    const b = req.body;
    const client = await pool.connect();
    try {
      await client.query('BEGIN');
      const cleanPhone = b.phone.replace(/[^0-9]/g, '');
      const email = b.email ?? `${cleanPhone}@farmer.avrgreen.in`;

      const existing = await client.query(
        `SELECT id FROM users WHERE phone = $1 OR email = $2 LIMIT 1`,
        [b.phone, email]
      );
      if (existing.rows[0]) {
        throw new ConflictError('A user with this phone or email already exists');
      }

      const roleRes = await client.query(`SELECT id FROM roles WHERE name = 'customer' LIMIT 1`);
      const passwordHash = await bcrypt.hash(cleanPhone.slice(-6).padStart(6, '0'), 12);

      const userRes = await client.query(
        `INSERT INTO users (tenant_id, role_id, email, phone, password_hash, first_name, last_name, status)
         VALUES ($1, $2, $3, $4, $5, $6, $7, 'active')
         RETURNING id, first_name, last_name, email, phone`,
        [t, roleRes.rows[0].id, email, b.phone, passwordHash, b.firstName, b.lastName ?? '']
      );

      const custRes = await client.query(
        `INSERT INTO customers (tenant_id, user_id, address, notes)
         VALUES ($1, $2, $3, $4)
         RETURNING *`,
        [t, userRes.rows[0].id, JSON.stringify(b.address ?? {}), b.notes ?? null]
      );

      await auditService.log(
        {
          tenantId: t,
          userId: req.user!.userId,
          action: 'customer.create',
          resource: 'customers',
          resourceId: custRes.rows[0].id,
          details: { firstName: b.firstName, phone: b.phone },
          ipAddress: req.ip,
        },
        client
      );

      await client.query('COMMIT');
      res.status(201).json(successResponse({ ...custRes.rows[0], ...userRes.rows[0], id: custRes.rows[0].id }, 'Customer created'));
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  })
);

router.patch(
  '/customers/:id',
  requireRoles('owner', 'manager', 'staff'),
  validate({ params: uuidParam, body: customerUpdateDto }),
  asyncHandler(async (req, res) => {
    const t = tenant(req.tenantId);
    const b = req.body;
    const client = await pool.connect();
    try {
      await client.query('BEGIN');
      const custRes = await client.query(
        `SELECT * FROM customers WHERE id = $1 AND tenant_id = $2`,
        [req.params.id, t]
      );
      if (!custRes.rows[0]) throw new NotFoundError('Customer');

      await client.query(
        `UPDATE users SET
           first_name = COALESCE($1, first_name),
           last_name = COALESCE($2, last_name),
           phone = COALESCE($3, phone),
           email = COALESCE($4, email),
           updated_at = NOW()
         WHERE id = $5`,
        [b.firstName ?? null, b.lastName ?? null, b.phone ?? null, b.email ?? null, custRes.rows[0].user_id]
      );

      const updated = await client.query(
        `UPDATE customers SET
           loyalty_points = COALESCE($1, loyalty_points),
           address = COALESCE($2, address),
           notes = COALESCE($3, notes),
           updated_at = NOW()
         WHERE id = $4 AND tenant_id = $5
         RETURNING *`,
        [
          b.loyaltyPoints ?? null,
          b.address ? JSON.stringify(b.address) : null,
          b.notes ?? null,
          req.params.id,
          t,
        ]
      );

      await client.query('COMMIT');
      res.json(successResponse(updated.rows[0], 'Customer updated'));
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  })
);

// ── Suppliers & Purchase Orders ───────────────────────────────────────────────
router.get(
  '/suppliers',
  requireRoles('owner', 'manager', 'staff'),
  validate({ query: paginationQuery }),
  asyncHandler(async (req, res) => {
    const { limit, offset } = page(req.query);
    const t = tenant(req.tenantId);
    const result = await pool.query(
      'SELECT *, COUNT(*) OVER() AS total FROM suppliers WHERE tenant_id=$1 ORDER BY name LIMIT $2 OFFSET $3',
      [t, limit, offset]
    );
    res.json(
      successResponse(
        result.rows,
        'Suppliers retrieved',
        paginationMeta(Number(result.rows[0]?.total ?? 0), Number(req.query.page ?? 1), limit)
      )
    );
  })
);

router.post(
  '/suppliers',
  requireRoles('owner', 'manager'),
  validate({ body: supplierDto }),
  asyncHandler(async (req, res) => {
    const b = req.body;
    const t = tenant(req.tenantId);
    const result = await pool.query(
      `INSERT INTO suppliers (tenant_id,name,contact_name,email,phone,address,rating)
       VALUES ($1,$2,$3,$4,$5,$6,$7) RETURNING *`,
      [t, b.name, b.contactName ?? null, b.email ?? null, b.phone ?? null, JSON.stringify(b.address ?? {}), b.rating ?? 5]
    );
    await auditService.log({
      tenantId: t,
      userId: req.user!.userId,
      action: 'supplier.create',
      resource: 'suppliers',
      resourceId: result.rows[0].id,
      details: { name: b.name },
      ipAddress: req.ip,
    });
    res.status(201).json(successResponse(result.rows[0], 'Supplier created'));
  })
);

router.get(
  '/purchases',
  requireRoles('owner', 'manager', 'staff'),
  asyncHandler(async (req, res) => {
    const result = await pool.query(
      `SELECT po.*, s.name AS supplier_name, l.name AS location_name
       FROM purchase_orders po
       JOIN suppliers s ON s.id=po.supplier_id
       JOIN locations l ON l.id=po.location_id
       WHERE po.tenant_id=$1 ORDER BY po.created_at DESC`,
      [tenant(req.tenantId)]
    );
    res.json(successResponse(result.rows));
  })
);

router.post(
  '/purchases',
  requireRoles('owner', 'manager'),
  validate({ body: purchaseDto }),
  asyncHandler(async (req, res) => {
    const client = await pool.connect();
    const b = req.body;
    const t = tenant(req.tenantId);
    try {
      await client.query('BEGIN');
      const total = b.items.reduce((n: number, i: any) => n + i.quantity * i.unitPrice, 0);
      const po = await client.query(
        `INSERT INTO purchase_orders(tenant_id,supplier_id,location_id,po_number,total_amount,created_by)
         VALUES($1,$2,$3,$4,$5,$6) RETURNING *`,
        [t, b.supplierId, b.locationId, `PO-${Date.now()}`, total, req.user!.userId]
      );
      for (const i of b.items) {
        await client.query(
          'INSERT INTO purchase_order_items(purchase_order_id,product_id,quantity,unit_price,total_price) VALUES($1,$2,$3,$4,$5)',
          [po.rows[0].id, i.productId, i.quantity, i.unitPrice, i.quantity * i.unitPrice]
        );
      }
      await auditService.log(
        {
          tenantId: t,
          userId: req.user!.userId,
          action: 'purchase_order.create',
          resource: 'purchase_orders',
          resourceId: po.rows[0].id,
          details: { total, itemCount: b.items.length },
          ipAddress: req.ip,
        },
        client
      );
      await client.query('COMMIT');
      res.status(201).json(successResponse(po.rows[0], 'Purchase order created'));
    } catch (e) {
      await client.query('ROLLBACK');
      throw e;
    } finally {
      client.release();
    }
  })
);

router.post(
  '/purchases/:id/receive',
  requireRoles('owner', 'manager', 'staff'),
  validate({ params: uuidParam }),
  asyncHandler(async (req, res) => {
    const client = await pool.connect();
    const t = tenant(req.tenantId);
    try {
      await client.query('BEGIN');
      const po = await client.query(
        'SELECT * FROM purchase_orders WHERE id=$1 AND tenant_id=$2 FOR UPDATE',
        [req.params.id, t]
      );
      if (!po.rows[0]) throw new NotFoundError('Purchase order');
      if (po.rows[0].status === 'goods_received') {
        throw new ValidationError('Purchase order already received');
      }
      const items = await client.query('SELECT * FROM purchase_order_items WHERE purchase_order_id=$1', [req.params.id]);
      for (const i of items.rows) {
        const inv = await client.query(
          `INSERT INTO inventory(tenant_id,product_id,location_id,quantity_available,batch_number)
           VALUES($1,$2,$3,$4,'DEFAULT_BATCH')
           ON CONFLICT(product_id,location_id,batch_number)
           DO UPDATE SET quantity_available=inventory.quantity_available+EXCLUDED.quantity_available,updated_at=NOW()
           RETURNING id`,
          [t, i.product_id, po.rows[0].location_id, i.quantity]
        );
        await client.query(
          `INSERT INTO inventory_movements(tenant_id,inventory_id,type,quantity,reference_id,performed_by,notes)
           VALUES($1,$2,'purchase_in',$3,$4,$5,'Purchase received')`,
          [t, inv.rows[0].id, i.quantity, req.params.id, req.user!.userId]
        );
      }
      await client.query("UPDATE purchase_orders SET status='goods_received',updated_at=NOW() WHERE id=$1", [
        req.params.id,
      ]);
      await auditService.log(
        {
          tenantId: t,
          userId: req.user!.userId,
          action: 'purchase_order.receive',
          resource: 'purchase_orders',
          resourceId: req.params.id,
          ipAddress: req.ip,
        },
        client
      );
      await client.query('COMMIT');
      res.json(successResponse(null, 'Inventory received'));
    } catch (e) {
      await client.query('ROLLBACK');
      throw e;
    } finally {
      client.release();
    }
  })
);

// ── Payments & Billing ────────────────────────────────────────────────────────
router.get(
  '/payments',
  requireRoles('owner', 'manager', 'staff'),
  asyncHandler(async (req, res) => {
    const result = await pool.query(
      `SELECT p.*, o.order_number, o.status AS order_status
       FROM payments p
       JOIN orders o ON o.id=p.order_id
       WHERE p.tenant_id=$1
       ORDER BY p.created_at DESC`,
      [tenant(req.tenantId)]
    );
    res.json(successResponse(result.rows));
  })
);

router.post(
  '/payments/initiate',
  requireRoles('owner', 'manager', 'staff', 'customer'),
  validate({ body: paymentInitiateDto }),
  asyncHandler(async (req, res) => {
    const { orderId, method, idempotencyKey } = req.body;
    const orderRes = await pool.query(
      `SELECT o.*, c.user_id AS customer_user_id
       FROM orders o
       JOIN customers c ON c.id = o.customer_id
       WHERE o.id = $1`,
      [orderId]
    );
    const order = orderRes.rows[0];
    if (!order) throw new NotFoundError('Order');
    if (req.user!.roleName === 'customer' && order.customer_user_id !== req.user!.userId) {
      throw new ForbiddenError('Unauthorized order payment initiation');
    }
    if (req.user!.roleName !== 'customer' && order.tenant_id !== req.tenantId) {
      throw new ForbiddenError('Unauthorized cross-tenant payment');
    }

    const provider = getPaymentProvider();
    const init = await provider.createPaymentOrder(order.id, parseFloat(order.total_amount), 'INR');

    const payRes = await pool.query(
      `INSERT INTO payments (tenant_id, order_id, method, status, amount, gateway_reference, idempotency_key)
       VALUES ($1, $2, $3, 'initiated', $4, $5, $6)
       ON CONFLICT (idempotency_key) DO UPDATE SET updated_at = NOW()
       RETURNING *`,
      [order.tenant_id, order.id, method, order.total_amount, init.paymentId, idempotencyKey]
    );

    res.status(201).json(successResponse({ payment: payRes.rows[0], checkout: init }, 'Payment initiated'));
  })
);

router.post(
  '/payments/verify',
  requireRoles('owner', 'manager', 'staff', 'customer'),
  validate({ body: paymentVerifyDto }),
  asyncHandler(async (req, res) => {
    const { orderId, paymentId, signature, method } = req.body;
    const orderRes = await pool.query(
      `SELECT o.*, c.user_id AS customer_user_id
       FROM orders o
       JOIN customers c ON c.id = o.customer_id
       WHERE o.id = $1`,
      [orderId]
    );
    const order = orderRes.rows[0];
    if (!order) throw new NotFoundError('Order');
    if (req.user!.roleName === 'customer' && order.customer_user_id !== req.user!.userId) {
      throw new ForbiddenError('Unauthorized payment verification');
    }

    const provider = getPaymentProvider();
    const verification = await provider.verifyPayment({ paymentId, orderId, signature, method });
    if (!verification.verified || verification.status !== 'success') {
      await pool.query(
        `UPDATE payments SET status = 'failed', updated_at = NOW()
         WHERE order_id = $1 AND gateway_reference = $2`,
        [orderId, paymentId]
      );
      throw new ValidationError('Payment signature verification failed');
    }

    const client = await pool.connect();
    try {
      await client.query('BEGIN');
      const payUpd = await client.query(
        `UPDATE payments
         SET status = 'success', gateway_reference = $1, updated_at = NOW()
         WHERE order_id = $2 AND (gateway_reference = $3 OR status = 'initiated')
         RETURNING *`,
        [verification.gatewayReference, orderId, paymentId]
      );
      await client.query(
        `UPDATE orders
         SET status = CASE WHEN status = 'pending_payment' THEN 'confirmed' ELSE status END,
             payment_status = 'paid',
             payment_method = $1,
             updated_at = NOW()
         WHERE id = $2`,
        [method, orderId]
      );
      await InvoiceService.createInvoiceForOrder(client, order.tenant_id, orderId).catch(() => {});
      await auditService.log(
        {
          tenantId: order.tenant_id,
          userId: req.user!.userId,
          action: 'payment.verified',
          resource: 'payments',
          resourceId: payUpd.rows[0]?.id,
          details: { orderId, method, amount: order.total_amount },
          ipAddress: req.ip,
        },
        client
      );
      await client.query('COMMIT');
      res.json(successResponse({ verified: true, payment: payUpd.rows[0] }, 'Payment verified'));
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  })
);

// Manual/cash payment recording strictly restricted to Nursery Staff/Manager/Owner
router.post(
  '/payments',
  requireRoles('owner', 'manager', 'staff'),
  validate({ body: paymentRecordDto }),
  asyncHandler(async (req, res) => {
    const b = req.body;
    const t = tenant(req.tenantId);
    const result = await pool.query(
      `INSERT INTO payments(tenant_id,order_id,method,status,amount,idempotency_key)
       SELECT $1,$2,$3,$4,$5,$6
       WHERE EXISTS(SELECT 1 FROM orders WHERE id=$2 AND tenant_id=$1)
       ON CONFLICT(idempotency_key) DO UPDATE SET status=EXCLUDED.status,updated_at=NOW()
       RETURNING *`,
      [t, b.orderId, b.method, b.status, b.amount, b.idempotencyKey]
    );
    if (!result.rows[0]) throw new NotFoundError('Order');
    if (b.status === 'success') {
      await pool.query(
        `UPDATE orders
         SET status = CASE WHEN status = 'pending_payment' THEN 'confirmed' ELSE status END,
             payment_status = 'paid',
             updated_at = NOW()
         WHERE id = $1 AND tenant_id = $2`,
        [b.orderId, t]
      );
      await InvoiceService.createInvoiceForOrder(pool, t, b.orderId).catch(() => {});
    }
    await auditService.log({
      tenantId: t,
      userId: req.user!.userId,
      action: 'payment.recorded',
      resource: 'payments',
      resourceId: result.rows[0].id,
      details: b,
      ipAddress: req.ip,
    });
    res.status(201).json(successResponse(result.rows[0], 'Payment recorded'));
  })
);

// ── Employee / Staff Management, Roles & Attendance ───────────────────────────
router.get(
  '/roles',
  requireRoles('owner', 'manager', 'super_admin'),
  asyncHandler(async (_req, res) => {
    const r = await pool.query(
      `SELECT r.id, r.name, r.description,
              COALESCE(array_agg(p.code) FILTER (WHERE p.code IS NOT NULL), '{}') AS permissions
       FROM roles r
       LEFT JOIN role_permissions rp ON rp.role_id = r.id
       LEFT JOIN permissions p ON p.id = rp.permission_id
       GROUP BY r.id
       ORDER BY r.name`
    );
    res.json(successResponse(r.rows));
  })
);

router.get(
  '/staff',
  requireRoles('owner', 'manager'),
  asyncHandler(async (req, res) => {
    const r = await pool.query(
      `SELECT u.id, u.first_name, u.last_name, u.email, u.phone, u.status, u.created_at,
              r.name AS role
       FROM users u
       JOIN roles r ON r.id = u.role_id
       WHERE u.tenant_id = $1 AND u.deleted_at IS NULL
         AND r.name IN ('owner', 'manager', 'staff', 'delivery_agent')
       ORDER BY u.first_name ASC`,
      [tenant(req.tenantId)]
    );
    res.json(successResponse(r.rows));
  })
);

router.post(
  '/staff',
  requireRoles('owner', 'manager'),
  checkSubscriptionLimit('user'),
  validate({ body: staffCreateDto }),
  asyncHandler(async (req, res) => {
    const t = tenant(req.tenantId);
    const b = req.body;

    if (req.user!.roleName === 'manager' && b.role === 'manager') {
      throw new ForbiddenError('Only nursery owner can create manager accounts');
    }

    const dup = await pool.query(`SELECT id FROM users WHERE email = $1 OR phone = $2 LIMIT 1`, [b.email, b.phone]);
    if (dup.rows[0]) throw new ConflictError('Email or phone already in use');

    const roleRes = await pool.query(`SELECT id FROM roles WHERE name = $1`, [b.role]);
    if (!roleRes.rows[0]) throw new ValidationError('Invalid staff role');

    const hash = await bcrypt.hash(b.password, 12);
    const created = await pool.query(
      `INSERT INTO users (tenant_id, role_id, email, phone, password_hash, first_name, last_name, status)
       VALUES ($1, $2, $3, $4, $5, $6, $7, 'active')
       RETURNING id, first_name, last_name, email, phone, status, created_at`,
      [t, roleRes.rows[0].id, b.email, b.phone, hash, b.firstName, b.lastName ?? '']
    );

    await auditService.log({
      tenantId: t,
      userId: req.user!.userId,
      action: 'staff.create',
      resource: 'users',
      resourceId: created.rows[0].id,
      details: { email: b.email, role: b.role },
      ipAddress: req.ip,
    });

    res.status(201).json(successResponse({ ...created.rows[0], role: b.role }, 'Employee created'));
  })
);

router.patch(
  '/staff/:id',
  requireRoles('owner', 'manager'),
  validate({ params: uuidParam, body: staffUpdateDto }),
  asyncHandler(async (req, res) => {
    const t = tenant(req.tenantId);
    const b = req.body;

    let roleId: string | null = null;
    if (b.role) {
      const rRes = await pool.query(`SELECT id FROM roles WHERE name = $1`, [b.role]);
      roleId = rRes.rows[0]?.id ?? null;
    }

    const updated = await pool.query(
      `UPDATE users SET
         first_name = COALESCE($1, first_name),
         last_name = COALESCE($2, last_name),
         phone = COALESCE($3, phone),
         role_id = COALESCE($4, role_id),
         status = COALESCE($5, status),
         updated_at = NOW()
       WHERE id = $6 AND tenant_id = $7 AND deleted_at IS NULL
       RETURNING id, first_name, last_name, email, phone, status`,
      [b.firstName ?? null, b.lastName ?? null, b.phone ?? null, roleId, b.status ?? null, req.params.id, t]
    );
    if (!updated.rows[0]) throw new NotFoundError('Employee');

    await auditService.log({
      tenantId: t,
      userId: req.user!.userId,
      action: 'staff.update',
      resource: 'users',
      resourceId: req.params.id,
      details: b,
      ipAddress: req.ip,
    });

    res.json(successResponse(updated.rows[0], 'Employee updated'));
  })
);

router.delete(
  '/staff/:id',
  requireRoles('owner'),
  validate({ params: uuidParam }),
  asyncHandler(async (req, res) => {
    const t = tenant(req.tenantId);
    if (req.params.id === req.user!.userId) {
      throw new ValidationError('Cannot delete your own account');
    }
    const del = await pool.query(
      `UPDATE users SET deleted_at = NOW(), status = 'disabled'
       WHERE id = $1 AND tenant_id = $2 AND deleted_at IS NULL
       RETURNING id`,
      [req.params.id, t]
    );
    if (!del.rows[0]) throw new NotFoundError('Employee');
    res.json(successResponse(null, 'Employee deactivated'));
  })
);

router.get(
  '/attendance',
  requireRoles('owner', 'manager', 'staff'),
  asyncHandler(async (req, res) => {
    const t = tenant(req.tenantId);
    const date = (req.query.date as string) || new Date().toISOString().split('T')[0];
    const r = await pool.query(
      `SELECT ea.*, u.first_name, u.last_name, r.name AS role
       FROM employee_attendance ea
       JOIN users u ON u.id = ea.user_id
       JOIN roles r ON r.id = u.role_id
       WHERE ea.tenant_id = $1 AND ea.attendance_date = $2
       ORDER BY u.first_name ASC`,
      [t, date]
    );
    res.json(successResponse(r.rows));
  })
);

router.post(
  '/attendance',
  requireRoles('owner', 'manager', 'staff'),
  validate({ body: attendanceDto }),
  asyncHandler(async (req, res) => {
    const t = tenant(req.tenantId);
    const b = req.body;
    const date = b.attendanceDate ?? new Date().toISOString().split('T')[0];

    // Staff can only mark their own attendance; owner/manager can mark any employee
    if (req.user!.roleName === 'staff' && b.userId !== req.user!.userId) {
      throw new ForbiddenError('Staff can only record their own attendance');
    }

    const checkIn = b.action === 'check_in' ? 'NOW()' : 'NULL';
    const checkOut = b.action === 'check_out' ? 'NOW()' : 'NULL';

    const r = await pool.query(
      `INSERT INTO employee_attendance (tenant_id, user_id, attendance_date, check_in_at, check_out_at, status, notes, recorded_by)
       VALUES ($1, $2, $3, ${checkIn}, ${checkOut}, $4, $5, $6)
       ON CONFLICT (tenant_id, user_id, attendance_date)
       DO UPDATE SET
         check_in_at = COALESCE(employee_attendance.check_in_at, EXCLUDED.check_in_at),
         check_out_at = COALESCE(EXCLUDED.check_out_at, employee_attendance.check_out_at),
         status = EXCLUDED.status,
         notes = COALESCE(EXCLUDED.notes, employee_attendance.notes),
         updated_at = NOW()
       RETURNING *`,
      [t, b.userId, date, b.status, b.notes ?? null, req.user!.userId]
    );

    await auditService.log({
      tenantId: t,
      userId: req.user!.userId,
      action: `attendance.${b.action}`,
      resource: 'employee_attendance',
      resourceId: r.rows[0].id,
      details: { targetUserId: b.userId, date, status: b.status },
      ipAddress: req.ip,
    });

    res.status(201).json(successResponse(r.rows[0], 'Attendance recorded'));
  })
);

// ── Notifications & Audit Logs ────────────────────────────────────────────────
router.get(
  '/notifications',
  asyncHandler(async (req, res) => {
    const r = await pool.query(
      `SELECT *, COALESCE((payload->>'read')::boolean, false) AS is_read
       FROM notifications
       WHERE user_id = $1
       ORDER BY created_at DESC LIMIT 100`,
      [req.user!.userId]
    );
    res.json(successResponse(r.rows));
  })
);

router.patch(
  '/notifications/:id/read',
  validate({ params: uuidParam }),
  asyncHandler(async (req, res) => {
    const r = await pool.query(
      `UPDATE notifications
       SET status = 'sent',
           payload = COALESCE(payload, '{}'::jsonb) || '{"read": true}'::jsonb
       WHERE id = $1 AND user_id = $2
       RETURNING *, true AS is_read`,
      [req.params.id, req.user!.userId]
    );
    if (!r.rows[0]) throw new NotFoundError('Notification');
    res.json(successResponse(r.rows[0]));
  })
);

router.get(
  '/audit-logs',
  requireRoles('owner', 'manager'),
  asyncHandler(async (req, res) => {
    const r = await pool.query(
      `SELECT a.*, u.email, u.first_name, u.last_name
       FROM audit_logs a
       LEFT JOIN users u ON u.id = a.user_id
       WHERE a.tenant_id = $1
       ORDER BY a.created_at DESC LIMIT 200`,
      [tenant(req.tenantId)]
    );
    res.json(successResponse(r.rows));
  })
);

// ── Company, Nursery, Tax & Invoice Settings ──────────────────────────────────
router.get(
  '/settings',
  requireRoles('owner', 'manager', 'staff'),
  asyncHandler(async (req, res) => {
    const t = tenant(req.tenantId);
    const resData = await pool.query(
      `SELECT t.id AS tenant_id, t.name AS company_name, t.slug, t.status, t.settings,
              n.id AS nursery_id, n.name AS nursery_name, n.description, n.opening_time,
              n.closing_time, n.delivery_available, n.pickup_available,
              l.contact_phone AS primary_phone
       FROM tenants t
       LEFT JOIN nurseries n ON n.tenant_id = t.id
       LEFT JOIN locations l ON l.nursery_id = n.id
       WHERE t.id = $1
       ORDER BY l.created_at ASC
       LIMIT 1`,
      [t]
    );
    if (!resData.rows[0]) throw new NotFoundError('Tenant');
    res.json(successResponse(resData.rows[0]));
  })
);

router.put(
  '/settings',
  requireRoles('owner', 'manager'),
  validate({ body: settingsDto }),
  asyncHandler(async (req, res) => {
    const t = tenant(req.tenantId);
    const b = req.body;
    const client = await pool.connect();
    try {
      await client.query('BEGIN');
      const curTenant = await client.query(`SELECT name, settings FROM tenants WHERE id = $1`, [t]);
      if (!curTenant.rows[0]) throw new NotFoundError('Tenant');

      const mergedSettings = {
        ...(curTenant.rows[0].settings || {}),
        ...(b.phone !== undefined ? { phone: b.phone } : {}),
        ...(b.email !== undefined ? { email: b.email } : {}),
        ...(b.address !== undefined ? { address: b.address } : {}),
        ...(b.gstin !== undefined ? { gstin: b.gstin } : {}),
        ...(b.gstRate !== undefined ? { gstRate: b.gstRate } : {}),
        ...(b.gstEnabled !== undefined ? { gstEnabled: b.gstEnabled } : {}),
        ...(b.invoicePrefix !== undefined ? { invoicePrefix: b.invoicePrefix } : {}),
      };

      await client.query(
        `UPDATE tenants SET name = COALESCE($1, name), settings = $2, updated_at = NOW() WHERE id = $3`,
        [b.companyName ?? null, JSON.stringify(mergedSettings), t]
      );

      await client.query(
        `UPDATE nurseries SET
           name = COALESCE($1, name),
           description = COALESCE($2, description),
           opening_time = COALESCE($3, opening_time),
           closing_time = COALESCE($4, closing_time),
           delivery_available = COALESCE($5, delivery_available),
           pickup_available = COALESCE($6, pickup_available),
           updated_at = NOW()
         WHERE tenant_id = $7`,
        [
          b.nurseryName ?? null,
          b.description ?? null,
          b.openingTime ?? null,
          b.closingTime ?? null,
          b.deliveryAvailable ?? null,
          b.pickupAvailable ?? null,
          t,
        ]
      );

      await auditService.log(
        {
          tenantId: t,
          userId: req.user!.userId,
          action: 'settings.update',
          resource: 'tenants',
          resourceId: t,
          details: b,
          ipAddress: req.ip,
        },
        client
      );

      await client.query('COMMIT');
      res.json(successResponse({ settings: mergedSettings }, 'Settings updated successfully'));
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  })
);

// ── Super Admin Endpoints ─────────────────────────────────────────────────────
router.get(
  '/admin/tenants',
  requireRoles('super_admin'),
  asyncHandler(async (_req, res) => {
    const r = await pool.query(
      `SELECT t.*, sp.name AS plan_name, sp.price_monthly,
              COUNT(DISTINCT u.id)::int AS user_count,
              COUNT(DISTINCT l.id)::int AS branch_count
       FROM tenants t
       LEFT JOIN subscription_plans sp ON sp.id = t.subscription_plan_id
       LEFT JOIN users u ON u.tenant_id = t.id AND u.deleted_at IS NULL
       LEFT JOIN locations l ON l.tenant_id = t.id
       GROUP BY t.id, sp.name, sp.price_monthly
       ORDER BY t.created_at DESC`
    );
    res.json(successResponse(r.rows));
  })
);

router.get(
  '/admin/plans',
  requireRoles('super_admin', 'owner'),
  asyncHandler(async (_req, res) => {
    const r = await pool.query(`SELECT * FROM subscription_plans ORDER BY price_monthly ASC`);
    res.json(successResponse(r.rows));
  })
);

router.patch(
  '/admin/tenants/:id/status',
  requireRoles('super_admin'),
  validate({ params: uuidParam, body: z.object({ status: z.enum(['active', 'suspended', 'trial']) }) }),
  asyncHandler(async (req, res) => {
    const r = await pool.query('UPDATE tenants SET status=$1,updated_at=NOW() WHERE id=$2 RETURNING *', [
      req.body.status,
      req.params.id,
    ]);
    if (!r.rows[0]) throw new NotFoundError('Tenant');
    await auditService.log({
      tenantId: req.params.id,
      userId: req.user!.userId,
      action: 'tenant.status_update',
      resource: 'tenants',
      resourceId: req.params.id,
      details: { status: req.body.status },
      ipAddress: req.ip,
    });
    res.json(successResponse(r.rows[0]));
  })
);

router.get(
  '/admin/audit-logs',
  requireRoles('super_admin'),
  asyncHandler(async (_req, res) => {
    const r = await pool.query(
      'SELECT a.*,u.email,t.name AS tenant_name FROM audit_logs a LEFT JOIN users u ON u.id=a.user_id LEFT JOIN tenants t ON t.id=a.tenant_id ORDER BY a.created_at DESC LIMIT 200'
    );
    res.json(successResponse(r.rows));
  })
);

// ── Locations CRUD ────────────────────────────────────────────────────────────
router.get(
  '/locations',
  requireRoles('owner', 'manager', 'staff'),
  asyncHandler(async (req, res) => {
    const result = await pool.query('SELECT * FROM locations WHERE tenant_id = $1 ORDER BY created_at ASC', [
      tenant(req.tenantId),
    ]);
    res.json(successResponse(result.rows));
  })
);

router.post(
  '/locations',
  requireRoles('owner', 'manager'),
  checkSubscriptionLimit('branch'),
  validate({ body: locationDto }),
  asyncHandler(async (req, res) => {
    const t = tenant(req.tenantId);
    const b = req.body;
    const nurseryRes = await pool.query(`SELECT id FROM nurseries WHERE tenant_id = $1 LIMIT 1`, [t]);
    if (!nurseryRes.rows[0]) throw new NotFoundError('Nursery');

    const result = await pool.query(
      `INSERT INTO locations
         (tenant_id, nursery_id, type, name, address, address_line, area, taluka, city, district, state, pincode, geo_lat, geo_lng, contact_phone, is_published)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16)
       RETURNING *`,
      [
        t,
        nurseryRes.rows[0].id,
        b.type,
        b.name,
        JSON.stringify({
          street: b.address_line,
          area: b.area,
          taluka: b.taluka,
          city: b.city,
          district: b.district,
          state: b.state,
          pincode: b.pincode,
        }),
        b.address_line,
        b.area,
        b.taluka,
        b.city,
        b.district,
        b.state,
        b.pincode,
        b.geo_lat ?? null,
        b.geo_lng ?? null,
        b.contact_phone ?? null,
        b.is_published,
      ]
    );
    res.status(201).json(successResponse(result.rows[0], 'Location created successfully'));
  })
);

router.put(
  '/locations/:id',
  requireRoles('owner', 'manager'),
  validate({ params: uuidParam, body: locationDto }),
  asyncHandler(async (req, res) => {
    const b = req.body;
    const result = await pool.query(
      `UPDATE locations SET
         name = COALESCE($1, name),
         address = jsonb_build_object(
           'street', $2::text,
           'area', $3::text,
           'taluka', $4::text,
           'city', $5::text,
           'district', $6::text,
           'state', $7::text,
           'pincode', $8::text
         ),
         address_line = $2::text,
         area = $3::text,
         taluka = $4::text,
         city = $5::text,
         district = $6::text,
         state = $7::text,
         pincode = $8::text,
         geo_lat = COALESCE($9, geo_lat),
         geo_lng = COALESCE($10, geo_lng),
         contact_phone = COALESCE($11, contact_phone),
         is_published = $12,
         updated_at = NOW()
       WHERE id = $13 AND tenant_id = $14
       RETURNING *`,
      [
        b.name,
        b.address_line,
        b.area,
        b.taluka,
        b.city,
        b.district,
        b.state,
        b.pincode,
        b.geo_lat ?? null,
        b.geo_lng ?? null,
        b.contact_phone ?? null,
        b.is_published,
        req.params.id,
        tenant(req.tenantId),
      ]
    );

    if (!result.rows[0]) throw new NotFoundError('Location not found or unauthorized');
    res.json(successResponse(result.rows[0], 'Location updated successfully'));
  })
);

export default router;
