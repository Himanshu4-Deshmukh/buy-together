# BuyTogether Admin Console

Standalone React + Vite + TypeScript + Tailwind CSS admin panel wired to the NestJS backend (`/api/v1`).

## Setup

```bash
cd admin
npm install
npm run dev
```

By default, the Vite dev server runs at `http://localhost:5173` and proxies `/api/*` to `http://localhost:3001` (Docker Compose backend).

- If your NestJS API runs locally on port `3000`, set `VITE_API_PROXY_TARGET=http://localhost:3000` (or copy `.env.example` to `.env` and set `VITE_API_BASE_URL=http://localhost:3000/api/v1`).
- Ensure the backend allows your admin origin (`http://localhost:5173`) via `FRONTEND_URL` or `CORS_ALLOW_LOCALHOST=true` if calling the API directly without the Vite proxy.

## Scripts

- `npm run dev` — start Vite dev server
- `npm run typecheck` — run TypeScript checks
- `npm run build` — build production bundle in `dist/`
- `npm run preview` — preview production build locally

## Included Modules

- **Dashboard**: live user, slot, booking, property, fulfillment breakdown, recent slots, and audit activity
- **Slots & Slot Detail**: filter by status/category, view participants and bookings, cancel open slots, configure property site visits & seller details, set final discount, and trigger early reveal
- **Bookings**: filter/search bookings, update fulfillment status & admin note, manage automobile vehicle progress steps (0–7) & token amounts, and confirm manual property token receipts
- **Token Payments**: filter recorded property token receipts by mode (`RAZORPAY`, `MANUAL`, `SIMULATED`)
- **Users**: search, filter by role/status, suspend or reactivate customer accounts
- **Categories**: list all categories, create new categories, enable/disable categories
- **Properties**: create, edit, delete flat/plot listings, toggle featured/status, and upload/remove Cloudinary images (up to 5 per listing)
- **Construction Material Orders**: view grouped material orders, set group final discounts, and dispatch deliveries
- **Discounts & Material Pricing**: full CRUD + audit history for promotional discount rules, cement brand bag prices, and steel TMT brand/size configuration
- **Sellers**: review seller applications with status filters and approve/reject
- **Products & Moderation**: review the `PENDING_APPROVAL` queue (`GET /products/admin`) with one-click approve/reject (`PATCH /products/admin/:id/{approve,reject}`) and auto-refresh, plus browse active products
- **Audit Logs**: paginated administrative action history
