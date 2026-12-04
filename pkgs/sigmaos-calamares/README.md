# sigmaos-calamares

Calamares installer configuration for SigmaOS — the Phase 2 "Debian model"
installer from `SIGMAOS_DISTRIBUTION_GAP_PLAN.md` / the Arch-derivative plan.
Ships as a signed `repo.sigmaos` package alongside `sigmaos-repo-keyring`
and `sigmaos-base`.

## Contents (`src/etc/calamares/`)

- `settings.conf` — installer sequence, branding, UI, YAML answer-saving.
- `branding/sigmaos/branding.desc` — product name/version/links (drop a
  `logo.png` next to it for wizard art).
- `modules/*.conf` — per-module settings installed to `/etc/calamares/modules/`.

## Module sequence

welcome → locale → keyboard → partition → users → summary → unpackfs →
fstab → bootloader → services-systemd → umount

- `partition.conf`: guided + manual partitioning, Btrfs/LVM, optional LUKS —
  matches `installer-hooks/90-sigmaos-snapshot.hook`.
- `bootloader.conf`: GRUB for EFI and BIOS (matches
  `installer/grub-config.sh`).
- `services-systemd.conf`: NetworkManager + systemd-timesyncd.

## Companion package: `calamares`

`../calamares/` builds the Calamares binary itself as a `repo.sigmaos`
package (PKGBUILD adapted from the AUR package, x86_64-only — the aarch64
port was abandoned upstream). It carries the yay/paru backend patches
because SigmaOS ships `yay` as the default AUR helper
(`sigmaos-base.packages`).

## ISO integration

Once `repo.sigmaos` publishes these packages, the ISO build adds
`sigmaos-calamares` (and `calamares`) to the installed package set and the
live image gets an "Install SigmaOS" launcher. Wire
`installer/setup-profile.sh` (location-independent, honors
`SIGMAOS_WORK_DIR`) as a Calamares exec/unpackfs hook so the Btrfs
snapshot hook, theme symlinks, and init setup run post-install.

## Status

Scaffold. Next milestone: `scripts/build-packages.sh unstable` produces
both `.pkg.tar.zst` files; then a QEMU unattended-install test via
`sigmaos-work/iso-test/`.
