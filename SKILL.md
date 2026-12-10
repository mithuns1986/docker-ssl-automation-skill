---
name: docker-ssl-automation
description: Provision, validate, troubleshoot, and renew Let's Encrypt TLS certificates for Docker Compose applications behind Nginx using Certbot webroot challenges. Use when setting up HTTP/HTTPS, fixing ACME validation, configuring Compose mounts and ports, or automating certificate renewal.
---

# Docker SSL Automation Skill

Use this skill to configure and operate Let's Encrypt certificates for applications running in Docker Compose behind Nginx.

## Goals and operating principles

- Preserve application containers, persistent volumes, and database data.
- Keep HTTP and HTTPS behavior explicit. Do not add an HTTP-to-HTTPS redirect unless the operator asks for it.
- Use the ACME webroot challenge so Nginx can serve validation files without stopping the application.
- Back up existing Nginx configuration before changing it.
- Validate Compose and Nginx configuration before applying changes.
- Never run `docker compose down -v` as part of SSL setup or repair.
- Never publish private keys, account credentials, `.env` files, or real email addresses in examples.
- Do not claim renewal automation is working until the cron/systemd timer is installed and an execution is observed.

## Required inputs

Collect or identify:

- Application directory containing `compose.yaml` or `compose.yml`.
- Fully qualified domain name.
- ACME registration email.
- Compose service names for Nginx and Certbot.
- Application upstream address reachable from Nginx (for example `web:8080`).
- Whether HTTP should remain available or redirect to HTTPS.
- Whether ports 80 and 443 are reachable from the public internet.

Ask one focused question if an essential input is missing. Do not infer a domain, email, service name, or upstream.

## Expected Compose wiring

The Nginx service must publish TCP 80 and 443 and mount the challenge/certificate directories read-only:

```yaml
services:
  nginx:
    ports:
      - "80:80"
      - "443:443"
    volumes:
      - ./nginx/conf.d:/etc/nginx/conf.d:ro
      - ./certbot/conf:/etc/letsencrypt:ro
      - ./certbot/www:/var/www/certbot:ro

  certbot:
    image: certbot/certbot:latest
    volumes:
      - ./certbot/conf:/etc/letsencrypt
      - ./certbot/www:/var/www/certbot
```

Merge these settings into existing services. Never create duplicate YAML keys such as multiple `ports:` or `volumes:` sections.

## Setup workflow

1. Inspect the existing Compose file, Nginx configuration, service names, volumes, and port mappings.
2. Run `docker compose config -q` before editing.
3. Confirm the domain's DNS A/AAAA records point to the intended server. Confirm public inbound TCP 80 and 443 are allowed.
4. Create the Certbot webroot directory and a harmless test file:
   `certbot/www/.well-known/acme-challenge/health-check.txt`.
5. Add an HTTP server block with a dedicated ACME location:
   ```nginx
   location ^~ /.well-known/acme-challenge/ {
       root /var/www/certbot;
       default_type text/plain;
       try_files $uri =404;
   }
   ```
   Place it in the correct server block. Keep the app proxy in `location /`.
6. Start/reload only the required Nginx service. Do not restart or rebuild the database/application unless required.
7. Test from inside the Nginx container and from the host:
   - `docker compose exec nginx wget -S -O- http://127.0.0.1/.well-known/acme-challenge/health-check.txt`
   - `curl --noproxy '*' -i http://127.0.0.1/.well-known/acme-challenge/health-check.txt`
   - `curl --noproxy '*' -i -H "Host: DOMAIN" http://127.0.0.1/.well-known/acme-challenge/health-check.txt`
   The expected response is HTTP 200 with the test file body.
8. Request the certificate with Certbot webroot:
   ```bash
   docker compose run --rm certbot certonly \
     --webroot -w /var/www/certbot \
     -d DOMAIN --email EMAIL --agree-tos --no-eff-email
   ```
9. Configure the HTTPS server block using `/etc/letsencrypt/live/DOMAIN/fullchain.pem` and `privkey.pem`, TLS 1.2/1.3, and the correct upstream.
10. Preserve HTTP behavior as requested. For HTTP and HTTPS without redirect, maintain separate `listen 80` and `listen 443 ssl` server blocks, both proxying to the application.
11. Run `docker compose exec nginx nginx -t` before reload.
12. Verify the certificate, HTTP response, HTTPS response, and application login page. A `302` to an application login route may be expected and is not an SSL failure.

## Troubleshooting ACME challenge failures

If the test file exists on the host but Certbot health checks fail:

1. Check the file inside the Nginx container.
2. Run `nginx -T` and confirm the active server block includes the ACME location.
3. Test the URL from inside the container.
4. Test the host URL with `curl --noproxy '*'` to bypass proxy environment settings.
5. Check `docker compose port nginx 80`, `ss -ltnp`, and `docker ps`.
6. Inspect Nginx logs.

Interpretation:

- Container 200 + host 302: host request may be routed through a proxy or a different listener.
- Container 302: active Nginx routing is sending the ACME request to the app.
- 404: check webroot path and volume mount.
- Connection refused: check published ports, firewall, and listener.

Do not repeatedly rewrite Nginx configuration before identifying which layer fails.

## Renewal automation

Use a scheduled renewal check at least twice daily (Certbot itself renews only when renewal is due). The renewal helper should:

- Run from the directory containing the Compose file.
- Use `docker compose run --rm CERTBOT_SERVICE renew --quiet`.
- Compare the certificate fingerprint before and after renewal.
- Run `nginx -t` and reload Nginx only if the certificate actually changed.
- Log stdout/stderr.
- Use `flock` to prevent overlapping runs.
- Run under a reliable scheduler such as cron or a systemd timer.

Example cron entry (adjust schedule and paths):

```cron
SHELL=/bin/bash
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
0 3,15 * * * root flock -n /run/lock/docker-ssl-renew.lock /usr/local/sbin/docker-ssl-renew.sh >> /var/log/docker-ssl-renew.log 2>&1
```

## Validation checklist

- [ ] Compose config parses.
- [ ] Nginx publishes 80 and 443.
- [ ] Nginx and Certbot share the correct webroot and certificate storage.
- [ ] ACME test file returns 200 from inside container and host.
- [ ] DNS and public TCP 80 validation work.
- [ ] Certificate and private key exist.
- [ ] Nginx config test passes.
- [ ] HTTPS handshake succeeds and certificate SAN matches the domain.
- [ ] HTTP behavior matches the operator's explicit requirement.
- [ ] Renewal dry-run succeeds.
- [ ] Scheduler is enabled and a scheduled execution is observed.
- [ ] Persistent data and application services remain intact.

## Safety

Never print or commit private keys. Never expose real ACME account credentials. Never delete certificate directories or Docker volumes as a generic troubleshooting step. Before destructive changes, explain the impact and request explicit approval.
