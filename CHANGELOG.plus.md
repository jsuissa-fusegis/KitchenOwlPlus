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
- URL import sends a `blocked_by_site` status event when a site answers with a bot check /
  CAPTCHA (older clients ignore it). Challenge pages are no longer sent to the LLM fallback.

### Fixed
- Imported recipe steps no longer merge into one paragraph. Steps are now a numbered Markdown
  list, so they also show as separate steps in cooking mode. Existing "1." / "Step 2:" prefixes
  are stripped so numbers don't double up.
- Section labels such as "Dough:" or "Topping:" (WP Recipe Maker sites, e.g. cuisinicity.com)
  are no longer imported as ingredients; in the steps they now appear as bold subheadings.
- Step groups from schema.org `HowToSection` (e.g. thefirstmess.com: "Roast the mushrooms")
  are now bold subheadings instead of being numbered as if they were steps.
