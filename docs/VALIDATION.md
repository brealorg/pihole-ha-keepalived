# Validation

Run the static checks first:

```sh
./tools/validate.sh
```

Then validate the live deployment in small, reversible stages.

## Baseline

- Both nodes answer direct IPv4 DNS over UDP and TCP.
- Both nodes report healthy local resolver stacks.
- The expected node owns both VIPs.
- IPv4 and IPv6 queries through the VIP succeed.
- A DNSSEC-valid domain returns an authenticated answer.
- `dnssec-failed.org` returns the expected failure response.
- The configured blocking test matches the chosen Pi-hole blocking mode.

## Primary failure

1. Stop only the primary Pi-hole service or otherwise make its local health check fail.
2. Observe the primary Keepalived instance lower its effective priority.
3. Confirm the secondary owns both VIPs.
4. Repeat UDP and TCP queries through both VIPs.
5. Confirm the original primary no longer advertises itself as healthy.

## Recovery with `nopreempt`

1. Restore the primary stack.
2. Confirm it becomes healthy without immediately reclaiming the VIPs.
3. Confirm DNS continues through the secondary without a second transition.

## Secondary failure and preferred-node return

Repeat the process with the secondary as current VIP owner. When an intentional maintenance window is available, restart Keepalived on the current owner to return VIP ownership to the preferred node.

## Physical-link test

After service-level tests pass, disconnect one DNS node's network link. Confirm client resolution continues through the surviving owner and that monitoring identifies the failed direct node separately from the VIP.

## Router enforcement

Enable the optional router rules only after direct and VIP failover tests pass. Test a client that requests an external resolver on port 53 and confirm the query arrives at the VIP. Verify that intended port 853 blocking works and that unrelated forwarded traffic is unaffected.
