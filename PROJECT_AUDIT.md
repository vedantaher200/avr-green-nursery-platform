# AVR GREEN Enterprise Nursery Management System — Project Audit

**Audit Date:** 2026-12-03

**Repository:** `AVRGREEN-Nursery-Platform`

**Auditor:** Senior Architecture, Backend, Flutter, DB, Security & DevOps Review

---

## 1. Executive Summary

The repository already contains a strong foundational **Modular Monolith** backend (Node.js + Express + TypeScript + PostgreSQL + Redis + Socket.IO) and a **Flutter** multi-platform frontend (Riverpod + GoRouter + Material 3 + EN/HI/MR localization). PostgreSQL 18 is running locally on `localhost:5432` with 33 tables created.

However, a deep source-code, database, and runtime audit reveals **critical security flaws, broken RBAC, silent frontend mock fallbacks, hardcoded fake business analytics, and missing enterprise modules** that prevent the platform from operating as a genuine production nursery management system.

---

## 2. Verification Baseline (Observed Tool Outputs)

| Check | Command | Observed Result |
|---|---|---|
| Backend TypeScript build | `cd backend && npm.cmd run build` | **PASS** (exit code 0) |
| Backend test suite | `cd backend && npm.cmd test` | **PARTIAL FAIL** — `tenant_isolation.test.ts` passed 25/25 (uses in-memory mock DB, not real PostgreSQL); `offers_and_invoices.test.ts` **FAILED** at assertion 1 (`Discovered 0 active marketplace offers`) because seeded offers expired in October 2026 |
| Flutter static analysis | `cd frontend && flutter.bat analyze` | **PASS** (`No issues found!`) |
| Flutter test suite | `cd frontend && flutter.bat test` | **PASS** (38 tests passed) |
| Local PostgreSQL service | `Get-Service` / `pg` query | **RUNNING** (`postgresql-x64-18` on port `5432`, database `avrgreen_db`, 33 tables) |
| Local Redis service | Port `6379` check | **NOT RUNNING** (backend gracefully falls back to in-memory `devMemoryStore`) |
| Local Docker | `docker --version` | **NOT INSTALLED** |

---

## 3. Completed Functionality (Verified in Source)

- **Backend Core (`backend/src/`):**
  - `app.ts` & `server.ts`: Express bootstrap, Helmet, CORS, rate limiting, Winston logging, `/health` and `/ready` endpoints, Socket.IO `/tracking` and `/notifications` namespaces.
  - `modules/auth/`: JWT access + refresh token rotation with `sessions` table, bcryptjs hashing, Zod DTOs, OTP endpoints.
  - `modules/catalog/`: Paginated product listing with search/crop/variety/category/tenant filters, create/soft-delete.
  - `modules/inventory/`: Stock listing, low-stock query, transactional adjustments (`FOR UPDATE`), inter-location transfer creation, movement history, owner supply overview, pre-booking status updates, announcements, and farmer demand signals.
  - `modules/order/`: Transactional order creation with `FOR UPDATE` stock reservation, offer discount application, 18% GST calculation, status updates with stock release on cancellation.
  - `modules/invoice/`: Pure TypeScript PDF 1.4 tax invoice generator (`pdf-generator.ts`) and `InvoiceService` with `LocalStorageProvider` persistence and customer/tenant authorization.
  - `modules/offers/`: Marketplace offer discovery, single offer detail, authoritative backend discount calculator, owner offer CRUD.
  - `modules/marketplace/`: Multi-nursery discovery with Haversine distance, 6-factor ranking, bulk quotes, pre-bookings, and notify-me demand signals.
  - `modules/management/`: Partial endpoints for dashboard KPIs, customers list, suppliers list/create, purchases list/create/receive, payments list/create, staff list, notifications list/mark-read, super-admin tenants/audit-logs, locations list/update.
- **Frontend Core (`frontend/lib/`):**
  - `core/theme/app_theme.dart`: Botanical Deep Forest Green (`#1F5D3A`), Warm Terracotta (`#C9713D`), Soft Sage (`#A8C5A0`) Material 3 theme.
  - `core/localization/app_strings.dart`: English, Hindi, Marathi translations.
  - `core/shell/main_shell.dart`: Responsive bottom navigation (mobile) and navigation rail (tablet/web).
  - Working screens connected to backend: `LoginScreen` (farmer PIN + owner password), `RegisterScreen`, `StorefrontScreen`, `CatalogScreen`, `ProductDetailScreen`, `CartScreen`, `FarmerOffersScreen`, `OwnerOffersScreen`, `ManageLocationScreen`, `InventoryScreen` (supply overview/pre-bookings/announcements), `OrdersScreen`, `InvoiceDownloadHelper`.

---

## 4. Critical Errors & Security Vulnerabilities

### 4.1 Security & Authentication Issues
1. **Universal Login Backdoor (`backend/src/modules/auth/auth.service.ts` L151-154):**
   `if (!passwordMatch && (secret === '123456' || secret === 'Admin@123456')) { passwordMatch = true; }` runs unconditionally in ALL environments (no `NODE_ENV` guard), allowing anyone to authenticate as any user (including `super_admin` and `owner`) using `'123456'` or `'Admin@123456'`.
2. **Empty `role_permissions` Table (Broken RBAC):**
   `seeds.sql` seeds `roles` and `permissions` but **0 rows** in `role_permissions`. Verified against PostgreSQL: every role has `0` permissions. Any route using `requirePermission(...)` (`catalog.write`, `inventory.write`, `orders.write`, `reports.view`) fails with `403 Forbidden` for `manager`, `staff`, `delivery_agent`, etc.
3. **Broken RLS Context Injection (`auth.middleware.ts` L58 & `database.ts` L35):**
   `await pool.query("SET LOCAL app.current_tenant_id = '...'")` executes outside a transaction on an arbitrary pool client (so `SET LOCAL` expires immediately and never applies to subsequent queries), and uses unsafe string interpolation.
4. **Incomplete RLS Policies (`schema.sql` L404-419):**
   RLS is enabled on 10 tables (`users`, `nurseries`, `locations`, `products`, `inventory`, `orders`, `payments`, `invoices`, `deliveries`, `audit_logs`), but policies exist for only 4 (`users`, `products`, `inventory`, `orders`).
5. **Unprotected Owner Endpoints (`inventory.routes.ts` L229, 360, 531, 586):**
   `/inventory/owner/overview`, `/inventory/owner/demand`, `/inventory/owner/pre-bookings`, and `/inventory/owner/announcements` only use `authenticate`, without `requireRoles('owner', 'manager', 'staff')`. Customers can read nursery-internal demand/customer phone numbers.
6. **Customer Cross-Customer Order Access (`order.routes.ts` L232-254):**
   `GET /orders/:id` filters by `tenant_id` only; a customer can view another customer's order in the same tenant if they know the UUID.
7. **Unverified Client-Trusted Payment Status (`management.routes.ts` L70):**
   `POST /management/payments` trusts `status: 'success'` directly from the client without verifying via `PaymentProvider`, and marks the order `confirmed` even for unpaid/unverified requests.
8. **Hardcoded Secrets in Stray Dev Scripts:**
   `backend/fetch_test.js` and `backend/get_token.js` contain hardcoded JWT secret strings; `backend/check_db.js` hardcodes `'password'`.
9. **Login Screen Mismatch (`login_screen.dart` L131):**
   Quick-login for delivery agent uses `driver@gmail.com`, while `seeds.sql` seeds `driver@avrlogistics.com`.

### 4.2 Backend & Database Issues
1. **Multi-Nursery Order & Product Mismatch:**
   - `catalog.routes.ts` `GET /products/:id` restricts `WHERE p.tenant_id = $2` using `req.tenantId`, breaking detail fetches for farmers browsing multi-nursery products from other tenants.
   - `catalog.routes.ts` `GET /products/categories/all` uses `req.tenantId` (which is `undefined` when unauthenticated).
   - `catalog.routes.ts` `PATCH /products/:id` only updates 4 fields (`common_name`, `price`, `description`, `status`), ignoring SKU, category, scientific name, crop, variety, cost price, tray size, images, care instructions.
   - `order.routes.ts` `POST /` requires `locationId` and products to match `req.tenantId` (the farmer's home tenant), preventing farmers from placing orders with other marketplace nurseries.
2. **Pre-Booking Foreign Key Violation (`marketplace.routes.ts` L413):**
   `POST /marketplace/pre-bookings` inserts `req.user?.userId` into `pre_bookings.customer_id`, which has `REFERENCES customers(id)`, failing with a PostgreSQL FK error whenever an authenticated user places a pre-booking.
3. **Hardcoded Nursery Ratings in Marketplace (`marketplace.routes.ts` L38-53):**
   `GET /marketplace/nurseries` selects hardcoded literals (`true AS is_verified, 4.8 AS rating, 326 AS review_count, ... NOW() AS last_active_at`) instead of reading the real columns from `nurseries`.
4. **Location Update Drops Discovery Columns (`management.routes.ts` L100-124):**
   `PUT /management/locations/:id` validates `address_line`, `area`, `taluka`, `city`, `district`, `state`, `pincode`, `is_published`, but the SQL `UPDATE` only updates `address` JSONB and never updates the explicit discovery columns (`city`, `state`, `pincode`, `is_published`, etc.) read by `ManageLocationScreen`.
5. **Expired Seed Offers:**
   Seeded offers in `nursery_offers` have `end_date` in October 2026, so `GET /marketplace/offers` returns 0 rows in December 2026 and `offers_and_invoices.test.ts` fails.
6. **Swagger Not Mounted:**
   `swagger-ui-express` is installed in `package.json`, but no OpenAPI specification or `/api-docs` route is mounted in `app.ts`.
7. **Missing Backend Endpoints & Tables:**
   - Forgot Password / Reset Password / Change Password endpoints (`auth.dto.ts` defines DTOs, no routes/service exist).
   - `audit_logs` table is never written to by any operational endpoint.
   - `employees` / `attendance` tracking table & endpoints do not exist.
   - `expenses` table & profit/expense reporting do not exist.
   - Customer CRUD (`POST`, `GET /:id`, `PATCH /:id`, order/purchase history) is incomplete.
   - Staff CRUD (`POST`, `PATCH`, `DELETE`), Role/Permission listing, Company/Tax/Invoice Settings (`GET/PUT /management/settings`) are missing.
   - Stock transfer listing & approval/dispatch/receive (`GET /inventory/transfers`, `PATCH /inventory/transfers/:id/status`) are missing.
   - Category CRUD (`POST/PATCH/DELETE /products/categories`) is missing.
   - Automatic low-stock notification generation on stock depletion is missing.
   - CSV report exports (`/reports/export`) and date-filtered dashboard KPIs are missing.

### 4.3 Frontend Incomplete / Fake / Broken Implementations
1. **`ReportsScreen` (`reports_screen.dart`):** Completely hardcoded fake KPIs (`₹1,42,850`, `184`, `₹4,85,200`) and hardcoded product rows; date filter does not fetch data; CSV export button only shows a SnackBar.
2. **`SuperAdminScreen` (`superadmin_screen.dart`):** Completely hardcoded `_tenants` list; status toggle only updates local UI state; never calls `/management/admin/tenants` or `/management/admin/audit-logs`.
3. **`DeliveryDashboardScreen` (`delivery_dashboard_screen.dart`) & `LiveTrackingScreen` (`live_tracking_screen.dart`):** Hardcoded `_deliveries` list and hardcoded `Rajesh DeliveryRider` / ETA; refresh & call buttons are no-ops; POD button only mutates local state without calling `DeliveryRepository`.
4. **`OwnerBusinessProfileScreen` (`owner_business_profile_screen.dart`):** Local-only TextEditingControllers; save button only shows a SnackBar and never persists to backend.
5. **`DashboardScreen` (`dashboard_screen.dart`):**
   - Notification bell `onPressed: () {}` is dead.
   - `_buildTopProductsList()` is hardcoded fake data (`G4 Green Chilli 14,200 saplings...`).
   - Customer KPIs (`1,240`, `₹320`) and Delivery Agent KPI (`Km Covered: 28`) are hardcoded.
   - `View All` / `Catalog` section headers have no `onActionTap` callbacks.
   - UTF-8 mojibake characters (`Ã¢â€šÂ¹`, `Ã¢â‚¬Â¢`) appear in UI strings.
   - Demand signal title interpolates empty parens `' ()'` at L923.
6. **`OrderProvider` (`order_provider.dart`) & `OrderDetailScreen` (`order_detail_screen.dart`):**
   - `ordersListProvider` swallows API errors and returns fake demo orders.
   - `PlaceOrderService.checkoutAndPlaceOrder` hardcodes `locationId`, does not call payment initiation/verification, ignores `offerId`, and swallows errors to return a fake mock order.
   - `OrderDetailScreen` falls back to a fake order and renders a static hardcoded timeline instead of reflecting `order.status`, and lacks owner/staff status transition and cancellation actions.
7. **`OwnerInventoryProvider` & `OffersProvider`:** Swallow API errors and fall back to fake hardcoded lists instead of surfacing real error/empty states cleanly.
8. **`ProfileScreen` (`profile_screen.dart`):** Hardcodes phone `'9900000005'`, profile edits don't persist to backend, tech support button is a SnackBar stub.
9. **`LoginScreen` (`login_screen.dart`):** Forgot PIN / Forgot Password are SnackBar stubs; driver quick-login email is wrong (`driver@gmail.com`).
10. **`OtpVerificationScreen` (`otp_verification_screen.dart`):** Placeholder screen with no OTP input or verification call.
11. **Missing Frontend Screens Required by Spec:**
    - Plant Add / Edit / Delete management UI for Owner/Manager.
    - Inventory Stock In/Out, Adjustments, Stock Transfers, Suppliers & Purchase Orders UI.
    - Customer Management UI (list, create/edit, purchase & order history).
    - Sales, Billing, Payment Records & Invoices management UI.
    - Employee Management (profiles, roles, attendance, audit activity logs).
    - Notifications Center screen.
    - Settings screen (company profile, nursery details, tax/GST & invoice settings, user management).
    - Forgot Password / Password Reset screen.

---

## 5. Recommended Implementation Order

1. **Database & Migrations:** Safe idempotent migration script fixing `role_permissions`, RLS policies, `attendance`, `expenses`, `password_reset_tokens`, and refreshing seed data without deleting existing records.
2. **Backend Security & Core Fixes:** Remove universal login backdoor, fix `withTenantClient` / parameterized `set_config`, enforce `requireRoles`/`requirePermission` everywhere, fix pre-booking `customer_id`, fix multi-nursery orders/products, fix `PUT /locations/:id`, fix `GET /marketplace/nurseries`, wire `AuditService` and low-stock notifications.
3. **Backend Missing Modules:** Forgot/Reset/Change Password, Settings API, Customers CRUD, Staff & Attendance APIs, Expenses & Profit/CSV Reports, Payment initiation/verification (`PaymentProvider`), Stock Transfers workflow, Category CRUD, Swagger `/api-docs`.
4. **Frontend Auth, Core & Real API Wiring:** Remove all fake mock fallbacks (`OrderProvider`, `OffersProvider`, `OwnerInventoryProvider`), fix mojibake, wire `DashboardScreen`, `ReportsScreen`, `SuperAdminScreen`, `DeliveryDashboardScreen`, `LiveTrackingScreen`, `OrderDetailScreen`, `ProfileScreen`, `OwnerBusinessProfileScreen`, and add Forgot/Reset Password.
5. **Frontend Missing Business Modules:** Plant CRUD management, Inventory Stock In/Out/Transfers/Suppliers/POs, Customer Management, Sales/Billing/Payments, Employee & Attendance & Audit Logs, Notifications Center, Settings.
6. **Testing & Verification:** Run backend unit + real PostgreSQL integration tests, `tsc`, `flutter analyze`, `flutter test`, start backend + frontend, verify live API & UI flows.
7. **Documentation & GitHub Preparation:** Update `README.md`, create `API_DOCUMENTATION.md`, `DATABASE_SETUP.md`, `RUN_PROJECT.md`, finalize `IMPLEMENTATION_STATUS.md`, clean stray scripts, and prepare clean Git commit workflow awaiting user confirmation for push.
