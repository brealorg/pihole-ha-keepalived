# Pi-hole HA with Keepalived

A sanitized, reusable example of a two-node Pi-hole setup with IPv4 and IPv6 virtual IP addresses, recursive Unbound, selective Pi-hole configuration synchronization, and external DNS monitoring.

This repository is an example architecture, not a drop-in copy of a private network. Every address and prefix below is sample data and must be replaced before deployment.

## Architecture

```mermaid
flowchart TD
    C["DNS clients"] --> V["DNS VIPs"]
    V --> P["Primary: native Pi-hole + Unbound"]
    V --> S["Secondary: Docker Pi-hole + Unbound"]
    N["Nebula Sync"] --> P
    N --> S
    M["Prometheus + Blackbox"] --> V
    M --> P
    M --> S
```

Keepalived runs on both DNS hosts. Both instances start in `BACKUP` state and use `nopreempt`, so a recovered higher-priority node does not immediately steal the VIP back. The health scripts only inspect local services, container health, and listening sockets; they do not generate DNS queries every two seconds.

## Included components

| Path | Purpose |
| --- | --- |
| `primary/` | Keepalived and Unbound examples for a native Pi-hole host |
| `secondary/` | Docker Compose, Keepalived, and recursive Unbound override for the replica |
| `sync/` | Selective Pi-hole v6 synchronization using Nebula Sync and Docker secrets |
| `monitoring/` | Prometheus rules and Blackbox Exporter DNS probes |
| `optional/unifi/` | Optional UDM port 53 redirection and DNS enforcement example |
| `tools/validate.sh` | Local static validation without touching a live deployment |

## Example address plan

| Role | IPv4 | IPv6 |
| --- | --- | --- |
| Primary | `10.0.0.10` | `fd00:53::10` |
| Secondary | `10.0.0.11` | `fd00:53::11` |
| DNS VIP | `10.0.0.53` | `fd00:53::53` |

Replace these addresses, the interface name, network prefixes, timezone, and VRRP router IDs before installation. Use a locally generated ULA prefix for a real IPv6 deployment.

## Design choices

- Both DNS nodes answer directly and through the VIP.
- Keepalived checks local health every two seconds, with three failures required before lowering priority.
- `nopreempt` avoids an unnecessary second transition when a failed preferred node returns.
- The secondary overrides the image's default Cloudflare forwarding file with an empty `forward-records.conf`, leaving Unbound in recursive mode.
- Pi-hole's Docker health check and the Unbound image health check are reused instead of issuing DNS queries from Keepalived.
- Monitoring probes run at one- to ten-minute intervals and cover UDP, TCP, filtering, DNSSEC failure handling, direct nodes, and VIPs.
- Nebula Sync uses files under `sync/secrets/`; credentials are never committed.

## Before deployment

1. Read [Deployment](docs/DEPLOYMENT.md) and replace every sample address.
2. Copy `secondary/.env.example` to `secondary/.env` and set a strong local password.
3. Create the Nebula Sync secret files described in [Deployment](docs/DEPLOYMENT.md).
4. Run `./tools/validate.sh`.
5. Test failover using [Validation](docs/VALIDATION.md) before changing client DNS or enabling the optional router script.

## Important limitations

- This does not replicate Pi-hole query history or databases.
- Prometheus evaluates the included alert rules, but notification delivery requires a separately configured Alertmanager or another integration.
- The optional UniFi script changes router firewall and NAT rules. Review it against the current UDM ruleset and keep console access available before enabling it.
- The example assumes the two DNS nodes share the client LAN at layer 2 and can exchange unicast VRRP traffic (IP protocol 112).

## Upstream projects

- [Pi-hole Docker](https://github.com/pi-hole/docker-pi-hole)
- [Keepalived](https://www.keepalived.org/)
- [Unbound](https://nlnetlabs.nl/projects/unbound/about/)
- [Unbound Docker for Raspberry Pi](https://github.com/MatthewVance/unbound-docker-rpi)
- [Nebula Sync](https://github.com/lovelaze/nebula-sync)
- [Prometheus](https://github.com/prometheus/prometheus)
- [Blackbox Exporter](https://github.com/prometheus/blackbox_exporter)

This project is independent and is not affiliated with Pi-hole LLC or the upstream projects.

## License

Licensed under the [MIT License](LICENSE).
