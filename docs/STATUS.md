# Status

_Last updated: 2026-12-04. Keep this short; history goes in [devlog/](devlog/)._

## Where we are

Moving from SQLite + SQLAlchemy `create_all` to **PostgreSQL with Flyway-managed schema**. The schema (migrations) is done. The Python code has **not** been updated to match it yet.

## Done

- Docs consolidated into `ARCHITECTURE.md` and `TECH_STACK.md`; old docx/html/txt removed.
- JWT key pair: `generate_key.sh` creates `secrets/jwt/{private,public}.pem` if missing. `secrets/` is gitignored.
- Flyway set up: `flyway.toml`, `migrate.sh`, `.env.example`.
- Migrations `V1`–`V7` in `migrations/` (12 tables, constraints, triggers, kiosk_config seed). Applied successfully.
- SQLite file removed; tests moved under `src/`.

## Next

1. Update `ARCHITECTURE.md` / `TECH_STACK.md` (12 tables, RS256, Postgres, Flyway).
2. Move DB code to one place: `src/database/` (merge `src/department/database/`).
3. Rewrite ORM models to match the migrations; stop using `create_all`.
4. Switch the engine to async (asyncpg), or to psycopg if staying sync.
5. Auth: HS256 → RS256, load keys from `JWT_PRIVATE_KEY_PATH` / `JWT_PUBLIC_KEY_PATH`.
6. Update `requirements.txt` (asyncpg, JWT lib, bcrypt; drop unused).

## Code changes the schema requires

- Money columns are `NUMERIC` (`Decimal`); timestamps are `TIMESTAMPTZ` (timezone-aware).
- `updated_at` is set by a DB trigger.
- `kiosk_sessions.otp_code` is now `otp_hash`.
- `payments.user_id` is a FK to `users.id`; new `payments.kiosk_session_id`.
- Status, role, department, gateway and method values are enforced by CHECK constraints.

## Open questions

- Frontend citizens use UUID ids in IndexedDB; how do they map to `users.id`?
- Gas department: how complete is `src/api/gas/` compared with the others?

## Housekeeping

- Rename `tests/interation` to `tests/integration`.
- Rename `docs/departments/elecrticity_README.md` to `electricity_README.md`.
