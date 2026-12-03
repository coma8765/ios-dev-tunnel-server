# Validation

A physical-device deployment test passed: native Xcode installed and launched a
fresh test application over the VPN with USB disconnected and direct transport
temporarily excluded. The app nonce and launch time matched the test window;
IPsec counters increased in both directions. PFS/DH14 rekey passed.

Isolated Linux tests passed: certificate/EAP authentication, 3/3 encrypted pings,
ARP appearance/removal with the VPN session, and graceful cleanup in a retained
network namespace. Tested image platform: Linux ARM64.

Device identifiers, endpoint addresses, timestamps and local topology are omitted
from this repository. Detailed evidence is retained locally. Internet deployment,
cross-network discovery and crash recovery were not tested.
