# AVR Green Nursery Platform — Database Architecture & Setup

## 1. Engine & Configuration

- **DBMS:** PostgreSQL 16 / 18
- **Isolation Strategy:** Shared PostgreSQL cluster with `tenant_id` foreign keys and PostgreSQL Row Level Security (`RLS`) policies using transactional `SET LOCAL app.current_tenant_id` (`withTenantClient`).
- **Connection Config:** Managed strictly through environment variables in `backend/.env` (template at `backend/.env.example`):
  - `DATABASE_URL` or `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, `DB_PASSWORD`

---

## 2. Schema Modules (`backend/src/db/schema.sql`)

- **Multi-Tenancy & Config:** `subscription_plans`, `tenants` (with JSONB `settings` for GSTIN, GST rate, invoice prefix, contact details), `nurseries`, `locations`
- **Identity & RBAC:** `roles`, `permissions`, `role_permissions`, `users`, `sessions`, `password_resets`, `employee_attendance`
- **Catalog & Suppliers:** `categories`, `suppliers`, `products` (pricing tiers: `price`, `cost_price`, `plant_price`, `tray_price`, `bulk_price`), `purchase_orders`, `purchase_order_items`
- **Inventory & Supply:** `inventory` (`quantity_available >= 0` & `quantity_reserved >= 0` constraints), `inventory_movements`, `stock_transfers`, `nursery_future_stock`, `nursery_announcements`, `pre_bookings`, `market_demand_signals`
- **Orders, Billing & Delivery:** `customers`, `nursery_offers`, `orders`, `order_items`, `payments` (`idempotency_key` unique constraint), `invoices`, `deliveries`
- **Financials & Governance:** `expenses`, `notifications`, `audit_logs`

---

## 3. Initial Provisioning & Safe Migrations

1. Create the database & role in PostgreSQL:
   ```sql
   CREATE USER avrgreen_user WITH PASSWORD 'your_secure_local_password';
   CREATE DATABASE avrgreen_db OWNER avrgreen_user;
   ```
2. Copy `backend/.env.example` to `backend/.env` and update database and JWT secrets.
3. Apply schema, base seeds, and enterprise migration idempotently:
   ```powershell
   cd backend
   npm.cmd install
   npm.cmd run seed
   npx.cmd ts-node src/db/migrate_enterprise_core.ts
   ```

`migrate_enterprise_core.ts` safely adds enterprise tables (`employee_attendance`, `expenses`, `password_resets`), missing RLS policies, completes the `role_permissions` matrix across all 7 roles, backfills `tenants.settings`, refreshes marketplace offer windows, and ensures valid bcrypt hashes for demo accounts without deleting existing data.

---

## 4. Seeded Demo Accounts (Development Only)

| Role | Email / Phone | Password / PIN |
|---|---|---|
| Super Admin | `admin@avrgreen.com` | `Admin@123456` |
| Nursery Owner | `owner@avrnursery.com` | `Admin@123456` |
| Branch Manager | `manager@avrnursery.com` | `Admin@123456` |
| Nursery Staff | `staff@avrnursery.com` | `Admin@123456` |
| Wholesale Supplier | `vendor@greenagro.com` | `Admin@123456` |
| Farmer / Customer | `9900000005` (`customer@gmail.com`) | `123456` |
| Delivery Agent | `9900000006` (`driver@avrlogistics.com`) | `123456` |
