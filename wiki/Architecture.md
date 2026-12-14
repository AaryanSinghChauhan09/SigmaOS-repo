# Architecture

## System diagram

```mermaid
graph TD
    BS["SigmaOS-build-system\n(builds .pkg.tar.zst + .sig)"]
    SR["SigmaOS-repo\n(signs & publishes repo database)"]
    SM["SigmaOS-mirror\n(distributes via HTTPS)"]
    SYS["Installed SigmaOS systems\n(pacman SigLevel = Required)"]

    BS -->|"signed package + .sig"| SR
    SR -->|"repo-publish.sh (rsync)"| SM
    SM -->|"pacman -Syu"| SYS
```

The build system produces signed packages; `SigmaOS-repo` gates them into the
archive and re-signs the database; the mirror distributes the archive; pacman
on installed systems verifies every package and database signature before
applying any update.

## repo-update flow

`scripts/repo-update.sh [--dry-run] <stable|unstable> [pkg-dir ...]`

```
acquire lockfile
  │
  ├─ for each pkg-dir
  │    └─ for each *.pkg.tar.*
  │         ├─ skip debug packages
  │         ├─ skip identical files (cmp -s)
  │         ├─ copy package → staging dir
  │         └─ copy .sig → staging dir
  │
  ├─ collect all packages in staging dir
  ├─ verify every package has a .sig
  ├─ repo-add --sign --include-sigs -k $KEY_ID staging/sigmaos.db.tar.gz pkg...
  ├─ materialize symlinks (db / files / sigs) as real files
  ├─ mv live-dir  →  live-dir.old.$$   (atomic swap)
  ├─ mv staging   →  live-dir
  └─ rm -rf live-dir.old.$$

release lockfile
```

The staging-then-rename pattern means pacman clients never see a half-updated
repo directory; they either read the old state or the new state, never a mix.

The lockfile (`/tmp/sigmaos-repo-update-<branch>.lock`) prevents two
concurrent invocations from corrupting the staging directory.

## repo-publish flow

`scripts/repo-publish.sh <stable|unstable> <user@host:/srv/repo/> [rsync args]`

```
rsync -avz --delete
  repo.sigmaos/<branch>/x86_64/   →   mirror:<dest>/<branch>/x86_64/
```

Rsync's `--delete` flag removes packages on the mirror that are no longer in
the local archive, keeping the mirror a faithful replica rather than an
accumulating dump.

## Key relationship to other components

| Component             | Role                                           |
|-----------------------|------------------------------------------------|
| `SigmaOS-build-system`| Produces signed `.pkg.tar.zst` files           |
| `SigmaOS-repo`        | Archives, signs the database, publishes        |
| `SigmaOS-mirror`      | Hosts the archive over HTTPS                   |
| `SigmaOS-ISO`         | Embeds the mirror URL for first-time installs  |
