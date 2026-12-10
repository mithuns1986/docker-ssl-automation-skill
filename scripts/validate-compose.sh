#!/usr/bin/env bash
set -Eeuo pipefail
APP_DIR="${APP_DIR:-}"
COMPOSE_FILE="${COMPOSE_FILE:-compose.yaml}"
NGINX_SERVICE="${NGINX_SERVICE:-nginx}"
CERTBOT_SERVICE="${CERTBOT_SERVICE:-certbot}"
[[ -n "$APP_DIR" ]] || { echo "Set APP_DIR, e.g. APP_DIR=/opt/myapp" >&2; exit 2; }
cd "$APP_DIR"
[[ -f "$COMPOSE_FILE" ]] || { echo "Compose file not found: $APP_DIR/$COMPOSE_FILE" >&2; exit 1; }
docker compose -f "$COMPOSE_FILE" config -q
docker compose -f "$COMPOSE_FILE" config --format json | python3 -c '
import json, sys
cfg=json.load(sys.stdin); services=cfg.get("services", {})
nginx_name, certbot_name=sys.argv[1:3]
if nginx_name not in services: raise SystemExit(f"Missing Compose service: {nginx_name}")
if certbot_name not in services: raise SystemExit(f"Missing Compose service: {certbot_name}")
ports=services[nginx_name].get("ports", [])
def has_port(n): return any(isinstance(p, dict) and str(p.get("target")) == str(n) and str(p.get("published")) == str(n) for p in ports)
for n in (80, 443):
    if not has_port(n): raise SystemExit(f"{nginx_name} must publish {n}:{n}")
print("Compose is valid; required services and published ports are present.")
' "$NGINX_SERVICE" "$CERTBOT_SERVICE"
