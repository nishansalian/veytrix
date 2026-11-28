# Sprint 0 — Repository Audit and Ubuntu Foundation Plan

**Status:** Audit complete; implementation not yet started.
**Target hardware:** Motorola Moto Book 60 (Intel Core 5 210H, x86_64).
**Build strategy:** Local development and GitHub Actions.
**Migration rule:** Preserve the existing Buildroot prototype on `main`. Develop the Ubuntu desktop direction on this branch.

## 1. Existing repository audit

The current repository is an early Buildroot-based x86_64 Linux prototype.

### Existing components
- `board/src/veycore.c`: native C utility using `uname()` to print kernel, architecture and hostname.
- `board/veytrix/src/veytop.c`: early process monitor reading CPU counters from `/proc/stat`, memory from `/proc/meminfo`, and process names from `/proc`.
- `board/rootfs-overlay/usr/bin/veyinfo`: shell-based system information.
- `board/rootfs-overlay/usr/bin/veyhw`: shell-based hardware inventory.
- `board/rootfs-overlay/usr/bin/veytrix`: text welcome/banner script.
- `board/rootfs-overlay/etc/os-release` and `etc/issue`: initial identity metadata.

### Findings and risks
1. The Buildroot defconfig is at `board/veytrix/veytrix_defconfig`, but references `board/qemu/patches`, `board/qemu/x86_64/post-build.sh`, `board/qemu/post-image.sh`, `board/qemu/x86_64/linux.config`, and `board/veytrix/rootfs-overlay`. The inspected repository layout instead contains `board/rootfs-overlay`; the referenced QEMU paths were not present in the inspected tree. The old build configuration is therefore inconsistent and must be validated before claiming it builds.
2. Version strings disagree: `os-release` reports 0.1, `/etc/issue` and `veytrix` report 0.2, and `veyinfo` reports 0.3.
3. `veytop` is a useful proof of concept, not yet a robust system monitor. It takes a one-second CPU sample and prints a single process snapshot; error handling, process state, sorting, terminal resize/refresh and edge cases need work.
4. The shell hardware report lists raw sysfs identifiers; it is not yet a user-friendly hardware centre.
5. No Ubuntu packaging, GNOME integration, installer, release ISO pipeline or verified automated build is present in the inspected source.

## 2. Sprint 0 objective

Create a clean, reproducible Ubuntu-based development foundation without deleting, renaming or rewriting the existing Buildroot prototype.

The first milestone is not a custom desktop or ISO. It is a documented repository structure and a repeatable way to install Veytrix components on a clean Ubuntu 26.04 x86_64 system.

## 3. Initial implementation tasks

### S0-1 — Preserve and document the prototype
- Keep the existing Buildroot code and history intact.
- Record the current Buildroot path inconsistencies.
- Decide whether to repair the legacy build in a separate follow-up, rather than mixing it with the Ubuntu migration.
- Do not remove old utilities until replacements are tested.

### S0-2 — Establish Ubuntu packaging skeleton
- Add a Debian packaging layout for a Veytrix base/meta-package.
- Separate system utilities, desktop defaults and branding into independently installable packages where practical.
- Define package naming, dependency policy and versioning.
- Do not replace Ubuntu core packages or kernel defaults in Sprint 0.

### S0-3 — Migrate native utilities safely
- Review and improve `veycore`, `veytop`, `veyinfo` and `veyhw`.
- Add a simple build system and compiler-warning checks.
- Install binaries under an appropriate system path through packaging, not manual copying.
- Add basic tests and document unsupported metrics.

### S0-4 — Establish local + CI validation
- Local build/test workflow on the Moto Book 60.
- GitHub Actions workflow for reproducible package builds and static checks.
- Store build logs and artifacts; do not publish an ISO until it passes VM installation tests.
- Use QEMU/KVM for clean-install smoke tests before testing on physical hardware.

### S0-5 — Define the desktop integration boundary
- Confirm GNOME Shell, Mutter, GTK4/libadwaita, GDM and Wayland as the intended platform.
- Keep visual customization in a separate desktop/branding layer.
- Avoid GNOME forks and avoid changing the user's daily Ubuntu installation during early development.

## 4. Proposed repository layout

```
veytrix/
  core/                 # Native system utilities
  desktop/              # GNOME extensions, defaults and integration
  applications/         # Veytrix GUI applications
  branding/             # Icons, themes, wallpapers, boot branding
  packaging/            # Debian packages and meta-package
  installer/            # Live image and installer configuration
  build/                # Local and CI build scripts
  tests/                # Automated checks and smoke tests
  docs/                 # Architecture and developer documentation
  board/                # Legacy Buildroot prototype; preserve for now
```

This is a target layout, not a claim that these directories already exist.

## 5. Acceptance criteria for Sprint 0

- Existing `main` branch remains unchanged by this migration work.
- Ubuntu work is isolated on `sprint-0/ubuntu-foundation`.
- A clean Ubuntu 26.04 x86_64 environment can build the initial Veytrix packages.
- CI runs the same checks as the documented local workflow.
- Existing utilities remain available in source control.
- Documentation clearly distinguishes tested functionality from planned functionality.

## 6. Explicitly out of scope for Sprint 0

- Custom GNOME shell or Mutter fork.
- Custom installer ISO or public release.
- Battery-life claims or hardware compatibility guarantees.
- Replacing the Ubuntu kernel, graphics stack or system services.
- Full glass UI, dock, icon theme or native settings applications.

## 7. Hardware validation plan

Primary physical test system: Moto Book 60, Intel Core 5 210H, x86_64, Intel integrated graphics. Record actual Ubuntu version, kernel, firmware, display, Wi-Fi, Bluetooth, audio, suspend/resume and power behaviour during validation. Use a VM for repeatable installation tests. Do not infer compatibility from CPU architecture alone.
