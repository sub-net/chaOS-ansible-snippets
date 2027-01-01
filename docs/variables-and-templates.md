---
title: "Ansible Variables, Templates, and Tap Filter"
summary: "Reference for chaOS-ansible-snippets inventory variables, Jinja2 templates, unified Proxmox args composition, and IPv6 tap filtering."
nav_group: "Tooling & Infra"
nav_order: 25
tags: ["infra", "ansible", "proxmox", "variables", "templates", "ipv6"]
slug: "ansible-variables"
---

# Ansible Variables, Templates, and Tap Filter

This reference lists the tunable variables, Jinja2 templates, and host tap-filter hookscript in `chaOS-ansible-snippets`. Copy `inventory/group_vars/all.example.yml` to a private inventory and replace every documentation placeholder (`2001:db8:100::/64`, `*.example.invalid`, PCI IDs, and VM IDs).

## Key Inventory Variables

### IPv6 UEFI HTTP and PXE Boot

| Variable | Example Default | Purpose |
| :--- | :--- | :--- |
| `chaos_boot_interface` | `"eth0"` | Interface for Kea DHCPv6 and `radvd` |
| `chaos_boot_ipv6_prefix` | `"2001:db8:100::/64"` | Boot VLAN IPv6 prefix |
| `chaos_boot_server_ipv6` | `"2001:db8:100::10"` | HTTP6 and TFTP6 server address |
| `chaos_boot_dhcp6_pool` | `"2001:db8:100::1000 - 2001:db8:100::1fff"` | DHCPv6 address pool range |
| `chaos_boot_dns_ipv6` | `"2001:db8:100::53"` | Recursive DNS address sent via DHCPv6 |
| `chaos_boot_http_root` | `"/srv/chaos-boot/http"` | `nginx` HTTP boot document root |
| `chaos_boot_tftp_root` | `"/srv/chaos-boot/tftp"` | `tftpd-hpa` PXE6 root directory |
| `chaos_boot_efi_filename` | `"BOOTX64.EFI"` | EFI binary filename |
| `chaos_boot_efi_http_url` | `"http://[{{ chaos_boot_server_ipv6 }}]/chaos/{{ chaos_boot_efi_filename }}"` | DHCPv6 Option `59` HTTP boot URL |
| `chaos_boot_efi_tftp_url` | `"tftp://[{{ chaos_boot_server_ipv6 }}]/chaos/{{ chaos_boot_efi_filename }}"` | PXE6 fallback TFTP URL |

### Host Prep (VFIO, NVDIMM, `ivshmem-plain`)

| Variable | Example Default | Purpose |
| :--- | :--- | :--- |
| `chaos_iommu_vendor` | `"amd"` | `"amd"` or `"intel"` IOMMU kernel parameter |
| `chaos_vfio_pci_ids` | `"10de:2b85,10de:22e8"` | Target GPU and HDA PCI vendor:device IDs |
| `chaos_vfio_blacklist_drivers` | `[nouveau, nvidia, nvidiafb]` | Conflicting host drivers to blacklist |
| `chaos_nvdimm_dir` | `"/var/lib/chaos/nvdimm"` | Host directory for ACPI `NFIT` backing files |
| `chaos_nvdimm_path` | `"/var/lib/chaos/nvdimm/chaos-weights.img"` | NVDIMM image path |
| `chaos_nvdimm_size_mib` | `64` | NVDIMM file size (`MiB`) |
| `chaos_nvdimm_readonly` | `false` | Mount aperture read-only when `true` |
| `chaos_nvdimm_prealloc` | `true` | Preallocate host backing pages |
| `chaos_nvdimm_maxmem_mib` | `2048` | QEMU `maxmem` slot ceiling (`MiB`) |
| `chaos_nvdimm_slots` | `2` | QEMU memory hotplug slot count |
| `chaos_ivshmem_path` | `"/dev/shm/chaos-ipc"` | Persistent `ivshmem-plain` backing file |
| `chaos_ivshmem_size_mib` | `16` | Shared-memory IPC file size (`MiB`) |

### Virtual Machine Composition (`proxmox-chaos-vm.yml`)

| Variable | Example Default | Purpose |
| :--- | :--- | :--- |
| `chaos_vm_id` / `chaos_vm_name` | `9001` / `"chaos-appliance"` | Proxmox VM ID and name |
| `chaos_vm_boot_mode` | `"pvh"` | `"pvh"` (direct SeaBIOS `-kernel`) or `"uefi"` (OVMF) |
| `chaos_pvh_kernel_path` | `"/var/lib/vz/images/chaos-appliance-pvh.elf"` | PVH ELF path on host |
| `chaos_pvh_initrd_path` | `""` | Optional firmware blob or `ustar` tar archive |
| `chaos_pvh_cmdline` | `""` | Space-separated guest `-append` parameters |
| `chaos_vm_cores` / `chaos_vm_memory_mib` | `2` / `1024` | Guest vCPU count and RAM (`MiB`) |
| `chaos_vm_hugepages` | `""` | `"1024"` (`1 GiB`) or `"2"` (`2 MiB`) host huge pages |
| `chaos_vm_cpu_affinity` | `""` | Optional NUMA-aligned host CPU list (for example `"0-1"`) |
| `chaos_vm_storage` | `"local-lvm"` | Proxmox storage pool for EFI disk when booting UEFI |
| `chaos_vm_gpu_pci_slot` | `"0000:01:00"` | VFIO GPU slot for `hostpci0` |
| `chaos_vm_bridge` / `chaos_vm_net_mtu` | `"vmbr0"` / `9000` | Bridge name and MTU when NIC is attached |
| `chaos_vm_net_firewall` | `false` | Proxmox firewall toggle on `net0` |
| `chaos_vm_net_queues` | `0` | VirtIO-net multiqueue count (`0` omits `queues=`) |
| `chaos_pmem_path` / `chaos_pmem_size_mib` | `"/var/lib/chaos/pmem/chaos-blobs.img"` / `1024` | Optional `virtio-pmem` backing file |

Proxmox keeps only one `args:` line per VM. Always compose PVH `-kernel`, `-initrd`, `-append`, CPU flags, NVDIMM, `virtio-pmem`, `ivshmem-plain`, and `virtio-rng` inside `proxmox-chaos-vm.yml`.

## Templates (`playbooks/templates/`)

- `kea-dhcp6.conf.j2`: IPv6 DHCPv6 pool with Option `59` (`bootfile-url`) and Option `16` (`HTTPClient`).
- `radvd.conf.j2`: Router advertisements with managed and other-config flags enabled.
- `nginx-chaos-httpboot.conf.j2`: IPv6-only HTTP boot server (`[::]:80`) serving `BOOTX64.EFI`.
- `modprobe-chaos-vfio.conf.j2`: Early `vfio-pci` ID binding and driver blacklist config.
- `tmpfiles-chaos-shm.conf.j2`: Persistent `/dev/shm` entry for `ivshmem-plain`.

## IPv6-Only Tap Filter (`scripts/chaos-ipv6-tap-filter.sh`)

When attached with `qm set <vmid> --hookscript local:snippets/chaos-ipv6-tap-filter.sh`, the script runs on `post-start` for `tap<vmid>i0`:

1. Reads the guest `virtio=` MAC from `qm config <vmid>`.
2. Computes the EUI-64 solicited-node multicast MAC (`33:33:ff:xx:yy:zz`) plus the solicited-node MAC for every static `ip=<ipv6>` token in `args:`.
3. Disables bridge broadcast flooding (`bridge link set dev tap<vmid>i0 bcast_flood off`).
4. Installs a `tc clsact` egress `flower` filter that passes IPv6 unicast to the VM MAC and its own solicited-node multicast MACs, then drops all other traffic (`pref 99 matchall action drop`).

This drops IPv4, ARP, VRRP, and unrelated multicast in the host kernel before `vhost-net` wakes the guest vCPU.

## Related Pages

- [chaOS-ansible-snippets](/infra/ansible-snippets)
- [Proxmox VFIO, NVDIMM, and ivshmem-plain](/infra/proxmox-vfio)
- [IPv6 UEFI HTTP Boot and Direct PVH](/infra/ipv6-uefi-boot)
