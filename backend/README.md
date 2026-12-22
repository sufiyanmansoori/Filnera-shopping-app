# FILNERA Backend

Production-ready Node.js e-commerce backend starter.

## Quick start

```bash
cd backend
npm install
# Configure MONGO_URI in .env; local development creates a temporary JWT secret.
npm run dev
```

Make sure MongoDB is running and `MONGO_URI` points to a reachable database
before starting the API. The backend waits for its database connection before
accepting requests.

To populate a local development database with 5,000 deterministic synthetic
products, run this from the `backend` directory:

```bash
npm run seed
```

The seed upserts by SKU, so rerunning it updates the same sample products and
does not delete existing records. Confirm `MONGO_URI` targets your local
development database before seeding; the sample catalog is generated data and
does not use another retailer's catalog.

The catalog API supports search and pagination, for example:
`GET /api/v1/products?q=headphones&page=1&page_size=30`.

## Order confirmations and tracking

Orders can be placed with Cash on Delivery or Stripe Checkout when Stripe is
configured. Supabase stores each order and its line items; the backend validates
product prices and stock against MongoDB before creating an order. Customers
can see the order items, shipping address, tracking code, estimated delivery
date, payment status, and timestamped status history in **My Orders**.
Order statuses can be advanced by an authenticated admin through
`PATCH /api/v1/orders/:id/status` with `{"status":"shipped","location":"Lucknow Hub"}`.
Status changes must move forward through `confirmed`, `processing`, `packed`,
`shipped`, `out_for_delivery`, and `delivered`. Tracking events and locations
are recorded in the existing Supabase `status_history` timeline.
Stripe orders remain in `pending_payment` until Stripe confirms settlement;
fulfillment status cannot advance before payment is verified.

### Product and promotion APIs

The product catalogue, variants, reviews, wishlists, and coupons use MongoDB;
the catalogue is not stored in Supabase, so it must not use a Supabase foreign
key to a `products` table. Seller products may include `highlights`,
`specifications`, and `variants` with SKU, size/color, price, stock, and an
optional HTTPS image. Checkout resolves each selected variant on the backend
and uses its stored price and stock.

- `GET /api/v1/wishlists`, `POST /api/v1/wishlists` (`productId`), and
  `DELETE /api/v1/wishlists/:productId` manage a signed-in user's wishlist.
- `GET /api/v1/reviews/:productId` reads paginated reviews;
  `POST /api/v1/reviews/:productId` creates one review per signed-in user and
  refreshes the product rating aggregate.
- `GET /api/v1/coupons` lists active coupons;
  `POST /api/v1/coupons/validate` accepts `code` and `cartTotal` for a quote.
  At order creation the backend revalidates the code against database product
  and variant prices, so the client-provided cart total or discount is not
  trusted. Admins can create coupons with `POST /api/v1/coupons`.

Apply `supabase/migrations/202612200001_orders.sql` in the Supabase SQL Editor
before placing orders. Configure `SUPABASE_URL` and the private
`SUPABASE_SERVICE_ROLE_KEY` in the backend environment. The service-role key
must never be included in Flutter, committed, or exposed to the browser. Order
creation is an atomic backend-only RPC; authenticated clients receive
read-only access to their own orders and items through RLS. Product IDs and
seller IDs are stored as text snapshots because those records remain in
MongoDB; no Supabase `products` foreign key is assumed.

### Stripe Checkout

Apply `supabase/migrations/202612210001_stripe_checkout.sql` after the orders
migration. Set `STRIPE_SECRET_KEY`, `STRIPE_WEBHOOK_SECRET`, and
`STRIPE_RETURN_URL` in the backend environment. The return URL must be the
Flutter app's HTTPS origin in production (localhost HTTP is allowed for local
development). Never put Stripe secret keys in Flutter or the browser.

Register `POST /api/v1/payments/webhook` in Stripe and subscribe to
`checkout.session.completed` and `checkout.session.async_payment_succeeded`.
Stripe-enabled payment methods are controlled by the Stripe Dashboard and
account eligibility. The app keeps Cash on Delivery available; gift cards and
EMI are not enabled.

After applying the migration and setting the backend service-role key, migrate
existing MongoDB orders once with `npm run migrate:orders` from `backend/`.
The script is safe to rerun: existing order numbers are skipped, and MongoDB
orders are retained as the source archive. Orders whose accounts are not
linked to a Supabase Auth user are reported as skipped and are not deleted.

Email and SMS providers are optional and disabled until configured:

- Gmail: configure `SMTP_USER` and a Google App Password in `SMTP_PASS`. Do
  not use or commit your regular Google account password. Spaces in the
  displayed App Password are removed automatically. `EMAIL_HOST`, `EMAIL_PORT`,
  `EMAIL_USER`, `EMAIL_PASS`, and `EMAIL_FROM` are also accepted aliases.
- SMS: configure Twilio `TWILIO_ACCOUNT_SID`, `TWILIO_AUTH_TOKEN`, and
  `TWILIO_FROM_NUMBER` (or `TWILIO_PHONE_NUMBER`). Use a real Twilio number;
  the delivery address phone number must be reachable by your Twilio account.
  Enable the destination in Twilio Geo Permissions and use an SMS-capable
  sender. Indian 10-digit mobile numbers are converted to `+91`. Customers
  must explicitly enable SMS order updates at checkout.

After changing provider settings, restart the backend. Failed customer email or
SMS notifications can then be retried from that order's details. SMS is retried
only when the customer opted in. Twilio trial accounts can message only
verified recipient numbers. Set `ORDER_NOTIFICATIONS_ENABLED=false` in
`backend/.env` to temporarily pause both notification channels; orders will
still be created and the skipped reason will be recorded.

For new orders containing a Seller Center product, the backend also emails the
registered seller using the same SMTP configuration. The alert includes only
that seller's line items and the delivery details needed to fulfill them.
Bundled Filnera catalog products without a registered seller do not generate a
seller alert.

The order is saved even if a notification provider is unavailable. Each
channel's `sent`, `skipped`, or `failed` result is recorded on the Supabase
order and shown in its details. Email/SMS credentials belong only in the
backend's private environment; never put them in the Flutter app. Automated
voice calls are not enabled.

Delivery addresses are saved to the authenticated customer's account through
`/api/v1/addresses` (list, create, update, choose a default, and delete). The
first saved address becomes the default, and deleting the default selects a
replacement when one remains. Previous device-only addresses are not imported
automatically; add them again while signed in to save them to the account.

Email/password identity is managed by Supabase Auth. Set `SUPABASE_URL` and
`SUPABASE_ANON_KEY` in the backend environment to the same Supabase project as
the Flutter app. The backend verifies each Supabase access token with Supabase
Auth, then issues its own signed API token. MongoDB remains the source of truth
for products, carts, addresses, and seller profiles; Supabase is the source of
truth for orders. Use only a Supabase publishable/anon key in the Flutter app;
never put a service-role key there.

Phone OTP sign-in and first-time registration use Supabase Auth SMS OTP. Enable
the Phone provider and configure an SMS provider in the Supabase Dashboard.
The verified Supabase session is exchanged through the same backend endpoint;
phone-only accounts are stored without an email address. Before deploying this
schema change to an existing MongoDB database, run `npm run migrate:phone-auth`
from `backend/` to replace the users email index with a unique sparse index.
This one-time migration preserves existing users and allows phone-only users
without email collisions.

## Seller Center

The authenticated Seller Center uses the MongoDB API as the source of truth
for seller profiles and listings, and Supabase-backed APIs for incoming
orders. Authenticated users can
create a seller profile at `POST /api/v1/sellers/register`; seller-only
endpoints under `/api/v1/sellers` scope product and order access to that
profile. Product listing deletion is a soft-hide so past orders remain intact.
New order line items retain the MongoDB seller ID in Supabase for fulfillment
reporting.

Supabase also stores orders. Do not add a foreign key from `order_items.product_id`
to a Supabase `products` table unless product storage is migrated there too;
current product IDs belong to MongoDB.

Product image bytes use the Supabase Storage `product-images` bucket. Apply
`supabase/migrations/202612180001_seller_product_images.sql` in the Supabase
SQL editor and keep the Flutter project's Supabase URL and publishable key
configured. The bucket is public-read for catalog images; uploads and edits
are restricted to each authenticated user's own storage folder. Bank payouts,
seller approval workflows, and per-seller shipment status are not enabled.

For the read-only seller wallet, apply
`supabase/migrations/202612220001_seller_wallet.sql` in the Supabase SQL Editor.
The Flutter app reads the authenticated seller's ledger through
`GET /api/v1/sellers/wallet`; direct client access to `seller_transactions` is
revoked and the backend service role is required. `seller_transactions.seller_id`
stores the seller's Supabase Auth UUID, not the MongoDB seller ID. Ledger
entries must be written by trusted backend payment/settlement logic. That writer
and real withdrawals are not enabled, so the wallet may be empty and its demo
withdrawal button does not submit a request or move money.

From the repository root, `npm run dev` starts both the API and Flutter web
app. The API listens on port 5000; Flutter defaults to
`http://127.0.0.1:5000/api/v1` on desktop and
`http://10.0.2.2:5000/api/v1` on the Android emulator. Set `API_BASE_URL` with
`--dart-define=API_BASE_URL=...` when using another API host. In production,
configure a persistent, unique `JWT_SECRET`.

For a physical phone, use a reachable HTTPS API or connect both devices to the
same network and build with the computer's LAN address as `API_BASE_URL`.
Debug Android builds allow HTTP for local development; release builds should
use HTTPS. Bundled product details remain available when the API is unreachable.

## Main features

- JWT authentication
- Role-based authorization
- Product catalog APIs
- Cart and order flows
- Payment integration readiness
- Redis caching and logging
- Docker support
