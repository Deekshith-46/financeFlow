# Finora Backend (Phase 7)

Standalone Node.js REST API for the existing Finora Flutter app. This folder has its own package manifest and lockfile; it does not alter the Flutter source or dependencies.

## Security notice

The Atlas URI previously pasted into chat included database credentials. Treat that password as compromised: rotate/revoke the Atlas database user's password and update Atlas network access. Do not paste the replacement into chat, source code, Postman exports, or `.env.example`. The actual `.env` is ignored by git.

## Runtime and local setup

Requirements: Node.js 20+ (tested with Node 24), npm, and a MongoDB Atlas cluster or local replica set. Atlas supports transactions; account creation and deletion use MongoDB transactions, so use a replica-set deployment (Atlas qualifies).

1. Copy `.env.example` to `.env` and set `MONGODB_URI` to the newly rotated connection URI locally.
2. Generate a strong random `JWT_ACCESS_SECRET` (at least 32 characters). Do not use the example secret in production.
3. Run `npm install`, `npm test`, and `npm run dev` from this folder.
4. Check `GET /health`; API docs are served at `/docs` and raw OpenAPI at `/openapi.json`.

For Flutter Web development, any `http://localhost:<port>` or `http://127.0.0.1:<port>` origin is accepted while `NODE_ENV` is not `production`, because Flutter's web-server port changes between runs. In production, set `CORS_ORIGINS` to the exact deployed web origins; localhost development exceptions are disabled.

### Troubleshooting `ECONNREFUSED 127.0.0.1:27017`

This means the active `.env` points to local MongoDB but no local `mongod` is listening. The current development `.env` in this workspace has that local URI. To use Atlas, replace only the local `MONGODB_URI` value with a fresh URI copied from Atlas after rotating the database-user password exposed earlier. Keep the new URI only in the ignored `.env`; URL-encode special characters in the password. Also allow the machine's current public IP in Atlas Network Access. Then restart with `npm run dev`. A successful startup prints `Finora API listening on port ...`; `http://localhost:8080/health` should return HTTP 200. If you intend to use local MongoDB instead, install/start the MongoDB service before starting the API.

`npm test` uses a temporary MongoDB replica set via mongodb-memory-server. It downloads a MongoDB binary on first use; set `MONGOMS_VERSION` if the test host needs a specific supported version.

## Collections

- `users`: normalized unique username/email, bcrypt password hash (excluded by default), profile, active status.
- `income_categories` / `expense_categories`: owner reference, icon/color, normalized name, default metadata.
- `transactions`: owner, `INCOME`/`EXPENSE`, category, integer `amountMinorUnits`, currency code, date and text fields.
- `user_settings`: one record per owner for currency, theme, date/number format, language and security preferences.
- `refresh_tokens`: SHA-256 token hashes only, owner, expiry and rotation/revocation metadata; MongoDB TTL index removes expired records.

Indexes enforce unique usernames/emails, unique category names per user, unique settings per user, and efficient user/type/date/category transaction queries. Text indexes are declared for searchable transaction text; current list search also safely escapes input into case-insensitive regular expressions.

## Ownership and authentication

- Private endpoints require `Authorization: Bearer <accessToken>`.
- The backend derives owner identity solely from the verified JWT subject. `userId` is not accepted in request bodies or used as an ownership selector from a client-supplied value.
- Refresh tokens are opaque random values; only their SHA-256 hashes are persisted. Rotation revokes the old token atomically. Password change revokes existing refresh tokens and returns a fresh session.
- Passwords are bcrypt-hashed. Authentication failures use generic credential messages. Login/register/refresh have a rate limit.
- Account deletion runs scoped deletes for the authenticated owner in a Mongo transaction.
- HTTPS must be provided by the deployment platform/reverse proxy. MongoDB credentials and JWT secrets remain server-side.

## API summary

Base path: `/api/v1`

### Auth/profile

- `POST /auth/register` — username, email, optional displayName, password; returns user, access token, refresh token. Seeds default categories/settings.
- `POST /auth/login` — `identifier` (username or email), password.
- `POST /auth/refresh` — refreshToken; one-time rotation.
- `POST /auth/logout` — revoke refreshToken (204).
- `GET /auth/me`, `PATCH /auth/me` — current profile.
- `POST /auth/change-password` — currentPassword/newPassword; revokes previous refresh sessions.
- `DELETE /auth/me` — transactionally delete the current user's local cloud account/data.

### Income and expenses

Each route is owner-scoped:

- `GET|POST /income/categories`, `PATCH|DELETE /income/categories/:id`
- `GET|POST /income/transactions`, `GET|PATCH|DELETE /income/transactions/:id`
- Same paths under `/expense`.
- Transaction list supports `page`, `limit` (max 100), `sort` (`date_desc`, `date_asc`, `amount_desc`, `amount_asc`), `from`, `to` (RFC3339; end exclusive), `categoryId`, and `search`.
- Amounts use integer `amountMinorUnits`, never floating-point major-unit values. Currency defaults to the account preference and is recorded per transaction. Changing settings does not convert historical transactions.
- A custom category with transactions cannot be deleted until its transactions are moved/deleted; default categories are protected.

### Dashboard, analytics and settings

- `GET /analytics/dashboard` — lifetime, today, current week/month/year totals and recent records.
- `GET /analytics/summary?from=...&to=...`
- `GET /analytics/income-distribution`, `GET /analytics/expense-distribution` (optional range)
- `GET /analytics/cashflow?period=weekly|monthly|quarterly|yearly`
- `GET /analytics/monthly-comparison?month=YYYY-MM`
- `GET /analytics/top-expenses?from=...&to=...&limit=5`
- `GET|PATCH /settings`

## Existing Flutter app / migration boundary

The current Flutter app still authenticates and stores data locally in Hive. This Phase 7 backend is independent and does not migrate or synchronize existing local accounts, categories or transactions. Existing local users have no email field; before cloud cutover, design and test an explicit, authenticated migration/import process with conflict handling and backups. Phase 8 should add a Flutter API repository and secure token storage, then migrate feature providers in stages. Do not delete the Hive database until verified server sync and restore are available.

## Hosting

Render is a straightforward first deployment choice for a Node web service; use a paid always-on instance for predictable availability, set environment variables in the host dashboard, restrict Atlas network access to the host's egress IP where practical, and terminate HTTPS at the platform. Keep Atlas and backend secrets out of the Flutter app. Railway is another option if its pricing/region suits the project.
