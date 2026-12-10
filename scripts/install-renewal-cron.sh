#!/usr/bin/env bash
set -Eeuo pipefail
[[ "${EUID}" -eq 0 ]] || { echo "Run as root." >&2; exit 1; }
APP_DIR="${APP_DIR:?Set APP_DIR, e.g. /opt/myapp}"
CONFIG_FILE="${CONFIG_FILE:-/etc/default/docker-ssl-renew}"
SCHEDULE="${SCHEDULE:-0 3,15 * * *}"
SCRIPT_SOURCE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/renew-cert.sh"
INSTALL_PATH="/usr/local/sbin/docker-ssl-renew.sh"
CRON_FILE="/etc/cron.d/docker-ssl-renew"
[[ -r "$CONFIG_FILE" ]] || { echo "Create and edit $CONFIG_FILE first." >&2; exit 1; }
command -v flock >/dev/null || { echo "flock is required (util-linux)." >&2; exit 1; }
install -m 0755 "$SCRIPT_SOURCE" "$INSTALL_PATH"
cat > "$CRON_FILE" <<EOF
SHELL=/bin/bash
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
${SCHEDULE} root flock -n /run/lock/docker-ssl-renew.lock env CONFIG_FILE=${CONFIG_FILE} ${INSTALL_PATH} >> /var/log/docker-ssl-renew.log 2>&1
EOF
chmod 0644 "$CRON_FILE"
if command -v systemctl >/dev/null 2>&1; then
    systemctl enable --now cron 2>/dev/null || systemctl enable --now crond 2>/dev/null || true
fi
echo "Installed $INSTALL_PATH and $CRON_FILE"
echo "Check scheduler logs after the next scheduled run: /var/log/docker-ssl-renew.log"
