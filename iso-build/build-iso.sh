#!/usr/bin/env bash
set -euo pipefail

# Veytrix OS Beta — Bootable Live ISO Builder (Debian/Ubuntu base + GNOME)
# Run as root: sudo ./iso-build/build-iso.sh

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK_DIR="${WORK_DIR:-/tmp/veytrix-iso-work}"
CHROOT_DIR="$WORK_DIR/chroot"
ISO_DIR="$WORK_DIR/iso"
OUT_ISO="${OUT_ISO:-$REPO_ROOT/veytrix-os-beta-amd64.iso}"

DEBIAN_SUITE="${DEBIAN_SUITE:-trixie}"
DEBIAN_MIRROR="${DEBIAN_MIRROR:-http://deb.debian.org/debian}"
HOSTNAME_VAL="veytrix"

if [ "$(id -u)" -ne 0 ]; then
    echo "Error: run this script with sudo: sudo $0" >&2
    exit 1
fi

for cmd in debootstrap mksquashfs grub-mkrescue xorriso gcc; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "Error: missing required tool '$cmd'." >&2
        echo "Install prerequisites with:" >&2
        echo "  sudo apt update && sudo apt install -y debootstrap squashfs-tools grub-pc-bin grub-efi-amd64-bin xorriso mtools build-essential" >&2
        exit 1
    fi
done

echo "==> [1/6] Preparing workspace at $WORK_DIR"
rm -rf "$WORK_DIR"
mkdir -p "$CHROOT_DIR" "$ISO_DIR/live" "$ISO_DIR/boot/grub"

echo "==> [2/6] Bootstrapping Debian ($DEBIAN_SUITE) base system"
debootstrap --arch=amd64 --variant=minbase "$DEBIAN_SUITE" "$CHROOT_DIR" "$DEBIAN_MIRROR"

echo "==> [3/6] Mounting virtual filesystems & installing kernel + GNOME"
mount --bind /dev "$CHROOT_DIR/dev"
mount --bind /dev/pts "$CHROOT_DIR/dev/pts"
mount -t proc proc "$CHROOT_DIR/proc"
mount -t sysfs sysfs "$CHROOT_DIR/sys"

cleanup() {
    set +e
    umount -lf "$CHROOT_DIR/sys" 2>/dev/null || true
    umount -lf "$CHROOT_DIR/proc" 2>/dev/null || true
    umount -lf "$CHROOT_DIR/dev/pts" 2>/dev/null || true
    umount -lf "$CHROOT_DIR/dev" 2>/dev/null || true
}
trap cleanup EXIT

echo "$HOSTNAME_VAL" > "$CHROOT_DIR/etc/hostname"
cat > "$CHROOT_DIR/etc/hosts" <<EOF
127.0.0.1   localhost
127.0.1.1   $HOSTNAME_VAL
EOF

chroot "$CHROOT_DIR" /bin/bash -e <<'CHROOT_EOF'
export DEBIAN_FRONTEND=noninteractive

apt-get update
apt-get install -y --no-install-recommends \
    linux-image-amd64 \
    live-boot \
    systemd-sysv \
    network-manager \
    sudo \
    gdm3 \
    gnome-core \
    gnome-terminal \
    dbus-x11 \
    locales \
    ca-certificates \
    curl \
    nano \
    plymouth \
    plymouth-themes

# Create live user: veytrix / veytrix (auto-login via GDM)
useradd -m -s /bin/bash -G sudo veytrix
echo "veytrix:veytrix" | chpasswd
echo "root:veytrix" | chpasswd

mkdir -p /etc/gdm3
cat > /etc/gdm3/daemon.conf <<GDM
[daemon]
AutomaticLoginEnable=true
AutomaticLogin=veytrix
GDM

# Clean apt caches to keep ISO smaller
apt-get clean
rm -rf /var/lib/apt/lists/*
CHROOT_EOF

echo "==> [4/6] Applying Veytrix branding & utilities"
cp -f "$REPO_ROOT/board/rootfs-overlay/etc/os-release" "$CHROOT_DIR/etc/os-release"
cp -f "$REPO_ROOT/board/rootfs-overlay/etc/issue" "$CHROOT_DIR/etc/issue"
cp -f "$REPO_ROOT/board/rootfs-overlay/usr/bin/veyhw" "$CHROOT_DIR/usr/bin/"
cp -f "$REPO_ROOT/board/rootfs-overlay/usr/bin/veyinfo" "$CHROOT_DIR/usr/bin/"
cp -f "$REPO_ROOT/board/rootfs-overlay/usr/bin/veytrix" "$CHROOT_DIR/usr/bin/"
chmod +x "$CHROOT_DIR/usr/bin/veyhw" "$CHROOT_DIR/usr/bin/veyinfo" "$CHROOT_DIR/usr/bin/veytrix"

# Compile native C utilities directly into the target rootfs
gcc -Wall -Wextra -O2 -o "$CHROOT_DIR/usr/bin/veycore" "$REPO_ROOT/board/src/veycore.c"
gcc -Wall -Wextra -O2 -o "$CHROOT_DIR/usr/bin/veytop" "$REPO_ROOT/board/veytrix/src/veytop.c"

# Install custom Plymouth boot animation if present
if [ -d "$REPO_ROOT/iso-build/plymouth/veytrix" ]; then
    mkdir -p "$CHROOT_DIR/usr/share/plymouth/themes/veytrix"
    cp -a "$REPO_ROOT/iso-build/plymouth/veytrix/." "$CHROOT_DIR/usr/share/plymouth/themes/veytrix/"
    chroot "$CHROOT_DIR" plymouth-set-default-theme -R veytrix || true
fi

# Replace GDM login screen logo with Veytrix logo if present
if [ -f "$REPO_ROOT/iso-build/assets/veytrix-logo.png" ]; then
    mkdir -p "$CHROOT_DIR/usr/share/pixmaps/veytrix"
    cp -f "$REPO_ROOT/iso-build/assets/veytrix-logo.png" "$CHROOT_DIR/usr/share/pixmaps/veytrix/veytrix-logo.png"

    # Override Debian's vendor-logos image directly (used by GDM & desktop-base)
    if [ -d "$CHROOT_DIR/usr/share/images/vendor-logos" ]; then
        for f in "$CHROOT_DIR"/usr/share/images/vendor-logos/logo*.png; do
            [ -e "$f" ] || [ -L "$f" ] || continue
            ln -sf /usr/share/pixmaps/veytrix/veytrix-logo.png "$f"
        done
    fi

    # Update /etc/gdm3/greeter.dconf-defaults if present
    if [ -f "$CHROOT_DIR/etc/gdm3/greeter.dconf-defaults" ]; then
        sed -i "s|^logo=.*|logo='/usr/share/pixmaps/veytrix/veytrix-logo.png'|g" "$CHROOT_DIR/etc/gdm3/greeter.dconf-defaults"
    fi

    mkdir -p "$CHROOT_DIR/etc/dconf/profile" "$CHROOT_DIR/etc/dconf/db/gdm.d"
    cat > "$CHROOT_DIR/etc/dconf/profile/gdm" <<'DCONF_PROFILE'
user-db:user
system-db:gdm
file-db:/usr/share/gdm/greeter-dconf-defaults
DCONF_PROFILE
    cat > "$CHROOT_DIR/etc/dconf/db/gdm.d/01-veytrix-logo" <<'DCONF_LOGO'
[org/gnome/login-screen]
logo='/usr/share/pixmaps/veytrix/veytrix-logo.png'
DCONF_LOGO
    chroot "$CHROOT_DIR" dconf update || true
fi

cleanup
trap - EXIT

echo "==> [5/6] Copying kernel/initrd & compressing squashfs"
cp "$CHROOT_DIR"/boot/vmlinuz-* "$ISO_DIR/live/vmlinuz"
cp "$CHROOT_DIR"/boot/initrd.img-* "$ISO_DIR/live/initrd"

mksquashfs "$CHROOT_DIR" "$ISO_DIR/live/filesystem.squashfs" \
    -comp zstd -Xcompression-level 6 -e boot

echo "==> [6/6] Generating bootable ISO with GRUB"
cat > "$ISO_DIR/boot/grub/grub.cfg" <<'GRUB_EOF'
set default=0
set timeout=5

menuentry "Veytrix OS Beta (GNOME Live)" {
    linux /live/vmlinuz boot=live components quiet splash
    initrd /live/initrd
}

menuentry "Veytrix OS Beta (Safe Graphics)" {
    linux /live/vmlinuz boot=live components nomodeset
    initrd /live/initrd
}
GRUB_EOF

grub-mkrescue -o "$OUT_ISO" "$ISO_DIR"
echo ""
echo "Done! Bootable ISO written to: $OUT_ISO"
echo "Test it in QEMU with:"
echo "  qemu-system-x86_64 -m 4096 -smp 4 -enable-kvm -cdrom \"$OUT_ISO\""
