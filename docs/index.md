---
title: "chaOS-ansible-snippets"
summary: "Sanitized IPv6-first Ansible playbooks for UEFI HTTP/PXE6 boot, Proxmox VFIO, NVDIMM, ivshmem-plain, and PVH VMs."
nav_group: "Tooling & Infra"
nav_order: 20
tags: ["chaos", "ansible", "proxmox", "vfio", "nvdimm", "ivshmem", "ipv6"]
slug: "ansible-snippets"
---

# chaOS-ansible-snippets

Sanitized, MITNC-1.1-licensed Ansible playbooks, Jinja2 templates, and a Proxmox tap hookscript for bare-metal and Proxmox VE hosts running [chaOS](/chaos/overview) Ring-0 unikernels. All examples are **IPv6-first** (`[::]` listeners, RFC 3849 `2001:db8::/32`) with zero internal hostnames, private addresses, or credentials.

Source repository: [git.exil.es/chaos/chaOS-ansible-snippets](https://git.exil.es/chaos/chaOS-ansible-snippets) (MITNC-1.1).

## Included Playbooks

| Playbook | Purpose | Matching `chaOS` Features |
| :--- | :--- | :--- |
| `playbooks/uefi-ipv6-http-pxe-boot.yml` | Kea DHCPv6 (Option 59 + Option 16 `HTTPClient`), `radvd`, `nginx` on `[::]:80`, `tftpd-hpa` on `[::]:69` | `ipv6`, UEFI `BOOTX64.EFI` |
| `playbooks/proxmox-vfio.yml` | Proxmox VE IOMMU (`systemd-boot` and GRUB), initramfs VFIO modules, early `vfio-pci` binding | `pci`, `dma`, `gpu-gb202` |
| `playbooks/proxmox-nvdimm.yml` | File-backed host NVDIMM image (`64 MiB` default, `root:kvm 0660`) and NFIT attachment | `nvdimm` |
| `playbooks/proxmox-ivshmem.yml` | `/etc/tmpfiles.d/chaos-shm.conf` + `chaos-ivshmem-size.service` for persistent `/dev/shm/chaos-ipc` | `ivshmem` (`chaos-ipc`) |
| `playbooks/proxmox-chaos-vm.yml` | Unified Proxmox `q35` VM (`PVH` default or `UEFI` OVMF), single composed `--args` line | `pvh`, `serial`, `acpi`, `idt`, `smp`, `nvdimm`, `virtio-pmem`, `ivshmem`, `rng`, `pci` |

## Safe Quickstart

1. Copy the example inventory and variable files **without overwriting existing files**:

```bash
cp -n inventory/hosts.example.yml inventory/hosts.yml
cp -n inventory/group_vars/all.example.yml inventory/group_vars/all.yml
```

2. **Required customization:** Edit `inventory/hosts.yml` and `inventory/group_vars/all.yml` to replace `2001:db8:100::/64`, `*.example.invalid`, PCI IDs, and VM IDs. Store real inventories in a separate private repository.

3. Validate syntax and lint locally before running against any host:

```bash
ansible-lint playbooks/*.yml
for pb in playbooks/*.yml; do
  ansible-playbook --syntax-check "$pb"
done
```

4. Dry-run with `--check --diff` before applying (the playbooks modify Proxmox boot configs and VMs):

```bash
ansible-playbook -i inventory/hosts.yml --check --diff playbooks/proxmox-vfio.yml
ansible-playbook -i inventory/hosts.yml --check --diff playbooks/proxmox-nvdimm.yml
ansible-playbook -i inventory/hosts.yml --check --diff playbooks/proxmox-ivshmem.yml
ansible-playbook -i inventory/hosts.yml --check --diff playbooks/proxmox-chaos-vm.yml
```

Remove `--check` only after reviewing the diff for your target host.

## Key Implementation Notes

- **Single `args:` line:** Proxmox keeps one `args:` line per VM. Use `proxmox-chaos-vm.yml` when combining PVH `-kernel`, `-initrd`, `-append`, CPU flags, NVDIMM, `virtio-pmem`, `ivshmem-plain`, and `virtio-rng` so flags do not overwrite one another.
- **IPv6-only tap filter (`chaos_vm_ipv6_tap_filter: true`):** Installs `scripts/chaos-ipv6-tap-filter.sh`, disables `bcast_flood`, and applies `tc clsact` egress `flower` rules passing only IPv6 unicast to the VM MAC plus solicited-node multicast (`33:33:ff:xx:yy:zz`), dropping IPv4/ARP/VRRP before `vhost-net` wakes the vCPU (`<0.5%` idle host CPU).
- **Zero-network GPU guests:** Keep `chaos_vm_attach_net: false` (default) when using `ivshmem-plain`.

See [Ansible Variables, Templates, and Tap Filter](/infra/ansible-variables) for key tunable inventory variables, Jinja2 templates, and the `tc clsact` tap filter script.
