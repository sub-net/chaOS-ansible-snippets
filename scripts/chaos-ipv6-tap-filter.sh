#!/usr/bin/env bash
# Proxmox VE VM hookscript: restrict a chaOS VM's primary tap interface (tap<vmid>i0)
# to IPv6-only unicast + its own solicited-node multicast MACs (33:33:ff:xx:yy:zz).
#
# Drops IPv4 ARP, VRRP, and unrelated multicast/broadcast in kernel space before
# vhost-net wakes the guest vCPU, cutting idle host CPU on noisy VLAN bridges to <0.5%.
#
# Install on each Proxmox host at /var/lib/vz/snippets/chaos-ipv6-tap-filter.sh (chmod +x)
# and attach via: qm set <vmid> --hookscript local:snippets/chaos-ipv6-tap-filter.sh
set -euo pipefail

VMID="${1:-}"
PHASE="${2:-}"

if [[ "$PHASE" != "post-start" || -z "$VMID" ]]; then
  exit 0
fi

DEV="tap${VMID}i0"
if ! ip link show dev "$DEV" >/dev/null 2>&1; then
  exit 0
fi

CFG="$(qm config "$VMID")"
VM_MAC="$(printf '%s\n' "$CFG" | sed -n 's/^net0:.*virtio=\([0-9A-Fa-f:]\+\).*/\1/p' | tr '[:upper:]' '[:lower:]')"
if [[ -z "$VM_MAC" ]]; then
  exit 0
fi

# Collect unique solicited-node multicast MACs: EUI-64 link-local + any static `ip=<v6>` in args.
readarray -t SOL_MACS < <(python3 - "$VM_MAC" "$CFG" <<'PY'
import ipaddress, re, sys

mac = sys.argv[1].lower().split(":")
cfg = sys.argv[2]
macs = {f"33:33:ff:{mac[3]}:{mac[4]}:{mac[5]}"}

for match in re.finditer(r'(?:^|[\s"\'])ip=([0-9a-fA-F:]+)(?:/\d+)?', cfg):
    try:
        packed = ipaddress.IPv6Address(match.group(1)).packed
        macs.add(f"33:33:ff:{packed[13]:02x}:{packed[14]:02x}:{packed[15]:02x}")
    except ValueError:
        pass

for m in sorted(macs):
    print(m)
PY
)

# Stop Linux bridge L2 broadcast (IPv4 ARP) flooding onto this IPv6-only tap port.
bridge link set dev "$DEV" bcast_flood off || true

# Install clsact egress filter (bridge -> guest RX): allow IPv6 unicast to VM MAC +
# own solicited-node multicast only; drop all IPv4, ARP, VRRP, and foreign multicast.
tc qdisc replace dev "$DEV" clsact
tc filter del dev "$DEV" egress 2>/dev/null || true
tc filter add dev "$DEV" egress protocol ipv6 pref 10 flower dst_mac "$VM_MAC" action pass

pref=20
for sol in "${SOL_MACS[@]}"; do
  tc filter add dev "$DEV" egress protocol ipv6 pref "$pref" flower dst_mac "$sol" action pass
  pref=$((pref + 1))
done

tc filter add dev "$DEV" egress protocol all pref 99 matchall action drop
