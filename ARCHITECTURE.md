# BuyTogether architecture

BuyTogether is a Flutter client backed by one modular NestJS application and MongoDB. The Flutter app owns presentation and navigation; the API owns authentication, roles, prices, eligibility, campaign state transitions, and order creation. No client-provided campaign status, price, or participant count is authoritative.

## Repository layout

```text
frontend/lib/                Flutter app (feature-first migration in Phase 4)
backend/src/
  common/                    guards, decorators, shared types
  config/                    validated runtime configuration
  database/schemas/          MongoDB persistence models
  auth/                      register, login, refresh, logout
  users/                     authenticated profile endpoints
  sellers/ categories/       Phase 2
  products/                  Phase 2
  campaigns/ group-requests/ Phase 3
  orders/ notifications/     Phase 5
```

## Data boundaries

Users, seller profiles, categories, products, campaigns, campaign memberships, customer group requests, seller offers, individual orders, notifications, addresses, and reviews are separate collections. Membership rows are unique by campaign and user. Orders are per customer and are separate from memberships. Campaign and membership services own all counters and transitions. MongoDB transactions are used when deployed on a replica set; atomic conditional writes and unique indexes protect joins against duplicate or over-capacity membership.

## Delivery phases

1. NestJS, MongoDB, auth, user profile, Swagger, and schemas.
2. Categories, products, seller registration and verification.
3. Campaigns, group requests, joins, pricing and qualification.
4. Flutter auth and customer browsing/group flows connected to the API.
5. Seller, order, admin and notification interfaces.
6. Automated tests, security review and deployment preparation. A development Docker Compose stack is included for the API and a MongoDB replica set.

## Local backend

Copy `backend/.env.example` to `backend/.env`, set unique secrets, then run `npm install`, `npm run start:dev`, and open `/api/docs`. Or use `docker compose up --build` for the API and a persistent MongoDB replica set.
