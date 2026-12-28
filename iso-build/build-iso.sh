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
debootstrap --arch=amd64 --variant=minbase --components=main,contrib,non-free,non-free-firmware "$DEBIAN_SUITE" "$CHROOT_DIR" "$DEBIAN_MIRROR"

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

# Enable full components + trixie-backports for newer kernel & hardware support
if [ -f /etc/apt/sources.list ]; then
    sed -i 's/main$/main contrib non-free non-free-firmware/g' /etc/apt/sources.list
fi
echo "deb http://deb.debian.org/debian trixie-backports main contrib non-free non-free-firmware" > /etc/apt/sources.list.d/backports.list

apt-get update

# Install newer backports kernel if available, otherwise fall back to suite kernel
apt-get install -y -t trixie-backports linux-image-amd64 || apt-get install -y linux-image-amd64

apt-get install -y --no-install-recommends \
    live-boot \
    systemd-sysv \
    network-manager \
    sudo \
    gdm3 \
    gnome-core \
    gnome-session \
    xwayland \
    gnome-terminal \
    dbus-x11 \
    locales \
    ca-certificates \
    curl \
    nano \
    plymouth \
    plymouth-themes \
    dconf-cli \
    libgl1-mesa-dri \
    mesa-vulkan-drivers \
    mesa-utils \
    va-driver-all \
    xserver-xorg \
    xserver-xorg-video-all \
    intel-media-va-driver \
    pipewire \
    pipewire-pulse \
    wireplumber \
    libspa-0.2-bluetooth \
    bluez \
    alsa-utils \
    power-profiles-daemon \
    zram-tools \
    flatpak \
    gnome-software \
    gnome-software-plugin-flatpak \
    calamares \
    calamares-settings-debian \
    firmware-linux \
    firmware-linux-free \
    firmware-linux-nonfree \
    firmware-misc-nonfree \
    firmware-amd-graphics \
    firmware-intel-graphics \
    firmware-iwlwifi \
    firmware-realtek \
    firmware-atheros \
    firmware-sof-signed

# Create live user: veytrix / veytrix (auto-login via GDM)
useradd -m -s /bin/bash -G sudo,video,render,audio,bluetooth,netdev,plugdev veytrix
echo "veytrix:veytrix" | chpasswd
echo "root:veytrix" | chpasswd

mkdir -p /etc/gdm3
cat > /etc/gdm3/daemon.conf <<GDM
[daemon]
AutomaticLoginEnable=true
AutomaticLogin=veytrix
GDM

# Configure Flathub (no Snaps)
flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo || true

# Rebuild initramfs so i915/GPU firmware is included in /live/initrd
update-initramfs -u -k all || true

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

# Remove stock Debian/GNOME wallpapers and install custom Veytrix wallpapers
if [ -d "$REPO_ROOT/iso-build/assets/wallpapers" ]; then
    rm -rf "$CHROOT_DIR/usr/share/backgrounds/"* "$CHROOT_DIR/usr/share/gnome-background-properties/"*
    mkdir -p "$CHROOT_DIR/usr/share/backgrounds/veytrix" "$CHROOT_DIR/usr/share/gnome-background-properties"
    cp -f "$REPO_ROOT/iso-build/assets/wallpapers/"*.png "$CHROOT_DIR/usr/share/backgrounds/veytrix/"

    cat > "$CHROOT_DIR/usr/share/gnome-background-properties/veytrix-wallpapers.xml" <<'WP_XML'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE wallpapers SYSTEM "gnome-wp-list.dtd">
<wallpapers>
  <wallpaper deleted="false">
    <name>Veytrix Obsidian</name>
    <filename>/usr/share/backgrounds/veytrix/veytrix-obsidian.png</filename>
    <options>zoom</options>
  </wallpaper>
  <wallpaper deleted="false">
    <name>Veytrix Aurora</name>
    <filename>/usr/share/backgrounds/veytrix/veytrix-aurora.png</filename>
    <options>zoom</options>
  </wallpaper>
  <wallpaper deleted="false">
    <name>Veytrix Horizon</name>
    <filename>/usr/share/backgrounds/veytrix/veytrix-horizon.png</filename>
    <options>zoom</options>
  </wallpaper>
  <wallpaper deleted="false">
    <name>Veytrix Glacier</name>
    <filename>/usr/share/backgrounds/veytrix/veytrix-glacier.png</filename>
    <options>zoom</options>
  </wallpaper>
</wallpapers>
WP_XML

    mkdir -p "$CHROOT_DIR/etc/dconf/profile" "$CHROOT_DIR/etc/dconf/db/local.d"
    if [ ! -f "$CHROOT_DIR/etc/dconf/profile/user" ]; then
        cat > "$CHROOT_DIR/etc/dconf/profile/user" <<'USER_PROFILE'
user-db:user
system-db:local
USER_PROFILE
    fi
    cat > "$CHROOT_DIR/etc/dconf/db/local.d/01-veytrix-wallpaper" <<'DCONF_WP'
[org/gnome/desktop/background]
picture-uri='file:///usr/share/backgrounds/veytrix/veytrix-horizon.png'
picture-uri-dark='file:///usr/share/backgrounds/veytrix/veytrix-horizon.png'
picture-options='zoom'

[org/gnome/desktop/screensaver]
picture-uri='file:///usr/share/backgrounds/veytrix/veytrix-horizon.png'
picture-options='zoom'
DCONF_WP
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
if [ -d "$REPO_ROOT/iso-build/grub-theme/veytrix-opencore" ]; then
    mkdir -p "$ISO_DIR/boot/grub/themes/veytrix-opencore"
    cp -a "$REPO_ROOT/iso-build/grub-theme/veytrix-opencore/." "$ISO_DIR/boot/grub/themes/veytrix-opencore/"
fi

cat > "$ISO_DIR/boot/grub/grub.cfg" <<'GRUB_EOF'
set default=0
set timeout=5

insmod all_video
insmod gfxterm
insmod png
set gfxmode=1920x1080,auto
terminal_output gfxterm
set theme=/boot/grub/themes/veytrix-opencore/theme.txt

menuentry "Veytrix OS Beta" --class veytrix {
    linux /live/vmlinuz boot=live components quiet splash
    initrd /live/initrd
}

menuentry "Veytrix OS Beta (Safe Graphics)" --class recovery {
    linux /live/vmlinuz boot=live components nomodeset
    initrd /live/initrd
}
GRUB_EOF

grub-mkrescue -o "$OUT_ISO" "$ISO_DIR"
echo ""
echo "Done! Bootable ISO written to: $OUT_ISO"
echo "Test it in QEMU with:"
echo "  qemu-system-x86_64 -m 4096 -smp 4 -enable-kvm -cdrom \"$OUT_ISO\""
