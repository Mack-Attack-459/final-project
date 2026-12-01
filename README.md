# Campus Artwork Exhibit

COSC 459 Final Project — Milestone 3 README

Prepared for the [README assignment and 50-point rubric](https://morganstate.instructure.com/courses/51227/assignments/1169508). The seven sections below follow its required organization.

## 1. Project Overview & Team

**Team members:** Okikioluwa Popoola and Jesse Obasi.

Campus Artwork Exhibit is a gallery website for the Morgan State University community. It addresses the need for a central place to discover artists, browse artwork, find campus exhibitions, and keep artwork and sale records organized.

The intended users are visitors exploring the gallery, student artists publishing their work, customers trying the demonstration purchase flow, and gallery administrators managing exhibition locations, artwork placements, and recorded sales.

The application uses HTML, CSS, and JavaScript for its interface, PHP JSON endpoints for server-side operations, and MySQL for persistent data. It is a local academic demonstration. Its artwork catalog uses public-domain collection works as demo listings, and inventory and checkout are samples that do not collect payment information or charge money.

## 2. Setup & Installation

### Required software

| Software | Tested configuration | Purpose |
| --- | --- | --- |
| MAMP | 7.5 on macOS | Runs Apache, PHP, MySQL, and phpMyAdmin locally. |
| PHP | 8.3.36, with `mysqli` enabled | Runs the API. Use PHP 8.x with `mysqli` and `mysqlnd` support for prepared-statement results. |
| MySQL | 8.0.46 | Stores accounts, artwork, exhibitions, and sales; supports the schema's checks and triggers. |
| Browser | Google Chrome | Runs the JavaScript interface. JavaScript and cookies must be enabled. |
| Git | Optional | Clones the repository; downloading its ZIP also works. |

MAMP provides the application runtime; there are no Composer packages, frontend build commands, or npm dependencies required to use the site. Python 3 and Node.js/Playwright are optional tools for the regression tests described below.

### A. Place the project in MAMP

Clone or download this repository into MAMP's document root:

```sh
cd /Applications/MAMP/htdocs
git clone https://github.com/Mack-Attack-459/final-project.git final-project
```

The resulting folder should contain `/Applications/MAMP/htdocs/final-project/index.html`, `database.sql`, and the `api/` directory. If downloading a ZIP, rename the extracted folder to `final-project` and place that folder in `htdocs`.

Alternatively, keep an existing checkout elsewhere and link it into `htdocs`. Do not replace an existing project folder:

```sh
ln -s "/absolute/path/to/final-project" /Applications/MAMP/htdocs/final-project
```

Open MAMP, select **Apache** and PHP **8.3.36** (or a compatible PHP 8.x version), and use the default document root `/Applications/MAMP/htdocs`. In MAMP's port settings, use **Apache 8888** and **MySQL 8889**, then click **Start**.

### B. Import the database on a fresh setup

**Import `database.sql` only into a fresh installation or after backing up existing data. It starts with `DROP DATABASE IF EXISTS campus_artwork_exhibit` and rebuilds that entire database.** It also runs the numbered demonstration queries at the end, including sample updates and deletes.

Using phpMyAdmin:

1. Open MAMP's **WebStart** page, then choose **Tools → phpMyAdmin**. With default ports, phpMyAdmin is available at [http://localhost:8888/phpMyAdmin/](http://localhost:8888/phpMyAdmin/).
2. If prompted, sign in with the local MAMP defaults: username `root`, password `root`.
3. Use **Import**, choose `database.sql` from this repository, and run the import. The script creates and selects `campus_artwork_exhibit` itself.
4. Select `campus_artwork_exhibit` in the left sidebar and confirm its eight tables are present.

The equivalent macOS MAMP terminal command is:

```sh
/Applications/MAMP/Library/bin/mysql80/bin/mysql \
  -h 127.0.0.1 -P 8889 -u root -p < database.sql
```

Run it from the project folder and enter the local database password when prompted. If using a different MySQL installation, use its `mysql` executable instead.

For an **existing database created before account profile pictures were added**, run only this additive migration instead of importing `database.sql` again:

```sh
/Applications/MAMP/Library/bin/mysql80/bin/mysql \
  -h 127.0.0.1 -P 8889 -u root -p campus_artwork_exhibit \
  < migrations/001_account_profile_photo.sql
```

This migration adds the optional account photo column and copies existing artist photo links into it without rebuilding tables. It is safe to re-run. A fresh import of the current `database.sql` already includes that column.

For an **existing database created before the sourced artwork catalog was added**, first export a backup, then run `artwork_catalog_migration.sql` once against `campus_artwork_exhibit`. It adds the artwork source fields, updates the existing sample catalog, and inserts the additional CC0 works without dropping the database. Do not run this migration a second time; a fresh setup should import the current `database.sql` instead.

### C. Configure the database connection

The connection is created in `api/common.php` using these defaults:

| Environment variable | Default |
| --- | --- |
| `CAE_DB_HOST` | `127.0.0.1` |
| `CAE_DB_PORT` | `8889` |
| `CAE_DB_USER` | `root` |
| `CAE_DB_PASS` | `root` |
| `CAE_DB_NAME` | `campus_artwork_exhibit` |

No connection changes are needed with the default local MAMP setup. For another database server, supply these environment variables to the PHP process, or change the corresponding defaults in `api/common.php` for your local setup. Setting variables in a terminal does not automatically change the environment of an already-running MAMP Apache process. Do not commit private credentials. The `root` defaults are for the local demonstration only.

An alternative to MAMP's Apache server is to keep MAMP MySQL running and start PHP directly from the repository folder:

```sh
CAE_DB_HOST=127.0.0.1 CAE_DB_PORT=8889 CAE_DB_USER=root CAE_DB_PASS=root \
  /Applications/MAMP/bin/php/php8.3.36/bin/php -S 127.0.0.1:8000
```

Then use `http://127.0.0.1:8000/` instead of the Apache URL below. Adjust the PHP executable path if your installed version differs.

### D. Open and verify the application

Open [http://localhost:8888/final-project/](http://localhost:8888/final-project/). Open **Collection** to confirm that database artwork loads, then sign in with a test account from Section 4.

Keep MAMP running while using the site. Opening HTML files directly, running a static-only server, or visiting GitHub Pages does not execute the PHP API. The repository's GitHub Pages preview is not a deployment of the database application.

## 3. Database Documentation

### Tables, purposes, and keys

All primary keys are auto-incrementing integers. Foreign keys use `ON UPDATE CASCADE` and `ON DELETE RESTRICT` in the schema.

| Table | Purpose and important data | Primary key | Foreign keys and unique keys |
| --- | --- | --- | --- |
| `Account` | Identity, email, password hash, role, active/inactive status, optional profile-photo URL, and creation timestamp. Roles are Artist, Customer, or Administrator. | `account_id` | Unique `email`. |
| `Artist` | Public artist display name, biography, artwork medium, and optional profile-photo URL. | `artist_id` | `account_id` → `Account.account_id`; unique `account_id` allows one artist profile per account. |
| `Customer` | Customer profile and optional phone number. | `customer_id` | `account_id` → `Account.account_id`; unique `account_id` allows one customer profile per account. |
| `Artwork` | Artist-owned title, description, medium, creation date, image URL, source creator/record/credit/license, optional asking price, and availability. | `artwork_id` | `artist_id` → `Artist.artist_id`. |
| `Location` | Gallery name, building, room, and street address. | `location_id` | No foreign keys. |
| `Exhibition` | Exhibition title, description, start/end dates, Planned/Open/Closed status, and location. | `exhibition_id` | `location_id` → `Location.location_id`. |
| `ExhibitionArtwork` | Bridge between exhibitions and artwork; stores the display label and position. | `exhibition_artwork_id` | `exhibition_id` → `Exhibition.exhibition_id`; `artwork_id` → `Artwork.artwork_id`; unique `(exhibition_id, artwork_id)` and `(exhibition_id, display_position)`. |
| `Sale` | Artwork, purchasing customer, administrator recorder, sale date, amount, and Pending/Completed/Cancelled status. | `sale_id` | `artwork_id` → `Artwork.artwork_id`; `customer_id` → `Customer.customer_id`; `recorded_by_account_id` → `Account.account_id`. |

### Relationships and ER diagram

An account may have one artist profile or one customer profile, according to its role; administrators have neither profile table. An artist can register many artworks. A location can host many exhibitions. Artwork can appear in many exhibitions, and each exhibition can contain many artworks, through `ExhibitionArtwork`. Customers and recording administrators can each be associated with many sales.

The following Mermaid ER diagram renders on GitHub. The attributes shown identify the keys and representative data; `database.sql` defines the complete columns and constraints.

```mermaid
erDiagram
    Account ||--o| Artist : has
    Account ||--o| Customer : has
    Artist ||--o{ Artwork : creates
    Location ||--o{ Exhibition : hosts
    Exhibition ||--o{ ExhibitionArtwork : contains
    Artwork ||--o{ ExhibitionArtwork : appears_in
    Artwork ||--o{ Sale : has_sale_records
    Customer ||--o{ Sale : purchases
    Account ||--o{ Sale : administrator_records

    Account {
        int account_id PK
        varchar email UK
        varchar password_hash
        varchar role
        varchar profile_photo_url
    }
    Artist {
        int artist_id PK
        int account_id FK,UK
        varchar display_name
        text biography
        varchar art_medium
        varchar profile_photo_url
    }
    Customer {
        int customer_id PK
        int account_id FK,UK
        varchar phone_number
    }
    Artwork {
        int artwork_id PK
        int artist_id FK
        varchar title
        varchar image_url
        decimal asking_price
        varchar availability_status
    }
    Location {
        int location_id PK
        varchar location_name
        varchar building_name
        varchar room_number
    }
    Exhibition {
        int exhibition_id PK
        int location_id FK
        varchar exhibition_title
        date start_date
        date end_date
        varchar exhibition_status
    }
    ExhibitionArtwork {
        int exhibition_artwork_id PK
        int exhibition_id FK
        int artwork_id FK
        varchar display_label
        int display_position
    }
    Sale {
        int sale_id PK
        int artwork_id FK
        int customer_id FK
        int recorded_by_account_id FK
        datetime sale_date
        decimal sale_amount
        varchar sale_status
    }
```

`Artwork` → `Sale` is one-to-many for the historical Pending/Cancelled records allowed by the schema. A completed purchase is permitted only once for available artwork. The PHP sale endpoints lock the artwork row during the transaction; sale triggers check the rules and set the artwork's availability to Sold.

Other constraints enforce valid roles/statuses, nonnegative prices and amounts, exhibition end dates on or after start dates, positive display positions, and unique artwork/position assignments per exhibition. Artist and customer triggers require a matching account role. Completed sales cannot be reassigned to another artwork or changed to another status through the update trigger.

### Image storage

Images are **paths/URLs stored as text, not binary image data in MySQL**:

- `Artwork.image_url` stores a project-relative path for the 50 bundled artwork JPEGs in `assets/artworks/`. New artist submissions may use a validated HTTP(S) image URL.
- `Artist.profile_photo_url` stores the public artist photo URL.
- `Account.profile_photo_url` stores the account photo URL. Artist photo updates through the application synchronize it with the public artist profile.
- New image links are validated as HTTP(S) URLs. There is no image-file upload endpoint.
- Bundled local artwork fallbacks and fonts live in `assets/`. The seeded artwork records use bundled CC0 JPEGs from the Cleveland Museum of Art Open Access collection. Each `Artwork.image_url` is a database-stored relative path into `assets/artworks/`; `source_url`, `source_credit`, and `source_license` retain the museum record and credit information. Profile-photo links and artwork URLs added by artists may still be remote, and the interface keeps local fallback images for artwork. Profile-picture areas remain blank when a photo is missing or unavailable.
- Exhibition previews use the first placed artwork's image when available, with local demo images as fallbacks. They do not have a separate image column.

The SQL seed includes 50 CC0 artworks from the Cleveland Museum of Art Open Access collection, with five works for each of 10 artist profiles. These are sample gallery listings; the prices, inventory, and sales are not actual offers to sell the museum's works.

## 4. Features Implemented & Not Implemented

### User roles and test accounts

These accounts are included in a fresh SQL import. **All three listed accounts use `demo-password-01!`.**

| Role | Test email | Access |
| --- | --- | --- |
| Artist | `amina.cole@example.edu` | Own studio, public profile editing, artwork registration, and deletion of eligible owned artwork. |
| Customer | `olivia.king@example.edu` | Account details, profile picture, demo checkout, and personal purchase history. |
| Administrator | `morgan.james@example.edu` | Gallery administration: locations, exhibitions, artwork placements, and recorded sales. |
| Visitor | No account needed | Public gallery, artist search/profiles, and exhibitions. |

Public account creation offers Artist or Visitor/Customer roles; it does not create administrators. New passwords use PHP `password_hash`/`password_verify`. Seed passwords are SHA-256 hashes from the academic SQL script and are upgraded to PHP password hashes after a successful first sign-in. PHP sessions keep users signed in; endpoints check role and ownership rather than relying only on hidden buttons.

### Implemented features and how to use them

| Feature | How to use it |
| --- | --- |
| Account creation and sign-in/out | Open **My account** or **Artist sign in**, sign in or create an Artist/Customer account, and use **Sign out** on the account page to end the session. |
| Account profile picture and contact details | On **My account**, paste an image URL, review the preview, and select **Save details**. Clear the picture field and save to remove it. Customer accounts can also save a phone number. |
| Collection and artwork details | Open **Collection**, browse the 50 database-backed public-domain demo artworks, filter by medium and availability, then select artwork to see its artist, description, price/status, source credit, and exhibition placements. |
| Artist search and public profiles | Open **Artists**, search by name or artwork type, and choose **View profile** for the biography, profile-picture area, artwork previews, and up to three similar artists ranked by medium. |
| Exhibition browsing | Open **Exhibitions** to see five image-led cards per page. Use **Next/Previous** or open a card for its location and placed artwork. |
| Artist profile editing | Sign in as an artist, open **My studio → Edit artist profile**, edit the display name, medium, biography, or photo URL, and save. **Preview artist profile** opens the public profile. |
| Artwork registration | From **My studio**, select **Register new artwork**, enter the image URL and artwork information, and submit. The saved work appears in the collection and studio. |
| Owner-only artwork deletion | From the artist's public profile or studio, select **Delete artwork** and confirm. The endpoint checks ownership. Eligible artwork and its exhibition placements are deleted; artwork with any recorded sale is retained. |
| Studio totals | The artist studio shows database-backed artwork, exhibition, and completed-sale counts. |
| Gallery administration | Sign in as the administrator, open **Gallery admin**, and use the forms to add a location, create an exhibition, assign artwork with a label/position, or record a completed sale. |
| Demo buying and purchase history | Sign in as a Customer, open an available priced artwork, choose **Buy artwork**, and confirm the fake purchase. It records a sample completed sale, marks the artwork Sold, and opens purchase history. Canceling changes nothing. No payment information is requested or money charged. |
| Responsive navigation and form feedback | Pages adapt to phone, tablet, and desktop widths. Forms show success/error feedback, and save buttons prevent duplicate submissions while a request is pending. |

Demo checkout uses the first active administrator as the sale recorder to satisfy the academic schema. It requires an active administrator account in the database and does not represent a real administrator manually approving that purchase.

### Not implemented / outside the delivered scope

The following are not available in this version; they are not claims about requirements in an unavailable earlier proposal:

- Real payment processing, shopping carts, shipping, refunds, or financial settlement.
- Uploading image files from a device; artwork and profile pictures use URLs.
- Editing an already-registered artwork's details, price, or image through the UI.
- Editing/deleting existing exhibitions and locations, or moving/removing individual placements through an administrator UI.
- Password resets, email verification, two-factor authentication, or account deletion.
- Public administrator registration or an administrator account-management interface.
- Direct artist messaging, favorites, notifications, or public reviews.
- Production hosting and a production security/operations configuration.

### Verification

Regression checks covered account sessions/roles, profile updates and pictures, artwork registration/deletion, exhibition placements, fake checkout and duplicate-purchase rejection, purchase history, search, button feedback, and desktop/mobile layouts. Layout audits included 320, 768, 1024, and 1440 pixel viewport widths. No failing core flows were identified in the last completed checks; the limitations in Section 5 still apply.

Optional tests **create accounts, artwork, exhibitions, and sample sales, and delete test artwork**. Run them only with a separate disposable MySQL database/server, with the PHP process configured using `CAE_DB_*` for that test environment. `CAE_TEST_DISPOSABLE=1` is an acknowledgment, not automatic database isolation. Import the schema and apply any needed migration to that disposable environment first.

With its PHP server running on port 8000:

```sh
CAE_TEST_DISPOSABLE=1 CAE_TEST_URL=http://127.0.0.1:8000 python3 tests/api_smoke.py
```

Browser tests additionally need Node.js, a local Playwright installation, and Chromium or an installed Chrome executable:

```sh
CAE_TEST_DISPOSABLE=1 CAE_TEST_URL=http://127.0.0.1:8000 node tests/browser_smoke.cjs
CAE_TEST_DISPOSABLE=1 CAE_TEST_URL=http://127.0.0.1:8000 node tests/profile_features.cjs
CAE_TEST_DISPOSABLE=1 CAE_TEST_URL=http://127.0.0.1:8000 node tests/account_photo.cjs
```

`PLAYWRIGHT_MODULE` can point to an existing Playwright package; `CHROME_PATH` can select an installed Chrome executable. `CAE_SCREENSHOT_DIR` optionally saves screenshots in the profile and photo tests. The browser tests replace third-party demo image responses with a local image so their results do not depend on external image hosts.

## 5. Known Bugs & Limitations

| Issue or limitation | Workaround / expected behavior |
| --- | --- |
| The database warning appears on GitHub Pages, `file://` pages, or a static-only server. | Run Apache/PHP and MySQL through MAMP and use `http://localhost:8888/final-project/`. A public database-backed deployment needs PHP/MySQL hosting. |
| Missing account photo column on an older database causes API failures. | Apply `migrations/001_account_profile_photo.sql` to that database. Do not re-import the destructive schema script to fix an existing installation. |
| Artist-supplied remote artwork and profile-photo links may fail, be removed, or be blocked by their host. | Seed artwork is bundled locally; use a direct image URL that the browser can load for new submissions. |
| Existing artwork cannot be edited through the UI. | For work with no sale records, delete and re-register it, then ask the gallery administrator to place it again if needed. Work with sale records must remain in the database. |
| The artist studio's decorative recent-sale panel is hidden rather than populated. | The completed-sale total is live; customer accounts can inspect their purchase-history records. |
| Similar-artist results are a simple medium/text match. | Matching mediums rank first; other artists fill remaining places. Fewer than three appear if there are too few other artist profiles. |
| Legacy standalone sample pages (`horizons.html`, `roots.html`, `together.html`, and artwork detail without an ID) are sample content. | Use **Collection** and its `artwork.html?id=…` links for actual database records and checkout. |
| Demo purchases change inventory and sale history. | Use sample accounts/inventory for demonstrations and a disposable database for tests. There is no refund/undo checkout feature. |
| MAMP defaults and demo account credentials are intended for a local class project. | Use dedicated database credentials, HTTPS, restricted hosting, and a separate production hardening review before any real deployment. |

## 6. File Structure

```text
final-project/
├── README.md
├── database.sql
├── migrations/
│   └── 001_account_profile_photo.sql
├── api/
│   ├── common.php
│   ├── auth.php
│   ├── profile.php
│   ├── artworks.php
│   ├── artists.php
│   ├── exhibitions.php
│   ├── purchases.php
│   └── admin.php
├── assets/                 50 bundled CC0 artwork JPEGs, local fallback images, bundled fonts, and font licenses
├── tests/
│   ├── api_smoke.py
│   ├── browser_smoke.cjs
│   ├── profile_features.cjs
│   └── account_photo.cjs
├── app.js
├── styles.css
└── *.html                  Page templates listed below
```

| File(s) | Responsibility |
| --- | --- |
| `index.html`, `discover.html`, `collection.html` | Landing page, featured discovery, and filterable collection. |
| `artists.html`, `exhibition.html`, `artwork.html` | Artist directory/profiles, paginated exhibitions/details, and database artwork details. |
| `sign-in.html`, `create-account.html`, `account.html` | Authentication forms, account profile/picture, and purchase history. |
| `studio.html`, `edit-profile.html`, `register-artwork.html` | Artist workspace and profile/artwork forms. |
| `admin.html` | Location, exhibition, placement, and recorded-sale administration forms. |
| `horizons.html`, `roots.html`, `together.html` | Legacy static sample artwork pages. |
| `app.js` | Loads API data, renders cards/profiles, filters/searches, handles forms, pictures, checkout, and deletion. |
| `styles.css` | Shared fonts, colors, card/button styling, responsive layouts, and focus/hover states. |
| `api/common.php` | Database connection, sessions, role checks, JSON responses, URL validation, and shared error handling. |
| `api/auth.php` | Sign-up, sign-in/out, current session, and seed-password hash upgrades. |
| `api/profile.php` | Reads/updates account contact information, profile pictures, and artist biography/medium. |
| `api/artworks.php` | Public/owned artwork reads, detail/placement data, studio statistics, registration, and owner-only deletion. |
| `api/artists.php` | Public artist directory data and artwork counts. |
| `api/exhibitions.php` | Exhibition list, preview image, location, and placed-artwork detail data. |
| `api/purchases.php` | Customer purchase history and transactional fake checkout. |
| `api/admin.php` | Administrator-only location/exhibition creation, artwork placement, and completed-sale recording. |
| `database.sql` | Eight tables, keys/checks, eight triggers, sample data including 50 sourced CC0 artwork records, and 15 numbered class demonstration queries. Its import resets the database. |
| `artwork_catalog_migration.sql` | One-time, non-destructive migration for an existing project database; backs up the database first and do not re-run after applying. |
| `migrations/001_account_profile_photo.sql` | Non-destructive optional-photo-column upgrade for older databases. |
| `tests/api_smoke.py` | API integration checks, including permissions, validation, sale protection, deletion, and photo persistence. |
| `tests/browser_smoke.cjs` | Signup, collection filters, checkout, profiles, administration loading, and responsive regression checks. |
| `tests/profile_features.cjs` | Artist search, similar artists, photo placeholders, owner deletion, and exhibition-card navigation checks. |
| `tests/account_photo.cjs` | Account-picture preview/persistence/removal, duplicate-submit protection, and error-recovery checks. |

## 7. Credits & AI Use

- **Project team:** Okikioluwa Popoola and Jesse Obasi, as listed in the project and submitted SQL script.
- **Design reference:** the supplied [Campus Artwork Exhibit Figma prototype](https://www.figma.com/proto/tgMbWfvX1MpPEgJwy9UPmF/Campus-Artwork-Exhibit-%E2%80%94-Design-Concept?node-id=58-283). The implementation adapts this concept into responsive HTML/CSS and a PHP/MySQL application.
- **Placeholder images:** the team confirmed that imagery is fake/demo content. Bundled raster images came from the supplied Figma concept and are not photographs or artwork credits for the fictional database artists. Separate original-image creator/source details were not provided.
- **Artwork catalog and images:** 50 artworks (five each for Claude Monet, Vincent van Gogh, Pierre-Auguste Renoir, Rembrandt van Rijn, Edgar Degas, Katsushika Hokusai, Mary Cassatt, Paul Gauguin, Albrecht Dürer, and Camille Pissarro) use Cleveland Museum of Art Open Access records and CC0 images. Artwork titles, source links, and credit/license fields are stored in MySQL and served by the PHP API; they are not hard-coded into the page. See [Cleveland Museum of Art Open Access](https://www.clevelandart.org/open-access) and [Open Access API](https://www.clevelandart.org/open-access-api).
- **DM Sans:** The DM Sans Project Authors; distributed under the SIL Open Font License. See [the bundled license](assets/OFL-DM-Sans.txt) and [font project](https://github.com/googlefonts/dm-fonts).
- **Playfair Display:** The Playfair Display Project Authors; distributed under the SIL Open Font License. See [the bundled license](assets/OFL-Playfair-Display.txt) and [font project](https://github.com/clauseggers/Playfair-Display).
- **AI assistance:** OpenAI ChatGPT/Codex was used to translate the supplied design into HTML/CSS, implement and revise JavaScript/PHP features, assist with database integration and the profile-photo migration, diagnose MAMP issues, create/run regression checks, and draft/reorganize this README. These were substantive implementation and documentation contributions, not only spelling corrections. The ER diagram was derived from `database.sql` with AI assistance.
- **Development tools:** Figma's connected tools were used to inspect the reference and obtain demo assets. Chrome/Playwright supported browser checks. Mermaid represents the ER diagram; it is documentation, not an application dependency.
- **Other outside material:** No additional tutorials, third-party templates, or copied code sources were identified by the team. The application uses native browser APIs, PHP `mysqli`, and MySQL rather than a frontend framework or payment SDK.
