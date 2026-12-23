# repo.sigmaos — SigmaOS binary overlay repository

Signed pacman binary repository carrying only SigmaOS packages
(`sigmaos-*` tools, themes, configs, `sigmaos-keyring`). Arch packages
always come from official Arch mirrors — this repo is a strict overlay,
EndeavourOS `endeavouros`-style.

Every package and the repository database are signed with the SigmaOS repo
key. Package `.sig` files are embedded in `sigmaos.db`, so clients can keep
`SigLevel = Required DatabaseOptional` without trusting unsigned packages.

## Layout

```
repo.sigmaos/
  stable/x86_64/     # snapshot-tested overlay (repo.db, *.pkg.tar.*)
  unstable/x86_64/   # rolling overlay
keys/                # public keys only — private signing key stays offline
docs/                # key lifecycle, signing and release procedures
scripts/
  repo-update.sh     # repo-add + GPG sign a branch
  repo-publish.sh    # rsync a branch to the mirror
pkgs/sigmaos-repo-keyring/pacman.conf.snippet  # shipped inside sigmaos-repo-keyring package
```

## Workflow

1. Build packages on an Arch host (`makepkg`).
2. `scripts/repo-update.sh stable /path/to/pkgdir` — adds packages,
   regenerates `repo.db`/`repo.db.sig`.
3. `scripts/repo-publish.sh stable user@repo-host:/srv/repo/`
4. Clients get the `[sigmaos]` block automatically via the
   `sigmaos-repo-keyring` package (install scriptlet appends it to
   `/etc/pacman.conf`).

## Rules

- Never commit private keys or `*.sig` private material — `keys/` holds
  public keys only.
- Packages here must be SigmaOS-authored; never repackage Arch packages.
- Bump `stable` only after the ISO/VM smoke test passes.

## Status note (2026-12-03)

`SigmaOS-pkgs` (`pkgs.sigmaos.org/<channel>/<arch>`, channels
edge → rc → stable) is the **canonical** package pipeline — it already
implements this overlay model at production scale (354 recipes,
containerized builds, vendored PGP keys). This component remains useful as
the lightweight stable/unstable branch scaffold and for its
`repo-update.sh`/`repo-publish.sh` signing flow, but new package recipes
belong in `SigmaOS-pkgs/pkgbuilds/`, not `pkgs/` here. The `calamares` and
`sigmaos-calamares` experiments moved there.

## What's next

- Harden edge cases, extend differential tests against the reference behavior, and wire the component into the ISO image / dependent suites.
- Agent entry points: `AGENTS.md` (rules), `STATUS.md` (current state + fleet connections), `COMPONENT.toml` (contract), `wiki/` (full docs).

## See Also

- [SigmaOS](https://github.com/AaryanSinghChauhan09/SigmaOS) — fleet connector & registry
- [SigmaOS-meta](https://github.com/AaryanSinghChauhan09/SigmaOS-meta) — fleet status & agent guide
- [SigmaOS-ISO](https://github.com/AaryanSinghChauhan09/SigmaOS-ISO) — bootable images + installers
