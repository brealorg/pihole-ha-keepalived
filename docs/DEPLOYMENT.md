# Deployment

The files are intentionally explicit examples. Customize them locally; do not commit real passwords, API credentials, internal hostnames, or private topology details.

## 1. Choose the address plan

Replace every occurrence of the example addresses and prefixes across the repository:

```sh
rg -n '10\.0\.0\.|10\.20\.0\.|10\.50\.0\.|fd00:53' .
```

Also replace `eth0` if the DNS hosts use another interface. Give this VRRP pair router IDs that do not collide with other VRRP instances on the same network.

Allow unicast traffic between the two nodes and IP protocol 112 in both directions. Confirm that the VIPs are unused before starting Keepalived.

## 2. Primary node

The primary example assumes native systemd services named `pihole-FTL` and `unbound`.

- Install `primary/check-pihole-stack` as `/usr/local/sbin/check-pihole-stack`, owned by root and mode `0755`.
- Install `primary/keepalived.conf` as `/etc/keepalived/keepalived.conf`, owned by root and mode `0644`.
- Adapt `primary/unbound/pi-hole.conf` to the Unbound include path used by the operating system.
- Validate the Unbound and Keepalived configuration with the distribution's native tools before restarting either service.

The health script requires TCP and UDP listeners on ports 53 and 5335. Adjust it if the local resolver layout differs.

## 3. Secondary node

The replica runs Pi-hole and Unbound in Docker while Keepalived runs on the host.

```sh
cd secondary
cp .env.example .env
chmod 600 .env
docker compose config
docker compose up -d
```

Set a real `PIHOLE_WEB_PASSWORD` and timezone in `.env`. The empty `unbound/forward-records.conf` replaces the image's default forwarding configuration so the image performs recursive resolution on its internal port 53. The separate custom `unbound.conf` from the source capture was deliberately omitted because the Compose file did not mount it and it specified port 5335, while Pi-hole correctly targets `unbound#53` inside the Docker network.

Install `secondary/check-pihole-stack` and `secondary/keepalived.conf` on the host using the same ownership and modes as the primary equivalents. The check expects containers named `pihole` and `unbound`, both running and healthy.

## 4. Nebula Sync

Create two untracked files:

```text
sync/secrets/primary
sync/secrets/replicas
```

Each file uses Nebula Sync's `URL|password` format. The replica file accepts a comma-separated list. Example values are deliberately not included because these files contain live credentials.

The container runs as UID 1001 by default. Make the secret files readable by that UID without making them world-readable, then start the service from `sync/` with Docker Compose.

This example performs a selective sync rather than a full Teleporter import. Review every enabled `SYNC_*` key before using it with an existing replica.

## 5. Monitoring

Edit the target addresses in `monitoring/prometheus.yml`, then run:

```sh
cd monitoring
docker compose config
docker compose up -d
```

The exporter listens only on `127.0.0.1:9115`, and Prometheus reaches it through host networking. The included alert rules are evaluated locally. Add an `alerting:` section and an Alertmanager deployment only if notification delivery is required.

The filtering probes expect Pi-hole's blocked A response to contain `0.0.0.0`. Change the regex or expected return code if the chosen blocking mode returns `NXDOMAIN`, `NODATA`, or another value.

## 6. Optional UniFi enforcement

The script under `optional/unifi/` is deployment-specific and intentionally not part of the base install. It redirects client port 53 traffic to the VIP, applies same-subnet masquerading so replies return through the router, and blocks port 853 for the listed client networks.

Review every CIDR and address, confirm compatibility with the current UniFi OS firewall implementation, and test recovery access before enabling it through `udm-boot`.
