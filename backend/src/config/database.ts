import { Pool, PoolClient } from 'pg';
import { config } from './index';
import { logger } from '../shared/logger';

// ─────────────────────────────────────────────────────────────────────────────
// PostgreSQL connection pool with RLS tenant context injection
// ─────────────────────────────────────────────────────────────────────────────

export const pool = new Pool({
  host: config.db.host,
  port: config.db.port,
  user: config.db.user,
  password: config.db.password,
  database: config.db.name,
  max: config.db.poolMax,
  idleTimeoutMillis: 30_000,
  connectionTimeoutMillis: 10_000,
});

pool.on('connect', () => {
  logger.debug('PostgreSQL: new client connected to pool');
});

pool.on('error', (err) => {
  logger.error('PostgreSQL pool error', { error: err.message });
});

const UUID_REGEX = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/**
 * Returns a pool client inside a transaction with tenant isolation applied via
 * PostgreSQL's `set_config('app.current_tenant_id', $1, true)`.
 * Always call `client.release()` when done — prefer `withTenantClient`.
 */
export async function getTenantClient(tenantId: string): Promise<PoolClient> {
  if (!UUID_REGEX.test(tenantId)) {
    throw new Error('Invalid tenant UUID');
  }
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    await client.query(`SELECT set_config('app.current_tenant_id', $1, true)`, [tenantId]);
    return client;
  } catch (err) {
    await client.query('ROLLBACK').catch(() => {});
    client.release();
    throw err;
  }
}

/**
 * Convenience helper: acquires a tenant-scoped transactional client, runs the callback,
 * commits on success or rolls back on error, and guarantees release.
 */
export async function withTenantClient<T>(
  tenantId: string,
  fn: (client: PoolClient) => Promise<T>
): Promise<T> {
  const client = await getTenantClient(tenantId);
  try {
    const result = await fn(client);
    await client.query('COMMIT');
    return result;
  } catch (err) {
    await client.query('ROLLBACK').catch(() => {});
    throw err;
  } finally {
    client.release();
  }
}

export async function checkDatabaseConnection(): Promise<void> {
  try {
    const result = await pool.query('SELECT NOW() as time, current_database() as db');
    logger.info(`PostgreSQL connected: ${result.rows[0].db} @ ${result.rows[0].time}`);
  } catch (err) {
    logger.error('PostgreSQL connection failed', { error: err });
    throw err;
  }
}
