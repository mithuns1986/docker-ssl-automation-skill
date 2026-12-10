#!/usr/bin/env bash
set -Eeuo pipefail
CONFIG_FILE="${CONFIG_FILE:-/etc/default/docker-ssl-renew}"
[[ -r "$CONFIG_FILE" ]] || { echo "Cannot read config: $CONFIG_FILE" >&2; exit 1; }
# shellcheck disable=SC1090
source "$CONFIG_FILE"
: "${APP_DIR:?Set APP_DIR in $CONFIG_FILE}"
: "${COMPOSE_FILE:=compose.yaml}"
: "${CERTBOT_SERVICE:=certbot}"
: "${NGINX_SERVICE:=nginx}"
: "${CERT_FULLCHAIN:?Set CERT_FULLCHAIN in $CONFIG_FILE}"
cd "$APP_DIR"
[[ -s "$CERT_FULLCHAIN" ]] || { echo "Certificate not found: $CERT_FULLCHAIN" >&2; exit 1; }
command -v openssl >/dev/null
before="$(openssl x509 -in "$CERT_FULLCHAIN" -noout -fingerprint -sha256)"
docker compose -f "$COMPOSE_FILE" run --rm "$CERTBOT_SERVICE" renew --quiet
after="$(openssl x509 -in "$CERT_FULLCHAIN" -noout -fingerprint -sha256)"
if [[ "$before" != "$after" ]]; then
    echo "Certificate changed; validating and reloading Nginx."
    docker compose -f "$COMPOSE_FILE" exec -T "$NGINX_SERVICE" nginx -t
    docker compose -f "$COMPOSE_FILE" exec -T "$NGINX_SERVICE" nginx -s reload
else
    echo "No certificate renewal was needed; Nginx reload skipped."
fi
