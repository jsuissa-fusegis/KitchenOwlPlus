#!/usr/bin/env bash
# One-time (and safe to re-run) setup of the KitchenOwlPlus VM: Docker, firewall, app folder.
# Run on the VM from the folder holding the deploy files:  sudo bash setup-vm.sh
# Expects next to it: docker-compose.prod.yml, .env.prod.example, kitchenowl.env.prod.example
set -euo pipefail

APP_DIR=/opt/kitchenowlplus
SRC_DIR=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null
CODENAME=$(. /etc/os-release && echo "$VERSION_CODENAME")

[ "$(id -u)" = 0 ] || { echo "run with sudo" >&2; exit 1; }

echo "== Docker (from Docker's apt repo; reachable over IPv6)"
if ! command -v docker >/dev/null; then
  install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
  chmod a+r /etc/apt/keyrings/docker.asc
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $CODENAME stable" \
    > /etc/apt/sources.list.d/docker.list
  apt-get update -q
  DEBIAN_FRONTEND=noninteractive apt-get install -y -q \
    docker-ce docker-ce-cli containerd.io docker-compose-plugin
fi
systemctl enable --now docker

# unattended-upgrades only patches Ubuntu's own archives by default; add Docker's repo so
# security fixes to the engine land too (containers come back via restart: unless-stopped).
cat > /etc/apt/apt.conf.d/53unattended-upgrades-docker <<EOF
Unattended-Upgrade::Origins-Pattern { "origin=Docker,codename=$CODENAME"; };
EOF

echo "== Host firewall (defense in depth behind GCP's firewall)"
# The app runs with host networking, so uWSGI's :8080/:5000 listen on the VM's interfaces.
# GCP already drops all inbound except IAP SSH; ufw makes that hold even if a GCP rule is
# added by mistake later. Only SSH from Google's IAP range is allowed in.
DEBIAN_FRONTEND=noninteractive apt-get install -y -q ufw nano >/dev/null  # nano: Ubuntu minimal ships no editor
ufw default deny incoming >/dev/null
ufw default allow outgoing >/dev/null
ufw allow from 35.235.240.0/20 to any port 22 proto tcp comment 'IAP SSH' >/dev/null
ufw --force enable >/dev/null
ufw status verbose | sed -n '1,12p'

echo "== App folder $APP_DIR"
# 0755 so the runbook can `cd` here; the secrets (.env files 0600) and data/ (0700) stay private.
install -d -m 0755 "$APP_DIR"
install -d -m 0700 "$APP_DIR/data"
install -m 0644 "$SRC_DIR/docker-compose.prod.yml" "$APP_DIR/docker-compose.yml"
if [ ! -f "$APP_DIR/.env" ]; then
  install -m 0600 "$SRC_DIR/.env.prod.example" "$APP_DIR/.env"
  echo "   created .env from template: fill in DOCKERHUB_USER and TUNNEL_TOKEN"
fi
if [ ! -f "$APP_DIR/kitchenowl.env" ]; then
  install -m 0600 "$SRC_DIR/kitchenowl.env.prod.example" "$APP_DIR/kitchenowl.env"
  # Generated here so the secret never leaves the VM.
  sed -i "s/^JWT_SECRET_KEY=.*/JWT_SECRET_KEY=$(openssl rand -hex 32)/" "$APP_DIR/kitchenowl.env"
  echo "   created kitchenowl.env with a fresh JWT_SECRET_KEY"
fi

echo
echo "Next: sudo nano $APP_DIR/.env   (DOCKERHUB_USER, TUNNEL_TOKEN)"
echo "Then: cd $APP_DIR && sudo docker compose pull && sudo docker compose up -d"
