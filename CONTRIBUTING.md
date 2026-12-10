# Contributing

Thanks for helping improve Docker SSL Automation Skill.

Before opening a pull request:
1. Keep examples generic; never add real domains, email addresses, IPs, credentials, private keys, or account files.
2. Never introduce `docker compose down -v` into setup or repair workflows.
3. Preserve existing application and database services; merge Compose settings rather than replacing whole files.
4. Run `./tests/test-shell-syntax.sh`.
5. Explain operational impact for changes to renewal, cron, Nginx, or Certbot behavior.
6. Test meaningful changes against a disposable Compose environment and use Let's Encrypt staging where possible.

Include the problem, change, validation performed, and compatibility considerations in pull requests.
