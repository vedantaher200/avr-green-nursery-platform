import { Router } from 'express';
import { authenticate } from '../../middlewares/auth.middleware';
import { requirePermission, requireRoles } from '../../middlewares/rbac.middleware';
import { validate, uuidParam } from '../../middlewares/validate.middleware';
import { asyncHandler, ForbiddenError, NotFoundError, ValidationError } from '../../middlewares/error.middleware';
import { successResponse } from '../../shared/response';
import { pool } from '../../config/database';
import { auditService } from '../../shared/audit.service';
import { z } from 'zod';

// ─────────────────────────────────────────────────────────────────────────────
// Delivery Module — Assignment, GPS Tracking, Proof of Delivery
// ─────────────────────────────────────────────────────────────────────────────

const AssignDeliveryDto = z.object({
  orderId: z.string().uuid(),
  deliveryAgentId: z.string().uuid(),
});

const UpdateLocationDto = z.object({
  lat: z.number().min(-90).max(90),
  lng: z.number().min(-180).max(180),
});

const ProofOfDeliveryDto = z.object({
  photoKey: z.string().optional(),
  signatureKey: z.string().optional(),
  notes: z.string().optional(),
});

const FailDeliveryDto = z.object({
  reason: z.string().min(5),
});

const router = Router();
router.use(authenticate);

// ── GET / — list tenant deliveries ────────────────────────────────────────────
router.get(
  '/',
  requireRoles('owner', 'manager', 'staff'),
  asyncHandler(async (req, res) => {
    const result = await pool.query(
      `SELECT d.*, o.order_number, o.total_amount, o.status AS order_status,
              o.shipping_address,
              u.first_name AS agent_first, u.last_name AS agent_last, u.phone AS agent_phone
       FROM deliveries d
       JOIN orders o ON o.id = d.order_id
       LEFT JOIN users u ON u.id = d.delivery_agent_id
       WHERE d.tenant_id = $1
       ORDER BY d.created_at DESC LIMIT 50`,
      [req.tenantId]
    );
    res.json(successResponse(result.rows));
  })
);

// ── POST /assign — assign order to delivery agent ─────────────────────────────
router.post(
  '/assign',
  requirePermission('orders.write'),
  validate({ body: AssignDeliveryDto }),
  asyncHandler(async (req, res) => {
    const d = req.body;
    const client = await pool.connect();
    try {
      await client.query('BEGIN');

      // Verify order belongs to tenant and is in correct state
      const orderResult = await client.query(
        `SELECT id, status FROM orders WHERE id = $1 AND tenant_id = $2`,
        [d.orderId, req.tenantId]
      );
      if (!orderResult.rows[0]) throw new NotFoundError('Order');
      if (!['confirmed', 'packed'].includes(orderResult.rows[0].status)) {
        throw new ValidationError('Order must be confirmed or packed before delivery assignment');
      }

      // Create or update delivery record
      const deliveryResult = await client.query(
        `INSERT INTO deliveries (tenant_id, order_id, delivery_agent_id, status)
         VALUES ($1, $2, $3, 'assigned')
         ON CONFLICT (order_id) DO UPDATE
           SET delivery_agent_id = EXCLUDED.delivery_agent_id,
               status = 'assigned',
               updated_at = NOW()
         RETURNING *`,
        [req.tenantId, d.orderId, d.deliveryAgentId]
      );

      // Update order status
      await client.query(
        `UPDATE orders SET status = 'dispatched', updated_at = NOW() WHERE id = $1`,
        [d.orderId]
      );

      await client.query('COMMIT');
      res.status(201).json(successResponse(deliveryResult.rows[0], 'Delivery assigned'));
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  })
);

// ── PATCH /:id/location — update live GPS position (delivery agent) ───────────
router.patch(
  '/:id/location',
  validate({ params: uuidParam, body: UpdateLocationDto }),
  asyncHandler(async (req, res) => {
    const { lat, lng } = req.body;
    await pool.query(
      `UPDATE deliveries SET current_lat = $1, current_lng = $2, updated_at = NOW()
       WHERE id = $3 AND delivery_agent_id = $4`,
      [lat, lng, req.params.id, req.user!.userId]
    );
    res.json(successResponse({ lat, lng }, 'Location updated'));
  })
);

// ── PATCH /:id/status — pickup / in_transit transition ────────────────────────
router.patch(
  '/:id/status',
  requireRoles('delivery_agent', 'owner', 'manager', 'staff'),
  validate({ params: uuidParam, body: z.object({ status: z.enum(['picked_up', 'in_transit']) }) }),
  asyncHandler(async (req, res) => {
    const result = await pool.query(
      `UPDATE deliveries SET status = $1, updated_at = NOW()
       WHERE id = $2 AND (delivery_agent_id = $3 OR tenant_id = $4)
       RETURNING *`,
      [req.body.status, req.params.id, req.user!.userId, req.tenantId]
    );
    if (!result.rows[0]) throw new NotFoundError('Delivery');
    res.json(successResponse(result.rows[0], `Delivery marked ${req.body.status}`));
  })
);

// ── POST /:id/delivered — mark as delivered with proof ───────────────────────
router.post(
  '/:id/delivered',
  validate({ params: uuidParam, body: ProofOfDeliveryDto }),
  asyncHandler(async (req, res) => {
    const client = await pool.connect();
    try {
      await client.query('BEGIN');

      const result = await client.query(
        `UPDATE deliveries
         SET status = 'delivered',
             proof_of_delivery = $1,
             updated_at = NOW()
         WHERE id = $2 AND (delivery_agent_id = $3 OR tenant_id = $4)
         RETURNING order_id, tenant_id`,
        [JSON.stringify(req.body), req.params.id, req.user!.userId, req.tenantId]
      );

      if (!result.rows[0]) throw new NotFoundError('Delivery');
      const { order_id: orderId, tenant_id: tenantId } = result.rows[0];

      const ordRes = await client.query(
        `UPDATE orders SET status = 'delivered', updated_at = NOW()
         WHERE id = $1
         RETURNING customer_id, location_id, total_amount`,
        [orderId]
      );

      if (ordRes.rows[0]) {
        const ord = ordRes.rows[0];
        const items = await client.query(`SELECT * FROM order_items WHERE order_id = $1`, [orderId]);
        for (const item of items.rows) {
          const invRes = await client.query(
            `UPDATE inventory
             SET quantity_reserved = GREATEST(0, quantity_reserved - $1), updated_at = NOW()
             WHERE product_id = $2 AND location_id = $3 AND tenant_id = $4
             RETURNING id`,
            [item.quantity, item.product_id, ord.location_id, tenantId]
          );
          if (invRes.rows[0]) {
            await client.query(
              `INSERT INTO inventory_movements
                 (tenant_id, inventory_id, type, quantity, reference_id, performed_by, notes)
               VALUES ($1, $2, 'sale_out', $3, $4, $5, 'Delivered to customer')`,
              [tenantId, invRes.rows[0].id, -item.quantity, orderId, req.user!.userId]
            );
          }
        }
        const pointsEarned = Math.floor(parseFloat(ord.total_amount) / 100);
        await client.query(
          `UPDATE customers
           SET total_spent = total_spent + $1,
               loyalty_points = loyalty_points + $2,
               updated_at = NOW()
           WHERE id = $3`,
          [parseFloat(ord.total_amount), pointsEarned, ord.customer_id]
        );
      }

      await auditService.log(
        {
          tenantId,
          userId: req.user!.userId,
          action: 'delivery.completed',
          resource: 'deliveries',
          resourceId: req.params.id,
          details: { orderId },
          ipAddress: req.ip,
        },
        client
      );

      await client.query('COMMIT');
      res.json(successResponse(null, 'Delivery marked as completed'));
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  })
);

// ── POST /:id/failed — mark delivery as failed ────────────────────────────────
router.post(
  '/:id/failed',
  validate({ params: uuidParam, body: FailDeliveryDto }),
  asyncHandler(async (req, res) => {
    await pool.query(
      `UPDATE deliveries SET status = 'failed', failure_reason = $1, updated_at = NOW()
       WHERE id = $2 AND delivery_agent_id = $3`,
      [req.body.reason, req.params.id, req.user!.userId]
    );
    res.json(successResponse(null, 'Delivery marked as failed'));
  })
);

// ── GET /agent/me — delivery agent's active & recent deliveries ────────────────
router.get(
  '/agent/me',
  requireRoles('delivery_agent', 'owner', 'manager', 'staff'),
  asyncHandler(async (req, res) => {
    const result = await pool.query(
      `SELECT d.*, o.order_number, o.total_amount, o.shipping_address, o.payment_method, o.payment_status,
              u.first_name AS customer_first, u.last_name AS customer_last, u.phone AS customer_phone
       FROM deliveries d
       JOIN orders o ON o.id = d.order_id
       JOIN customers c ON c.id = o.customer_id
       JOIN users u ON u.id = c.user_id
       WHERE d.delivery_agent_id = $1
       ORDER BY CASE WHEN d.status IN ('assigned', 'picked_up', 'in_transit') THEN 0 ELSE 1 END, d.created_at DESC`,
      [req.user!.userId]
    );
    res.json(successResponse(result.rows));
  })
);

// ── GET /track/:orderId — customer tracking view ──────────────────────────────
router.get(
  '/track/:orderId',
  validate({ params: z.object({ orderId: z.string().uuid() }) }),
  asyncHandler(async (req, res) => {
    const orderRes = await pool.query(
      `SELECT o.id, o.order_number, o.status AS order_status, o.tenant_id, o.shipping_address,
              c.user_id AS customer_user_id
       FROM orders o
       JOIN customers c ON c.id = o.customer_id
       WHERE o.id = $1`,
      [req.params.orderId]
    );
    const order = orderRes.rows[0];
    if (!order) throw new NotFoundError('Order');

    if (req.user!.roleName === 'customer' && order.customer_user_id !== req.user!.userId) {
      throw new ForbiddenError('Unauthorized tracking access');
    } else if (
      req.user!.roleName !== 'customer' &&
      req.user!.roleName !== 'super_admin' &&
      order.tenant_id !== req.tenantId
    ) {
      throw new ForbiddenError('Unauthorized tracking access');
    }

    const result = await pool.query(
      `SELECT d.id, d.status, d.current_lat, d.current_lng, d.proof_of_delivery, d.updated_at,
              u.first_name AS agent_first, u.last_name AS agent_last, u.phone AS agent_phone
       FROM deliveries d
       LEFT JOIN users u ON u.id = d.delivery_agent_id
       WHERE d.order_id = $1`,
      [req.params.orderId]
    );

    const delivery = result.rows[0] ?? {
      status: order.order_status,
      current_lat: null,
      current_lng: null,
      proof_of_delivery: {},
      agent_first: null,
      agent_last: null,
      agent_phone: null,
    };

    res.json(
      successResponse({
        ...delivery,
        order_number: order.order_number,
        order_status: order.order_status,
        shipping_address: order.shipping_address,
      })
    );
  })
);

export default router;
