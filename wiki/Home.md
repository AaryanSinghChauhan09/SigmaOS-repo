# SigmaOS-repo

SigmaOS-repo is the signed pacman overlay repository for SigmaOS. It manages
the binary package archive: organizing packages by branch (`stable` / `unstable`),
signing the repository database with GPG, and publishing the archive to the
SigmaOS mirror for distribution to installed systems.

## Purpose

SigmaOS is an Arch-based distribution that ships its own overlay packages on
top of the Arch Linux upstream. Rather than patching every package into the
Arch repos, SigmaOS maintains a lightweight overlay that holds only the packages
unique to the SigmaOS identity (themes, first-boot tooling, branding, etc.).

`SigmaOS-repo` provides the tooling to build and maintain that overlay. It is
inspired by Debian's `dak` archive kit: packages move through a signing gate
before they reach users, and the repository database is regenerated atomically
to avoid partial-update windows.

## Signed overlay repo model

Packages enter the repo in two steps:

1. **Build**: a package is built (by `SigmaOS-build-system` or a developer) and
   signed with the SigmaOS GPG key to produce a `.pkg.tar.zst` + `.sig` pair.
2. **Publish**: `scripts/repo-update.sh` copies the signed package into the
   repo archive, regenerates and re-signs the `sigmaos.db` database, then
   atomically swaps the new archive into place. `scripts/repo-publish.sh`
   syncs the archive to the SigmaOS mirror via rsync.

Pacman is configured with `SigLevel = Required` for the `sigmaos` section,
so it will reject any package or database whose signature is missing or does
not verify against the trusted key.

## Branches

| Branch     | Purpose                                 |
|------------|-----------------------------------------|
| `stable`   | Released packages; default for installs |
| `unstable` | Testing / pre-release builds            |

## Quick start

```bash
# Rebuild the stable repo with one new package dir
export SIGMAOS_REPO_KEY=YOUR_GPG_KEY_ID
bash scripts/repo-update.sh stable /path/to/pkg-output/

# Dry-run to see what would happen without making changes
bash scripts/repo-update.sh --dry-run stable /path/to/pkg-output/

# Publish to mirror
bash scripts/repo-publish.sh stable user@mirror.example.com:/srv/repo/
```

## See also

- [Architecture](Architecture.md) — system diagram and data flow
- [Development](Development.md) — agent and contributor rules
- [Key Management](Key-Management.md) — GPG lifecycle
- [Changelog](Changelog.md) — history of changes
