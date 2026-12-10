# BuyTogether

BuyTogether is a slot-based group booking app. A customer starts a buying period for a product and category, then other customers can join until it ends. The creator is the first participant. There is no participant cap or fixed product price. The current discount grows each day during the buying period. At its end, one booking is created for every member still in the slot. The final discount is hidden until it is revealed in My Bookings.

## Repository

- `frontend/`: Flutter app using Provider, Navigator named routes, Dio, and Flutter Secure Storage.
- `backend/`: NestJS API, MongoDB schemas, cron scheduler, and seed scripts.
- `docker-compose.yml`: API plus MongoDB replica set for transaction support.

The core data collections are users, categories, slots, slot members, bookings, notifications, and addresses. Product/seller schemas remain available for marketplace extensions and linked products may cap the final discount. The old participant discount-tier collection and the campaigns, group requests, offers, orders, and reviews flow are no longer used.

## Local setup

Requires Node.js 20+, MongoDB, Flutter, and Dart. From the repository root:

1. Copy `backend/.env.example` to `backend/.env`.
2. Set `MONGODB_URI` to your local development database URI (use a database name ending in `_dev`), unique access/refresh JWT secrets, `BASE_DISCOUNT_PERCENT=1.0` and `FINAL_DISCOUNT_PERCENT=1.5` (both optional; these are the defaults).
3. Start the backend and MongoDB:

```sh
docker compose up --build
```

The Compose API is at `http://localhost:3001`; Swagger is at `http://localhost:3001/api/docs`. Set `API_HOST_PORT` to use a different host port (for example, `API_HOST_PORT=3002 docker compose up --build`). Compose initializes MongoDB as replica set `rs0`, which enables multi-document transactions. The slot service falls back to atomic writes and unique indexes on standalone MongoDB, but use a replica set for deployment.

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

The `seed:categories`, `seed:demo`, and `migrate:category-kind` scripts refuse to run unless the database name ends in `_dev` or `_test`. For a deliberate one-off against another database, pass `--i-know-this-is-not-production`; inspect the target database name before doing so. The scripts never print database URIs or credentials. `seed:demo` also requires `SEED_DEMO_PASSWORD` and `SEED_ADMIN_PASSWORD` to be configured in the environment. It upserts demo accounts/categories, replaces demo-owned slots, and removes legacy campaign/order/group-request collections from the selected database.

To start Flutter, from `frontend/`:

```sh
flutter pub get
flutter run -d web-server --web-port 8080
flutter run
```

The default API base URL is `http://localhost:3001` for Compose. For an Android emulator, use `flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3001`; on a physical device, use your computer's LAN IP and port `3001`. A locally run backend still listens on port `3000` by default; set `API_BASE_URL` to that port when using it.

## Demo accounts

The admin email defaults to `admin@buytogether.com`. Configure account passwords through environment variables; do not put them in source control or command output.

| Role | Email |
| --- | --- |
| Admin | `admin@buytogether.com` |
| Customer | `aarav@example.com` |
| Customer | `diya@example.com` |
| Customer | `kabir@example.com` |
| Customer | `nisha@example.com` |

Demo data includes open slots in multiple categories, a closed slot with generated bookings and notifications, and a cancelled slot. The actual admin email can be overridden with `SEED_ADMIN_EMAIL`.

For a separate initial admin bootstrap, set `MONGODB_URI`, `SEED_ADMIN_EMAIL`, `SEED_ADMIN_PASSWORD` (at least 16 characters), and `SEED_ADMIN_NAME` in `backend/.env`, then run `npm run seed:admin` from `backend/`. Existing accounts require `npm run seed:admin -- --promote` before their admin roles are changed.

## Discount visibility

The API returns only the current discount while a buying period is open. It stores the final booking discount internally when the period ends, then reveals it after `DISCOUNT_REVEAL_DELAY_DAYS` (default 7, allowed range 1–14). A linked product's optional maximum discount can cap the stored value. Creators select an end date in IST; the API closes the slot at 00:00 IST on the following day and returns `lastJoinDate` as `YYYY-MM-DD` with the end timestamp.

## API flow

- `GET /api/v1/categories`: browse active categories.
- `GET /api/v1/slots/config`: read the discount starting percentage and reveal delay.
- `GET /api/v1/slots?categoryId=<id>&city=<city>`: list open slots with `lastJoinDate`, current discount, participant count, and time remaining.
- `POST /api/v1/slots`: create a slot from a `lastDate` (`YYYY-MM-DD`) or legacy end timestamp; creator is automatically added as its first member.
- `POST /api/v1/slots/:id/join` and `/leave`: join or leave while the buying period is open.
- `GET /api/v1/slots/:id`: get slot details and membership state when authenticated.
- `GET /api/v1/bookings/me` and `/bookings/:id`: view a user's bookings.
- `GET /api/v1/notifications`: view booking-confirmation notifications.
- Property deals use the existing slot and booking records. After a property slot closes, members can request a site visit from their booking. Admin completes the visit, sets and reveals the final discount, then records token receipt on each booking. In non-production, customers can record a demo token payment.

Property bookings use the existing slot, booking, and notification records. After the slot closes and the site visit is marked complete, an admin can reveal the final offer immediately. Eligible users receive a persisted in-app notification and a live update. They can accept or reject the offer; accepting makes the token payment action available. After token payment is verified, the receipt is recorded and seller details remain hidden. Admins receive live updates for offer responses and token payments.

In non-production, demo token payments create a clearly labeled simulated receipt and do not move money. For real payments, configure Razorpay using `RAZORPAY_KEY_ID`, `RAZORPAY_KEY_SECRET`, and `RAZORPAY_WEBHOOK_SECRET` in `backend/.env`. Set the Razorpay webhook URL to `https://<api-host>/api/v1/webhooks/razorpay/payment-link` and subscribe to `payment_link.paid`. The server verifies the webhook signature, captured amount, and currency before recording a receipt; the API does not expose merchant secrets to the app. Demo payments remain disabled in production unless `ENABLE_DEMO_TOKEN_PAYMENTS=true` is explicitly enabled.

Automobile bookings use the `automobile_buying_v1` category flow, controlled by `AUTOMOBILE_BUYING_FLOW` on the API and the matching `--dart-define` on Flutter. Set both to `false` to disable the automobile-only experience. Automobile workflow data is stored in the separate `automobile_bookings` collection; `AUTOMOBILE_ADMIN` and `AUTOMOBILE_DEALER` roles can access its admin view and actions. Its 13 stages run from booking received through delivery, with status changes notified to the customer and a token-confirmation PDF available only to the booking owner.

One scheduler checks every minute and closes due slots atomically, locks the final discount, creates a booking per remaining member, and sends a notice without a percentage. The five-minute reveal scheduler remains for ordinary bookings; property deals use the admin's immediate reveal action after the site visit. Authenticated Socket.IO workflow events deliver offers, notifications, responses, and payment updates to connected users; persisted notifications and booking state are loaded after reconnect for offline users.

## Tests

From `backend/`:

```sh
npm test -- --runInBand
npm run build
```

The integration suite uses `MONGODB_TEST_URI` only. Set it to a disposable MongoDB database whose name ends in `_test` (preferably a replica set) or the suite is skipped. A URI with any other database name is rejected before a connection is attempted. No integration test uses `MONGODB_URI`.
