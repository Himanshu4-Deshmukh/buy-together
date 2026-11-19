# BuyTogether

BuyTogether is a slot-based group booking app. A customer creates a slot for a product and category, then joins are open to other customers until the deadline. The creator is the first participant. There is no participant cap or fixed product price. Discount grows with elapsed slot time from a base to a final percentage. At the deadline, one booking is created for every member still in the slot.

## Repository

- `frontend/`: Flutter app using Provider, Navigator named routes, Dio, and Flutter Secure Storage.
- `backend/`: NestJS API, MongoDB schemas, cron scheduler, and seed scripts.
- `docker-compose.yml`: API plus MongoDB replica set for transaction support.

The core data collections are users, categories, slots, slot members, bookings, notifications, and addresses. Product/seller schemas remain available for marketplace extensions and linked products may cap the final discount. The old participant discount-tier collection and the campaigns, group requests, offers, orders, and reviews flow are no longer used.

## Local setup

Requires Node.js 20+, MongoDB, Flutter, and Dart. From the repository root:

1. Copy `backend/.env.example` to `backend/.env`.
2. Set `MONGODB_URI=mongodb://localhost:27017/buytogether?replicaSet=rs0`, unique access/refresh JWT secrets, `BASE_DISCOUNT_PERCENT=1.0` and `FINAL_DISCOUNT_PERCENT=1.5` (both optional; these are the defaults).
3. Start the backend and MongoDB:

```sh
docker compose up --build
```

The API is at `http://localhost:3000`; Swagger is at `http://localhost:3000/api/docs`. Compose initializes MongoDB as replica set `rs0`, which enables multi-document transactions. The slot service falls back to atomic writes and unique indexes on standalone MongoDB, but use a replica set for deployment.

After Compose is healthy, seed through the API container so the replica-set hostname `mongo` resolves correctly:

```sh
docker compose exec api npm run seed:categories
docker compose exec api npm run seed:demo
```

To run the API outside Docker, start a local MongoDB replica set that advertises a hostname resolvable from your host, then from `backend/` run:

```sh
npm install
npm run seed:categories
npm run seed:demo
npm run start:dev
```

Seed commands require `MONGODB_URI` in `backend/.env`. `npm run seed:demo` upserts demo accounts/categories and replaces demo-owned slots with examples at different elapsed-time percentages. It also removes legacy campaign/order/group-request collections from the configured BuyTogether database.

To start Flutter, from `frontend/`:

```sh
flutter pub get
flutter run -d web-server --web-port 8080
flutter run
```

The default API base URL is `http://localhost:3000`. For an Android emulator, use `flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000`; on a physical device, use your computer's LAN IP.

## Demo accounts

The admin email defaults to `admin@buytogether.com`; the password is the configured `SEED_ADMIN_PASSWORD` (default `Admin@1234567890`). Customers use `Demo@12345`.

| Role | Email | Password |
| --- | --- | --- |
| Admin | `admin@buytogether.com` | `SEED_ADMIN_PASSWORD` |
| Customer | `aarav@example.com` | `Demo@12345` |
| Customer | `diya@example.com` | `Demo@12345` |
| Customer | `kabir@example.com` | `Demo@12345` |
| Customer | `nisha@example.com` | `Demo@12345` |

Demo data includes open slots in multiple categories, a closed slot with generated bookings and notifications, and a cancelled slot. The actual admin email can be overridden with `SEED_ADMIN_EMAIL`.

For a separate initial admin bootstrap, set `SEED_ADMIN_EMAIL`, `SEED_ADMIN_PASSWORD` (at least 16 characters), and `SEED_ADMIN_NAME` in `backend/.env`, then run `npm run seed:admin` from `backend/`. Existing accounts require `npm run seed:admin -- --promote` before their admin roles are changed.

## Time-based discount

The API computes `base + (final - base) * clamp((now - createdAt) / (deadline - createdAt), 0, 1)` using timestamps. Defaults are 1.0% and 1.5%, configured by `BASE_DISCOUNT_PERCENT` and `FINAL_DISCOUNT_PERCENT`. A linked product's optional `maxDiscountPercent` caps the final percentage. Values retain full precision internally and are rounded to two decimals for display. `perDayIncreasePercent` is derived from the actual slot duration.

## API flow

- `GET /api/v1/categories`: browse active categories.
- `GET /api/v1/slots?categoryId=<id>&city=<city>`: list open slots with base/current/final discounts, per-day increase, participant count, and time remaining.
- `POST /api/v1/slots`: create a slot; creator is automatically added as its first member.
- `POST /api/v1/slots/:id/join` and `/leave`: join or leave before the deadline.
- `GET /api/v1/slots/:id`: get slot details and membership state when authenticated.
- `GET /api/v1/bookings/me` and `/bookings/:id`: view a user's bookings.
- `GET /api/v1/notifications`: view booking-confirmation notifications.

The scheduler checks once per minute. When a deadline passes, it atomically changes an `OPEN` slot to `CLOSED`, locks the final discount (including any product cap), upserts one booking per remaining member, and upserts a deduplicated in-app confirmation notification per booking. Create and join also return and notify the member with the current discount.

## Tests

From `backend/`:

```sh
npm test -- --runInBand
npm run build
```

The slot integration suite uses a MongoDB database configured through `MONGODB_URI`; without it, Jest skips that suite. Use a disposable test database, preferably a Mongo replica set, when running those tests.
