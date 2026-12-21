# Changelog (KitchenOwlPlus fork)
Fork-specific changes on top of upstream KitchenOwl. Upstream changes: see [CHANGELOG.md](CHANGELOG.md).
Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Versioning: `<upstream>-plus.N`.

Base: upstream `v0.9.1`.

## [Unreleased]
### Added
- Fork docs: CLAUDE.md, ROADMAP.md, this changelog, and a fork notice in README.md.
- `deploy/docker-compose.dev.yml` and `deploy/.env.example` to build and run the fork locally.
- `deploy/docker-compose.test.yml`: backend tests and lint in a container (no host build deps needed).

### Fixed
- Imported recipe steps no longer merge into one paragraph. Steps are now a numbered Markdown
  list, so they also show as separate steps in cooking mode. Existing "1." / "Step 2:" prefixes
  are stripped so numbers don't double up.
- Section labels such as "Dough:" or "Topping:" (WP Recipe Maker sites, e.g. cuisinicity.com)
  are no longer imported as ingredients; in the steps they now appear as bold subheadings.
- Step groups from schema.org `HowToSection` (e.g. thefirstmess.com: "Roast the mushrooms")
  are now bold subheadings instead of being numbered as if they were steps.
