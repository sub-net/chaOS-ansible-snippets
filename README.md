# chaOS-ansible-snippets

Sanitized, MITNC-1.1-licensed Ansible snippets for deploying bare-metal and Proxmox VE hosts running [chaOS](https://git.exil.es/chaos/chaOS) Ring-0 Rust unikernels.

All examples are **IPv6-first** (`[::]` listeners, RFC 3849 `2001:db8::/32` documentation prefixes) and contain no internal hostnames, private addresses, or credentials. Keep real inventories and host variables in a separate private repository.

## Snippets Included

| Playbook | Purpose | Matching `chaOS` Feature(s) |
| :--- | :--- | :--- |
| `playbooks/uefi-ipv6-http-pxe-boot.yml` | IPv6-only UEFI HTTP Boot (RFC 5970 via Kea DHCPv6 Option 59 + Option 16 `HTTPClient`, `radvd`, `nginx` on `[::]:80`) with `tftpd-hpa` (`[::]:69`) PXE6 fallback | `ipv6` (optional after boot), UEFI `BOOTX64.EFI` |
| `playbooks/proxmox-vfio.yml` | Proxmox VE IOMMU (`systemd-boot` and GRUB), initramfs VFIO modules, and early `vfio-pci` PCIe binding (e.g. Blackwell GPUs) | `pci`, `dma`, `gpu-gb202` |
| `playbooks/proxmox-nvdimm.yml` | File-backed host NVDIMM image provisioning and optional Proxmox `qm` ACPI NFIT attachment (`-machine q35,nvdimm=on`) | `nvdimm` (ACPI `NFIT` SPA discovery) |
| `playbooks/proxmox-ivshmem.yml` | Persistent `/dev/shm` `ivshmem-plain` backing file via `systemd-tmpfiles` + boot-time `systemd` sizing unit and optional `qm` attachment | `ivshmem` (`chaos-ipc`) |
| `playbooks/proxmox-chaos-vm.yml` | End-to-end Proxmox `q35` VM supporting **PVH direct boot (`~50 ms`, SeaBIOS `-kernel`, 1 GiB guest huge pages)** and **UEFI OVMF**, SMP, COM1 `serial0`, VFIO `hostpci0`, ACPI NFIT NVDIMM, `virtio-pmem`, `ivshmem-plain`, and `virtio-rng` | `pvh`, `serial`, `acpi`, `idt`, `smp`, `nvdimm`, `virtio-pmem`, `ivshmem`, `rng`, `pci` |

## Quickstart

1. Copy the example inventory and variables into your private inventory:

```bash
cp inventory/hosts.example.yml inventory/hosts.yml
cp inventory/group_vars/all.example.yml inventory/group_vars/all.yml
```

2. Replace `2001:db8:100::/64`, hostnames (`*.example.invalid`), PCI IDs, and VM IDs in your private copy.

3. Run the snippet you need against your private inventory:

```bash
# IPv6-only UEFI HTTP/PXE boot server (+ stage BOOTX64.EFI)
ansible-playbook -i inventory/hosts.yml playbooks/uefi-ipv6-http-pxe-boot.yml \
  -e chaos_local_efi_src=/path/to/BOOTX64.EFI

# Proxmox VE host prep (VFIO + NVDIMM + ivshmem)
ansible-playbook -i inventory/hosts.yml playbooks/proxmox-vfio.yml
ansible-playbook -i inventory/hosts.yml playbooks/proxmox-nvdimm.yml
ansible-playbook -i inventory/hosts.yml playbooks/proxmox-ivshmem.yml

# Create/update combined Proxmox VM (COM1 serial -> `qm terminal 9001`)
ansible-playbook -i inventory/hosts.yml playbooks/proxmox-chaos-vm.yml
```

## Validation

```bash
ansible-lint playbooks/*.yml
for pb in playbooks/*.yml; do
  ansible-playbook --syntax-check "$pb"
done
```

## Notes

- **Direct PVH boot (`chaos_vm_boot_mode: pvh`, default):** Uses Proxmox's built-in SeaBIOS (`bios: seabios`) with `-kernel <pvh.elf>`, optional `-initrd` (raw firmware blob or `ustar` tar bundle), and `-append`. Skips OVMF, efidisk0, and FAT32 ESP staging (~48–61 ms cold VM boot vs. 1.2–2.2 s on OVMF), keeps full Q35 64-bit PCIe/VFIO/ReBAR BAR allocation, and pairs `pdpe1gb=on` + optional host `hugepages: 1024` for 1-level 1 GiB EPT/NPT mappings. Set `chaos_vm_boot_mode: uefi` for OVMF HTTP/PXE6 boot.
- **Ring-0 performance defaults in `proxmox-chaos-vm.yml`:** Disables USB tablet (`tablet: 0`), guest agent (`agent: 0`), ballooning (`balloon: 0`), and emulated VGA (`vga: none`, keeping COM1 `serial0: socket`); trims Q35 legacy hardware (`sata=off,hpet=off,graphics=off`) in PVH mode; passes `-cpu host,host-phys-bits=true,migratable=no,invtsc=on,pdpe1gb=on,kvm-pv-eoi=on` + `prealloc=on`; supports optional `hugepages` (`1024` / `2`) and NUMA-aligned CPU `affinity`; and configures `virtio-net` with `mtu=9000,firewall=0` (plus optional `queues`).
- **Proxmox `--args` precedence:** Proxmox stores one `args:` line per VM. Use `playbooks/proxmox-chaos-vm.yml` when combining PVH `-kernel`, CPU flags, NVDIMM, `virtio-pmem`, `ivshmem-plain`, and `virtio-rng` on the same VM so flags do not overwrite one another.
- **Zero-network appliances:** Keep `chaos_vm_attach_net: false` (default in `proxmox-chaos-vm.yml`) and disable the `ipv6` Cargo feature in your `chaOS` module when using `ivshmem-plain` for host-to-guest IPC.
- **IPv6-only tap filter hookscript (`chaos_vm_ipv6_tap_filter: true`):** Installs `scripts/chaos-ipv6-tap-filter.sh` to `/var/lib/vz/snippets/` and attaches it via `--hookscript`. On `post-start`, it sets `bcast_flood off` and adds a `tc clsact` egress `flower` filter on `tap<vmid>i0` passing only IPv6 unicast to the VM MAC and its own solicited-node multicast (`33:33:ff:xx:yy:zz`), dropping IPv4/ARP/VRRP/foreign multicast in kernel before `vhost-net` wakes the vCPU.
- **License:** MITNC-1.1 (see `LICENSE`).

> **Contributing:** Development happens on [git.exil.es](https://git.exil.es) (GitHub is a mirror). If you want to contribute to this project, email **florian.berthold@sub-net.at** to request a `git.exil.es` account.
