# Changelog (KitchenOwlPlus fork)
Fork-specific changes on top of upstream KitchenOwl. Upstream changes: see [CHANGELOG.md](CHANGELOG.md).
Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Versioning: `<upstream>-plus.N`.

Base: upstream `v0.9.1`.

## [Unreleased]

## [0.9.1-plus.5] - 2026-12-25
### Added
- Recipe editor: tap an ingredient to change it (also its name, for this recipe only) or remove it,
  on the same page as when importing. Its tags in the steps and its recipe link follow.
- Fraction buttons (1/4, 1/3, 1/2, 2/3, 3/4) with the amounts: "1 cup" + 1/2 = "1 1/2 cups".
- Calendar icon on recipes planned for today, later, or without a day.

### Changed
- Tapping an ingredient in the recipe editor opens it (was: removed it at once).
- "Automatically detect ingredients" also finds other wordings: singular/plural and shorter names
  ("onions" for "Red onion", "garlic" for "Garlic cloves"), unless several ingredients fit.
- If the steps already have ingredient tags, ingredients added or renamed later are tagged too.
- Recipe names are green only while planned for today or later (was: also after the day had passed).

### Fixed
- Sharing or the bookmarklet sometimes ended on "No households". The first import after a restart
  loads the ingredient parser, which blocked the whole server (14 to 59 s on the VM). The app gave
  up after 5 s and took that for "not a member". The loading now runs in its own thread, and the app
  only leaves a household when the server says so.
- Ingredient detection only knew the ingredients from before editing, not new or renamed ones.


## [0.9.1-plus.4] - 2026-12-25
### Added
- Unit buttons (teaspoon, tablespoon, cup, oz) next to the quick amounts, on the import screen and
  wherever an ingredient or shopping item's amount is edited.
- Import: "Add an ingredient" under the list, for anything the recipe page didn't mention.
- Import: `ingredient_details` also has each line's `name` and `amount` (additive).

### Changed
- Import: an ingredient's name, icon, amount, prep note and optional switch are on **one screen**
  (was: pick an item, then long press it to edit the rest). It's filled in from the recipe line and
  suggests your existing ingredients. A new ingredient is saved with its icon right away, so it can
  be picked again even if you don't finish the import.
- Shopping list: amounts add up when their units mean the same ("1 cup" + "2 cups" = "3 cups",
  "1 oz" + "2 ounces" = "3 oz", also tsp, tbsp, lb, ...). Different units aren't converted.
- Units are singular or plural to fit the number, on the shopping list, when scaling a recipe, in
  imports and with the unit buttons. Imported ounces are written "oz".

### Fixed
- Mixed numbers are one number: "1½ cup" was added up as 10.5, and "1 1/2 cup" was scaled in two parts.
- Import: when two lines use the same ingredient, both amounts are kept (was: only the first).
- Import: a prep note you clear stays cleared.

## [0.9.1-plus.3] - 2026-12-24
### Fixed
- After an update, browsers kept running the previous version for up to 4 hours: Cloudflare
  overrides the server's no-cache header on `flutter_bootstrap.js`. Its URL now has a content hash.
  This also made Android sharing say "Nothing to import" (new Share entry, old app).

## [0.9.1-plus.2] - 2026-12-24
### Added
- **Share from Android**: with the web app installed (Chrome → ⋮ → Install app), KitchenOwl is in
  the phone's Share menu. Sharing a recipe page imports its link; sharing selected text imports the
  text. A small service worker (`web/share_worker.js`) hands it over on the phone, so shared text
  stays out of URLs and request logs. If the app was installed before, reinstall it once.

## [0.9.1-plus.1] - 2026-12-23
### Upgrading (from upstream v0.9.1 or an earlier fork build)
- Three database migrations run on start, all additive (existing data is unchanged):
  `a1b2c3d4e5f6` (ingredient original text / prep), `b2c3d4e5f6a7` (meal slots, servings,
  planner notes, calendar feed) and `c3d4e5f6a7b8` (linked recipes). After an upstream sync that adds migrations, add an Alembic
  merge revision (`flask db merge heads`).
- New Python dependencies: `icalendar`, `recurring-ical-events` (pip-audit clean).
- Optional setting: `SHOPPING_TRIP_GAP_MINUTES` (see `deploy/.env.example`).
- Re-drag the bookmarklet from `/bookmarklet.html` (notes capture, one reused tab).
- Reload every open KitchenOwl tab after updating (Ctrl+Shift+R); sign in again if the old
  multi-tab bug already signed you out.
- The official mobile apps keep working (all API changes are additive) but don't show fork
  features (linked recipes, planner notes and slots, prep, highlights, ...); use the web app on phones.

### Added
#### Recipe import
- `POST /api/household/<id>/recipe/import-content`: import a recipe from pasted HTML (e.g. a
  page's JSON-LD) or plain text (e.g. OneNote). Nothing is fetched server-side. Responds like
  `/recipe/scrape`; optional `use_ai` uses the configured LLM (paid) and is off by default.
- Plain-text recipe parser: title, Ingredients/Directions/Notes headings, servings and times,
  bullets/checkboxes/numbering, sub-sections; falls back to amount-led lines when there are no headings.
- Web app: **Paste recipe** in the recipes + menu (plain text such as OneNote, or page source),
  with an optional source URL and an "Use AI" switch shown only when the server has an LLM.
- Web app: when a site blocks the import, a clear message with a **Paste recipe** button replaces
  "This website is not supported".
- **Bookmarklet** (`/bookmarklet.html`): sends the current page's recipe data (or selected/visible
  text) from your own browser to the import screen. Data travels in the URL fragment, so it isn't
  sent to the server as part of the URL or logged.
- URL import sends a `site_unreachable` status event when the server gets no answer from a site
  (on the IPv6-only VM: every IPv4-only site). The web app then points to the bookmarklet and
  **Paste recipe** instead of saying "not supported". Older clients ignore the event.
- URL import sends a `blocked_by_site` status event when a site answers with a bot check /
  CAPTCHA (older clients ignore it). Challenge pages are no longer sent to the LLM fallback.
- Recipe **notes** ("*Cashew Cream: ...", "Makes 12 cups.") are imported from URL, HTML and
  bookmarklet imports as a **Notes** section at the end of the recipe. They come from recipe-plugin
  notes boxes (WP Recipe Maker, Tasty, Mediavine, ...) or a "Notes" heading in the recipe card;
  comment sections are ignored. The bookmarklet sends the page's notes too (re-drag it to update).
- Health endpoint reports `llm_available` when an LLM is configured.

#### Recipes
- **Linked recipes**: a recipe can contain other recipes (recipe editor → Linked recipes), with a
  number of batches (½, 1, 1½, ...) and optionally the ingredient it makes. Covers "make this first"
  recipes (Basic TVP makes the "rehydrated TVP" in TVP meatsauce) and meals built from parts
  (Sloppy Joe = TVP meatsauce + buns).
  - Recipe page: an **Ingredient recipe, check here first** list; tap to open. Below the recipe's own
    ingredients, each linked recipe's ingredients are listed and can be ticked one by one (or all at
    once) for the shopping list. They replace the ingredient the linked recipe makes.
  - Import: each ingredient line on the review screen can be linked to one of your recipes
    ("2 cups cashew Caesar dressing" → the dressing). A recipe with a matching name is suggested.
  - Planner: the entry names the recipes to make first. The add-to-shopping-list screen has a section per
    contained recipe; untick one you have left over, and what goes into it is dropped too.
  - Batches scale with the servings. Up to 5 levels deep; loops are refused.
  - API (additive): `linked_recipes` on recipes (omitted by older clients = unchanged; never in
    the public view of a recipe). Included in export/import. Migration `c3d4e5f6a7b8`.
- Recipe page: **½** serving option (step down from 1). Planning a recipe at ½ saves it as 1
  serving; set ½ on the plan itself in the planner (entry menu → Yields).
- Recipe ingredients keep their **original line** ("3 cloves garlic, minced") and a **prep note**
  ("minced"). The ingredient page shows the original line (selectable, with a copy button) and
  an editable Prep field; the recipe page lists all prep notes under **Prep** ("garlic, 3 cloves:
  minced"), with scaled amounts. API: optional `original_text`/`prep` on recipe items (omitted
  by older clients = unchanged); imports return `ingredient_details` with the parser's prep notes.
  Migration `a1b2c3d4e5f6` adds two nullable columns to `recipe_items`. Only new imports get them.
- Recipe steps and notes **highlight temperatures and times** for quick glances while cooking:
  temperatures and stovetop heat ("425°F", "350 degrees F", "medium-high heat") as orange pills
  with a thermometer, times ("25-30 minutes", "1 hour 15 minutes", "overnight") as blue pills with
  a timer. Also in cooking mode, where they grow with the text size. Pattern based, offline.
- Recipe editor: **paste a photo**: a Paste button on the photo box (web) and Ctrl+V anywhere on
  the page. Copy the image on the recipe site (right-click → Copy image), then paste: works even
  when the site blocks the server from downloading the photo.
- Recipe editor: **suggested tags** from the name and ingredients: Vegan / Vegetarian, main
  protein (Beef, Pork, Lamb, Poultry, Seafood, Tofu, Beans & legumes) and dish type (Pasta, Soup,
  Salad, Appetizer, Side dish, Main dish). Tap to apply; nothing is applied automatically.
  Keyword rules, free and offline (no AI).
- Recipe search also finds recipes **by ingredient**, plural-insensitive ("mushrooms" finds
  "Mushroom"); separate several with commas to require all ("mushroom, garlic"). Name matches
  come first. Runs in the app on the loaded recipes, so it also works offline.

#### Meal planner
- **Meal planner calendar**: a week view (Sunday first; 7 columns on wide screens, a list of
  days on narrow ones) with a "Not scheduled" tray. Each day has a **+** to add a recipe or a
  **note** ("Bagel", "Leftovers") with optional shopping items; note items show up in the
  planner's "add to shopping list" screen next to recipe ingredients.
- **New meal** (day **+** → New meal): combine recipes and single items (a sauce + buns) without
  leaving the planner. Saved as a recipe tagged "Meal", so it can be planned again or edited.
- **Add to shopping list** in every planner entry's menu, for just that entry. The cart button at
  the top still covers the whole plan. Note items have an amount field.
- **Meal slots**, optional per entry: Breakfast, Lunch, Dinner, Snack, or Any time (default).
- Move plans by **drag and drop** (long press on phones) onto any day/meal, or with
  **Move to…** in the entry's menu. Planned recipes can be set to **½** (or any) servings.
- **Calendar sync**: paste a calendar's *secret iCal address* (Google Calendar → Settings →
  Integrate calendar). Events in the next 6 weeks whose title contains a "not cooking" word
  (eat out, order in, leftovers, takeout, ...; editable) become a **dinner** note with the
  event's title, so empty dinners are the ones left to plan. Synced every 30 minutes and on
  demand; synced notes follow the event (moved/removed with it); past days are kept.
- API (additive): `meal` and `servings` on planner entries; `POST planner/recipe/<id>/plan`
  (move/meal/servings); `planner/notes` CRUD; `planner/calendar` (+ `/sync`). Migration
  `b2c3d4e5f6a7`. New dependencies: `icalendar`, `recurring-ical-events` (pip-audit clean).

#### Shopping list & household
- **Clear list** button next to the shopping list's sorting: takes all remaining items off the
  selected list, after a confirmation. Cleared items show under recent items.
- Household settings → Categories: pick an **emoji icon** when adding or renaming a category
  (stored as a prefix of the name, like the default categories).
- `SHOPPING_TRIP_GAP_MINUTES` (default 10, 1-240): the longest pause between two ticked-off items
  that still counts as one shopping trip for "Algorithmic" sorting.

#### Setup & development
- Nightly backup of the production data to a private Cloud Storage bucket, kept 14 days
  (`deploy/gcp/backup.py`, `setup-backup.sh`, systemd timer). Refuses to upload when the bucket
  would near the 5 GB free limit. Restore steps are in the runbook.
- Fork docs: CLAUDE.md, ROADMAP.md, this changelog, and a fork notice in README.md.
- `deploy/docker-compose.dev.yml` and `deploy/.env.example` to build and run the fork locally.
- `deploy/docker-compose.test.yml`: backend tests and lint in a container (no host build deps needed).
- `deploy/docker-compose.test.yml` `flutter` service: `flutter analyze` + `flutter test` in Docker.
- GitHub Actions workflow `plus-image.yml`: builds the image (amd64) and pushes it to Docker Hub
  as `<user>/kitchenowlplus` (`:main` on pushes to main; `:vX.Y.Z-plus.N` + `:latest` on fork
  release tags). Needs the `DOCKERHUB_USERNAME` / `DOCKERHUB_TOKEN` repo secrets.
- Production deploy for a free GCP e2-micro: `deploy/docker-compose.prod.yml` (CI image +
  Cloudflare Tunnel, no published ports, host networking for the IPv6-only VM, memory caps, log
  rotation), env templates that keep the tunnel token and app secrets in separate files,
  `deploy/gcp/setup-vm.sh` (Docker, ufw allowing only IAP SSH, `/opt/kitchenowlplus`, generates
  `JWT_SECRET_KEY` on the VM) and a runbook in `deploy/gcp/README.md`.

### Changed
- Recipe page: the Prep list uses a chef's knife instead of scissors as its bullet.
- Meal planner: the list of planned recipes is replaced by the week calendar (recent and
  suggested recipes stay below it). The official mobile apps still see recipe plans (not notes).
- Recipes without a servings count are treated as 1 serving, so they can be scaled.
- Recipe page shows the photo as a 4:3 card (max 560 px wide, tap for full size) instead of a
  stretched full-width banner.
- "Discover recipes" (planner button and page title) is now "Discover Recipes from Other
  KitchenOwlers" (English).

### Fixed
- Meal planner: a recipe picked with a day's **+** sometimes didn't show until the next change.
  A refresh asked for while another was still running was dropped; it now runs right after.
- Meal planner: the add-to-shopping-list button was missing when only notes had items, or when
  /planner was opened directly.
- **AVIF photos** are stored as JPEG instead of being dropped on import or refused on upload
  (more and more recipe sites serve AVIF).
- Web app: having KitchenOwl open in two tabs (e.g. after a bookmarklet import) kept signing you
  out. Each tab refreshed the shared login and cancelled the other tab's token; refreshing at the
  same moment looked like token theft to the server, which logs out everywhere. Tabs now share the
  access token and take turns refreshing (Web Locks). Also an upstream bug.
- Bookmarklet: opens the import screen in the same "kitchenowl" tab each time instead of a new tab
  (re-drag the bookmarklet to update).
- Household settings → Categories: drag a category by its ≡ handle to reorder it right away.
  With a mouse, dragging the row itself started swipe-to-delete, and the press-and-hold reorder
  was easy to miss (it still works).
- Import review: the ingredient page opened from an ingredient ("…" / long press) now shows the
  original line and prep note too (before, only after saving the recipe).
- Household settings: the Features list (shopping list / recipes / planner / balances switches)
  and the Categories page showed a grey box, hiding everything below it (Items, Categories,
  Tags...). The `reorderables` package throws on current Flutter (3.50); both lists now use
  Flutter's built-in reorderable lists (still long press to reorder).
- Imported recipe steps no longer merge into one paragraph. Steps are now a numbered Markdown
  list, so they also show as separate steps in cooking mode. Existing "1." / "Step 2:" prefixes
  are stripped so numbers don't double up.
- Section labels such as "Dough:" or "Topping:" (WP Recipe Maker sites, e.g. cuisinicity.com)
  are no longer imported as ingredients; in the steps they now appear as bold subheadings.
- Step groups from schema.org `HowToSection` (e.g. thefirstmess.com: "Roast the mushrooms")
  are now bold subheadings instead of being numbered as if they were steps.

### Security
- Outbound fetches for untrusted URLs (recipe pages, recipe photos, KitchenOwl-to-KitchenOwl
  import) are now capped at 5 MB / 15 MB and 30 s total, so a huge or slow response can't
  exhaust memory or hold a worker on a small VM. SSRF filtering is unchanged and was verified
  (private, loopback, link-local/cloud metadata, encoded-IP and DNS-to-localhost cases blocked).
- Photo download skips non-2xx responses and no longer crashes when `Content-Type` is missing.
- Upstream's publishing workflows (Docker Hub, app stores, docs, releases) are disabled on the
  fork via GitHub settings; the test workflows stay active.

## Decisions
Key decisions and why (moved here from ROADMAP.md on 2026-12-23). Format: date - decision - reason.

- 2026-12-20 - GitHub fork (not standalone repo) - easy upstream sync and PRs back.
- 2026-12-20 - SQLite over Postgres - one household; saves ~150 MB RAM on e2-micro; backups are a simple file copy.
- 2026-12-20 - Fork changes in `CHANGELOG.plus.md`, not `CHANGELOG.md` - upstream's is auto-generated; avoids merge conflicts.
- 2026-12-20 - HTTPS through Caddy on own domain - simplest auto-TLS; alternatives were Tailscale (more private, needs a client on every device) and Cloudflare Tunnel.
- 2026-12-23 - Cloudflare Tunnel instead of Caddy; VM has no external IPv4, only free Standard-tier IPv6 - an in-use IPv4 address isn't in GCP's free tier (~$3.65/month) and the goal is $0. The tunnel also means no open inbound ports (no Caddy or fail2ban needed). Tradeoffs: Cloudflare terminates TLS (sees traffic), and the server can't fetch IPv4-only recipe sites (use bookmarklet/paste).
- 2026-12-23 - Images on Docker Hub instead of GHCR - ghcr.io has no IPv6 address.
- 2026-12-23 - Host networking for the production containers - on a Docker bridge they'd get a private IPv6 (ULA) address and prefer the dead IPv4 path; ufw + GCP firewall keep the host ports closed.
- 2026-12-23 - Backups to a Cloud Storage bucket, not disk snapshots - snapshots aren't in the free tier; Cloud Storage has 5 GB free in us-central1.
- 2026-12-20 - Build images in CI and pull on the VM - a Flutter web build won't fit in e2-micro's 1 GB.
- 2026-12-20 - Flutter submodule not checked out locally - ~1 GB, and the Dockerfile clones Flutter anyway.
- 2026-12-20 - Cloned over HTTPS with a repo-local `gh` credential helper - the local SSH key isn't registered with this GitHub account.
- 2026-12-21 - Disable upstream publish workflows in GitHub settings, not by deleting files - no diff vs upstream; setting persists across syncs (keyed by file path).
- 2026-12-21 - Content import as a new endpoint (`/import-content`), not new options on `/scrape` - keeps upstream's endpoint untouched and the server never fetches user-supplied content.
- 2026-12-21 - Plain-text parsing is heuristic by default; LLM parsing is opt-in per import - free and private by default; AI only when the user asks for it and the server has a key.
- 2026-12-21 - Bookmarklet payload in the URL fragment - not sent to the server or written to logs; no browser extension to maintain.
- 2026-12-21 - Backend tests run in the Dockerfile's `backend_builder` stage - host has no ICU/re2 dev packages or sudo; avoids host setup drift.
- 2026-12-21 - Don't bypass bot protection on recipe sites - out of bounds; offer paste-import instead.
- 2026-12-21 - Test fixtures are synthetic, not copies of recipe pages - public repo; avoid redistributing copyrighted content.
- 2026-12-21 - Recipe types use existing tags (with suggested tags), not a new field - no schema change; tags already filter the recipe list.
- 2026-12-21 - Phone use = the web app (PWA), not the official store apps - fork UI changes only reach the web build.
- 2026-12-21 - Planner meal slots are optional per entry - plan "just dinner" on a day without filling in slots.
- 2026-12-21 - Trip gap is an env var, not a household setting - one household; no schema/UI change. Upgrade to a setting if needed.
- 2026-12-21 - ½ serving lives only in the client; recipe/planner yields stay integers - additive, no migration; planner ½ waits for the planner rework. *(Superseded 2026-12-22: the planner got its own `servings` column; recipe `yields` stays an integer.)*
- 2026-12-21 - Prep shown as "garlic, 3 cloves: minced" (parser words), not rewritten commands - reliable; rewriting breaks on odd phrasings.
- 2026-12-21 - Prep notes sent as a separate `ingredient_details` map in import responses - unmatched ingredients are null in `items`, and older clients expect that shape.
- 2026-12-21 - Replace `reorderables` widgets with Flutter's built-in reorderable lists in the two places used - package is unmaintained and broken on Flutter 3.50; built-ins need no dependency.
- 2026-12-21 - Fork DB migrations sit on upstream's head - after an upstream sync that adds migrations, add an Alembic merge revision.
- 2026-12-22 - Recipe notes go into the description as a "**Notes**" section, not a new field - same as the text importer; shows in the app and in exports with no schema/API change.
- 2026-12-22 - Category icons stay an emoji prefix of the name - upstream's defaults already do this; no schema change and the official apps show them too.
- 2026-12-22 - Ingredient search runs in the app, not the server - upstream's recipe search is already client-side over loaded recipes (which include ingredients); works offline, no API change.
- 2026-12-22 - Vegan recipes are also suggested "Vegetarian" - a Vegetarian filter then finds vegan recipes too.
- 2026-12-22 - Meal slots are a `meal` column, not times of day - user cares about "lunch", not the hour; keeps upstream's planner rows readable by the official apps.
- 2026-12-22 - Recipe plans stay in upstream's `planner` table (+ meal/servings columns); notes get a new table - official apps keep seeing recipe plans; additive migration.
- 2026-12-22 - Calendar sync reads the secret iCal address, not the Google Calendar API - no OAuth app, no Google Cloud project, free; read-only. Tradeoff: the address is a secret that grants read access to the whole calendar, so the API never returns it and it's never logged.
- 2026-12-22 - Synced "not cooking" notes are owned by the sync - they follow the event; edit the event, not the note. Past days are kept as history.
- 2026-12-22 - No plain "delivery" keyword by default - matches "Furniture delivery"; "food delivery" instead.
- 2026-12-23 - Web tabs share the access token and refresh one at a time (Web Locks), instead of loosening the server's refresh-token reuse check - keeps the theft protection; the bug was the client racing itself.
- 2026-12-23 - Bookmarklet reuses one named "kitchenowl" tab - fewer tabs, fewer parallel refreshes.
- 2026-12-23 - Temperatures/times highlighted at display time with Markdown inline syntaxes, not stored markup - works for every existing recipe and import; no data change.
- 2026-12-23 - AVIF converted to JPEG on the server rather than adding AVIF to allowed types - the official apps and older browsers can't show AVIF.
- 2026-12-23 - Meals are recipes that contain recipes, not tags or a separate "meal" type - tags can't hold amounts or shop; as recipes they work in the planner, search and the official apps.
- 2026-12-23 - "New meal" in the planner saves a normal recipe with links - one way to store meals, two ways to make them; no second data model.
- 2026-12-23 - Linked ingredients are listed (ticked) on the recipe page instead of one checkbox per linked recipe - you can skip the single thing you already have.
- 2026-12-23 - Linked amounts are batches, not converted cups/grams - predictable, and US unit conversion doesn't exist yet.
- 2026-12-23 - Backups go to Cloud Storage with the VM's own identity (create + read only) - no key file on the VM, and a compromised VM can't delete backups. The bucket's lifecycle rule does the deleting.
- 2026-12-24 - Android sharing uses POST + a service worker limited to `share-target/`, not a GET share target - GET would write shared recipe text into request logs.
- 2026-12-25 - Unit spellings are a fixed English table, once on the server (adding up) and once in the app (scaling offline) - predictable, no new dependency. Units are not converted into each other.
- 2026-12-25 - The ingredient parser is still loaded on the first import, not at start - it needs ~185 MB on a 1 GB VM. A thread keeps the server responsive meanwhile, so only that import waits.
- 2026-12-25 - Renaming an ingredient in a recipe picks or creates another ingredient instead of renaming it everywhere - other recipes and shopping lists stay as they are.
