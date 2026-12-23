# Roadmap (KitchenOwlPlus fork)

_Last updated: 2026-12-23_

## Vision
Pull recipes from everywhere (websites, OneNote) into one KitchenOwl, then go from "pick recipes"
to a shopping list, and from "what's in the kitchen" to "what can I cook", with as little friction as possible.

## Milestones
### v0.1 - Fork runs locally  (status: in progress)
- [x] Public GitHub fork created, upstream remote set up (push disabled)
- [x] Fork docs scaffolded (CLAUDE.md, ROADMAP.md, CHANGELOG.plus.md, README banner)
- [x] `deploy/docker-compose.dev.yml` builds the fork from source and runs at localhost:8080 (~150 MB RAM idle)
- [x] Backend tests pass in Docker (168/168 at v0.9.1); fork files are ruff-clean
- [x] Turn off upstream deploy workflows in the fork (8 disabled via `gh workflow disable`; Pytesting + Quality kept)

### v0.2 - Smarter recipe import  (status: in progress)
- [x] cuisinicity.com import error: their CAPTCHA wall (intermittent) - now reported clearly, with paste/bookmarklet as the way around it
- [x] HowToSection step-group titles (thefirstmess.com) shown as headings, not numbered steps
- [x] Steps merged into one paragraph (all sites): now a numbered Markdown list
- [x] Section labels ("Dough:") imported as ingredients/steps: filtered out / shown as bold subheadings
- [x] Regression tests with a synthetic fixture (no live network, no third-party content)
- [x] "Paste recipe text/HTML" import for sites behind bot checks (thefirstmess.com bot check blocked curl but not the app on 2026-12-21; still worth having)
- [ ] Decide whether the fixes go upstream as PRs (recipe-scrapers or KitchenOwl)
- [x] Backend: `/recipe/import-content` (HTML or plain text) + bot-check detection
- [x] Web UI: "Paste recipe" in the + menu; show "site blocked import" message
- [x] Bookmarklet (desktop): send the page's JSON-LD or visible text to the review screen
- [x] Try paste import on real OneNote recipes (works in local testing; keep an eye on it)

### v0.3 - Live on GCP  (status: planned)
- [x] SSRF review of photo download + recipe fetch (filter verified); added size/time caps
- [ ] GitHub Actions: build image, push to GHCR (VM can't build Flutter in 1 GB RAM)
- [ ] `deploy/docker-compose.prod.yml` + Caddyfile (auto HTTPS on your domain)
- [ ] e2-micro (us-central1/us-west1/us-east1), standard 30 GB disk, swap, unattended-upgrades
- [ ] Firewall 80/443 only; SSH through IAP; fail2ban on Caddy logs
- [ ] Check external-IPv4 billing for free-tier VMs before creating the VM
- [ ] Backup of `/data` (SQLite + uploads) to a free location; test a restore
- [ ] Create admin, then `DISABLE_ONBOARDING=true`

### v0.4 - Plan & shop  (status: done; rest in backlog)
- [x] Review what upstream already does (adding recipes to the list, meal planner) before building
- [x] Pick several recipes → one merged shopping list: plan them, then the planner's cart button
      (recipes + note items). Same-unit amounts add up ("1" + "2" = "3", "1 medium" + "2 medium");
      metric converts (500 g + 1 kg = 1500 g)
- Moved to backlog: US units, "can make"

### v0.5 - Everyday polish  (status: done, testing locally)
Quick wins:
- [x] Planner: rename "Discover recipes" to "Discover Recipes from Other KitchenOwlers"
- [x] Hide Balances: Household settings → Features → turn off Balances (needed the grey-box fix below)
- [x] Manual category order: Household settings → Categories, drag by the ≡ handle (or long press); list sort "Category"
- [x] Fix grey box in household settings Features list + Categories page (`reorderables` broken on Flutter 3.50)
- [x] Shopping-trip gap for algorithmic sorting: `SHOPPING_TRIP_GAP_MINUTES` env var (default 10 min *between ticks*)
- [x] Recipes without servings default to 1; offer ½ as a serving amount when scaling
- [x] Recipe page: show the photo at its natural shape (like the grid card), not a stretched banner
Ingredients:
- [x] Keep each ingredient's original text (e.g. "3 cloves garlic, minced") and show it when editing the description
- [x] Prep notes per ingredient ("minced") from the parser + a "Prep" list on the recipe page
- [x] Show original line + prep on the ingredient page during import review
- [x] Import recipe notes into a Notes section (URL/HTML/bookmarklet; text import already did)
- [x] Emoji icons for categories (add/rename dialog)
- [x] Search recipes by ingredient, comma = all of them (feeds "what can I make" in v0.4)
- [x] Suggest tags from a recipe: vegan / vegetarian / main protein; pasta, soup, salad, appetizer, side, main (rule-based, free)
- [x] AVIF photos converted to JPEG (imports and uploads)
- [x] Paste a recipe photo (Paste button + Ctrl+V) for sites that block photo downloads
- [x] Highlight temperatures and times in recipe steps (orange heat, blue time pills)
Planner (Mealie-style):
- [x] Week calendar (Sunday first); drag and drop + Move to… for days and meals
- [x] Non-recipe entries: title ("Bagel") + optional items, addable to the shopping list
- [x] Optional meal slots (breakfast/lunch/dinner/snack) per entry; "any time" by default
- [x] ½ servings in the planner (new `servings` column; `yields` rounded up for old clients)
- [x] Google Calendar sync: "not cooking" events (eat out, leftovers, ...) become dinner notes

## Backlog / ideas
- Tap a highlighted time to start a timer (cooking mode)
- Keep a failed photo's URL and offer "Retry photo" in the recipe editor
- "Can make / almost can make": rank recipes by missing ingredients (start by typing what's on
  hand, plus always-have staples). Partial today: recipe search "mushroom, garlic"
- Add up US units on the shopping list (tsp/tbsp/cup, oz/lb); today "1 cup" + "2 tbsp" stays as is
- OneNote: bulk import (export → many recipes at once)
- Upstream PR: two web tabs signing each other out (shared access token + Web Locks fix)
- `pillow` 13.0.0 has CVE-2026-137940 (no fixed release yet; upstream dependency) - upgrade when a fix ships
- Planner: direct URL load of /planner can hide the add-to-shopping-list button until the household reloads (upstream behaviour)
- Planner: same recipe twice on one day isn't possible (upstream primary key); use a note ("Leftovers: ...")
- Calendar sync: also mark "cook" days / show the calendar's other events
- Drop the unused `reorderables` dependency (left in pubspec to keep the lockfile in sync with upstream); report the Flutter 3.50 breakage upstream
- LLM ingredient parsing: also return prep notes (only the free NLP parser does today)
- Upstream bug: marshmallow 4 ignores validator return values, so ~100 `validate=lambda ...` checks in API schemas never run (e.g. blank names accepted). Good upstream PR.
- OneNote import: export (HTML/.docx or Microsoft Graph) → parse into recipes, LLM-assisted
- Bulk URL import
- Smarter item categorization / shopping-list ordering
- Self-built mobile app if UI changes need to reach phones

## Decisions log
- 2026-12-20 - GitHub fork (not standalone repo) - easy upstream sync and PRs back.
- 2026-12-20 - SQLite over Postgres - one household; saves ~150 MB RAM on e2-micro; backups are a simple file copy.
- 2026-12-20 - Fork changes in `CHANGELOG.plus.md`, not `CHANGELOG.md` - upstream's is auto-generated; avoids merge conflicts.
- 2026-12-20 - HTTPS through Caddy on own domain - simplest auto-TLS; alternatives were Tailscale (more private, needs a client on every device) and Cloudflare Tunnel.
- 2026-12-20 - Build images in CI and pull on the VM - a Flutter web build won't fit in e2-micro's 1 GB.
- 2026-12-20 - Flutter submodule not checked out locally - ~1 GB, and the Dockerfile clones Flutter anyway.
- 2026-12-21 - Disable upstream publish workflows in GitHub settings, not by deleting files - no diff vs upstream; setting persists across syncs (keyed by file path).
- 2026-12-21 - Content import as a new endpoint (`/import-content`), not new options on `/scrape` - keeps upstream's endpoint untouched and the server never fetches user-supplied content.
- 2026-12-21 - Plain-text parsing is heuristic by default; LLM parsing is opt-in per import - free and private by default; AI only when the user asks for it and the server has a key.
- 2026-12-21 - Bookmarklet payload in the URL fragment - not sent to the server or written to logs; no browser extension to maintain.
- 2026-12-21 - Backend tests run in the Dockerfile's `backend_builder` stage - host has no ICU/re2 dev packages or sudo; avoids host setup drift.
- 2026-12-21 - Don't bypass bot protection on recipe sites - out of bounds; offer paste-import instead.
- 2026-12-21 - Test fixtures are synthetic, not copies of recipe pages - public repo; avoid redistributing copyrighted content.
- 2026-12-20 - Cloned over HTTPS with a repo-local `gh` credential helper - the local SSH key isn't registered with this GitHub account.
- 2026-12-21 - Recipe types use existing tags (with suggested tags), not a new field - no schema change; tags already filter the recipe list.
- 2026-12-21 - Phone use = the web app (PWA), not the official store apps - fork UI changes only reach the web build.
- 2026-12-21 - Planner meal slots are optional per entry - plan "just dinner" on a day without filling in slots.
- 2026-12-21 - Trip gap is an env var, not a household setting - one household; no schema/UI change. Upgrade to a setting if needed.
- 2026-12-21 - ½ serving lives only in the client; recipe/planner yields stay integers - additive, no migration; planner ½ waits for the planner rework.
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
