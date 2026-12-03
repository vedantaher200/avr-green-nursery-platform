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

- **Frontend**: Flutter 3.47+, Dart 3.13+, Material 3 Botanical Design System, Riverpod 2.6 state management, GoRouter 13.2 with role guards, Dio 5.11 HTTP client.
- **Backend**: Node.js v25+, Express.js 4.18, TypeScript 5.3, Modular Monolith architecture.
- **Database**: PostgreSQL with UUID primary keys, normalized tables, constraints (`quantity_available >= 0`), indexes, and Row Level Security (RLS) policies.
- **Security**: JWT Access + Refresh token rotation, bcrypt hashing, Helmet security headers, rate limiting, and server-enforced tenant authorization.
- **External Provider Abstractions**:
  - `PaymentProvider`: Provider-agnostic interface with **SandboxPaymentProvider** for verifiable local testing (UPI, Card, Net Banking, COD) and **RazorpayPaymentProvider** for production HMAC verification.
  - `StorageProvider`: **LocalStorageProvider** for local file streaming and **CloudflareR2StorageProvider** for cloud assets.
  - `NotificationProvider`: Multi-channel persistence for In-App notifications with development logging for SMS, Email, and Push notifications.

---

## 🎨 Design System & Botanical Palette

Optimized for mobile one-hand touch interaction, outdoor visibility, and botanical elegance:
| Token | Color Code | Role |
|---|---|---|
| **Deep Forest Green** | `#1F5D3A` | Primary brand color, headers, primary buttons |
| **Warm Terracotta** | `#C9713D` | Secondary accent, CTAs, buy now, badges |
| **Soft Sage** | `#A8C5A0` | Light accent, backgrounds, subtle borders |
| **Success** | `#3C9A5F` | Confirmed orders, in-stock indicators |
| **Warning** | `#D98E27` | Low-stock warnings, in-transit status |
| **Error** | `#B84C3C` | Destructive actions, out of stock |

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
│   │   └── tenant_isolation.test.ts # Mandatory 25-assertion test suite
│   ├── package.json
│   └── tsconfig.json
│
├── frontend/
│   ├── lib/
│   │   ├── core/
│   │   │   ├── theme/           # AVRColors, AVRTheme, Typography
│   │   │   ├── router/          # GoRouter with role guards
│   │   │   ├── localization/    # English, Hindi, Marathi strings
│   │   │   ├── network/         # ApiClient (Dio with auth interceptor)
│   │   │   └── widgets/         # Buttons, Cards, Inputs, Metric Tiles
│   │   ├── features/
│   │   │   ├── auth/            # Login, Register, OTP verification
│   │   │   ├── dashboard/       # Role-adaptive KPI dashboard
│   │   │   ├── catalog/         # Plants, Categories, Plant Management CRUD
│   │   │   ├── customer/        # Storefront, Plant details, Cart, Checkout, Profile
│   │   │   ├── dashboard/       # Role-adaptive KPI dashboard & Business Profile
│   │   │   ├── delivery/        # Fleet console & live Socket.IO GPS tracking
│   │   │   ├── inventory/       # Multi-location stock, batches & pre-bookings
│   │   │   ├── management/      # Customers, Employees, Attendance, Suppliers, Billing, Notifications, Settings
│   │   │   ├── order/           # Orders, status workflow, cancellation & invoice PDF
│   │   │   ├── report/          # Sales, Valuation, Profit/Expense, CSV & PDF exports
│   │   │   └── superadmin/      # Tenant onboarding, plans, platform audit logs
│   │   └── main.dart            # Flutter app root
│   ├── test/
│   │   └── widget_test.dart     # Flutter widget & unit tests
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
├── IMPLEMENTATION_STATUS.md     # Engineering Status & Verification Summary
└── README.md                    # Project Overview & Quick Start
```

---

## 🧪 Verification & Automated Testing

See [RUN_PROJECT.md](file:///c:/Users/vedan/OneDrive/Desktop/AVRGREEN-Nursery-Platform/RUN_PROJECT.md), [API_DOCUMENTATION.md](file:///c:/Users/vedan/OneDrive/Desktop/AVRGREEN-Nursery-Platform/API_DOCUMENTATION.md), and [DATABASE_SETUP.md](file:///c:/Users/vedan/OneDrive/Desktop/AVRGREEN-Nursery-Platform/DATABASE_SETUP.md) for complete setup and endpoint details.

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
