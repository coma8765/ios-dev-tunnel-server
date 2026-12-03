# iOS development tunnel server

One Linux container provides strongSwan IKEv2/IPsec and proxy ARP through its
`farp` plugin. ARP replies follow negotiated client traffic selectors. A private
dummy interface routes the client subnet without ICMP redirects; LAN bypass is
disabled. The entrypoint adds only tagged IPsec FORWARD rules and removes its
interface, route and added rules on graceful shutdown.

## Run

Use a dedicated Linux host/VM with XFRM, IPv4 forwarding, and UDP 500/4500 available.
The container uses host networking and `NET_ADMIN`/`NET_RAW`. It refuses to overwrite
an existing route for the client subnet. Tested on Linux ARM64.

1. Copy `.env.example` to `.env`; set the Linux LAN interface, client subnet and
   absolute path to the swanctl directory.
2. Provide `swanctl.conf` (see `config/swanctl.conf.example`), `x509/server.pem`,
   `private/server-key.pem`, and `x509ca/ca.pem`. Set the server identity, LAN traffic
   selector and EAP credentials for your environment. No credentials are in the image.
3. Run `docker compose up -d --build`, then `docker compose logs -f vpn`.

The iOS profile must trust the server CA, match its identity and enable PFS/DH14.
Use `docker compose down` for graceful cleanup. Run one instance per client subnet.
Health checks confirm that the daemon and connection configuration are available;
they do not claim that a client tunnel is established.

## Xcode / macOS

The Mac still needs an on-link route and Bonjour discovery for the iPhone VPN
address. Proxy ARP must be adjacent to that Mac interface: deploying this image on
a remote VPS alone does not carry ARP across an IP-only VPN. With Colima, host
networking refers to the Linux VM, not macOS. Disable automatic host port forwarding
when using a separate, narrowly bound UDP relay.

See `docs/validation.md` for the tested topology and physical-device results.
