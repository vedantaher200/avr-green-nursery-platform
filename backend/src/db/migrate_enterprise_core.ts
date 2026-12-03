import bcrypt from 'bcryptjs';
import { pool } from '../config/database';

/**
 * Idempotent enterprise schema & seed hardening migration.
 * Safe to run repeatedly on an existing database without deleting user data.
 */
export async function migrateEnterpriseCore(): Promise<void> {
  console.log('--- Applying Enterprise Core Migration ---');
  const client = await pool.connect();

  try {
    await client.query('BEGIN');

    // 1. Extend existing tables with missing production columns
    await client.query(`
      ALTER TABLE nurseries ADD COLUMN IF NOT EXISTS description TEXT;
      ALTER TABLE nurseries ADD COLUMN IF NOT EXISTS is_verified BOOLEAN DEFAULT TRUE;
      ALTER TABLE nurseries ADD COLUMN IF NOT EXISTS delivery_available BOOLEAN DEFAULT TRUE;
      ALTER TABLE nurseries ADD COLUMN IF NOT EXISTS pickup_available BOOLEAN DEFAULT TRUE;
      ALTER TABLE nurseries ADD COLUMN IF NOT EXISTS rating NUMERIC(3, 2) DEFAULT 4.8;
      ALTER TABLE nurseries ADD COLUMN IF NOT EXISTS review_count INT DEFAULT 0;
      ALTER TABLE nurseries ADD COLUMN IF NOT EXISTS image_url TEXT DEFAULT 'assets/images/nursery_hero_banner.jpg';
      ALTER TABLE nurseries ADD COLUMN IF NOT EXISTS opening_time VARCHAR(20) DEFAULT '07:00 AM';
      ALTER TABLE nurseries ADD COLUMN IF NOT EXISTS closing_time VARCHAR(20) DEFAULT '07:00 PM';
      ALTER TABLE nurseries ADD COLUMN IF NOT EXISTS is_open BOOLEAN DEFAULT TRUE;

      ALTER TABLE customers ADD COLUMN IF NOT EXISTS address JSONB DEFAULT '{}';
      ALTER TABLE customers ADD COLUMN IF NOT EXISTS notes TEXT;

      ALTER TABLE orders ADD COLUMN IF NOT EXISTS payment_method VARCHAR(30) DEFAULT 'upi';
      ALTER TABLE orders ADD COLUMN IF NOT EXISTS payment_status VARCHAR(30) DEFAULT 'pending';
    `);

    // 2. Employee attendance table
    await client.query(`
      CREATE TABLE IF NOT EXISTS employee_attendance (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
        user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        attendance_date DATE NOT NULL DEFAULT CURRENT_DATE,
        check_in_at TIMESTAMP WITH TIME ZONE,
        check_out_at TIMESTAMP WITH TIME ZONE,
        status VARCHAR(30) NOT NULL DEFAULT 'present',
        notes TEXT,
        recorded_by UUID REFERENCES users(id) ON DELETE SET NULL,
        created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
        updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
        UNIQUE (tenant_id, user_id, attendance_date)
      );

      CREATE INDEX IF NOT EXISTS idx_attendance_tenant_date
        ON employee_attendance(tenant_id, attendance_date DESC);
    `);

    // 3. Nursery expenses table (for real profit & expense reporting)
    await client.query(`
      CREATE TABLE IF NOT EXISTS expenses (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
        location_id UUID REFERENCES locations(id) ON DELETE SET NULL,
        category VARCHAR(100) NOT NULL,
        description TEXT NOT NULL,
        amount NUMERIC(12, 2) NOT NULL CHECK (amount > 0),
        expense_date DATE NOT NULL DEFAULT CURRENT_DATE,
        recorded_by UUID REFERENCES users(id) ON DELETE SET NULL,
        created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
      );

      CREATE INDEX IF NOT EXISTS idx_expenses_tenant_date
        ON expenses(tenant_id, expense_date DESC);
    `);

    // 4. Password reset tokens table
    await client.query(`
      CREATE TABLE IF NOT EXISTS password_resets (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        token_hash TEXT NOT NULL,
        expires_at TIMESTAMP WITH TIME ZONE NOT NULL,
        used_at TIMESTAMP WITH TIME ZONE,
        created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
      );

      CREATE INDEX IF NOT EXISTS idx_password_resets_user
        ON password_resets(user_id, expires_at DESC);
    `);

    // 5. Complete missing RLS policies on tables where RLS is enabled
    await client.query(`
      DO $$
      BEGIN
        IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='nurseries' AND policyname='tenant_isolation_nurseries') THEN
          CREATE POLICY tenant_isolation_nurseries ON nurseries
            USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::UUID);
        END IF;
        IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='locations' AND policyname='tenant_isolation_locations') THEN
          CREATE POLICY tenant_isolation_locations ON locations
            USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::UUID);
        END IF;
        IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='payments' AND policyname='tenant_isolation_payments') THEN
          CREATE POLICY tenant_isolation_payments ON payments
            USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::UUID);
        END IF;
        IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='invoices' AND policyname='tenant_isolation_invoices') THEN
          CREATE POLICY tenant_isolation_invoices ON invoices
            USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::UUID);
        END IF;
        IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='deliveries' AND policyname='tenant_isolation_deliveries') THEN
          CREATE POLICY tenant_isolation_deliveries ON deliveries
            USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::UUID);
        END IF;
        IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='audit_logs' AND policyname='tenant_isolation_audit_logs') THEN
          CREATE POLICY tenant_isolation_audit_logs ON audit_logs
            USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::UUID OR tenant_id IS NULL);
        END IF;
      END $$;
    `);

    // 6. Populate role_permissions mappings (previously 0 rows, breaking requirePermission for manager/staff/etc.)
    const rolePermMatrix: Record<string, string[]> = {
      super_admin: [
        'tenants.manage', 'nursery.read', 'nursery.write', 'catalog.read', 'catalog.write',
        'inventory.read', 'inventory.write', 'orders.read', 'orders.write', 'delivery.execute', 'reports.view',
      ],
      owner: [
        'nursery.read', 'nursery.write', 'catalog.read', 'catalog.write',
        'inventory.read', 'inventory.write', 'orders.read', 'orders.write', 'delivery.execute', 'reports.view',
      ],
      manager: [
        'nursery.read', 'nursery.write', 'catalog.read', 'catalog.write',
        'inventory.read', 'inventory.write', 'orders.read', 'orders.write', 'delivery.execute', 'reports.view',
      ],
      staff: [
        'nursery.read', 'catalog.read', 'inventory.read', 'inventory.write', 'orders.read', 'orders.write',
      ],
      delivery_agent: ['orders.read', 'delivery.execute'],
      customer: ['nursery.read', 'catalog.read', 'orders.read'],
      supplier: ['nursery.read', 'catalog.read', 'inventory.read'],
    };

    for (const [roleName, permCodes] of Object.entries(rolePermMatrix)) {
      for (const code of permCodes) {
        await client.query(
          `INSERT INTO role_permissions (role_id, permission_id)
           SELECT r.id, p.id
           FROM roles r, permissions p
           WHERE r.name = $1 AND p.code = $2
           ON CONFLICT (role_id, permission_id) DO NOTHING`,
          [roleName, code]
        );
      }
    }

    // 7. Fix seeded demo user password hashes so authentication works with real bcrypt (no universal backdoor)
    const adminPassHash = await bcrypt.hash('Admin@123456', 12);
    const pinPassHash = await bcrypt.hash('123456', 12);

    await client.query(
      `UPDATE users SET password_hash = $1
       WHERE id IN (
         '66666666-6666-6666-6666-666666666601',
         '66666666-6666-6666-6666-666666666602',
         '66666666-6666-6666-6666-666666666603',
         '66666666-6666-6666-6666-666666666604',
         '66666666-6666-6666-6666-666666666607'
       )`,
      [adminPassHash]
    );

    await client.query(
      `UPDATE users SET password_hash = $1
       WHERE id IN (
         '66666666-6666-6666-6666-666666666605',
         '66666666-6666-6666-6666-666666666606'
       )`,
      [pinPassHash]
    );

    // 8. Refresh expired seeded offer windows so marketplace offers stay valid in current dev/test runs
    await client.query(`
      UPDATE nursery_offers
      SET start_date = NOW() - INTERVAL '2 days',
          end_date = NOW() + INTERVAL '30 days',
          status = 'active',
          updated_at = NOW()
      WHERE id IN (
        '77777777-1111-1111-1111-111111111101',
        '77777777-1111-1111-1111-111111111102',
        '77777777-1111-1111-1111-111111111103',
        '77777777-1111-1111-1111-111111111104'
      );
    `);

    // 9. Ensure locations explicit columns are backfilled from JSONB where missing
    await client.query(`
      UPDATE locations SET
        state = COALESCE(state, address->>'state'),
        city = COALESCE(city, address->>'city'),
        district = COALESCE(district, address->>'district', 'Nashik'),
        pincode = COALESCE(pincode, address->>'pincode'),
        address_line = COALESCE(address_line, address->>'street'),
        is_published = COALESCE(is_published, TRUE)
      WHERE state IS NULL OR city IS NULL OR address_line IS NULL;
    `);

    // 10. Ensure seeded customer has a customer profile row
    await client.query(`
      INSERT INTO customers (id, tenant_id, user_id, loyalty_points)
      SELECT uuid_generate_v4(), u.tenant_id, u.id, 120
      FROM users u
      JOIN roles r ON r.id = u.role_id
      WHERE r.name = 'customer' AND u.tenant_id IS NOT NULL
        AND NOT EXISTS (SELECT 1 FROM customers c WHERE c.user_id = u.id);
    `);

    // 11. Backfill tenant settings defaults where empty
    await client.query(`
      UPDATE tenants
      SET settings = jsonb_build_object(
        'gstin', COALESCE(settings->>'gstin', '27AABCA1234F1Z5'),
        'gstRate', COALESCE((settings->>'gstRate')::numeric, 18),
        'gstEnabled', COALESCE((settings->>'gstEnabled')::boolean, true),
        'invoicePrefix', COALESCE(settings->>'invoicePrefix', 'INV'),
        'phone', COALESCE(settings->>'phone', '+91 99000 00002'),
        'email', COALESCE(settings->>'email', 'contact@avrgreen.com'),
        'address', COALESCE(settings->>'address', 'Yeola Highway, Nashik, Maharashtra 423401'),
        'currency', COALESCE(settings->>'currency', 'INR')
      )
      WHERE settings IS NULL OR settings = '{}'::jsonb;
    `);

    await client.query('COMMIT');
    console.log('✅ Enterprise Core Migration completed successfully.');
  } catch (err) {
    await client.query('ROLLBACK');
    console.error('❌ Enterprise Core Migration failed:', err);
    throw err;
  } finally {
    client.release();
  }
}

if (require.main === module) {
  migrateEnterpriseCore()
    .then(() => pool.end())
    .catch(() => {
      pool.end();
      process.exit(1);
    });
}
