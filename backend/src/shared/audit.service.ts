import { PoolClient } from 'pg';
import { pool } from '../config/database';
import { logger } from './logger';

export interface AuditLogInput {
  tenantId?: string | null;
  userId?: string | null;
  action: string;
  resource: string;
  resourceId?: string | null;
  details?: Record<string, unknown>;
  ipAddress?: string | null;
}

/**
 * Persists security and operational activity records to `audit_logs`.
 */
export const auditService = {
  async log(input: AuditLogInput, client?: PoolClient): Promise<void> {
    const db = client ?? pool;
    try {
      await db.query(
        `INSERT INTO audit_logs (tenant_id, user_id, action, resource, resource_id, details, ip_address)
         VALUES ($1, $2, $3, $4, $5, $6, $7)`,
        [
          input.tenantId ?? null,
          input.userId ?? null,
          input.action,
          input.resource,
          input.resourceId ?? null,
          JSON.stringify(input.details ?? {}),
          input.ipAddress ?? null,
        ]
      );
    } catch (err) {
      logger.warn('Failed to write audit log', { action: input.action, resource: input.resource, err });
    }
  },
};
