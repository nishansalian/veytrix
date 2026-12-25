# Veytrix OS Beta — Bootable GNOME ISO Builder

This script builds a **bootable x86_64 live ISO** for **Veytrix OS Beta** with the **GNOME** desktop environment (`gnome-core` + `gdm3` auto-login), plus Veytrix's branding (`/etc/os-release`, `/etc/issue`) and custom utilities (`veycore`, `veytop`, `veyhw`, `veyinfo`, `veytrix`).

> **Why Debian/Ubuntu base instead of Buildroot?**
> Buildroot is great for minimal embedded images, but it does not ship GNOME Shell. Using `debootstrap` + `live-boot` gives a clean, reproducible GNOME live ISO that can boot in QEMU, VirtualBox, or on real USB hardware.

## Prerequisites

On Ubuntu/Debian:

```bash
sudo apt update && sudo apt install -y \
  debootstrap squashfs-tools grub-pc-bin grub-efi-amd64-bin \
  xorriso mtools build-essential qemu-system-x86
```

## Build the ISO

```bash
chmod +x iso-build/build-iso.sh
sudo ./iso-build/build-iso.sh
```

The output file will be created at:

```text
./veytrix-os-beta-amd64.iso
```

## Test in QEMU

```bash
qemu-system-x86_64 -m 4096 -smp 4 -enable-kvm -cdrom ./veytrix-os-beta-amd64.iso
```

Default live login (auto-logs in to GNOME):
- **User:** `veytrix`
- **Password:** `veytrix`
