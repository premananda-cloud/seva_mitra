# Architecture

SUVIDHA / Seva Mitra is a touch-first civic utility kiosk. Citizens pay utility bills, apply for connections, file complaints and request municipal certificates. This document describes how the system is put together. For the libraries and versions used, see [TECH_STACK.md](TECH_STACK.md).

## 1. System overview

```
┌──────────────────────────────┐
│ Frontend (React + Vite)      │   Kiosk UI, 8 languages, virtual keyboard
│  • Zustand stores            │
│  • IndexedDB (localDB)       │
└──────────────┬───────────────┘
               │
┌──────────────▼───────────────┐
│ Orchestrator (orchestrator.js)│  Online  → HTTP (Axios + JWT) → FastAPI
│                              │  Offline → mock service + IndexedDB queue
└──────────────┬───────────────┘
               │  REST /api/v1/*, GET /health
┌──────────────▼───────────────┐
│ Backend (FastAPI)            │
│  src/api/        routers     │
│  src/department/ services    │
│  src/payment/    gateways    │
│  src/security/   auth        │
│  src/database/   ORM models  │
└──────────────┬───────────────┘
               │ SQLAlchemy
┌──────────────▼───────────────┐
│ Database                     │   Now: SQLite → Target: PostgreSQL + Flyway
└──────────────────────────────┘
```

The system is three-tier with an Orchestrator on the frontend. The Orchestrator checks backend reachability and sends each request either to the real API or to a local mock and queue, so a citizen is never blocked by connectivity.

## 2. Backend layout

```
main.py                    App factory: mounts routers, CORS, startup hook
admin_app.py               Admin application entry point
src/
├── api/                   HTTP layer (one router per area)
│   ├── admin/             router.py (admin API), ui.py (admin UI)
│   ├── complaints/
│   ├── electricity/
│   ├── gas/
│   ├── kiosk/             department catalogue, OTP sessions
│   ├── municipal/
│   ├── payments/
│   ├── water/
│   └── shared/            deps.py (JWT deps), schemas.py, utils.py
├── department/            Business logic per department
│   ├── electricity/  gas/  municipal/  water/
│   └── database/          department-level database.py + models.py
├── payment/               mock_payment_engine.py, payment_handler.py
├── security/              auth.py, auth_routes.py
└── database/              models.py (ORM models)
tests/
├── unit/                  business-logic tests
└── interation/            API integration tests (auth, departments, kiosk, payments/admin)
```

Responsibilities are split in three:

| Layer | Location | Responsibility |
| --- | --- | --- |
| Routers | `src/api/*` | Request validation, auth dependencies, response shaping |
| Services | `src/department/*` | Department business rules |
| Infrastructure | `src/payment`, `src/security`, `src/database` | Payment gateways, auth primitives, persistence |

## 3. Request lifecycle

1. The frontend calls an endpoint under `/api/v1/{dept}/...`, with a JWT or kiosk session token.
2. A dependency in `src/api/shared/deps.py` validates the token and loads the caller.
3. The router delegates to the department service.
4. State changes are recorded as a `service_requests` row, via `save_request` in `shared/utils.py`.
5. The response uses the shared `SuccessResponse` schema.

`GET /health` is used by the Orchestrator for connectivity detection.

## 4. Authentication and security

Two separate auth layers exist.

### 4.1 Admin: JWT

- `POST /admin/login` takes an OAuth2 password form, checks the bcrypt hash and issues an HS256 JWT valid for 8 hours (configurable).
- Claims: `sub` (username), `role`, `department`, `exp`.
- Roles:

| Role | Scope |
| --- | --- |
| `super_admin` | All departments, kiosk config, merchant setup |
| `department_admin` | Own department only |
| `merchant` | Merchant/payment setup |

- `get_current_admin` validates the token and checks `is_active`. `require_super_admin` wraps it and returns 403 for other roles.
- Admin endpoints that read `service_requests` or `payments` add a `department == admin.department` filter for non-super-admins.

### 4.2 Citizen: kiosk OTP session

Citizens do not hold persistent accounts on the terminal. Each visit creates a session.

| Step | Action | Endpoint |
| --- | --- | --- |
| 1 | Citizen enters name and phone | `POST /kiosk/session/start` |
| 2 | 6-digit OTP generated, SHA-256 hashed, stored, sent via SMS stub | same |
| 3 | OTP verified (5-minute window, 3 attempts) | `POST /kiosk/session/verify-otp` |
| 4 | Gateway customer created (new user) or reused (returning user) | same |
| 5 | `session_token` issued (`secrets.token_urlsafe(32)`, 30-minute TTL) | same |
| 6 | Citizen taps Done, token is nulled | `POST /kiosk/session/end` |

`GET /kiosk/session/validate` is a lightweight token check before any service request.

### 4.3 Security properties

- Admin passwords: bcrypt via passlib.
- OTPs: stored as SHA-256 hashes, never logged or stored in plaintext.
- Brute-force protection: 3 OTP attempts, then the session must restart.
- Webhooks: signature verified (Razorpay HMAC, PortOne signature).
- Per-department gateway keys live server-side. Only the last 4 characters are returned to the UI.
- CORS is environment-configured. Sentry is included for production error monitoring.

### 4.4 Frontend citizen auth

The frontend also keeps a local login for the offline-first flow: phone plus 4-digit PIN, stored in IndexedDB, with an 8-hour session record in localStorage. The PIN is currently stored without hashing. Moving it to bcrypt-js is a pending item.

## 5. Payments

Three gateway modes, selected per deployment through environment variables and per department through the `kiosk_config` table.

| Mode | Use | Notes |
| --- | --- | --- |
| Mock engine | Development, demo | `svc_initiate` / `svc_complete` mirror the real gateway interface, with a configurable failure rate |
| PortOne | Primary production gateway | UPI, card, net banking; customer IDs in `payment_profiles` |
| Razorpay | Per-department alternative | Department keys set via `/admin/kiosk-config` |

Payment flow, shared by all departments:

1. `POST /api/v1/{dept}/pay-bill` calls `svc_initiate()` and returns `orderId` and an `isMock` flag.
2. If `isMock`, `svc_complete()` returns the receipt immediately.
3. Otherwise the frontend completes payment with the gateway SDK, then calls `POST /api/v1/payments/complete`.
4. The gateway calls `POST /api/v1/payments/webhook`. The signature is verified and the payment status updated.

**Offline queue:** if the backend is unreachable, the Orchestrator stores the payment in the IndexedDB `syncQueue` and replays it when connectivity returns. An `OfflineBanner` tells the citizen.

## 6. Data model

All ORM models share a single declarative `Base` in `src/database/models.py`.

| Table | Purpose |
| --- | --- |
| `users` | Citizens: username, name, phone, hashed password, active flag |
| `admins` | Admin staff: role, department, `merchant_config` (JSON) |
| `service_requests` | Unified audit log of all department requests, with status and JSON payload |
| `electricity_meters` | Meters and outstanding amounts |
| `water_consumers` | Water consumer records |
| `municipal_consumers` | Property records, ward, trade licence, annual tax |
| `payments` | Every payment attempt: gateway, status, reference, paid time |
| `payment_profiles` | Per-user gateway customer IDs |
| `refunds` | Refunds linked to payments |
| `kiosk_sessions` | Kiosk visits: OTP hash, attempts, session token, returning-user flag |
| `kiosk_config` | Per-department gateway keys and settings (one row per department plus a global row) |

### Service request state machine

```
DRAFT → SUBMITTED → ACKNOWLEDGED → PENDING → APPROVED / DENIED → IN_PROGRESS → DELIVERED / FAILED / CANCELLED
```

Transitions are made by admins through `PATCH /admin/requests/{id}/status`. `completed_at` is set automatically on a terminal status.

### Database migration (planned)

The target is PostgreSQL with Flyway owning the schema:

- Flyway SQL migrations become the source of truth for DDL (`V1__baseline.sql` onward).
- SQLAlchemy models map to the schema and no longer create it.
- JSON columns become `JSONB`.
- `DATABASE_URL` selects the environment.

## 7. Departments and services

| Service | Electricity | Water | Municipal | Gas |
| --- | :-: | :-: | :-: | :-: |
| Pay bill | ✓ | ✓ | ✓ (property tax) | router present |
| New connection | ✓ | ✓ | | |
| Meter change | ✓ | ✓ | | |
| Service transfer | ✓ | | | |
| Submit meter reading | ✓ | ✓ | | |
| Complaint / grievance | ✓ | ✓ | ✓ | |
| Leak complaint | | ✓ | | |
| Trade licence (new and renewal) | | | ✓ | |
| Birth certificate | | | ✓ | |
| Death certificate | | | ✓ | |
| Building plan approval | | | ✓ | |

Endpoints follow the pattern `/api/v1/{dept}/{service}`, for example `GET /api/v1/electricity/bills/{user_id}`, `POST /api/v1/water/pay-bill` and `POST /api/v1/municipal/trade-license`. The kiosk catalogue at `GET /kiosk/departments` lists the departments with their active status and services. Per-department details are in [`departments/`](departments/).

## 8. Frontend

React SPA served to the kiosk browser.

```
src/
├── App.jsx, main.jsx
├── config/languages.js        SUPPORTED_LANGUAGES, the single source of truth
├── context/KeyboardContext.jsx  global virtual keyboard state
├── hooks/useKeyboardInput.js
├── modules/
│   ├── auth/                  Login, Register, authStore (Zustand)
│   ├── language/              LanguageSelect, i18n.js, locales/*.json
│   ├── localdb/               IndexedDB: users, sessions, payments, bills, requests, syncQueue
│   ├── orchestrator/          orchestrator.js, mockPaymentService.js
│   └── payment/               paymentService, paymentStore, offlineQueue, gatewayAdapters
└── components/
    ├── kiosk/                 Dashboard, Keyboard
    └── payment/               PaymentFlow, PaymentMethodSelector, CardInput, UPIInput, ReceiptScreen, OfflineBanner
```

**Citizen flow:** Language select (`/`) → Login/Register → Dashboard (department tiles) → Service selection → Bill or form entry → Payment wizard → OTP verify → Receipt.

**Multilingual:** eight locales: English, Hindi, Odia, Telugu, Tamil, Kannada, Marathi and Manipuri (Meitei-Mayek). Adding a ninth needs three steps and no component changes:

1. Add `locales/<code>.json`.
2. Register it in `i18n.js`.
3. Add an entry to `SUPPORTED_LANGUAGES`.

The chosen language is persisted in localStorage under `koisk_language`, with English as the fallback.

**Kiosk UX decisions:**
- Minimum 64×64 px touch targets.
- Floating virtual keyboard for all inputs.
- Language selection is the entry screen.
- Text selection is disabled on the body, except in inputs.
- Auto-logout through session timeouts.
