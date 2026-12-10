# Docker SSL Automation Skill

Reusable Agent Skill and shell toolkit for provisioning and renewing Let's Encrypt TLS certificates for Docker Compose applications behind Nginx.

Based on a tested FleetScan deployment: ACME HTTP-01 webroot validation, certificate issuance, Nginx on ports 80/443, HTTP retained without forced redirect, successful `certbot renew --dry-run`, and observed scheduled cron execution. Examples use placeholders and contain no deployment domain, email, keys, or credentials.

## Contents
- `SKILL.md` — operational workflow and troubleshooting guidance.
- `scripts/` — Compose validation, safe renewal, and cron installation.
- `examples/` — Compose, Nginx, and renewal configuration examples.
- `tests/` — shell syntax checks.
- `.github/workflows/ci.yml` — GitHub Actions checks.

## Prerequisites
Linux, Docker Engine + Compose plugin, Nginx and Certbot Compose services, DNS pointing to the host, public inbound TCP 80/443, and root access for cron installation.

## Quick start
1. Read `SKILL.md` and merge the Compose example into your existing file; do not replace unrelated services or duplicate YAML keys.
2. Configure Nginx with `examples/nginx-http.conf` for initial issuance, then `examples/nginx-http-https.conf` after certificate issuance. Replace `DOMAIN` and `APP_UPSTREAM`.
3. Validate: `APP_DIR=/opt/myapp ./scripts/validate-compose.sh`.
4. Ensure the ACME challenge test file returns HTTP 200 from inside the Nginx container and from the host.
5. Issue: `docker compose run --rm certbot certonly --webroot -w /var/www/certbot -d app.example.com --email admin@example.com --agree-tos --no-eff-email`.
6. Copy `examples/renewal.env.example` to `/etc/default/docker-ssl-renew` and edit all paths and service names.
7. Install cron: `sudo APP_DIR=/opt/myapp CONFIG_FILE=/etc/default/docker-ssl-renew ./scripts/install-renewal-cron.sh`.
8. Test: `docker compose run --rm certbot renew --dry-run` and inspect `/var/log/docker-ssl-renew.log` after scheduled execution.

The renewal helper compares certificate fingerprints and only tests/reloads Nginx if the certificate changes.

## Safety
Never run `docker compose down -v` for routine SSL work. Back up Nginx configuration. Keep private keys and ACME account data out of Git. A 302 to an application login page may be an application response, not an SSL failure. Do not claim scheduled renewal works until a scheduler execution is observed.

## Tests
Run `./tests/test-shell-syntax.sh`. These syntax checks do not replace live ACME staging issuance or a renewal dry-run.

## License
MIT.