# KitchenOwlPlus on GCP (fork-only runbook)

One household, $0/month: GCP free-tier e2-micro + Cloudflare free plan.

```
browser ──HTTPS──> Cloudflare ──tunnel (outbound from VM, IPv6)──> cloudflared ─> kitchenowl :8080
                                                                    (both containers, host network)
```

## What's set up (and why)
| Piece | Setting | Why |
|---|---|---|
| VM | `instance-20261223-051617`, e2-micro, us-central1-c, 30 GB standard disk, Ubuntu 24.04 minimal | Free tier |
| Network | **No external IPv4**; Standard-tier external IPv6 | An in-use IPv4 costs ~$3.65/month; IPv6 is free |
| Inbound | Nothing. GCP firewall only allows tcp:22 from IAP (35.235.240.0/20); ufw mirrors that | The tunnel dials out, so no open ports, no Caddy/fail2ban |
| SSH | IAP + OS Login | No public SSH port, no SSH keys in metadata |
| Hardening | Secure Boot, unattended-upgrades (auto-reboot 10:00 UTC), 2 GB swap | |
| Removed on purpose | Ops Agent (~130 MB RAM, billable metrics), daily snapshot schedule (not free) | |
| Images | Docker Hub `<user>/kitchenowlplus` built by `.github/workflows/plus-image.yml` | ghcr.io has no IPv6; the VM can't build Flutter |
| Domain | `kitchenowlplus.digitalsandbar.com` (Cloudflare DNS + tunnel `kitchenowlplus`) | |

**Known limit:** the VM can't reach IPv4-only websites, so URL import fails for those recipe
sites (e.g. NYT Cooking, Smitten Kitchen). Use the bookmarklet or **Paste recipe** instead.

**Cost rule:** never add anything billable on GCP (static IPs, snapshots, NAT, Ops Agent, Premium
tier, ...) without an explicit OK. Check Billing → Reports now and then.

## SSH
```bash
# once per WSL session, if your key has a passphrase (lets tools reuse it):
ssh-agent -a ~/.ssh/agent.sock > /dev/null; SSH_AUTH_SOCK=~/.ssh/agent.sock ssh-add ~/.ssh/google_compute_engine
gcloud compute ssh instance-20261223-051617 --zone us-central1-c --tunnel-through-iap
```

## First install
From the repo root in WSL:
```bash
gcloud compute scp --zone us-central1-c --tunnel-through-iap \
  deploy/docker-compose.prod.yml deploy/.env.prod.example deploy/kitchenowl.env.prod.example \
  deploy/gcp/setup-vm.sh instance-20261223-051617:~/
```
On the VM:
```bash
sudo bash ~/setup-vm.sh                # Docker, ufw, /opt/kitchenowlplus, JWT secret
sudo nano /opt/kitchenowlplus/.env     # DOCKERHUB_USER, TUNNEL_TOKEN (from Cloudflare)
cd /opt/kitchenowlplus && sudo docker compose pull && sudo docker compose up -d
sudo docker compose ps                 # kitchenowl should turn "healthy" within ~1 min
```
Then open https://kitchenowlplus.digitalsandbar.com, create the admin account, and close onboarding:
```bash
sudo sed -i 's/^DISABLE_ONBOARDING=.*/DISABLE_ONBOARDING=true/' /opt/kitchenowlplus/kitchenowl.env
cd /opt/kitchenowlplus && sudo docker compose up -d
```

## Update to a new version
Tag a fork release (`git tag v0.9.1-plus.1 && git push origin v0.9.1-plus.1`), wait for the
"Plus image" workflow, then on the VM:
```bash
cd /opt/kitchenowlplus
sudo sed -i 's/^KITCHENOWL_TAG=.*/KITCHENOWL_TAG=v0.9.1-plus.1/' .env
sudo docker compose pull && sudo docker compose up -d && sudo docker image prune -f
```
Database migrations run automatically on start. Roll back by setting the previous tag (only if
the new version added no migrations; otherwise restore a backup).

## Troubleshooting
- Logs: `sudo docker compose logs --tail 100 kitchenowl` (or `cloudflared`)
- Tunnel status: Cloudflare Zero Trust → Networks → Tunnels (should say *Healthy*)
- Memory: `free -h`; the app is capped at 640 MB, swap absorbs spikes
