# repo.sigmaos — SigmaOS binary overlay repository

Signed pacman binary repository carrying only SigmaOS packages
(`sigmaos-*` tools, themes, configs, `sigmaos-keyring`). Arch packages
always come from official Arch mirrors — this repo is a strict overlay,
EndeavourOS `endeavouros`-style.

## Layout

```
repo.sigmaos/
  stable/x86_64/     # snapshot-tested overlay (repo.db, *.pkg.tar.*)
  unstable/x86_64/   # rolling overlay
keys/                # public keys only — private signing key stays offline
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
