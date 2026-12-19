# BuyTogether

BuyTogether is a slot-based group booking platform. A customer starts a buying period for a product and category, then other customers can join until it ends. The creator is the first participant. There is no participant cap or fixed product price. The current discount grows each day during the buying period. At its end, one booking is created for every member still in the slot. The final discount stays hidden until it is revealed in **My Bookings**.

## Repository structure

- `backend/` — NestJS REST API, MongoDB schemas (Mongoose), cron schedulers, Socket.IO gateway, and seed scripts.
- `frontend/` — Customer-facing Flutter app using Provider, Navigator named routes, Dio, and Flutter Secure Storage. All admin screens have been removed from the Flutter app.
- `admin/` — **Single Admin Dashboard** built with React, Vite, TypeScript, and Tailwind CSS, connected to the NestJS `/api/v1` API (see [admin/README.md](admin/README.md)).
- `docker-compose.yml` — Runs the API together with a MongoDB replica set (`rs0`) for transaction support.

The core data collections are users, categories, slots, slot members, bookings, notifications, addresses, properties, seller profiles, products, construction material orders/pricing/discounts, and admin audit logs. The old participant discount-tier collection and the campaigns, group requests, offers, orders, and reviews flow are no longer used.

## Local setup

Requires Node.js 20+, MongoDB (local replica set or Atlas), Flutter, and Dart.

### 1. Backend (`backend/`)

1. Copy `backend/.env.example` to `backend/.env`.
2. Configure `MONGODB_URI`, unique `JWT_ACCESS_SECRET` / `JWT_REFRESH_SECRET` values, and optional settings such as `BASE_DISCOUNT_PERCENT=1.0`, `FINAL_DISCOUNT_PERCENT=1.5`, Cloudinary credentials, and Razorpay keys.

**Option A — Docker Compose (recommended for local replica set, API on `:3001`):**

```sh
docker compose up --build
```

Swagger is available at `http://localhost:3001/api/docs`. Set `API_HOST_PORT` to use a different host port (for example, `API_HOST_PORT=3002 docker compose up --build`).

After Compose is healthy, seed through the API container so the replica-set hostname `mongo` resolves correctly:

```sh
docker compose exec api npm run seed:categories
docker compose exec api npm run seed:demo
```

**Option B — Local Node.js (API on `:3000` by default):**

```sh
cd backend
npm install
npm run start:dev
```

Swagger is available at `http://localhost:3000/api/docs`.

> **Seeding safety:** `seed:categories`, `seed:demo`, and `migrate:category-kind` refuse to run unless the database name ends in `_dev` or `_test`. For a deliberate one-off against another database, pass `--i-know-this-is-not-production`. Scripts never print database URIs or credentials. `seed:demo` requires `SEED_DEMO_PASSWORD` and `SEED_ADMIN_PASSWORD` in the environment.

### 2. Admin Dashboard (`admin/`)

The React web app in `admin/` is the only Admin Dashboard for the application.

```sh
cd admin
npm install
npm run dev
```

Open `http://localhost:5173/`.

- By default, the Vite dev server proxies `/api/*` to `http://localhost:3001` (Docker Compose).
- If your NestJS backend runs locally on port `3000`, set `VITE_API_PROXY_TARGET`:
  ```powershell
  # PowerShell
  $env:VITE_API_PROXY_TARGET="http://localhost:3000"
  npm run dev
  ```
  Or copy `admin/.env.example` to `admin/.env` and set `VITE_API_BASE_URL=http://localhost:3000/api/v1` (with `CORS_ALLOW_LOCALHOST=true` or `http://localhost:5173` in `FRONTEND_URL` on the backend).

**Admin Dashboard modules:**
- **Dashboard** — live metrics, fulfillment breakdown, recent slots, and recent audit logs.
- **Slots & Slot Detail** — filter slots, inspect participants/bookings, cancel open slots, configure property site visits & seller details, set final discounts, and trigger early reveals.
- **Bookings** — search/filter bookings, update fulfillment status & notes, manage automobile vehicle steps (0–7) and token amounts (set/recover), and confirm manual property token receipts.
- **Token Payments** — audit property token receipts across `RAZORPAY`, `MANUAL`, and `SIMULATED` modes.
- **Users** — search/filter accounts and suspend or activate customer accounts.
- **Categories** — list, create, and enable/disable marketplace categories.
- **Properties** — create, edit, publish, feature, and delete flat/plot listings with Cloudinary photo uploads (up to 5 per listing).
- **Material Orders** — grouped construction material orders, group final discount assignment, and delivery dispatch.
- **Discounts & Pricing** — promotional discount rules (with history), cement brand bag prices, and steel TMT brand/size configuration.
- **Sellers** — review seller onboarding applications and approve/reject.
- **Products & Moderation** — review `PENDING_APPROVAL` seller submissions (`GET /api/v1/products/admin`), approve/reject with automatic list refresh, and browse active products.
- **Audit Logs** — paginated record of privileged admin actions.

### 3. Customer App (`frontend/`)

```sh
cd frontend
flutter pub get
flutter run -d web-server --web-port 8080
flutter run
```

The default API base URL is `http://localhost:3001` for Docker Compose. For an Android emulator, use `flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3001`; on a physical device, use your computer's LAN IP. When running the backend locally on port `3000`, pass `--dart-define=API_BASE_URL=http://localhost:3000`.

## Demo & admin accounts

The default seed admin email is `admin@buytogether.com` (overridable via `SEED_ADMIN_EMAIL`). Always configure passwords in `backend/.env` — never commit or print credentials.

| Role | Email |
| --- | --- |
| Admin | `admin@buytogether.com` (or `SEED_ADMIN_EMAIL`) |
| Customer | `aarav@example.com` |
| Customer | `diya@example.com` |
| Customer | `kabir@example.com` |
| Customer | `nisha@example.com` |

To bootstrap an initial admin account, set `MONGODB_URI`, `SEED_ADMIN_EMAIL`, `SEED_ADMIN_PASSWORD` (at least 16 characters), and `SEED_ADMIN_NAME` in `backend/.env`, then run from `backend/`:

```sh
npm run seed:admin
```

Existing accounts require `npm run seed:admin -- --promote` before their admin roles are changed.

## Discount visibility

The API returns only the current discount while a buying period is open. It stores the final booking discount internally when the period ends, then reveals it after `DISCOUNT_REVEAL_DELAY_DAYS` (default `7`, allowed range `1–14`). A linked product's optional maximum discount can cap the stored value. Creators select an end date in IST; the API closes the slot at `00:00 IST` on the following day and returns `lastJoinDate` as `YYYY-MM-DD` with the end timestamp.

## Key API endpoints

**Customer & public:**
- `GET /api/v1/categories` — browse active categories.
- `GET /api/v1/slots/config` — read the discount starting percentage and reveal delay.
- `GET /api/v1/slots?categoryId=<id>&city=<city>` — list open slots with `lastJoinDate`, current discount, participant count, and time remaining.
- `POST /api/v1/slots` — create a slot from a `lastDate` (`YYYY-MM-DD`) or legacy end timestamp; creator is automatically added as its first member.
- `POST /api/v1/slots/:id/join` and `/leave` — join or leave while the buying period is open.
- `GET /api/v1/slots/:id` — slot details and membership state when authenticated.
- `GET /api/v1/bookings/me` and `/bookings/:id` — view a user's bookings.
- `GET /api/v1/notifications` — view booking and workflow notifications.
- `GET /api/v1/products` — browse active marketplace products.

**Admin (JWT + `ADMIN` or `SUPER_ADMIN` role):**
- `GET /api/v1/admin/dashboard`, `/users`, `/slots`, `/slots/:id`, `/bookings`, `/token-payments`, `/audit-logs`
- `PATCH /api/v1/admin/users/:id/status`, `/slots/:id/property-workflow`, `/bookings/:id`, `/bookings/:id/token-amount`
- `POST /api/v1/admin/slots/:id/cancel`, `/final-discount`, `/reveal`
- `GET/POST /api/v1/admin/categories` and `PATCH /api/v1/categories/:id`
- `GET/POST/PATCH/DELETE /api/v1/admin/properties` and `POST/DELETE /api/v1/admin/properties/:id/images`
- `GET/PATCH/POST/DELETE /api/v1/admin/construction-orders/**`
- `GET /api/v1/sellers/admin/applications` and `PATCH /api/v1/sellers/admin/:id/{approve,reject}`
- `GET /api/v1/products/admin` — list `PENDING_APPROVAL` products (supports `search`, `categoryId`, `city`, `page`, `limit`).
- `PATCH /api/v1/products/admin/:id/{approve,reject}` — approve (`ACTIVE`) or reject (`REJECTED`) a pending product.

## Property workflow, payments & schedulers

Property deals reuse the existing slot, booking, and notification records. After a property slot closes, members can request a site visit from their booking. An admin marks the visit complete, sets the final discount, and reveals the offer immediately. Eligible users receive a persisted notification and live Socket.IO update, and can accept or reject the offer; accepting unlocks token payment. After verification, the receipt is recorded and seller details remain hidden from customers.

In non-production, demo token payments create a clearly labeled simulated receipt without moving money (disabled in production unless `ENABLE_DEMO_TOKEN_PAYMENTS=true`). For real payments, set `RAZORPAY_KEY_ID`, `RAZORPAY_KEY_SECRET`, and `RAZORPAY_WEBHOOK_SECRET` in `backend/.env`, point the Razorpay webhook to `https://<api-host>/api/v1/webhooks/razorpay/payment-link`, and subscribe to `payment_link.paid`.

One scheduler runs every minute to close due slots atomically, lock the final discount, create a booking per remaining member, and send a notice without a percentage. A five-minute scheduler reveals due ordinary bookings.

## Tests & builds

**Backend (`backend/`):**

```sh
npm test -- --runInBand
npm run build
```

The integration suite uses `MONGODB_TEST_URI` only (database name must end in `_test`, otherwise the suite is skipped or rejected). No integration test touches `MONGODB_URI`.

**Admin Dashboard (`admin/`):**

```sh
npm run typecheck
npm run build
```

**Flutter Customer App (`frontend/`):**

```sh
flutter analyze
flutter test
```
