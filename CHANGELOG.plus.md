# Changelog (KitchenOwlPlus fork)
Fork-specific changes on top of upstream KitchenOwl. Upstream changes: see [CHANGELOG.md](CHANGELOG.md).
Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Versioning: `<upstream>-plus.N`.

Base: upstream `v0.9.1`.

## [Unreleased]
### Added
- Fork docs: CLAUDE.md, ROADMAP.md, this changelog, and a fork notice in README.md.
- `deploy/docker-compose.dev.yml` and `deploy/.env.example` to build and run the fork locally.
- `deploy/docker-compose.test.yml`: backend tests and lint in a container (no host build deps needed).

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
- Health endpoint reports `llm_available` when an LLM is configured.
- `deploy/docker-compose.test.yml` `flutter` service: `flutter analyze` + `flutter test` in Docker.
- URL import sends a `blocked_by_site` status event when a site answers with a bot check /
  CAPTCHA (older clients ignore it). Challenge pages are no longer sent to the LLM fallback.

- Recipe page: **½** serving option (step down from 1). Planning a recipe at ½ saves it as 1
  serving; set ½ on the plan itself in the planner (entry menu → Yields).
- Recipe ingredients keep their **original line** ("3 cloves garlic, minced") and a **prep note**
  ("minced"). The ingredient page shows the original line (selectable, with a copy button) and
  an editable Prep field; the recipe page lists all prep notes under **Prep** ("garlic, 3 cloves:
  minced"), with scaled amounts. API: optional `original_text`/`prep` on recipe items (omitted
  by older clients = unchanged); imports return `ingredient_details` with the parser's prep notes.
  Migration `a1b2c3d4e5f6` adds two nullable columns to `recipe_items`. Only new imports get them.
- Recipe **notes** ("*Cashew Cream: ...", "Makes 12 cups.") are imported from URL, HTML and
  bookmarklet imports as a **Notes** section at the end of the recipe. They come from recipe-plugin
  notes boxes (WP Recipe Maker, Tasty, Mediavine, ...) or a "Notes" heading in the recipe card;
  comment sections are ignored. The bookmarklet sends the page's notes too (re-drag it to update).
- Household settings → Categories: pick an **emoji icon** when adding or renaming a category
  (stored as a prefix of the name, like the default categories).
- Recipe search also finds recipes **by ingredient**, plural-insensitive ("mushrooms" finds
  "Mushroom"); separate several with commas to require all ("mushroom, garlic"). Name matches
  come first. Runs in the app on the loaded recipes, so it also works offline.
- Recipe editor: **suggested tags** from the name and ingredients: Vegan / Vegetarian, main
  protein (Beef, Pork, Lamb, Poultry, Seafood, Tofu, Beans & legumes) and dish type (Pasta, Soup,
  Salad, Appetizer, Side dish, Main dish). Tap to apply; nothing is applied automatically.
  Keyword rules, free and offline (no AI).
- **Meal planner calendar**: a week view (Sunday first; 7 columns on wide screens, a list of
  days on narrow ones) with a "Not scheduled" tray. Each day has a **+** to add a recipe or a
  **note** ("Bagel", "Leftovers") with optional shopping items; note items show up in the
  planner's "add to shopping list" screen next to recipe ingredients.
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
- Recipe steps and notes **highlight temperatures and times** for quick glances while cooking:
  temperatures and stovetop heat ("425°F", "350 degrees F", "medium-high heat") as orange pills
  with a thermometer, times ("25-30 minutes", "1 hour 15 minutes", "overnight") as blue pills with
  a timer. Also in cooking mode, where they grow with the text size. Pattern based, offline.
- Recipe editor: **paste a photo**: a Paste button on the photo box (web) and Ctrl+V anywhere on
  the page. Copy the image on the recipe site (right-click → Copy image), then paste: works even
  when the site blocks the server from downloading the photo.
- `SHOPPING_TRIP_GAP_MINUTES` (default 10, 1-240): the longest pause between two ticked-off items
  that still counts as one shopping trip for "Algorithmic" sorting.

### Changed
- Meal planner: the list of planned recipes is replaced by the week calendar (recent and
  suggested recipes stay below it). The official mobile apps still see recipe plans (not notes).
- Recipes without a servings count are treated as 1 serving, so they can be scaled.
- Recipe page shows the photo as a 4:3 card (max 560 px wide, tap for full size) instead of a
  stretched full-width banner.
- "Discover recipes" (planner button and page title) is now "Discover Recipes from Other
  KitchenOwlers" (English).

### Fixed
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
