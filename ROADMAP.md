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

### v0.3 - Live on GCP  (status: in progress)
Setup: no external IPv4 (it isn't free); the VM has a free Standard-tier IPv6 address and is
reached only through a Cloudflare Tunnel. Nothing billable on GCP without an explicit OK.
- [x] SSRF review of photo download + recipe fetch (filter verified); added size/time caps
- [x] e2-micro in us-central1-c, standard 30 GB disk, Standard network tier, 2 GB swap,
      unattended-upgrades with auto-reboot at 10:00 UTC (2026-12-22/23)
- [x] Firewall: only tcp:22 from IAP (35.235.240.0/20); RDP/ICMP/internal/HTTP/HTTPS rules deleted
- [x] External IPv4 removed (~$3.65/month); Standard-tier external IPv6 instead (VPC switched to custom mode)
- [x] Hardening: Secure Boot on, OS Login (no SSH keys in metadata), Ops Agent removed (~130 MB RAM, metrics billable past 150 MiB)
- [x] Daily snapshot schedule removed (snapshots aren't free; backups go to Cloud Storage instead)
- [x] Verified the VM reaches Ubuntu mirrors, Docker Hub, Docker apt repo, Cloudflare, Cloud Storage over IPv6
- [ ] Billing → Reports in a few days: confirm $0 (the IPv4 address was attached ~1.5 h)
- [x] Domain `digitalsandbar.com` → Cloudflare free plan (fixed a dangling Route 53 delegation); tunnel `kitchenowlplus` routes
      https://kitchenowlplus.digitalsandbar.com → `http://kitchenowl:8080`
- [x] GitHub Actions: build image, push to **Docker Hub** (ghcr.io has no IPv6; VM can't build Flutter in 1 GB RAM)
- [x] `deploy/docker-compose.prod.yml` + cloudflared (Cloudflare Tunnel); host networking so containers use the VM's IPv6
- [x] VM bootstrap script + runbook in `deploy/gcp/` (Docker, ufw, app folder)
- [x] First deploy on the VM (2026-12-23): live at https://kitchenowlplus.digitalsandbar.com, ~160 MB RAM
- [x] Clearer import error when the server can't reach a site (e.g. no IPv6) → points to bookmarklet / Paste recipe
- [x] Nightly backup of `/data` (SQLite + uploads) to a private Cloud Storage bucket (us-central1, under 5 GB), kept 14 days; restore tested (2026-12-23)
- [x] Create admin, then `DISABLE_ONBOARDING=true`

### v0.8 - Recipe editing
- [x] Change, rename or remove an ingredient of a saved recipe on one page
- [x] Fraction buttons for amounts
- [x] Tag ingredients in steps with other wordings, and after adding or renaming one
- [x] Calendar icon on recipes planned for today or later

### v0.7 - Phone  (status: live)
- [x] First share after a server restart no longer ends on "No households"
- [x] Import: add an ingredient (name, icon, amount, prep) on one screen, with unit buttons
- [x] Import: add extra ingredients during the review
- [x] Shopping list adds up "cup"/"cups", "oz"/"ounce"; singular or plural fits the number
- [x] Android Share menu → import a recipe page or selected text

### v0.6 - Linked recipes  (status: live since v0.9.1-plus.1, 2026-12-23)
- [x] Link recipes: "make first" (Basic TVP → TVP meatsauce) and meals built from parts (Sloppy Joe)
- [x] Shopping takes the linked recipe's ingredients; untick a part you have left over
- [x] Planner entries and recipe pages show what to make first
- [x] Pick single ingredients of linked recipes on the recipe page
- [x] Link an ingredient line to a recipe while importing (with a suggestion)
- [x] Planner: build a meal from the day's +; shop for a single entry
- [x] Chef's knife bullets in the Prep list

### v0.4 - Plan & shop  (status: done; rest in backlog)
- [x] Review what upstream already does (adding recipes to the list, meal planner) before building
- [x] Pick several recipes → one merged shopping list: plan them, then the planner's cart button
      (recipes + note items). Same-unit amounts add up ("1" + "2" = "3", "1 medium" + "2 medium");
      metric converts (500 g + 1 kg = 1500 g)
- [x] Clear all remaining items from a shopping list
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
- Linked recipes: swap or add a part for one planned day (pasta instead of buns this week)
- Linked recipes: "plan the prep separately" on an earlier day
- Merging two items drops them from planner notes (`Item.merge` doesn't know the fork's note items)
- "Algorithmic" sorting ignores the order items were ticked off: `cluster_shoppings.py` removes duplicates with `list(set(...))`, which drops the order (upstream bug; `list(dict.fromkeys(...))` keeps it)
- Tap a highlighted time to start a timer (cooking mode)
- Keep a failed photo's URL and offer "Retry photo" in the recipe editor
- "Can make / almost can make": rank recipes by missing ingredients (start by typing what's on
  hand, plus always-have staples). Partial today: recipe search "mushroom, garlic"
- Add up US units on the shopping list (tsp/tbsp/cup, oz/lb); today "1 cup" + "2 tbsp" stays as is
- OneNote: bulk import (export → many recipes at once)
- Upstream PR: two web tabs signing each other out (shared access token + Web Locks fix)
- `pillow` 13.0.0 has CVE-2026-137940 (no fixed release yet; upstream dependency) - upgrade when a fix ships
- Planner: same recipe twice on one day isn't possible (upstream primary key); use a note ("Leftovers: ...")
- Calendar sync: also mark "cook" days / show the calendar's other events
- Drop the unused `reorderables` dependency (left in pubspec to keep the lockfile in sync with upstream); report the Flutter 3.50 breakage upstream
- LLM ingredient parsing: also return prep notes (only the free NLP parser does today)
- Upstream bug: marshmallow 4 ignores validator return values, so ~100 `validate=lambda ...` checks in API schemas never run (e.g. blank names accepted). Good upstream PR.
- OneNote import: export (HTML/.docx or Microsoft Graph) → parse into recipes, LLM-assisted
- Bulk URL import
- Smarter item categorization / shopping-list ordering
- Self-built mobile app if UI changes need to reach phones
- IPv4 egress for URL import from IPv4-only sites (6 of 18 popular recipe sites tested, e.g. NYT Cooking, Smitten Kitchen) via Cloudflare WARP, if bookmarklet/paste gets tedious

## Decisions log
Moved to [CHANGELOG.plus.md → Decisions](CHANGELOG.plus.md#decisions) (2026-12-23).
