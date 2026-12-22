# flutter_app

A new Flutter project.

## Supabase Auth configuration

The app uses Supabase Auth for email/password sign-in, registration, and logout.
Copy `.env.example` to `.env` in this directory before running Flutter. The
`.env` file is loaded as a Flutter asset, so rebuild the app after changing it.
Use only a Supabase publishable/anon key here; never use a service-role key.

Configure the same `SUPABASE_URL` and `SUPABASE_ANON_KEY` in `backend/.env`.
The backend verifies Supabase sessions and exchanges them for its API token,
which keeps existing MongoDB-backed cart, saved-address, and order features
available after sign-in. Email confirmation must be enabled/configured in the
Supabase project's Auth settings if you want new registrations to require
verification. Enable the Email provider in Supabase Auth; social login needs
provider credentials and platform redirect URLs and is not enabled by this
email/password setup.
Phone login and registration use Supabase SMS OTP. Enable the Phone provider
and configure its SMS provider in Supabase Auth settings. New phone-only
accounts are created after successful OTP verification; existing phone
accounts can sign in the same way. On an existing backend database, first run
`npm run migrate:phone-auth` from `backend/` before using phone OTP.

The Seller Center uses the authenticated backend API for seller profiles,
product listings, dashboard statistics, and incoming orders. To enable product
image upload, apply `../supabase/migrations/202612180001_seller_product_images.sql`
in the Supabase SQL editor. This creates a public-read image bucket with uploads
limited to each signed-in user's own folder. Products and orders remain in the
backend MongoDB catalog; no duplicate Supabase `products` table is used.
If image upload reports `Bucket not found`, run this migration before retrying;
the mobile app cannot create Storage buckets with its public key.

Run the app from this directory with `flutter run`. Set `API_BASE_URL` through
`--dart-define=API_BASE_URL=...` when the backend is not at the development
default.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
