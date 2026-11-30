# Campus Artwork Exhibit

**COSC 459 Final Project**

**Team:** Okikioluwa Popoola and Jesse Obasi

Campus Artwork Exhibit is a Morgan State University gallery concept where visitors can discover student artwork, artists, and exhibitions. This repository contains the multi-page website prototype and the team's submitted MySQL schema and query script.

## Run the PHP and MySQL app

1. Start MySQL in MAMP (or another local MySQL server). The default configuration expects MySQL at `127.0.0.1:8889` with the local MAMP `root` account. Override it with the environment variables listed below if your setup differs.
2. Import `database.sql` once into MySQL. For MAMP, open phpMyAdmin or run:

   ```sh
   mysql -h 127.0.0.1 -P 8889 -u root -p < database.sql
   ```

   The schema script creates the database and includes sample records.
3. Confirm PHP has the `mysqli` extension, then start the built-in PHP server from this folder:

   ```sh
   php -S 127.0.0.1:8000
   ```

4. Open <http://127.0.0.1:8000>.

Database settings can be overridden with `CAE_DB_HOST`, `CAE_DB_PORT`, `CAE_DB_USER`, `CAE_DB_PASS`, and `CAE_DB_NAME`. Defaults are `127.0.0.1`, `8889`, `root`, `root`, and `campus_artwork_exhibit`.

## Connected features

- Visitors can create accounts and sign in. PHP sessions keep the signed-in account, and PHP `password_hash`/`password_verify` handle new account passwords.
- Artists can edit their artist profile and register artwork. Artwork is saved to MySQL and appears in the public collection and the artist studio.
- Visitors can browse and filter artwork, open artwork details, browse artist profiles, and see exhibitions from MySQL.
- Gallery administrators can add locations and exhibitions, place artwork in exhibitions, and record a completed sale. The sale uses the listed price; the database trigger changes the artwork status to Sold. Customer accounts can view recorded purchases.
- The seeded SQL accounts use `SHA2` hashes to match the class SQL script. On a successful first sign-in, the PHP endpoint upgrades that account's hash to PHP's password hash.

Sample accounts use the password `demo-password-01!`:

- Artist: `amina.cole@example.edu`
- Customer: `olivia.king@example.edu`
- Administrator: `morgan.james@example.edu`

## Database

`database.sql` contains the MySQL schema, constraints, triggers, sample records, and queries submitted for Milestone 2. It creates the `campus_artwork_exhibit` database and begins with `DROP DATABASE IF EXISTS`; importing it again will erase and rebuild that database. Import it only into a fresh database or after backing up any data you need.

## Prototype scope

This is a local academic project, not a production deployment. Keep database credentials local and use a dedicated database account outside MAMP. Artwork images are entered as URLs; the application does not upload image files or process payments. PHP role checks and database constraints protect the local demo flows.

## Suggested video walkthrough

The exact video prompt is in Canvas, which currently requires signing in. For a project demo, a clear walkthrough would show one user journey end to end: sign in as an artist, update the profile, register artwork, find it in the public collection, then sign in as an administrator to create an exhibition and record a sale; finish by showing the artwork's Sold status and the customer's purchase history. Explain which database tables each step uses. Check the Canvas prompt for its required length, format, and submission details before recording.

## Project files

- `index.html`, `discover.html`, `collection.html`, `exhibition.html`, `artists.html`: public gallery and discovery pages.
- `sign-in.html`, `create-account.html`, `account.html`: visitor account flows.
- `studio.html`, `edit-profile.html`, `register-artwork.html`: artist workspace and artwork entry.
- `app.js`: browser-side interactions that call the PHP API.
- `api/`: PHP endpoints for account sessions, profiles, artwork, artists, exhibitions, gallery administration, and customer purchase history.
- `styles.css`: responsive layout, type, colors, focus states, and interaction styling.
- `assets/`: artwork imagery and licensed font files.
- `database.sql`: submitted MySQL implementation and query script.

## Demo artwork checkout

1. Sign in as a visitor / customer (or create a Customer account).
2. Open **Collection**, choose an available artwork with a price, and select **Buy artwork**.
3. Confirm the clearly labeled fake purchase. No payment details are requested and no money is charged.
4. The app records a completed sample sale, marks the artwork Sold, and opens the customer's purchase history. Canceling makes no changes. The server rejects repeat purchases of sold or unpriced artwork.

This simulation writes to the local gallery database. The schema requires an administrator to record every sale, so demo checkout uses the first active administrator as its recorder. The seeded database includes that account. This is a local class-project demo, not a payment integration.

## Regression checks

Use a **disposable MySQL instance** when running these tests: they create accounts, artwork, exhibition placements, and fake sales. Never import `database.sql` over a database you need to keep. Set `CAE_DB_*` for your disposable instance and run the PHP server against it, then run:

```sh
CAE_TEST_DISPOSABLE=1 CAE_TEST_URL=http://127.0.0.1:8000 python3 tests/api_smoke.py
```

The API test covers role permissions, profile persistence, validation, exhibition placements, checkout, duplicate-purchase protection, purchase history, and artist statistics. The browser test also covers signup, filters, checkout cancellation and confirmation, profile navigation, and desktop/mobile layout overflow:

```sh
# Requires a local Playwright installation and its Chromium browser.
CAE_TEST_DISPOSABLE=1 CAE_TEST_URL=http://127.0.0.1:8000 node tests/browser_smoke.cjs
```

`PLAYWRIGHT_MODULE` can point to an existing Playwright package, and `CHROME_PATH` can select an installed Chrome executable. Browser tests replace external sample image responses with a local image to keep them independent of third-party hosts. The app itself falls back to local artwork when image URLs fail.

## Artist discovery and exhibitions

- Search the artist directory by name or artwork type. Profiles include a biography, a reserved profile-photo area, artwork previews, and up to three similar artists, ranked by matching mediums. Placeholder seed photo URLs leave the profile picture blank.
- The exhibition directory shows five cards per page across the full content area. Pagination keeps the remaining exhibitions accessible; opening a card shows its location and artwork.
- Signed-in visitors see an account or studio link on the homepage instead of the artist sign-in prompt.
- Artists can delete their own artwork from their public profile or studio after confirming. Deletion removes its exhibition placements too. Any artwork with a recorded sale is protected to preserve purchase history. Other users cannot delete it.

Run `tests/profile_features.cjs` using the same disposable-database and Playwright environment described above to verify these flows. Optional `CAE_SCREENSHOT_DIR` saves desktop and mobile screenshots.

## Account profile pictures

On **My account**, paste an HTTP(S) image URL into **Profile picture URL**, review the preview, and select **Save details**. Clear the field and save to remove the photo. Artist account photos are shared with their public artist profile. This uses image links, without file uploads.

For an existing database, apply this additive migration once (it is safe to re-run). It preserves existing accounts, artwork, and sales:

```sh
mysql -h 127.0.0.1 -P 8889 -u root -p campus_artwork_exhibit < migrations/001_account_profile_photo.sql
```

New databases created from `database.sql` already have the photo column. Avoid re-importing `database.sql` into an existing database because that script resets it.
