# BuyTogether architecture

BuyTogether is a Flutter client backed by a modular NestJS API and MongoDB. The core workflow is a slot-based group booking: each open slot has a category, requested product details, quantity per user, city, and deadline. Its creator is automatically the first member. Participants can join or leave while the slot remains open and before the deadline; there is no participant cap.

## Data boundaries

The primary collections are users, categories, slots, slot members, bookings, notifications, and addresses. A unique `(slotId, userId)` index enforces one active membership record per user and slot. Slot counters are maintained with conditional atomic writes. At closure, a unique `(slotId, userId)` booking index and upsert writes make booking creation idempotent. Notification dedupe keys make create/join congratulations and closure confirmations idempotent.

The API owns membership, participant counts, discount calculation, deadline closure, bookings, and notifications. Discount is time-based: `base + (final - base) * clamp((now - createdAt) / (deadline - createdAt), 0, 1)`. Defaults are `BASE_DISCOUNT_PERCENT=1.0` and `FINAL_DISCOUNT_PERCENT=1.5`; an optional linked product's `maxDiscountPercent` caps the final value. Discount is independent of participant count.

## Backend modules

- `auth/`, `users/`: registration, login, refresh rotation, password reset, profiles, and user's slot/bookings overview.
- `categories/`: public active-category browsing and admin category management.
- `slots/`: create/list/detail, join/leave, discount calculation, and one-minute deadline scheduler.
- `bookings/`: authenticated user's bookings.
- `notifications/`, `addresses/`: in-app notifications and customer address management.
- `admin/`: account moderation and slot/booking summaries.

Some product/seller schemas and endpoints remain for future marketplace extensions. Campaigns, group requests, offers, old orders, and product reviews are removed from the active application.

## Transactions and scheduler

MongoDB transactions are used for multi-document slot membership and closure operations when the database is a replica set. The checked-in Docker Compose stack starts MongoDB with replica set `rs0`. Conditional updates and unique indexes provide a standalone fallback, though a replica set is recommended for production consistency.

The `@nestjs/schedule` job runs every minute. It conditionally changes due slots from `OPEN` to `CLOSED`, locks the final discount, bulk-upserts bookings for current members, and upserts one confirmation notification per booking. A run may be repeated safely.

## Flutter client

`frontend/lib/Screens` contains the category, slot list/detail/create, booking, notification, profile, and address screens. `route_generator.dart` uses named Navigator routes. `AuthProvider` is wired at the app root, and `core/network/api_client.dart` uses Dio, secure token storage, and a shared refresh future so concurrent 401s reuse the same token rotation.

## Local development

See [README.md](README.md) for exact setup, seed commands, demo accounts, and API routes. The API uses the `/api/v1` prefix; Swagger is available at `/api/docs`.
