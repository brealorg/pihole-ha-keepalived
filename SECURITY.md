# Security policy

Do not open a public issue containing passwords, API credentials, private keys, internal hostnames, real network ranges, logs with client queries, or Pi-hole database exports.

For a suspected vulnerability in this repository, use GitHub's private security advisory feature after the repository is published. For vulnerabilities in an upstream component, follow that project's security policy.

Before every public update:

- inspect the complete diff;
- verify that only `.env.example` files are tracked;
- verify that `sync/secrets/`, Pi-hole runtime data, certificates, databases, logs, and backups are absent;
- run `./tools/validate.sh`;
- publish by immutable commit rather than copying files directly from a live host.
