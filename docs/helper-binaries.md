# Helper binaries

This tree mixes source-backed helpers, partially-audited helpers, and one
missing helper family.

## Source-backed

`vtoytool_*`

- Source location in this tree: `third_party/vtoytool-src/`
- Local origin: copied from `Ventoy-master/VtoyTool/`
- Build path: `./scripts/build-vtoytool.sh`

## Standalone vtoyboot disk scanners

The three `tools/vtoydump*` files come from the tarball inside the official
[vtoyboot 1.0.36 release](https://github.com/ventoy/vtoyboot/releases/tag/v1.0.36).
The ISO SHA-256 is `e0fd493014b57f2c72c7b1b45c53b3e7cd3b746fedee5a9f20b057811168267e`.
Check the extracted files with `sha256sum -c docs/vtoydump.sha256`.

The vendored multicall applet expects a parameter file. It cannot replace
the standalone metadata probe (`-c`) or linear table generator (`-L`).
The standalone helper sources are absent from this tree.

## Upstream source identified, not yet vendored

`vtoypartx*`

- Upstream source family: `util-linux` `partx`
- Existing local note: `toolsbuild.txt` at the project root
- Why still shipped as binaries here:
  static cross-builds for all shipped architectures are not wired into this
  normalized project yet

## Binary kept for now

`vtoycheck*`

- Purpose inferred from runtime use and embedded strings:
  validates that the target disk is GPT and suitable for the legacy GRUB embed
  path used by `tools/efi_legacy_grub.sh`
- Embedded strings include:
  `usage: vtoycheck /dev/sdb`
  `EFI PART`
  `NOT gpt partition`
  `biosgrub partition exist`
- Status:
  source not recovered from the local dump, and not yet reimplemented in this
  normalized tree
