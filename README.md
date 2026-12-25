# 🌿 AVR Green Nursery Platform

<div align="center">
  <h2>Commercial Multi-Tenant SaaS Platform for Nursery Businesses</h2>
  <p><b>Company:</b> AVR Mitra &nbsp;|&nbsp; <b>Product:</b> AVR Green Nursery &nbsp;|&nbsp; <b>Architecture:</b> Mobile-First Modular Monolith</p>

  ![Flutter](https://img.shields.io/badge/Flutter-3.47.1-02569B?logo=flutter)
  ![Dart](https://img.shields.io/badge/Dart-3.13.1-0175C2?logo=dart)
  ![TypeScript](https://img.shields.io/badge/TypeScript-5.3-3178C6?logo=typescript)
  ![Express](https://img.shields.io/badge/Express.js-4.18-000000?logo=express)
  ![PostgreSQL](https://img.shields.io/badge/PostgreSQL-16%2F18-336791?logo=postgresql)
  ![Redis](https://img.shields.io/badge/Redis-7.x-DC382D?logo=redis)
  ![Tests](https://img.shields.io/badge/Tests-All%20Passing-brightgreen)
</div>

---

## 📖 Executive Summary

The **AVR Green Nursery Platform** is an enterprise-grade, mobile-first SaaS solution engineered by **AVR Mitra** to digitize end-to-end nursery operations. It supports the entire agricultural commercial lifecycle:
```
AVR Mitra (SaaS Platform Owner)
      │
      ▼  SaaS Platform
Nursery Owner (Primary SaaS Customer)
      │
      ▼  Nursery Commerce & Advisory
Farmer / End Customer (Touch-First Mobile Buyer)
```

The system addresses the fragmented spreadsheets, stock discrepancies, manual invoicing, and delivery opacity common in commercial nurseries by providing a unified, multi-tenant solution with centralized inventory, automatic GST-compliant PDF invoicing, atomic stock reservation, and real-time order tracking.

---

## 🏗️ Architecture & Technology Stack

```
                   Mobile-First Flutter App (Android / iOS)
                                      │
                                      ▼ HTTPS / REST API
                       Node.js + Express + TypeScript
                                      │
            ┌─────────────────────────┼─────────────────────────┐
            ▼                         ▼                         ▼
   PostgreSQL 16/18                 Redis               Object Storage
 (Multi-Tenant Schema)       (Tokens / Cache)          (Local / R2 / S3)
```

- **Frontend**: Flutter 3.47+, Dart 3.13+ (`sdk: '>=3.2.0 <4.0.0'`), Material 3 Modern Glass Design System (Emerald + Soft Cream), Riverpod (`flutter_riverpod ^2.4.10`) state management, GoRouter (`^13.2.0`) with role guards, Dio (`^5.4.1`) HTTP client.
- **Backend**: Node.js 20+ (verified on v25.2.1), Express.js 4.18, TypeScript 5.3, Modular Monolith architecture.
- **Database**: PostgreSQL with UUID primary keys, normalized tables, constraints (`quantity_available >= 0`), indexes, and Row Level Security (RLS) policies.
- **Security**: JWT Access + Refresh token rotation, bcrypt hashing, Helmet security headers, rate limiting, and server-enforced tenant authorization.
- **External Provider Abstractions**:
  - `PaymentProvider`: Provider-agnostic interface with **SandboxPaymentProvider** for verifiable local testing (UPI, Card, Net Banking, COD) and **RazorpayPaymentProvider** for production HMAC verification.
  - `StorageProvider`: **LocalStorageProvider** for local file streaming and **CloudflareR2StorageProvider** for cloud assets.
  - `NotificationProvider`: Multi-channel persistence for In-App notifications with development logging for SMS, Email, and Push notifications.

---

## 🚀 Quick Start (Local Setup)

**Prerequisites:** Node.js 20+, PostgreSQL 16/18 on port `5432` (required), Flutter SDK 3.47+ / Dart 3.13+, and Redis 7.x on port `6379` (optional in development — falls back to in-memory token store).

### 1. Backend API
```powershell
cd backend
npm.cmd install
Copy-Item .env.example .env            # Configure local DB credentials & secrets
npm.cmd run seed                       # First-time database setup only
npx.cmd ts-node src/db/migrate_enterprise_core.ts
npm.cmd run dev                        # Hot-reload dev server (or npm run build && npm start)
```
Verify startup at `http://localhost:5000/health`, `http://localhost:5000/ready`, and Swagger UI at `http://localhost:5000/api-docs`.

### 2. Frontend App (Flutter)
```powershell
cd frontend
flutter.bat pub get
flutter.bat run -d chrome --dart-define=API_URL=http://localhost:5000/api/v1/
```
Other targets: replace `-d chrome` with `-d windows`, or use `-d android --dart-define=API_URL=http://10.0.2.2:5000/api/v1/` for the Android Emulator.

For full native and Docker Compose instructions, see [RUN_PROJECT.md](RUN_PROJECT.md).

---

## 🎨 Modern Glass Design System (Emerald + Soft Cream)

Built with a **Modern Glass** visual direction pairing deep botanical contrast with airy soft-cream surfaces and subtle emerald-tinted borders, optimized for outdoor readability and one-hand mobile interaction:

| Token | Color Code | Role |
|---|---|---|
| **Primary Emerald** | `#087F5B` | Primary actions, active navigation states, key accents |
| **Deep Forest** | `#183C30` | Desktop navigation rail, high-contrast headers & branding |
| **Soft Cream** | `#F8F5EA` | App backdrop across customer storefront, catalog & profile |
| **Mint Glass** | `#DDF3E8` | Icon wells, neutral product image placeholders, soft chips |
| **White Surface** | `#FFFFFF` | Elevated surfaces and translucent glass card base |
| **Primary Text** | `#20382E` | Primary body copy and headings |
| **Secondary Text** | `#718078` | Supporting labels, metadata, and subtitles |
| **Glass Border** | `#2E087F5B` | Translucent emerald border for cards, pills, and inputs |

Reusable primitives live in `frontend/lib/core/widgets/glass_components.dart`:
- **`GlassCard`**: Translucent surface with `18px` rounded corners, subtle `glassBorder`, optional `BackdropFilter` (`enableBlur: false` by default for smooth performance on low-end mobile GPUs), and ink splash feedback.
- **`GlassPill`**: Rounded glass filter/action chip with icon support.
- **`GlassSearchInput`**: Pill-shaped search bar with clear action.
- **`GlassSectionHeader`**: Consistent section heading with optional subtitle and trailing action.

Legacy semantic tokens (`Success`, `Warning`, `Error`) remain preserved in `frontend/lib/core/theme/app_theme.dart` for accessible status indicators across all routes. See [PREMIUM_UI_IMPLEMENTATION.md](PREMIUM_UI_IMPLEMENTATION.md) for full details.

---

## 📊 Separate Customer / Farmer & Admin / Owner Experiences

The platform routes users into tailored, role-guarded experiences inside `frontend/lib/core/shell/main_shell.dart`:

- **Customer / Farmer Dashboard & Marketplace (`storefront_screen.dart`):**
  - Personalized **Glass Welcome & Quick Shopping Access** card bound to `authStateProvider`.
  - Live **Recent Orders** card powered by `ordersListProvider`.
  - **Catalog & Search** (`catalog_screen.dart`) with availability and saved filter chips (`All Stock`, `Ready Now`, `Pre-Book`, `Saved (N)`), sorting (`Featured`, `Price Low → High`, `Price High → Low`, `Top Rated`), and persistent `SharedPreferences` wishlist (`wishlist_provider.dart`).
  - Product details, cart, checkout, order history/detail thumbnails, and customer profile with live saved-plant count.
- **Admin / Owner Dashboard & Operations (`dashboard_screen.dart`):**
  - Role-gated access (`owner`, `manager`, `staff`, `super_admin`) using Modern Glass `DashboardStatCard` components (`enterprise_components.dart`).
  - Live PostgreSQL-backed KPI grid: **Total Revenue**, **Pending Orders** (with total count), **Product Count** (with ready stock units), **Low Stock Alerts**, **Total Customers** (with pending deliveries), and **Pre-Booked Supply**.
  - Quick navigation strip, Sales Analytics (`fl_chart`), Low-Stock Alerts, Recent Transactions, Top Selling Plants, Calendar, Plant Management CRUD, Inventory, Delivery Fleet, Reports, and Business Profile.

---

## 📱 Mobile-First Responsive Design

Designed around a **Mobile-First (`70%` Mobile + `30%` Desktop)** layout strategy:

- **Adaptive Customer Navigation Shell:**
  - **Mobile (`< 900px`):** Frosted glass `NavigationBar` wrapped in `SafeArea` with 5 destinations (**Home**, **Categories**, **Cart** with live badge, **Orders**, **Profile**).
  - **Desktop (`>= 900px`):** Expanded **Deep Forest (`#183C30`)** navigation rail adding direct access to **Offers**.
- **Bounded Card & Grid Scaling:**
  - `CompactProductCard` bounds thumbnail height relative to available cell dimensions and keeps the primary CTA pinned at the bottom to prevent overflow on narrow devices.
  - Responsive 2-column mobile grid aspect ratios scale from `0.55` (`< 400px`) to `0.63` (`400px–599px`) and up to `0.73` on desktop.
- **Viewport Verification:** All 10 target widths (`320px`, `360px`, `375px`, `390px`, `412px`, `430px`, `768px`, `1024px`, `1280px`, `1440px`) pass automated Flutter widget geometry tests with zero overflow exceptions. See [RESPONSIVE_TEST_REPORT.md](RESPONSIVE_TEST_REPORT.md).

---

## 🖼️ Product Image Verification System

To guarantee accurate botanical imagery with zero misleading fallbacks, all product-rendering surfaces resolve images through `ProductImageResolver` (`frontend/lib/core/utils/product_image_resolver.dart`) and render them via `AppProductImage` (`frontend/lib/core/widgets/app_product_image.dart`):

1. **Verified Backend Media First:** Uses remote `http(s)` URLs or product-specific assets when populated on the database record.
2. **Strict Crop Matching:** Falls back only to verified local crop assets (`frontend/assets/images/products/`, 23 bundled `.jpg` assets).
3. **Neutral Mint Glass Placeholder:** When no verified variety or crop photo exists, returns `null` so `AppProductImage` displays a neutral Mint Glass category placeholder instead of an unrelated vegetable image (e.g., `tomato.jpg` / `green_chilli.jpg`).

- **Audit Coverage:** All **49 active PostgreSQL product records** audited (`41` verified crop matches / `83.7%`, `8` neutral Mint Glass placeholders / `16.3%`, `0` cross-crop mismatches).
- **Integrated Surfaces:** Storefront, Catalog, `CompactProductCard`, Product Details, Cart, Checkout, Order History & Details, Admin Plant Management, and Admin Inventory.
- **Populating Real Photos:** Upload species/variety images via **Admin → Plant Management** (`POST /api/v1/products` or `PATCH /api/v1/products/:id`) to replace the 8 placeholder SKUs (`POT-CER-14`, `PLANT-FIC-06`, `PLANT-POT-05`, `PLANT-HIB-09`, `PLANT-MON-01`, `PLANT-SNK-02`, `ANG-SUG-860`, `POT-TERR-15`).
- See [PRODUCT_IMAGE_AUDIT.md](PRODUCT_IMAGE_AUDIT.md) for the complete SKU-by-SKU audit table.

---

## 🌐 Multilingual Architecture

Supports English, Hindi, and Marathi ready for regional farmers:
```dart
AppStrings.get('app_name', AppLanguage.hi) // एवीआर ग्रीन नर्सरी
AppStrings.get('add_to_cart', AppLanguage.mr) // कार्टमध्ये जोडा
```

---

## 📁 Repository Structure

```
AVR-Green-Nursery-Platform/
├── backend/
│   ├── src/
│   │   ├── config/              # PostgreSQL pool, Redis, Socket, App config
│   │   ├── db/                  # schema.sql, seeds.sql, seedRunner.ts
│   │   ├── middlewares/         # Auth, RBAC, Validate, Error, Subscription Limits
│   │   ├── modules/
│   │   │   ├── auth/            # Registration, Login, Refresh tokens, OTP
│   │   │   ├── catalog/         # Products, Categories, Botanical Metadata
│   │   │   ├── inventory/       # Stock levels, Batches, Movements, Transfers
│   │   │   ├── order/           # Cart, Checkout, Atomic stock reservation
│   │   │   ├── invoice/         # Pure TS PDF 1.4 Tax Invoice Generator & routes
│   │   │   ├── delivery/        # Route dispatch, Agent console, Live tracking
│   │   │   ├── report/          # Revenue analytics, Top plants, CSV exports
│   │   │   └── management/      # Suppliers, Purchase Orders, Staff, Tenants
│   │   ├── shared/
│   │   │   ├── providers/       # Payment, Storage, Notification abstractions
│   │   │   ├── logger.ts        # Winston logger
│   │   │   └── response.ts      # Standardized JSON response formatting
│   │   ├── app.ts               # Express bootstrap & route mounting
│   │   └── server.ts            # Server entrypoint & graceful shutdown
│   ├── tests/
│   │   ├── tenant_isolation.test.ts    # Multi-tenant isolation suite (25 assertions)
│   │   ├── offers_and_invoices.test.ts # Offers & invoice workflow assertions
│   │   └── e2e_workflows.test.ts       # End-to-end API workflow suite (33 assertions)
│   ├── package.json
│   └── tsconfig.json
│
├── frontend/
│   ├── lib/
│   │   ├── core/
│   │   │   ├── theme/           # AVRColors (Emerald + Soft Cream), AVRTheme, Typography
│   │   │   ├── shell/           # Role-adaptive mobile bottom bar & desktop rail
│   │   │   ├── router/          # GoRouter with role guards
│   │   │   ├── localization/    # English, Hindi, Marathi strings
│   │   │   ├── network/         # ApiClient (Dio with auth interceptor)
│   │   │   ├── utils/           # ProductImageResolver & helpers
│   │   │   └── widgets/         # GlassCard, AppProductImage, Buttons, Metric Tiles
│   │   ├── features/
│   │   │   ├── auth/            # Login, Register, OTP verification
│   │   │   ├── catalog/         # Plants, Categories, Plant Management CRUD
│   │   │   ├── customer/        # Storefront, Wishlist, Cart, Checkout, Profile
│   │   │   ├── dashboard/       # Admin/Owner KPI dashboard & Business Profile
│   │   │   ├── delivery/        # Fleet console & live Socket.IO GPS tracking
│   │   │   ├── inventory/       # Multi-location stock, batches & pre-bookings
│   │   │   ├── management/      # Customers, Employees, Attendance, Suppliers, Billing, Notifications, Settings
│   │   │   ├── order/           # Orders, status workflow, cancellation & invoice PDF
│   │   │   ├── report/          # Sales, Valuation, Profit/Expense, CSV & PDF exports
│   │   │   └── superadmin/      # Tenant onboarding, plans, platform audit logs
│   │   └── main.dart            # Flutter app root
│   ├── test/
│   │   ├── enterprise_redesign_test.dart         # Glass UI, 10-viewport & image resolver tests
│   │   ├── mobile_marketplace_viewport_test.dart # Mobile viewport checks
│   │   ├── multilingual_localization_test.dart   # EN / HI / MR localization checks
│   │   ├── realistic_product_image_test.dart     # Product image asset checks
│   │   └── widget_test.dart                      # Flutter widget & unit tests
│   └── pubspec.yaml
│
├── 01-PRD.md                    # Product Requirements Document
├── 02-TRD.md                    # Technical Architecture Document
├── 03-App-Flow.md               # User & Role Flow Specifications
├── 04-UI-UX-Design-Brief.md     # Botanical UI/UX Guidelines
├── 05-Backend-Schema.md         # Database Schema Documentation
├── API_DOCUMENTATION.md         # REST & Socket.IO API Reference
├── DATABASE_SETUP.md            # PostgreSQL Schema, RLS & Migration Guide
├── RUN_PROJECT.md               # Windows / Chrome / Android Runbook
├── PROJECT_AUDIT.md             # Phase 1 Full Repository Audit
├── PREMIUM_UI_IMPLEMENTATION.md # Modern Glass UI/UX Redesign Summary
├── PRODUCT_IMAGE_AUDIT.md       # 49-Product Image Verification Audit
├── RESPONSIVE_TEST_REPORT.md    # 10-Viewport Responsive Verification Report
├── IMPLEMENTATION_STATUS.md     # Engineering Status & Verification Summary
└── README.md                    # Project Overview & Quick Start
```

---

## 🧪 Verification & Automated Testing

See [RUN_PROJECT.md](RUN_PROJECT.md), [API_DOCUMENTATION.md](API_DOCUMENTATION.md), [DATABASE_SETUP.md](DATABASE_SETUP.md), [IMPLEMENTATION_STATUS.md](IMPLEMENTATION_STATUS.md), and [RESPONSIVE_TEST_REPORT.md](RESPONSIVE_TEST_REPORT.md) for complete setup, endpoint, and verification details.

Run backend compilation & tests (`tenant_isolation.test.ts`, `offers_and_invoices.test.ts`, `e2e_workflows.test.ts`):
```bash
cd backend
npm run build
npm test
```

Run Flutter static analysis & test suite:
```bash
cd frontend
flutter analyze
flutter test
```

Interactive Swagger API docs are served at `http://localhost:5000/api-docs` when the backend is running.

---

## 👥 Default Demo Credentials (Development Seed Data)

- Enterprise/Staff accounts (`Admin@123456`): `admin@avrgreen.com`, `owner@avrnursery.com`, `manager@avrnursery.com`, `staff@avrnursery.com`, `vendor@greenagro.com`
- Farmer / Driver PIN accounts (`123456`): `9900000005` (`customer@gmail.com`) and `9900000006` (`driver@avrlogistics.com`)

---

## 📄 License

Licensed under the [Apache-2.0 License](LICENSE).
