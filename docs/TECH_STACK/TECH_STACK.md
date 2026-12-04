# Tech Stack

What the project is built with, and why. For how the pieces fit together, see [ARCHITECTURE.md](ARCHITECTURE.md).

> Versions below are taken from the original design docs. Check `requirements.txt` and `package.json` for the exact pinned versions.

## Backend

| Concern | Choice | Notes |
| --- | --- | --- |
| Language | Python 3.11 | |
| Web framework | FastAPI 0.110+ | Async REST, modular routers under `src/api/` |
| ORM | SQLAlchemy 2.0 | Single declarative `Base` |
| Validation | Pydantic | Shared schemas in `src/api/shared/schemas.py` |
| Auth | python-jose (JWT HS256), passlib + bcrypt, `OAuth2PasswordBearer` | |
| Payments | Mock engine, PortOne, Razorpay | See ARCHITECTURE §5 |
| Monitoring | Sentry SDK | Production error tracking |
| Testing | pytest | `tests/unit`, `tests/interation`, config in `tests/pytest.ini` |

## Database

| Stage | Choice |
| --- | --- |
| Current (dev/demo) | SQLite |
| Target | PostgreSQL |
| Migrations (planned) | Flyway: versioned SQL migrations, schema owned by Flyway rather than SQLAlchemy |

JSON columns are `JSON` on SQLite and `JSONB` on PostgreSQL.

## Frontend

| Concern | Choice |
| --- | --- |
| UI library | React 18 |
| Build tool | Vite |
| Routing | React Router v6 |
| State | Zustand (auth store, payment store, offline queue) |
| i18n | i18next + react-i18next, 8 locales |
| Styling | Tailwind CSS, with the Sora display font |
| HTTP | Axios, JWT Bearer attached automatically |
| Local storage | IndexedDB via `localDB.js` (v3); localStorage for session and language |
| Offline | Orchestrator, offline sync queue, service-worker ready |

## Languages supported

English, Hindi, Odia, Telugu, Tamil, Kannada, Marathi, Manipuri (Meitei-Mayek).

## Payment gateways

| Gateway | Role |
| --- | --- |
| Mock engine | Development and demo; same interface as real gateways, configurable failure rate |
| PortOne | Primary production gateway (UPI, card, net banking) |
| Razorpay | Per-department alternative, with keys in `kiosk_config` |

## Planned / not yet done

| Item | Status |
| --- | --- |
| PostgreSQL migration | Planned |
| Flyway for schema migrations | Planned |
| bcrypt-js for the frontend PIN | Pending |
| FastAPI `lifespan` instead of `@app.on_event` | Pending |
| Text-to-speech (browser SpeechSynthesis) | Idea |
| Font-size toggle | Idea |
