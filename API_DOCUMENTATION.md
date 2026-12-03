# AVR Green Nursery Platform — REST API & Socket.IO Documentation

Base URL (local development): `http://localhost:5000/api/v1`

Interactive Swagger UI: `http://localhost:5000/api-docs` (OpenAPI spec at `http://localhost:5000/api-docs.json`)

Health Probes: `GET /health` and `GET /ready` (verifies PostgreSQL connectivity)

All authenticated endpoints expect `Authorization: Bearer <accessToken>`.

---

## 1. Authentication (`/api/v1/auth`)

| Method | Endpoint | Auth | Description |
|---|---|---|---|
| `POST` | `/auth/register` | Public | Register a new `customer` or `owner` (owner creates tenant, nursery, and default branch) |
| `POST` | `/auth/login` | Public | Login with email/phone + password/PIN -> returns `accessToken`, `refreshToken`, `user` |
| `POST` | `/auth/refresh` | Public | Rotate refresh token and obtain fresh token pair |
| `POST` | `/auth/logout` | Auth | Revoke refresh session and record audit log |
| `GET` | `/auth/me` | Auth | Return current authenticated user profile from PostgreSQL |
| `PATCH` | `/auth/profile` | Auth | Update current user `firstName`, `lastName`, `phone` |
| `POST` | `/auth/otp/send` | Public | Request 6-digit phone OTP |
| `POST` | `/auth/otp/verify` | Public | Verify 6-digit OTP |
| `POST` | `/auth/forgot-password` | Public | Generate password/PIN reset code stored in `password_resets` |
| `POST` | `/auth/reset-password` | Public | Complete reset using identifier + reset code + new password/PIN |
| `POST` | `/auth/change-password` | Auth | Verify current password/PIN and update hash |

---

## 2. Plant Catalog & Categories (`/api/v1/products`)

| Method | Endpoint | Roles | Description |
|---|---|---|---|
| `GET` | `/products` | Optional Auth | Paginated list (`search`, `categoryId`, `tenantId`, `includeInactive`, `page`, `limit`) |
| `GET` | `/products/:id` | Optional Auth | Single plant details with total stock breakdown |
| `POST` | `/products` | Owner, Manager, Staff (`catalog.write`) | Create plant variety + optional `initialStock` & `locationId` |
| `PATCH` | `/products/:id` | Owner, Manager, Staff (`catalog.write`) | Update plant price, metadata, images, or `status` |
| `DELETE` | `/products/:id` | Owner, Manager, Staff (`catalog.write`) | Soft delete plant (`deleted_at = NOW()`) |
| `GET` | `/products/categories/all` | Optional Auth | List categories (tenant-scoped for staff, public marketplace view for customers) |
| `POST` | `/products/categories` | Owner, Manager (`catalog.write`) | Create plant category |
| `PATCH` | `/products/categories/:id` | Owner, Manager (`catalog.write`) | Rename/update category |
| `DELETE` | `/products/categories/:id` | Owner, Manager (`catalog.write`) | Delete category |

---

## 3. Inventory & Inter-Branch Transfers (`/api/v1/inventory`)

| Method | Endpoint | Roles | Description |
|---|---|---|---|
| `GET` | `/inventory` | `inventory.read` | Paginated tenant stock by location and batch |
| `GET` | `/inventory/low-stock` | `inventory.read` | List items where `quantity_available <= low_stock_threshold` |
| `GET` | `/inventory/movements/:productId` | `inventory.read` | Stock movement audit history (`purchase_in`, `sale_out`, `adjustment`, `transfer_in/out`) |
| `POST` | `/inventory/adjust` | `inventory.write` | Adjust stock atomically (`purchase_in`, `adjustment`, `damaged`) + low-stock alert check |
| `GET` | `/inventory/transfers` | `inventory.read` | List inter-location stock transfers |
| `POST` | `/inventory/transfer` | `inventory.write` | Request stock transfer between two branch locations |
| `PATCH` | `/inventory/transfers/:id/status` | `inventory.write` | Advance transfer (`approved`, `dispatched`, `received`, `cancelled`); `received` updates both locations transactionally |
| `GET` | `/inventory/owner/overview` | Owner, Manager, Staff | Greenhouse ready/reserved/prebooked/future stock summary |
| `POST` | `/inventory/owner/future-stock` | Owner, Manager, Staff | Add propagation/plug-tray batch |
| `POST/PATCH` | `/inventory/owner/pre-bookings...` | Staff / Customer | Create & approve/reject farmer advance pre-bookings |

---

## 4. Orders, Invoices & Payments

| Method | Endpoint | Roles | Description |
|---|---|---|---|
| `GET` | `/orders` | Auth | Tenant orders (staff) or own orders (customer/rider) with aggregated line `items` |
| `GET` | `/orders/:id` | Auth | Single order details with ownership / tenant verification |
| `POST` | `/orders` | Auth | Atomic stock-validated checkout, multi-nursery `locationId` resolution, tenant GST settings calculation |
| `PATCH` | `/orders/:id/status` | Auth | Staff status updates (`confirmed`, `packed`, `dispatched`, `delivered`, `cancelled`) + customer cancellation (`pending_payment`/`confirmed`) |
| `GET` | `/invoices` | Auth | List customer or tenant GST invoices |
| `GET` | `/invoices/:orderId/pdf` | Auth | Generate/download real PDF 1.4 GST Tax Invoice |
| `GET` | `/management/payments` | Owner, Manager, Staff | List payment records |
| `POST` | `/management/payments/initiate` | Auth | Create sandbox/provider payment intent |
| `POST` | `/management/payments/verify` | Auth | Verify signature, mark order paid, and auto-create invoice |
| `POST` | `/management/payments` | Owner, Manager, Staff | Record manual Cash/UPI/POS payment |

---

## 5. Deliveries (`/api/v1/deliveries`) & Real-Time Socket.IO (`/tracking`)

| Method | Endpoint | Roles | Description |
|---|---|---|---|
| `GET` | `/deliveries` | Owner, Manager, Staff | List tenant deliveries |
| `GET` | `/deliveries/agent/me` | Delivery Agent / Staff | Assigned deliveries for current user |
| `POST` | `/deliveries/assign` | Owner, Manager, Staff | Assign order to rider & set order status to `dispatched` |
| `PATCH` | `/deliveries/:id/status` | Delivery Agent / Staff | Mark `picked_up` or `in_transit` |
| `PATCH` | `/deliveries/:id/location` | Delivery Agent | Update live GPS `lat`, `lng` |
| `POST` | `/deliveries/:id/delivered` | Delivery Agent / Staff | Complete delivery with proof notes, release reservation & record `sale_out` |
| `POST` | `/deliveries/:id/failed` | Delivery Agent | Record failed delivery reason |
| `GET` | `/deliveries/track/:orderId` | Auth (Customer / Tenant) | Live delivery tracking status, coordinates & assigned rider details |

Socket.IO Namespace `/tracking` requires `auth: { token: accessToken }`:
- Client emits `track:delivery` (`deliveryId`)
- Rider emits `location:update` / `delivery:status`
- Server broadcasts `location:changed` and `delivery:status_changed`

---

## 6. Management, Employees, Reports, Notifications & Settings

- `GET/GET:id/POST/PATCH /management/customers` — Full Customer CRM & order history
- `GET/POST /management/suppliers`, `GET/POST /management/purchases`, `POST /management/purchases/:id/receive`
- `GET /management/roles`, `GET/POST/PATCH/DELETE /management/staff` — Employee & Role management
- `GET/POST /management/attendance` — Daily check-in, check-out, leave/absent tracking
- `GET /management/notifications`, `PATCH /management/notifications/:id/read` — In-app alerts (including low-stock)
- `GET /management/audit-logs` — Tenant security & operational audit trail
- `GET/PUT /management/settings` — Company profile, nursery timings, GSTIN, GST rate/toggle, invoice prefix
- `GET /management/admin/tenants`, `GET /management/admin/plans`, `PATCH /management/admin/tenants/:id/status`, `GET /management/admin/audit-logs` (`super_admin` only)
- `GET /reports/dashboard`, `/reports/sales`, `/reports/inventory-valuation`, `/reports/top-customers`, `/reports/profit-expense`, `GET/POST/DELETE /reports/expenses`, `GET /reports/export?type=sales|inventory|gst|customers|expenses`
