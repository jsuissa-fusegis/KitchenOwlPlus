# KitchenOwlPlus

Personal public fork of [KitchenOwl](https://github.com/TomBursch/kitchenowl) (AGPL-3.0), based on
upstream `v0.9.1`. The goal is to try out personal needs: smarter recipe import (websites, OneNote),
fixes for import bugs, multi-recipe shopping lists, and "what can I make" from ingredients on hand.
It's used by one household. We develop locally in Docker, then deploy to a GCP e2-micro (free tier).

## Stack / layout (upstream monorepo)
- `backend/`: Python 3.14+ Flask, SQLAlchemy, uWSGI+gevent, managed with `uv`. Recipe import code:
  `app/service/recipe_scraping.py` (fetch, SSRF-hardened via `requests_hardened`),
  `recipe_public_scraping.py` (recipe-scrapers, plus an LLM fallback through litellm), `ingredient_parsing.py`.
- `kitchenowl/`: Flutter app (web + mobile). The `flutter/` submodule is NOT checked out; the
  Dockerfile clones Flutter itself.
- `Dockerfile` (root): a single image with the Flutter web build and the backend, served on :8080.
- `deploy/`: **fork-only** compose files and env templates; `deploy/gcp/` has the VM setup
  script, nightly backup and the production runbook (GCP e2-micro, IPv6-only, Cloudflare Tunnel,
  Docker Hub image).

## Commands
- Run locally: `cp deploy/.env.example deploy/.env` (set `JWT_SECRET_KEY`), then
  `docker compose -f deploy/docker-compose.dev.yml up --build` and open http://localhost:8080
- Backend tests (in Docker; the host lacks the ICU/re2 build deps):
  `docker compose -f deploy/docker-compose.test.yml run --rm test [pytest args]`
  (full suite takes about 4 min; `tests/service` takes about 15 s)
- Lint: upstream has ~640 pre-existing ruff findings, so only check fork-owned files:
  `docker compose -f deploy/docker-compose.test.yml run --rm --entrypoint sh test -c "uv sync --frozen -q && ruff check --no-cache <files> && ruff format --no-cache --check <files>"`
- Flutter analyze + tests (in Docker; no local SDK needed; first build ~10 min):
  `docker compose -f deploy/docker-compose.test.yml run --rm flutter`
  Don't run `dart format` on whole upstream files: it reflows untouched code and causes merge
  conflicts. Format only fork-owned files.

## Fork conventions
- **Don't edit upstream's `CHANGELOG.md`** (it's auto-generated). Fork changes go under
  `[Unreleased]` in `CHANGELOG.plus.md`; log key decisions (date - decision - reason) in its
  `## Decisions` section. Keep `ROADMAP.md` current (checkboxes, backlog).
- Keep the diff against upstream small and contained: prefer new modules/files over editing
  upstream files, so merges stay easy. Fork-only files: CLAUDE.md, ROADMAP.md, CHANGELOG.plus.md,
  deploy/, README banner.
- Branches: `feat/...` or `fix/...` merged into `main`. Sync upstream by merging release tags
  (`git fetch upstream --tags && git merge vX.Y.Z`). Tag fork releases `vX.Y.Z-plus.N`.
  Pushing to `upstream` is disabled on purpose. Upstream PRs come from clean branches off upstream tags.
- Upstream's publishing workflows are disabled in GitHub settings (not deleted). After each upstream
  sync, run `gh workflow list --all` and disable any *new* upstream workflow that publishes/deploys.
- **API changes must be additive** (official mobile apps talk to this server).
- Comment the "why", add docstrings for new public functions, and add tests for import/parsing
  logic using saved HTML fixtures (no live network in tests).

## Security
- Secrets (`JWT_SECRET_KEY`, `OPENAI_API_KEY`, etc.) live only in `deploy/.env` (gitignored) or
  on the VM. Never commit or log them, and never log recipe-import page bodies tied to a user.
- Every outbound fetch of an untrusted URL goes through a `requests_hardened` manager (SSRF
  filter) via `app/service/bounded_fetch.fetch_bounded` (size/time caps).
- Production: `OPEN_REGISTRATION=false`. Set `DISABLE_ONBOARDING=true` once the admin exists.
  No inbound ports are public (Cloudflare Tunnel dials out); SSH goes through IAP only.
- LLM fallback = paid API calls. Mention the cost before turning it on or widening its use.
