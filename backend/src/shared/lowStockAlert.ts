import { PoolClient } from 'pg';
import { pool } from '../config/database';
import { notificationService } from './providers/notification.provider';

/**
 * Checks if an inventory item is at or below its low-stock threshold
 * and dispatches an in-app notification to the nursery owner/managers.
 */
export async function checkAndNotifyLowStock(
  tenantId: string,
  productId: string,
  locationId: string,
  client?: PoolClient
): Promise<void> {
  const db = client ?? pool;
  const res = await db.query(
    `SELECT i.quantity_available, i.low_stock_threshold, p.common_name, l.name AS location_name
     FROM inventory i
     JOIN products p ON p.id = i.product_id
     JOIN locations l ON l.id = i.location_id
     WHERE i.tenant_id = $1 AND i.product_id = $2 AND i.location_id = $3
     LIMIT 1`,
    [tenantId, productId, locationId]
  );

  const row = res.rows[0];
  if (!row || row.quantity_available > row.low_stock_threshold) return;

  const recipients = await pool.query<{ id: string }>(
    `SELECT u.id
     FROM users u
     JOIN roles r ON r.id = u.role_id
     WHERE u.tenant_id = $1 AND r.name IN ('owner', 'manager') AND u.deleted_at IS NULL`,
    [tenantId]
  );

  for (const user of recipients.rows) {
    await notificationService.send({
      tenantId,
      userId: user.id,
      eventType: 'low_stock_alert',
      title: `Low Stock Alert: ${row.common_name}`,
      body: `Only ${row.quantity_available} units remaining at ${row.location_name} (threshold: ${row.low_stock_threshold}).`,
      metadata: {
        productId,
        locationId,
        quantityAvailable: row.quantity_available,
        threshold: row.low_stock_threshold,
      },
    });
  }
}
