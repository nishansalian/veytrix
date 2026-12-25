# Veytrix OS

**Veytrix OS** is an open-source, Buildroot-based Linux distribution currently in active development.

> **Status:** Early development (`v0.1` — `ID_LIKE=buildroot`)

## Overview

Veytrix is a custom minimal Linux distro built with [Buildroot](https://buildroot.org/), featuring a custom root filesystem overlay and lightweight system utilities written in C.

## Repository Structure

```text
veytrix/
├── board/
│   ├── rootfs-overlay/
│   │   ├── etc/
│   │   │   ├── issue
│   │   │   └── os-release        # Veytrix OS 0.1 metadata
│   │   └── usr/bin/
│   │       ├── veycore
│   │       ├── veyhw
│   │       ├── veyinfo
│   │       └── veytrix
│   ├── src/
│   │   └── veycore.c             # Core utility source (C)
│   ├── veytrix/
│   │   ├── src/
│   │   │   └── veytop.c          # System monitor source (C)
│   │   └── veytrix_defconfig
│   └── veytrix_defconfig         # Buildroot configuration
└── .gitignore
```

## Included Utilities

- `veycore` — Core system utility (`board/src/veycore.c`)
- `veytop` — Lightweight system monitor (`board/veytrix/src/veytop.c`)
- `veyhw` — Hardware info helper
- `veyinfo` — System info helper
- `veytrix` — Veytrix CLI helper

## Building (Buildroot)

To build Veytrix OS using Buildroot, copy or point Buildroot at `board/veytrix_defconfig` and the `board/` directory as your board/overlay source, then run `make`.

*(Detailed step-by-step build instructions and ISO/image release steps will be added as the project matures.)*

## Contributing

Veytrix OS is open source and under active development. Issues, suggestions, and pull requests are welcome!

## License

No license file has been added yet. Feel free to open an issue if you have questions about usage or contributions.
