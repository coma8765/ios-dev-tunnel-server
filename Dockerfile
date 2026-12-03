FROM alpine:3.22@sha256:49340b346798875b5592e5d420241f2f9cfba5f47e62ebb1446a1b34734e898f
RUN apk add --no-cache strongswan iproute2 iptables iputils openssl python3 curl jq tcpdump
COPY entrypoint.sh /usr/local/bin/vpn-entrypoint
RUN chmod 755 /usr/local/bin/vpn-entrypoint
ENTRYPOINT ["/usr/local/bin/vpn-entrypoint"]

HEALTHCHECK --interval=10s --timeout=3s --start-period=20s CMD swanctl --list-conns | grep -q IKEv2
