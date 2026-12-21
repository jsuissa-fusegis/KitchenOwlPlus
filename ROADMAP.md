# Roadmap (KitchenOwlPlus fork)

_Last updated: 2026-12-20_

## Vision
Pull recipes from everywhere (websites, OneNote) into one KitchenOwl, then go from "pick recipes"
to a shopping list, and from "what's in the kitchen" to "what can I cook", with as little friction as possible.

## Milestones
### v0.1 - Fork runs locally  (status: in progress)
- [x] Public GitHub fork created, upstream remote set up (push disabled)
- [x] Fork docs scaffolded (CLAUDE.md, ROADMAP.md, CHANGELOG.plus.md, README banner)
- [ ] `deploy/docker-compose.dev.yml` builds the fork from source and runs at localhost:8080
- [ ] Backend tests + ruff pass locally under `uv`
- [ ] Turn off upstream deploy workflows in the fork (Docker Hub / app store / docs need upstream secrets)

### v0.2 - Smarter recipe import  (status: planned)
- [ ] Reproduce the cuisinicity.com import failure; save the HTML as a test fixture
- [ ] Reproduce the badly formatted steps (need the source URL); fix how instructions are split/formatted
- [ ] Regression test suite for import using saved fixtures (no live network)
- [ ] Decide whether the fixes go upstream as PRs (recipe-scrapers or KitchenOwl)

### v0.3 - Live on GCP  (status: planned)
- [ ] GitHub Actions: build image, push to GHCR (VM can't build Flutter in 1 GB RAM)
- [ ] `deploy/docker-compose.prod.yml` + Caddyfile (auto HTTPS on your domain)
- [ ] e2-micro (us-central1/us-west1/us-east1), standard 30 GB disk, swap, unattended-upgrades
- [ ] Firewall 80/443 only; SSH through IAP; fail2ban on Caddy logs
- [ ] Check external-IPv4 billing for free-tier VMs before creating the VM
- [ ] Backup of `/data` (SQLite + uploads) to a free location; test a restore
- [ ] Create admin, then `DISABLE_ONBOARDING=true`

### v0.4 - Plan & shop  (status: planned)
- [ ] Review what upstream already does (adding recipes to the list, meal planner) before building
- [ ] Pick several recipes → one merged shopping list (combine quantities)
- [ ] "Can make / almost can make": rank recipes by missing ingredients

## Backlog / ideas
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
- 2026-12-20 - Cloned over HTTPS with a repo-local `gh` credential helper - the local SSH key isn't registered with this GitHub account.
