#!/usr/bin/env bash
# Install (or update) the nightly backup on the VM. Safe to re-run.
# Run from the folder holding the files:  sudo bash setup-backup.sh <bucket-name>
set -euo pipefail

BUCKET=${1:?usage: sudo bash setup-backup.sh <bucket-name>}
APP_DIR=/opt/kitchenowlplus
SRC_DIR=$(cd "$(dirname "$0")" && pwd)
[ "$(id -u)" = 0 ] || { echo "run with sudo" >&2; exit 1; }

install -m 0755 "$SRC_DIR/backup.py" "$APP_DIR/backup.py"
echo "BACKUP_BUCKET=$BUCKET" > "$APP_DIR/backup.env"
install -m 0644 "$SRC_DIR/kitchenowl-backup.service" "$SRC_DIR/kitchenowl-backup.timer" /etc/systemd/system/
systemctl daemon-reload

echo "== First backup"
systemctl start kitchenowl-backup.service || { journalctl -u kitchenowl-backup.service -n 20 --no-pager; exit 1; }
journalctl -u kitchenowl-backup.service -n 5 --no-pager -o cat
# Only after a backup worked, so a broken setup is noticed now and not weeks later.
systemctl enable --now kitchenowl-backup.timer
systemctl list-timers kitchenowl-backup.timer --no-pager
