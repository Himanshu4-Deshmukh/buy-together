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

## Demo data

`npm run seed:demo` (from `backend/`) rebuilds a complete, consistent demo marketplace: 8 users, 3 seller profiles, 8 categories, 9 products, 8 campaigns, 11 memberships, 7 orders, 2 reviews, 3 group requests, 4 seller offers, 5 addresses, and 10 notifications. It is safe to re-run at any time; it only touches the database named in `MONGODB_URI`.

The database name must appear **before** the query string in `MONGODB_URI`, for example:

```text
mongodb+srv://<user>:<password>@<cluster>/buytogether?retryWrites=true&w=majority
```

If the name is missing (or placed after `?`), the driver connects to the default `test`/provider database instead of `buytogether`.

Demo accounts:

| Role | Email | Password |
| --- | --- | --- |
| Admin | `admin@gmail.com` | value of `SEED_ADMIN_PASSWORD` in `backend/.env` |
| Seller (approved) | `raj@adonelectronics.com` | `Demo@12345` |
| Seller (approved) | `meera@urbanfurniture.com` | `Demo@12345` |
| Seller (pending approval) | `arjun@pendingstore.com` | `Demo@12345` |
| Customer | `aarav@example.com` | `Demo@12345` |
| Customer | `diya@example.com` | `Demo@12345` |
| Customer | `kabir@example.com` | `Demo@12345` |
| Customer | `nisha@example.com` | `Demo@12345` |

The seeded campaigns intentionally cover every state so each screen has something to show: `ACTIVE` (headphones, chairs, laptops, vacuum), `QUALIFIED` (TV, with four buyers and pending/confirmed orders), `COMPLETED` (dining table, with completed and cancelled orders plus reviews), and `PENDING_APPROVAL` (iPhone and refrigerator, for the admin moderation queue). One product is also left in `PENDING_APPROVAL`.

## Guided walkthrough

Start the API (`npm run start:dev` from `backend/`) and the app (`flutter run` from `frontend/`). Use `--dart-define=API_BASE_URL=...` if the API is not on `http://localhost:3000`.

### As a customer

1. Log in as `aarav@example.com` / `Demo@12345`.
2. On **Home**, browse the active campaigns, change the city, and search products. Open a campaign to see the price tiers and the progress bar (`currentEligibleBuyers` vs `minimumBuyers`).
3. Open **Explore** to browse by category and open a product, its reviews, and related campaigns. Add a product to the wishlist.
4. Open the **Sony headphones** campaign and join it. The progress bar increases; joining again is rejected.
5. Open **Orders** to see the TV order (`PENDING_CONFIRMATION`) and the completed dining-table order. Confirm the pending order, then open **Profile → Addresses** and **Notifications**.
6. Open **Groups** to see the campaigns you joined and your group request, then accept one of the seller offers.

### As a seller

1. Log out and log in as `raj@adonelectronics.com` / `Demo@12345`.
2. Open **Profile → Seller dashboard** (or `/seller`). Review the product list and the campaign list, then create a product and a campaign. New products and campaigns start in `PENDING_APPROVAL`.
3. Open **Seller orders** to see orders placed against your campaigns and advance one through its statuses.
4. Open **Seller requests** to see customer group requests and send an offer. Log in as the requesting customer to accept it.

### As an admin

1. Log in as `admin@gmail.com` with `SEED_ADMIN_PASSWORD`.
2. Open **Profile → Admin console** (or `/admin`). The dashboard shows totals across users, sellers, products, campaigns, and orders.
3. Use the **Sellers** tab to approve `arjun@pendingstore.com`, the **Products** tab to approve the pending product, and the **Campaigns** tab to approve the pending iPhone/refrigerator campaigns.
4. Use **Customers** to suspend and reactivate an account, and **Categories** to add or deactivate a category.

After exploring, re-run `npm run seed:demo` to restore the original state.

## Troubleshooting

- **Port 3000 already in use:** start the API with `PORT=3100 npm run start:dev` and run Flutter with `--dart-define=API_BASE_URL=http://localhost:3100`. On Windows, check with `netstat -ano | findstr :3000`; another service bound to `127.0.0.1:3000` will intercept `localhost` requests even when Nest listens on `0.0.0.0:3000`.
- **Empty screens or 401 on every request:** confirm the API is the one you just started (Swagger at `/api/docs` should load) and that `MONGODB_URI` names the seeded database.

## API examples

```sh
curl -X POST http://localhost:3000/api/v1/auth/register \
  -H 'Content-Type: application/json' \
  -d '{"fullName":"Aarav Sharma","email":"aarav@example.com","password":"change-this-password"}'

curl 'http://localhost:3000/api/v1/campaigns?page=1&limit=20'
```

Authenticated endpoints use `Authorization: Bearer <accessToken>`. Use unique random JWT secrets and configure SMTP before enabling production password-reset email. Do not commit `backend/.env` or credentials.
