# chaOS-ansible-snippets

Sanitized, MIT-licensed Ansible snippets for deploying bare-metal and Proxmox VE hosts running [chaOS](https://github.com/sub-net/chaOS) Ring-0 Rust unikernels.

All examples are **IPv6-first** (`[::]` listeners, RFC 3849 `2001:db8::/32` documentation prefixes) and contain no internal hostnames, private addresses, or credentials. Keep real inventories and host variables in a separate private repository.

## Snippets Included

| Playbook | Purpose | Matching `chaOS` Feature(s) |
| :--- | :--- | :--- |
| `playbooks/uefi-ipv6-http-pxe-boot.yml` | IPv6-only UEFI HTTP Boot (RFC 5970 via Kea DHCPv6 Option 59 + Option 16 `HTTPClient`, `radvd`, `nginx` on `[::]:80`) with `tftpd-hpa` (`[::]:69`) PXE6 fallback | `ipv6` (optional after boot), UEFI `BOOTX64.EFI` |
| `playbooks/proxmox-vfio.yml` | Proxmox VE IOMMU (`systemd-boot` and GRUB), initramfs VFIO modules, and early `vfio-pci` PCIe binding (e.g. Blackwell GPUs) | `pci`, `dma`, `gpu-gb202` |
| `playbooks/proxmox-nvdimm.yml` | File-backed host NVDIMM image provisioning and optional Proxmox `qm` ACPI NFIT attachment (`-machine q35,nvdimm=on`) | `nvdimm` (ACPI `NFIT` SPA discovery) |
| `playbooks/proxmox-ivshmem.yml` | Persistent `/dev/shm` `ivshmem-plain` backing file via `systemd-tmpfiles` + boot-time `systemd` sizing unit and optional `qm` attachment | `ivshmem` (`chaos-ipc`) |
| `playbooks/proxmox-chaos-vm.yml` | End-to-end Proxmox `q35` + OVMF VM combining SMP (`cores`, `numa`), COM1 `serial0`, optional VFIO `hostpci0`, ACPI NFIT NVDIMM, and `ivshmem-plain` | `serial`, `acpi`, `idt`, `smp`, `nvdimm`, `ivshmem`, `pci` |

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

- **Performance defaults in `proxmox-chaos-vm.yml`:** Disables USB tablet (`tablet: 0`) and emulated VGA (`vga: none`, keeping COM1 `serial0: socket`), passes `-cpu host,host-phys-bits=true,migratable=no,invtsc=on` + `prealloc=on`, supports optional `hugepages` (`1024` / `2`) and NUMA-aligned CPU `affinity`, and defaults `virtio-net` to `mtu=9000,firewall=0` for high-throughput IPv6 behind HAProxy.
- **Proxmox `--args` precedence:** Proxmox stores one `args:` line per VM. Use `playbooks/proxmox-chaos-vm.yml` when combining `host-phys-bits=true`, NVDIMM, and `ivshmem-plain` on the same VM so flags do not overwrite one another.
- **Zero-network appliances:** Keep `chaos_vm_attach_net: false` (default in `proxmox-chaos-vm.yml`) and disable the `ipv6` Cargo feature in your `chaOS` module when using `ivshmem-plain` for host-to-guest IPC.
- **License:** MIT (see `LICENSE`).
