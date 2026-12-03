import { Router } from 'express';
import { authenticate } from '../../middlewares/auth.middleware';
import { validate, uuidParam, paginationQuery } from '../../middlewares/validate.middleware';
import {
  asyncHandler,
  ForbiddenError,
  NotFoundError,
  ValidationError,
} from '../../middlewares/error.middleware';
import { successResponse, paginationMeta } from '../../shared/response';
import { pool } from '../../config/database';
import { z } from 'zod';
import { InvoiceService } from '../invoice/invoice.service';
import { OffersService } from '../offers/offers.service';
import { notificationService } from '../../shared/providers/notification.provider';
import { auditService } from '../../shared/audit.service';
import { checkAndNotifyLowStock } from '../../shared/lowStockAlert';

// ─────────────────────────────────────────────────────────────────────────────
// Order Module — Cart, Checkout, Order Lifecycle & Order Tracking
// ─────────────────────────────────────────────────────────────────────────────

const CreateOrderDto = z.object({
  locationId: z.string().uuid(),
  customerId: z.string().uuid().optional(),
  shippingAddress: z.object({
    street: z.string().min(1),
    city: z.string().min(1),
    state: z.string().min(1),
    pincode: z.string().min(4),
    geo_lat: z.number().optional(),
    geo_lng: z.number().optional(),
  }),
  items: z
    .array(
      z.object({
        productId: z.string().uuid(),
        quantity: z.number().int().positive(),
      })
    )
    .min(1),
  paymentMethod: z.enum(['upi', 'card', 'net_banking', 'cash']).default('upi'),
  offerId: z.string().uuid().optional(),
  notes: z.string().optional(),
});

const UpdateStatusDto = z.object({
  status: z.enum(['confirmed', 'packed', 'dispatched', 'delivered', 'cancelled']),
  notes: z.string().optional(),
});

const router = Router();
router.use(authenticate);

// ── POST / — create new order ─────────────────────────────────────────────────
router.post(
  '/',
  validate({ body: CreateOrderDto }),
  asyncHandler(async (req, res) => {
    const d = req.body;
    const client = await pool.connect();
    try {
      await client.query('BEGIN');

      // 1. Resolve target nursery tenant from fulfilling locationId
      const locRes = await client.query(
        `SELECT l.id, l.tenant_id, l.name, t.settings AS tenant_settings
         FROM locations l
         JOIN tenants t ON t.id = l.tenant_id
         WHERE l.id = $1 AND t.status IN ('active', 'trial')`,
        [d.locationId]
      );
      if (!locRes.rows[0]) {
        throw new NotFoundError('Fulfilling nursery location');
      }
      const orderTenantId: string = locRes.rows[0].tenant_id;
      const tenantSettings = locRes.rows[0].tenant_settings || {};

      // Non-customers can only create orders inside their own tenant
      if (req.user!.roleName !== 'customer' && req.tenantId && orderTenantId !== req.tenantId) {
        throw new ForbiddenError('Cannot create order for another nursery tenant');
      }

      // 2. Resolve customer record (staff may specify customerId, otherwise resolve/create for logged-in user)
      let customerId: string;
      let customerUserId = req.user!.userId;
      if (d.customerId && req.user!.roleName !== 'customer') {
        const explicitCust = await client.query(
          `SELECT id, user_id FROM customers WHERE id = $1 AND tenant_id = $2`,
          [d.customerId, orderTenantId]
        );
        if (!explicitCust.rows[0]) throw new NotFoundError('Customer');
        customerId = explicitCust.rows[0].id;
        customerUserId = explicitCust.rows[0].user_id;
      } else {
        let custResult = await client.query(
          `SELECT id FROM customers WHERE user_id = $1`,
          [req.user!.userId]
        );
        if (!custResult.rows[0]) {
          custResult = await client.query(
            `INSERT INTO customers (id, tenant_id, user_id)
             VALUES (uuid_generate_v4(), $1, $2)
             RETURNING id`,
            [orderTenantId, req.user!.userId]
          );
        }
        customerId = custResult.rows[0].id;
      }

      let subtotal = 0;
      const enrichedItems: Array<{
        productId: string;
        common_name: string;
        sku: string;
        quantity: number;
        unit_price: number;
        total_price: number;
      }> = [];

      // 3. Validate products, prices, and atomically reserve stock
      for (const item of d.items) {
        const prodResult = await client.query(
          `SELECT id, common_name, sku, price
           FROM products
           WHERE id = $1 AND tenant_id = $2 AND deleted_at IS NULL AND status = 'active'`,
          [item.productId, orderTenantId]
        );
        if (!prodResult.rows[0]) {
          throw new NotFoundError(`Product ${item.productId}`);
        }

        const unitPrice = parseFloat(prodResult.rows[0].price);
        const totalPrice = parseFloat((unitPrice * item.quantity).toFixed(2));
        subtotal += totalPrice;

        const invResult = await client.query(
          `SELECT id, quantity_available
           FROM inventory
           WHERE product_id = $1 AND location_id = $2 AND tenant_id = $3
             AND quantity_available >= $4
           ORDER BY expiry_date ASC NULLS LAST
           LIMIT 1 FOR UPDATE`,
          [item.productId, d.locationId, orderTenantId, item.quantity]
        );
        if (!invResult.rows[0]) {
          throw new ValidationError(
            `Insufficient stock for ${prodResult.rows[0].common_name} at selected branch`
          );
        }

        await client.query(
          `UPDATE inventory
           SET quantity_available = quantity_available - $1,
               quantity_reserved = quantity_reserved + $1,
               updated_at = NOW()
           WHERE id = $2`,
          [item.quantity, invResult.rows[0].id]
        );

        enrichedItems.push({
          productId: item.productId,
          common_name: prodResult.rows[0].common_name,
          sku: prodResult.rows[0].sku,
          quantity: item.quantity,
          unit_price: unitPrice,
          total_price: totalPrice,
        });
      }

      // 4. Authoritative offer discount calculation
      let discountAmount = 0;
      let appliedOfferId: string | null = null;
      if (d.offerId) {
        const discountCalc = await OffersService.calculateDiscount(orderTenantId, d.offerId, d.items);
        if (discountCalc.isValid && discountCalc.discountAmount > 0) {
          discountAmount = discountCalc.discountAmount;
          appliedOfferId = d.offerId;
          await client.query(
            `UPDATE nursery_offers
             SET current_redemptions = current_redemptions + 1, updated_at = NOW()
             WHERE id = $1`,
            [d.offerId]
          );
        }
      }

      // 5. GST calculation from tenant settings (default 18% enabled)
      const gstEnabled = tenantSettings.gstEnabled !== false;
      const gstRate = typeof tenantSettings.gstRate === 'number' ? tenantSettings.gstRate : 18;
      const taxableSubtotal = Math.max(0, subtotal - discountAmount);
      const taxAmount = gstEnabled ? parseFloat(((taxableSubtotal * gstRate) / 100).toFixed(2)) : 0;
      const totalAmount = parseFloat((taxableSubtotal + taxAmount).toFixed(2));
      const orderNumber = `ORD-${Date.now()}-${Math.floor(100 + Math.random() * 900)}`;

      // COD goes straight to confirmed with pending payment; online starts as pending_payment
      const initialStatus = d.paymentMethod === 'cash' ? 'confirmed' : 'pending_payment';

      const orderResult = await client.query(
        `INSERT INTO orders
           (tenant_id, order_number, customer_id, location_id, status,
            subtotal, tax_amount, discount_amount, total_amount, shipping_address,
            notes, offer_id, payment_method, payment_status)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,'pending')
         RETURNING *`,
        [
          orderTenantId,
          orderNumber,
          customerId,
          d.locationId,
          initialStatus,
          subtotal,
          taxAmount,
          discountAmount,
          totalAmount,
          JSON.stringify(d.shippingAddress),
          d.notes ?? null,
          appliedOfferId,
          d.paymentMethod,
        ]
      );
      const order = orderResult.rows[0];

      for (const item of enrichedItems) {
        await client.query(
          `INSERT INTO order_items (order_id, product_id, quantity, unit_price, total_price)
           VALUES ($1,$2,$3,$4,$5)`,
          [order.id, item.productId, item.quantity, item.unit_price, item.total_price]
        );
      }

      if (d.paymentMethod === 'cash') {
        await InvoiceService.createInvoiceForOrder(client, orderTenantId, order.id).catch(() => {});
      }

      await auditService.log(
        {
          tenantId: orderTenantId,
          userId: req.user!.userId,
          action: 'order.create',
          resource: 'orders',
          resourceId: order.id,
          details: { orderNumber, totalAmount, paymentMethod: d.paymentMethod, itemCount: enrichedItems.length },
          ipAddress: req.ip,
        },
        client
      );

      await client.query('COMMIT');

      // Async low-stock check & notification dispatch
      for (const item of enrichedItems) {
        checkAndNotifyLowStock(orderTenantId, item.productId, d.locationId).catch(() => {});
      }

      notificationService
        .send({
          tenantId: orderTenantId,
          userId: customerUserId,
          eventType: 'order_created',
          title: 'Order Placed Successfully',
          body: `Order #${orderNumber} has been placed for INR ${totalAmount.toFixed(2)}.`,
          metadata: { orderId: order.id, orderNumber },
        })
        .catch(() => {});

      res.status(201).json(
        successResponse(
          { ...order, location_name: locRes.rows[0].name, items: enrichedItems },
          'Order created'
        )
      );
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  })
);

// ── GET / — list orders (customer sees own across nurseries; staff/manager see tenant's) ──
router.get(
  '/',
  validate({ query: paginationQuery }),
  asyncHandler(async (req, res) => {
    const { page, limit, status } = req.query as any;
    const offset = (page - 1) * limit;
    const isCustomer = req.user!.roleName === 'customer';

    const params: unknown[] = [];
    const conditions: string[] = [];

    if (isCustomer) {
      const custResult = await pool.query(
        `SELECT id FROM customers WHERE user_id = $1`,
        [req.user!.userId]
      );
      const customerDbId = custResult.rows[0]?.id ?? null;
      if (!customerDbId) {
        res.json(successResponse([], undefined, paginationMeta(0, page, limit)));
        return;
      }
      params.push(customerDbId);
      conditions.push(`o.customer_id = $${params.length}`);
    } else if (req.user!.roleName !== 'super_admin') {
      if (!req.tenantId) throw new ValidationError('Tenant context is required');
      params.push(req.tenantId);
      conditions.push(`o.tenant_id = $${params.length}`);
    }

    if (status && status !== 'all') {
      params.push(status);
      conditions.push(`o.status = $${params.length}`);
    }

    const whereClause = conditions.length ? `WHERE ${conditions.join(' AND ')}` : '';
    const countParams = [...params];

    params.push(limit);
    const limitIdx = params.length;
    params.push(offset);
    const offsetIdx = params.length;

    const [result, countResult] = await Promise.all([
      pool.query(
        `SELECT o.*,
                u.first_name, u.last_name, u.phone AS customer_phone,
                l.name AS location_name,
                n.name AS nursery_name,
                COALESCE(
                  json_agg(
                    json_build_object(
                      'id', oi.id,
                      'product_id', oi.product_id,
                      'common_name', p.common_name,
                      'sku', p.sku,
                      'quantity', oi.quantity,
                      'unit_price', oi.unit_price,
                      'total_price', oi.total_price
                    )
                  ) FILTER (WHERE oi.id IS NOT NULL),
                  '[]'
                ) AS items
         FROM orders o
         JOIN customers c ON c.id = o.customer_id
         JOIN users u ON u.id = c.user_id
         JOIN locations l ON l.id = o.location_id
         LEFT JOIN nurseries n ON n.tenant_id = o.tenant_id
         LEFT JOIN order_items oi ON oi.order_id = o.id
         LEFT JOIN products p ON p.id = oi.product_id
         ${whereClause}
         GROUP BY o.id, u.first_name, u.last_name, u.phone, l.name, n.name
         ORDER BY o.created_at DESC
         LIMIT $${limitIdx} OFFSET $${offsetIdx}`,
        params
      ),
      pool.query(`SELECT COUNT(*) FROM orders o ${whereClause}`, countParams),
    ]);

    res.json(
      successResponse(
        result.rows,
        undefined,
        paginationMeta(parseInt(countResult.rows[0].count, 10), page, limit)
      )
    );
  })
);

// ── GET /:id — order detail with items & ownership/tenant authorization ───────
router.get(
  '/:id',
  validate({ params: uuidParam }),
  asyncHandler(async (req, res) => {
    const orderResult = await pool.query(
      `SELECT o.*, l.name AS location_name, n.name AS nursery_name,
              c.user_id AS customer_user_id, u.first_name, u.last_name, u.phone AS customer_phone
       FROM orders o
       JOIN locations l ON l.id = o.location_id
       JOIN customers c ON c.id = o.customer_id
       JOIN users u ON u.id = c.user_id
       LEFT JOIN nurseries n ON n.tenant_id = o.tenant_id
       WHERE o.id = $1`,
      [req.params.id]
    );
    const order = orderResult.rows[0];
    if (!order) throw new NotFoundError('Order');

    if (req.user!.roleName === 'customer') {
      if (order.customer_user_id !== req.user!.userId) {
        throw new ForbiddenError('You are not authorized to view another customer order');
      }
    } else if (req.user!.roleName !== 'super_admin') {
      if (order.tenant_id !== req.tenantId) {
        throw new ForbiddenError('Unauthorized cross-tenant order access');
      }
    }

    const itemsResult = await pool.query(
      `SELECT oi.*, p.common_name, p.scientific_name, p.sku, p.images
       FROM order_items oi
       JOIN products p ON p.id = oi.product_id
       WHERE oi.order_id = $1`,
      [req.params.id]
    );

    res.json(successResponse({ ...order, items: itemsResult.rows }));
  })
);

// ── PATCH /:id/status — update order status (or customer self-cancel) ─────────
router.patch(
  '/:id/status',
  validate({ params: uuidParam, body: UpdateStatusDto }),
  asyncHandler(async (req, res) => {
    const isCustomer = req.user!.roleName === 'customer';
    const newStatus = req.body.status;

    if (isCustomer && newStatus !== 'cancelled') {
      throw new ForbiddenError('Customers can only cancel orders');
    }
    if (!isCustomer && !['owner', 'manager', 'staff', 'super_admin'].includes(req.user!.roleName)) {
      throw new ForbiddenError('Insufficient permissions to update order status');
    }

    const client = await pool.connect();
    try {
      await client.query('BEGIN');
      const orderRes = await client.query(
        `SELECT o.*, c.user_id AS customer_user_id
         FROM orders o
         JOIN customers c ON c.id = o.customer_id
         WHERE o.id = $1
         FOR UPDATE`,
        [req.params.id]
      );
      if (!orderRes.rows[0]) throw new NotFoundError('Order');

      const order = orderRes.rows[0];
      if (isCustomer && order.customer_user_id !== req.user!.userId) {
        throw new ForbiddenError('Cannot modify another customer order');
      }
      if (!isCustomer && req.user!.roleName !== 'super_admin' && order.tenant_id !== req.tenantId) {
        throw new ForbiddenError('Unauthorized cross-tenant order update');
      }

      const previousStatus = order.status;
      if (isCustomer && !['pending_payment', 'confirmed'].includes(previousStatus)) {
        throw new ValidationError('Order can no longer be cancelled after packing/dispatch');
      }

      const result = await client.query(
        `UPDATE orders SET status = $1, updated_at = NOW()
         WHERE id = $2
         RETURNING *`,
        [newStatus, req.params.id]
      );

      const items = await client.query(`SELECT * FROM order_items WHERE order_id = $1`, [req.params.id]);

      if (newStatus === 'cancelled' && ['pending_payment', 'confirmed', 'packed'].includes(previousStatus)) {
        for (const item of items.rows) {
          await client.query(
            `UPDATE inventory
             SET quantity_available = quantity_available + $1,
                 quantity_reserved = GREATEST(0, quantity_reserved - $1),
                 updated_at = NOW()
             WHERE product_id = $2 AND location_id = $3 AND tenant_id = $4`,
            [item.quantity, item.product_id, order.location_id, order.tenant_id]
          );
        }
      } else if (newStatus === 'delivered' && previousStatus !== 'delivered') {
        for (const item of items.rows) {
          const invRes = await client.query(
            `UPDATE inventory
             SET quantity_reserved = GREATEST(0, quantity_reserved - $1),
                 updated_at = NOW()
             WHERE product_id = $2 AND location_id = $3 AND tenant_id = $4
             RETURNING id`,
            [item.quantity, item.product_id, order.location_id, order.tenant_id]
          );
          if (invRes.rows[0]) {
            await client.query(
              `INSERT INTO inventory_movements
                 (tenant_id, inventory_id, type, quantity, reference_id, performed_by, notes)
               VALUES ($1, $2, 'sale_out', $3, $4, $5, 'Order delivered')`,
              [order.tenant_id, invRes.rows[0].id, -item.quantity, order.id, req.user!.userId]
            );
          }
        }
        // Award loyalty points (1 point per INR 100 spent) and update total_spent
        const pointsEarned = Math.floor(parseFloat(order.total_amount) / 100);
        await client.query(
          `UPDATE customers
           SET total_spent = total_spent + $1,
               loyalty_points = loyalty_points + $2,
               updated_at = NOW()
           WHERE id = $3`,
          [parseFloat(order.total_amount), pointsEarned, order.customer_id]
        );
      }

      if (['confirmed', 'delivered'].includes(newStatus)) {
        await InvoiceService.createInvoiceForOrder(client, order.tenant_id, req.params.id).catch(() => {});
      }

      await auditService.log(
        {
          tenantId: order.tenant_id,
          userId: req.user!.userId,
          action: 'order.status_update',
          resource: 'orders',
          resourceId: order.id,
          details: { previousStatus, newStatus, notes: req.body.notes },
          ipAddress: req.ip,
        },
        client
      );

      await client.query('COMMIT');

      notificationService
        .send({
          tenantId: order.tenant_id,
          userId: order.customer_user_id,
          eventType: 'order_status_update',
          title: `Order Status: ${newStatus.toUpperCase()}`,
          body: `Your order #${order.order_number} is now ${newStatus}.`,
          metadata: { orderId: req.params.id, status: newStatus },
        })
        .catch(() => {});

      res.json(successResponse(result.rows[0], `Order status updated to ${newStatus}`));
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  })
);

export default router;
