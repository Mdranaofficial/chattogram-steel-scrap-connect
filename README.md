# Chattogram Steel Scrap Connect

Static GitHub Pages website connected to Supabase.

## Website features
- Public visitors can read published indicative scrap rates from the `public.scrap_rates` table.
- Buyer and supplier enquiries are submitted to `public.private_leads`.
- The public site does not display private enquiry records.
- Admin dashboard: open `/admin.html` on the deployed website.
- Admin signs in with the existing Supabase Auth account whose user ID is authorized in the database.
- The administrator can view private enquiries and add/update published scrap rates.

## Supabase configuration
The frontend uses the Supabase project URL and publishable key. A service-role key must never be placed in this repository or browser code.

Required Row Level Security:
- `scrap_rates`: public SELECT; administrator-only INSERT, UPDATE, DELETE.
- `private_leads`: public INSERT; administrator-only SELECT and other access.
- Administrator UID is enforced by database policies and checked again in the dashboard.

## Publish
Commit the repository root files to `main` and ensure GitHub Pages is enabled for the repository (Settings → Pages). After deployment, open the published site and append `/admin.html` for the administrator login.

## Important
Rates are indicative and must not be represented as guaranteed mill-gate transaction prices. Verify actual grade, quality, delivery and payment terms directly before trading.
