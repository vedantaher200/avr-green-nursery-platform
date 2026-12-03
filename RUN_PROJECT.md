# AVR Green Nursery Platform — Setup & Execution Guide

## 1. Prerequisites

- **Node.js** 20+ (verified on v25.2.1)
- **PostgreSQL** 16 or 18 running locally on port `5432` (required)
- **Redis** 7.x on port `6379` (optional in development — automatically falls back to in-memory token store if unavailable)
- **Flutter SDK** 3.47+ / Dart 3.13+ (Chrome, Windows Desktop, or Android Emulator/Device)
- **Docker** (optional — use `docker-compose.yml` when Docker Desktop is installed; native run instructions below require no Docker)

---

## 2. Backend Setup & Startup (Windows PowerShell / Terminal)

```powershell
cd backend
npm.cmd install
Copy-Item .env.example .env   # Edit DB credentials & JWT secrets if needed
npm.cmd run seed              # Only on first fresh database setup
npx.cmd ts-node src/db/migrate_enterprise_core.ts
npm.cmd run build
npm.cmd start
```

For hot-reload development:
```powershell
cd backend
npm.cmd run dev
```

Verify backend is healthy:
- Health check: `http://localhost:5000/health`
- DB readiness: `http://localhost:5000/ready`
- Swagger UI: `http://localhost:5000/api-docs`

---

## 3. Frontend Setup & Startup (Flutter)

```powershell
cd frontend
flutter.bat pub get
flutter.bat analyze
```

Run on Chrome (Web):
```powershell
flutter.bat run -d chrome --dart-define=API_URL=http://localhost:5000/api/v1/
```

Run on Windows Desktop:
```powershell
flutter.bat run -d windows --dart-define=API_URL=http://localhost:5000/api/v1/
```

Run on Android Emulator:
```powershell
flutter.bat run -d android --dart-define=API_URL=http://10.0.2.2:5000/api/v1/
```

---

## 4. Verification & Test Commands

```powershell
# Backend TypeScript compilation + Tenant Isolation + Offers/Invoices + E2E Workflow suites
cd backend
npm.cmd run build
npm.cmd test

# Frontend static analysis + Flutter widget/unit test suite
cd ../frontend
flutter.bat analyze
flutter.bat test
```

---

## 5. Docker Compose Alternative (When Docker Is Available)

```bash
docker compose up -d --build
```
Check `docker-compose.yml` and ensure real secrets are provided via environment variables before any non-local deployment.
