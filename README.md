[![GitHub Sponsors](https://img.shields.io/github/sponsors/lostallmymoney?label=Sponsor&logo=GitHub)](https://github.com/sponsors/lostallmymoney)
# vtoyboot
Experimental modern Linux fork. Start with the [Arch installation and
verification guide](docs/arch.md). Test on a snapshot before replacing a
working image. Native systemd-boot installations keep their existing loader
entries. The legacy GRUB option `-s` restores backed-up shim files and does
not sign kernels or enable Secure Boot.

`vtoyboot` modifies a Linux guest installed inside a `vhd`/`vdi`/`raw` image so
that the image can later boot through Ventoy on real hardware.

This directory is a normalized local project assembled from the original
`vtoyboot` package dump, the recovered source-side fragments, and source code
copied from the local `Ventoy-master` tree where available.

## Layout

- `vtoyboot.sh`
  Installer entry point. Detects the initramfs backend and installs the
  Ventoy early-boot hook.
- `distros/`
  Backend-specific logic for `initramfs-tools`, `dracut`, and `mkinitcpio`.
- `tools/`
  Runtime helpers used by the installer and by the generated initramfs.
- `third_party/vtoytool-src/`
  Vendored `VtoyTool` source copied from the local Ventoy tree.
- `scripts/build-vtoytool.sh`
  Rebuilds `tools/vtoytool_*` from vendored source when toolchains are present.
- `docs/helper-binaries.md`
  Source mapping for the helper binaries and current audit status.

## Local changes

- Added Ubuntu 25.10 backend preference so Questing uses `dracut` when present.
- Supports mkinitcpio with BusyBox or systemd and persistent dracut configuration.
- Uses the standalone vtoyboot disk scanners and a shared early mapper.
- Lets the guest's udev rules manage UUID and PARTUUID links.

## Build

Rebuild the host `x86_64` helper:

```sh
./scripts/build-vtoytool.sh
```

Build a different target when the matching cross compiler is installed:

```sh
./scripts/build-vtoytool.sh i386
./scripts/build-vtoytool.sh aa64
./scripts/build-vtoytool.sh m64e
```

## Current source status

- `vtoytool_*`: source-backed in this tree via `third_party/vtoytool-src/`
- `vtoydump*`: standalone helpers from the upstream 1.0.36 ISO
- `vtoypartx*`: still shipped as binaries; upstream source is `util-linux` `partx`
- `vtoycheck*`: still shipped as binaries; source was not recovered from this dump

Run `bash tests/check.sh` for isolated shell tests. These do not boot Linux.
