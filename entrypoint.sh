#!/bin/sh
# One IKEv2 daemon; its farp plugin provides ARP replies for negotiated client IPs.
set -eu
: "${VPN_INTERFACE:?Set the Linux interface shared with LAN peers}"
VPN_CLIENT_SUBNET=${VPN_CLIENT_SUBNET:-10.77.77.0/24}
export VPN_CLIENT_SUBNET
python3 - <<'PY'
import ipaddress,os,re
if not re.fullmatch(r'[a-zA-Z0-9_.:-]{1,15}',os.environ['VPN_INTERFACE']):raise SystemExit('Invalid interface name')
ipaddress.IPv4Network(os.environ['VPN_CLIENT_SUBNET'])
PY
ip link show dev "$VPN_INTERFACE" >/dev/null
[ "$(cat /proc/sys/net/ipv4/ip_forward)" = 1 ] || {
 echo 'Enable IPv4 forwarding in the dedicated Linux host/VM first.' >&2; exit 1;
}
# Permit only traffic selected by an IPsec policy, even on a Docker host whose
# FORWARD policy is DROP. Do not flush or replace existing host firewall rules.
in_added=0
out_added=0
link_owned=0
charon_pid=''
forward_rule() {
 direction=$1; operation=$2
 if [ "$direction" = in ]; then match=-s; else match=-d; fi
 iptables "$operation" FORWARD "$match" "$VPN_CLIENT_SUBNET" -m policy --dir "$direction" --pol ipsec -m comment --comment xcode-vpn-unified -j ACCEPT
}
cleanup() {
 trap - EXIT INT TERM
 if [ -n "$charon_pid" ]; then kill "$charon_pid" 2>/dev/null || true; wait "$charon_pid" 2>/dev/null || true; fi
 if [ "$link_owned" = 1 ]; then ip link del dev vpnu0 2>/dev/null || true; fi
 if [ "$in_added" = 1 ]; then forward_rule in -D 2>/dev/null || true; fi
 if [ "$out_added" = 1 ]; then forward_rule out -D 2>/dev/null || true; fi
}
trap cleanup EXIT
trap 'exit 0' INT TERM
# Keep the inner route distinct from the physical IKE interface. This avoids
# ICMP redirects to a peer's transport address and drops packets when no SA exists.
if [ -n "$(ip -4 route show exact "$VPN_CLIENT_SUBNET")" ]; then
 echo 'Client-subnet route already exists; refusing to replace host routing.' >&2; exit 1
fi
ip link add vpnu0 type dummy
link_owned=1
ip link set dev vpnu0 alias xcode-vpn-unified up
ip route add "$VPN_CLIENT_SUBNET" dev vpnu0 proto static
if ! forward_rule in -C 2>/dev/null; then forward_rule in -I; in_added=1; fi
if ! forward_rule out -C 2>/dev/null; then forward_rule out -I; out_added=1; fi
cat > /run/unified-strongswan.conf <<EOF
charon {
 load_modular = yes
 interfaces_use = $VPN_INTERFACE
 install_routes = no
 plugins {
  include /etc/strongswan.d/charon/*.conf
  farp {
   load = yes
  }
  bypass-lan {
   load = no
  }
 }
 filelog {
  stdout {
   default = 1
   ike = 1
   flush_line = yes
  }
 }
}
include /etc/strongswan.d/*.conf
EOF
export STRONGSWAN_CONF=/run/unified-strongswan.conf
CHARON=''
for candidate in /usr/lib/strongswan/charon /usr/lib/ipsec/charon /usr/libexec/ipsec/charon; do
 if [ -x "$candidate" ]; then CHARON=$candidate; break; fi
done
[ -n "$CHARON" ] || { echo 'charon executable missing' >&2; exit 1; }
"$CHARON" &
charon_pid=$!
attempt=0
until swanctl --load-all; do
 kill -0 "$charon_pid" 2>/dev/null || exit 1
 attempt=$((attempt + 1)); [ "$attempt" -lt 30 ] || exit 1
 sleep 1
done
swanctl --stats | grep -qw farp || { echo 'farp plugin did not load' >&2; exit 1; }
echo "IKEv2 and dynamic ARP proxy ready on $VPN_INTERFACE"
wait "$charon_pid"
