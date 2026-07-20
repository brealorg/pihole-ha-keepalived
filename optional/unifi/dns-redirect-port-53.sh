#!/bin/sh

# When called by udm-boot, fork to background and exit immediately.
# This avoids udm-boot.service timing out while we wait for UniFi firewall rules.
if [ "$1" != "--apply" ]; then
  (
    sleep 120
    /data/on_boot.d/dns-redirect-port-53.sh --apply
  ) &
  exit 0
fi

logger "DNS enforcement script applying rules"


# ============================================================
# DNS enforcement for UDM Pro / UDM SE
#
# IPv4:
# - Redirect DNS port 53 from LAN, IoT, and WireGuard to the DNS VIP
# - Allow both Pi-hole servers to perform DNS lookups
# - Block DNS-over-TLS port 853 from LAN and IoT
#
# IPv6:
# - Allow internal IPv6 clients to query Pi-hole 1 and Pi-hole 2
# - Allow Pi-hole servers to perform outbound IPv6 DNS
# - Block all other IPv6 DNS port 53
# - Block IPv6 DNS-over-TLS port 853
#
# Networks:
# - LAN: 10.0.0.0/24
# - IoT: 10.20.0.0/24
# - IPv6 LAN prefix: fd00:53::/64
#
# Pi-hole:
# - Pi-hole 1: 10.0.0.10 / fd00:53::10
# - Pi-hole 2: 10.0.0.11 / fd00:53::11
# ============================================================

# -------------------------
# IPv4 networks
# -------------------------
LAN1_CIDR="10.0.0.0/24"
IOT_CIDR="10.20.0.0/24"
WG_CIDR="10.50.0.0/24"

# -------------------------
# IPv6 internal prefix
# -------------------------
LAN_V6="fd00:53::/64"
IOT_V6="fd00:53:20::/64"

# -------------------------
# Pi-hole IPv4
# -------------------------
PIHOLE1_V4="10.0.0.10"
PIHOLE2_V4="10.0.0.11"
DNS_VIP_V4="10.0.0.53"

# -------------------------
# Pi-hole IPv6
# -------------------------
PIHOLE1_V6="fd00:53::10"
PIHOLE2_V6="fd00:53::11"
DNS_VIP_V6="fd00:53::53"

# ============================================================
# IPv4 NAT: DNS redirect
# ============================================================

iptables -t nat -N DNS_REDIRECT 2>/dev/null
iptables -t nat -F DNS_REDIRECT

# Put our chain at the top of PREROUTING
iptables -t nat -D PREROUTING -j DNS_REDIRECT 2>/dev/null
iptables -t nat -I PREROUTING 1 -j DNS_REDIRECT

# Do not redirect DNS traffic from the Pi-hole servers themselves
iptables -t nat -A DNS_REDIRECT -s "$PIHOLE1_V4" -j RETURN
iptables -t nat -A DNS_REDIRECT -s "$PIHOLE2_V4" -j RETURN

# Redirect IPv4 DNS from LAN to the DNS VIP
iptables -t nat -A DNS_REDIRECT -s "$LAN1_CIDR" -p udp --dport 53 -j DNAT --to-destination "$DNS_VIP_V4"
iptables -t nat -A DNS_REDIRECT -s "$LAN1_CIDR" -p tcp --dport 53 -j DNAT --to-destination "$DNS_VIP_V4"

# Redirect IPv4 DNS from IoT and WireGuard to the DNS VIP
iptables -t nat -A DNS_REDIRECT -s "$IOT_CIDR" -p udp --dport 53 -j DNAT --to-destination "$DNS_VIP_V4"
iptables -t nat -A DNS_REDIRECT -s "$IOT_CIDR" -p tcp --dport 53 -j DNAT --to-destination "$DNS_VIP_V4"
iptables -t nat -A DNS_REDIRECT -s "$WG_CIDR" -p udp --dport 53 -j DNAT --to-destination "$DNS_VIP_V4"
iptables -t nat -A DNS_REDIRECT -s "$WG_CIDR" -p tcp --dport 53 -j DNAT --to-destination "$DNS_VIP_V4"

# ============================================================
# IPv4 NAT: masquerade redirected DNS
# ============================================================

iptables -t nat -N DNS_MASQ 2>/dev/null
iptables -t nat -F DNS_MASQ

# Put our chain at the top of POSTROUTING
iptables -t nat -D POSTROUTING -j DNS_MASQ 2>/dev/null
iptables -t nat -I POSTROUTING 1 -j DNS_MASQ

# Masquerade DNS from LAN
iptables -t nat -A DNS_MASQ -s "$LAN1_CIDR" -p udp --dport 53 -j MASQUERADE
iptables -t nat -A DNS_MASQ -s "$LAN1_CIDR" -p tcp --dport 53 -j MASQUERADE

# Masquerade DNS from IoT
iptables -t nat -A DNS_MASQ -s "$IOT_CIDR" -p udp --dport 53 -j MASQUERADE
iptables -t nat -A DNS_MASQ -s "$IOT_CIDR" -p tcp --dport 53 -j MASQUERADE
iptables -t nat -A DNS_MASQ -s "$WG_CIDR" -p udp --dport 53 -j MASQUERADE
iptables -t nat -A DNS_MASQ -s "$WG_CIDR" -p tcp --dport 53 -j MASQUERADE

# ============================================================
# IPv4 filter: allow DNS to Pi-hole and block DoT
# ============================================================

iptables -N DNS_V4_FILTER 2>/dev/null
iptables -F DNS_V4_FILTER

# Put our IPv4 filter chain at the top of FORWARD
iptables -D FORWARD -j DNS_V4_FILTER 2>/dev/null
iptables -I FORWARD 1 -j DNS_V4_FILTER

# Allow LAN DNS to both Pi-hole servers
iptables -A DNS_V4_FILTER -s "$LAN1_CIDR" -d "$DNS_VIP_V4" -p udp --dport 53 -j ACCEPT
iptables -A DNS_V4_FILTER -s "$LAN1_CIDR" -d "$DNS_VIP_V4" -p tcp --dport 53 -j ACCEPT
iptables -A DNS_V4_FILTER -s "$LAN1_CIDR" -d "$PIHOLE1_V4" -p udp --dport 53 -j ACCEPT
iptables -A DNS_V4_FILTER -s "$LAN1_CIDR" -d "$PIHOLE1_V4" -p tcp --dport 53 -j ACCEPT
iptables -A DNS_V4_FILTER -s "$LAN1_CIDR" -d "$PIHOLE2_V4" -p udp --dport 53 -j ACCEPT
iptables -A DNS_V4_FILTER -s "$LAN1_CIDR" -d "$PIHOLE2_V4" -p tcp --dport 53 -j ACCEPT

# Allow IoT DNS to both Pi-hole servers
iptables -A DNS_V4_FILTER -s "$IOT_CIDR" -d "$DNS_VIP_V4" -p udp --dport 53 -j ACCEPT
iptables -A DNS_V4_FILTER -s "$IOT_CIDR" -d "$DNS_VIP_V4" -p tcp --dport 53 -j ACCEPT
iptables -A DNS_V4_FILTER -s "$WG_CIDR" -d "$DNS_VIP_V4" -p udp --dport 53 -j ACCEPT
iptables -A DNS_V4_FILTER -s "$WG_CIDR" -d "$DNS_VIP_V4" -p tcp --dport 53 -j ACCEPT
iptables -A DNS_V4_FILTER -s "$IOT_CIDR" -d "$PIHOLE1_V4" -p udp --dport 53 -j ACCEPT
iptables -A DNS_V4_FILTER -s "$IOT_CIDR" -d "$PIHOLE1_V4" -p tcp --dport 53 -j ACCEPT
iptables -A DNS_V4_FILTER -s "$IOT_CIDR" -d "$PIHOLE2_V4" -p udp --dport 53 -j ACCEPT
iptables -A DNS_V4_FILTER -s "$IOT_CIDR" -d "$PIHOLE2_V4" -p tcp --dport 53 -j ACCEPT

# Allow Pi-hole servers to perform outbound IPv4 DNS
iptables -A DNS_V4_FILTER -s "$PIHOLE1_V4" -p udp --dport 53 -j ACCEPT
iptables -A DNS_V4_FILTER -s "$PIHOLE1_V4" -p tcp --dport 53 -j ACCEPT
iptables -A DNS_V4_FILTER -s "$PIHOLE2_V4" -p udp --dport 53 -j ACCEPT
iptables -A DNS_V4_FILTER -s "$PIHOLE2_V4" -p tcp --dport 53 -j ACCEPT

# Block DNS-over-TLS from LAN and IoT
iptables -A DNS_V4_FILTER -s "$LAN1_CIDR" -p tcp --dport 853 -j REJECT
iptables -A DNS_V4_FILTER -s "$LAN1_CIDR" -p udp --dport 853 -j REJECT
iptables -A DNS_V4_FILTER -s "$IOT_CIDR" -p tcp --dport 853 -j REJECT
iptables -A DNS_V4_FILTER -s "$IOT_CIDR" -p udp --dport 853 -j REJECT
iptables -A DNS_V4_FILTER -s "$WG_CIDR" -p tcp --dport 853 -j REJECT
iptables -A DNS_V4_FILTER -s "$WG_CIDR" -p udp --dport 853 -j REJECT

# Return all other IPv4 traffic back to normal UniFi rules
iptables -A DNS_V4_FILTER -j RETURN

# ============================================================
# IPv6 filter: allow DNS only to Pi-hole, block external DNS
# ============================================================

ip6tables -N DNS_V6_ENFORCE 2>/dev/null
ip6tables -F DNS_V6_ENFORCE

# Put our IPv6 enforcement chain at the top of FORWARD
ip6tables -D FORWARD -j DNS_V6_ENFORCE 2>/dev/null
ip6tables -I FORWARD 1 -j DNS_V6_ENFORCE

# Allow internal IPv6 clients to query Pi-hole 1
ip6tables -A DNS_V6_ENFORCE -s "$LAN_V6" -d "$DNS_VIP_V6" -p udp --dport 53 -j ACCEPT
ip6tables -A DNS_V6_ENFORCE -s "$LAN_V6" -d "$DNS_VIP_V6" -p tcp --dport 53 -j ACCEPT

# Allow IoT IPv6 clients to query the DNS VIP
ip6tables -A DNS_V6_ENFORCE -s "$IOT_V6" -d "$DNS_VIP_V6" -p udp --dport 53 -j ACCEPT
ip6tables -A DNS_V6_ENFORCE -s "$IOT_V6" -d "$DNS_VIP_V6" -p tcp --dport 53 -j ACCEPT
ip6tables -A DNS_V6_ENFORCE -s "$LAN_V6" -d "$PIHOLE1_V6" -p udp --dport 53 -j ACCEPT
ip6tables -A DNS_V6_ENFORCE -s "$LAN_V6" -d "$PIHOLE1_V6" -p tcp --dport 53 -j ACCEPT

# Allow internal IPv6 clients to query Pi-hole 2
ip6tables -A DNS_V6_ENFORCE -s "$LAN_V6" -d "$PIHOLE2_V6" -p udp --dport 53 -j ACCEPT
ip6tables -A DNS_V6_ENFORCE -s "$LAN_V6" -d "$PIHOLE2_V6" -p tcp --dport 53 -j ACCEPT

# Allow Pi-hole 1 outbound IPv6 DNS
ip6tables -A DNS_V6_ENFORCE -s "$PIHOLE1_V6" -p udp --dport 53 -j ACCEPT
ip6tables -A DNS_V6_ENFORCE -s "$PIHOLE1_V6" -p tcp --dport 53 -j ACCEPT

# Allow Pi-hole 2 outbound IPv6 DNS
ip6tables -A DNS_V6_ENFORCE -s "$PIHOLE2_V6" -p udp --dport 53 -j ACCEPT
ip6tables -A DNS_V6_ENFORCE -s "$PIHOLE2_V6" -p tcp --dport 53 -j ACCEPT

# Block all other IPv6 DNS on port 53
ip6tables -A DNS_V6_ENFORCE -p udp --dport 53 -j REJECT
ip6tables -A DNS_V6_ENFORCE -p tcp --dport 53 -j REJECT

# Block DNS-over-TLS IPv6
ip6tables -A DNS_V6_ENFORCE -p tcp --dport 853 -j REJECT
ip6tables -A DNS_V6_ENFORCE -p udp --dport 853 -j REJECT

# Return all other IPv6 traffic back to normal UniFi rules
ip6tables -A DNS_V6_ENFORCE -j RETURN

logger "DNS enforcement script finished applying rules"

exit 0
