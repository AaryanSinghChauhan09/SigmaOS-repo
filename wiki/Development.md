# Development

## AI-agent rules for SigmaOS-repo

These rules apply to any AI agent or automated contributor working in this
repository. They encode the signed overlay repo domain conventions.

### Adding a new package to the repo

1. The package must be built outside this repo (by `SigmaOS-build-system` or
   a developer's local build). This repo does not contain build recipes — it
   is an archive, not a build system.
2. Every package file (`.pkg.tar.zst`) must have a detached GPG signature
   (`.pkg.tar.zst.sig`) signed by the key stored in `SIGMAOS_REPO_KEY`.
   `repo-update.sh` will reject packages without a `.sig`.
3. Run `repo-update.sh` with `--dry-run` first to verify the package would be
   accepted:
   ```bash
   export SIGMAOS_REPO_KEY=YOUR_KEY_ID
   bash scripts/repo-update.sh --dry-run stable /path/to/pkgs/
   ```
4. Run without `--dry-run` to commit the package to the archive.
5. Run `repo-publish.sh` to push the updated archive to the mirror.

### Shellcheck conventions

All shell scripts in `scripts/` must be shellcheck-clean (exit 0).

Key rules enforced:

- Always quote variables: `"$var"`, `"${array[@]}"`.
- Use `[[` for conditionals in bash scripts, not `[`.
- Handle empty globs with `shopt -s nullglob` before glob expansion; unset
  it afterwards with `shopt -u nullglob`.
- Use `set -euo pipefail` at the top of every script.
- Fail fast when required env vars are unset:
  `KEY_ID="${SIGMAOS_REPO_KEY:?SIGMAOS_REPO_KEY must be set}"`.
- Handle `cd` failures: `cd /some/dir || exit 1`, or use subshells.
- Do not use `cd` without error handling; prefer absolute paths.

The CI workflow runs `shellcheck scripts/*.sh` on every push and PR. A
shellcheck failure blocks merge.

### Testing with --dry-run

The `--dry-run` flag is the primary local testing mechanism:

```bash
# Simulate a stable repo update — no files written, no GPG needed
SIGMAOS_REPO_KEY=test-key bash scripts/repo-update.sh --dry-run stable /tmp/fakepkgs/
```

Output lines prefixed with `[dry-run]` show what would happen. Use this to
verify argument parsing, path resolution, and package filtering before running
for real.

The CI `dry-run-test` job runs `repo-update.sh --dry-run` against an empty
temp directory on every push to confirm the script parses and exits cleanly.

### Repo structure

```
scripts/
  repo-update.sh    — rebuild + sign the repo database (atomic, lockfile)
  repo-publish.sh   — rsync archive to mirror
  key-rotation.sh   — GPG key rotation helper
  build-packages.sh — package build helper
  docker-build.sh   — Docker-based build environment
  publish-github.sh — GitHub Packages publish helper
repo.sigmaos/
  stable/x86_64/    — live stable archive (packages + db)
  unstable/x86_64/  — live unstable archive
keys/               — exported public keys
conf/               — optional: gpg-key-id, repo name overrides
COMPONENT.toml      — machine-readable component contract
CHANGELOG.md        — change history
wiki/               — this documentation
```

### Branching and releases

SigmaOS-repo follows a rolling-release model. There are no version tags on
this repository. Changes go directly to `main`. The `stable` and `unstable`
branches refer to pacman repo branches (subdirectories), not git branches.
