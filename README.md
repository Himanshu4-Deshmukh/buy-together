# BuyTogether

BuyTogether is a group-buying marketplace: customers join a seller's campaign to unlock backend-calculated bulk prices, then confirm their own individual orders. The Flutter client and NestJS API are kept in this repository.

## Repository layout

```text
frontend/     Flutter app
backend/      NestJS API, MongoDB schemas, seed scripts, Dockerfile
docker-compose.yml
```

## Architecture

See [ARCHITECTURE.md](ARCHITECTURE.md) for system boundaries, the MongoDB data model, and the staged plan. MongoDB schemas cover users, seller profiles, categories, products, campaigns, memberships, customer group requests, seller offers, individual orders, notifications, addresses, and reviews.

The API currently includes email/password registration and login, JWT access and rotating refresh tokens, password reset, profile and wishlist management, category/product browsing, verified showroom discovery, seller applications and moderation, campaign pricing and concurrency-safe joins, customer group requests and quantity-bounded seller offers, individual orders, notifications, addresses, verified-buyer reviews, customer account moderation, and basic admin dashboards. Campaign qualification creates separate confirmation orders for each eligible buyer.

The Flutter app includes a BuyTogether storefront, API-backed city selection, category and product browsing, nearby showrooms, recent group requests, product and campaign details, campaign joining, group requests and seller-offer acceptance, login and registration, basic seller application/product/campaign screens, orders, notifications, address management, wishlists, product reviews, and help FAQs. Admins can moderate sellers, products, campaigns, customer accounts, and categories in the basic console.

Some requested MVP areas still need implementation, including richer admin screens (such as reported-user management), payment integration, push notifications, and broader automated/integration testing. Payment capture is intentionally not enabled. The current client uses the template's Provider and Navigator route setup; the requested Riverpod, GoRouter, and Freezed stack is not yet in place.

## Flutter

Requires Flutter. Run from `frontend/`. The API host defaults to `http://localhost:3000`; override it with `--dart-define=API_BASE_URL=http://<host>:3000`.

```sh
cd frontend
flutter pub get
flutter run
flutter run -d web-server --web-hostname 0.0.0.0 --web-port 8080
```

For the Android emulator use `--dart-define=API_BASE_URL=http://10.0.2.2:3000`; for a physical device use your computer's LAN IP.

## Backend API

Requires Node.js 20+ and MongoDB. From `backend/`:

```sh
copy .env.example .env
npm install
npm run start:dev
```

Swagger UI is at `http://localhost:3000/api/docs`; OpenAPI JSON is at `http://localhost:3000/api/docs-json`.

Import [backend/postman/BuyTogether.postman_collection.json](backend/postman/BuyTogether.postman_collection.json) into Postman for sample auth, marketplace, and account requests. Set the `apiUrl` collection variable to your API base URL.

For Docker, copy `backend/.env.example` to `backend/.env`, replace both JWT secrets, then run `docker compose up --build`. Compose starts the API and a persistent MongoDB replica set for transactions.

To bootstrap the first administrator, set `SEED_ADMIN_EMAIL`, `SEED_ADMIN_PASSWORD` (at least 16 characters), and `SEED_ADMIN_NAME` in `backend/.env`, then run `npm run seed:admin` from `backend/` (or `docker compose exec api node scripts/seed-admin.js`). The script refuses to change an existing account's role unless you pass `--promote`, which grants `ADMIN`/`SUPER_ADMIN` and resets that account's password.

Seed the initial dynamic category records with `npm run seed:categories` from `backend/` after the database is available.

## API examples

```sh
curl -X POST http://localhost:3000/api/v1/auth/register \
  -H 'Content-Type: application/json' \
  -d '{"fullName":"Aarav Sharma","email":"aarav@example.com","password":"change-this-password"}'

curl 'http://localhost:3000/api/v1/campaigns?page=1&limit=20'
```

Authenticated endpoints use `Authorization: Bearer <accessToken>`. Use unique random JWT secrets and configure SMTP before enabling production password-reset email. Do not commit `backend/.env` or credentials.
