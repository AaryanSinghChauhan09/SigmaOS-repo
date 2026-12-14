#!/usr/bin/env bash
# repo-update.sh — rebuild and sign a pacman repo branch (stable|unstable).
# Run on an Arch (or Arch-chroot) build host with pacman-contrib installed.
# Usage: repo-update.sh [--dry-run] <stable|unstable> [pkg-dir ...]
set -euo pipefail

# ---------------------------------------------------------------------------
# Argument parsing
# ---------------------------------------------------------------------------
DRY_RUN=0
ARGS=()
for arg in "$@"; do
    if [[ "$arg" == "--dry-run" ]]; then
        DRY_RUN=1
    else
        ARGS+=("$arg")
    fi
done
set -- "${ARGS[@]+"${ARGS[@]}"}"

BRANCH="${1:-}"
shift || true
PKG_DIRS=("$@")

if [[ "$BRANCH" != "stable" && "$BRANCH" != "unstable" ]]; then
    echo "Usage: $0 [--dry-run] <stable|unstable> [pkg-dir ...]" >&2
    exit 1
fi

SIGMAOS_BASE="${SIGMAOS_REPO_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
REPO_DIR="$SIGMAOS_BASE/repo.sigmaos/$BRANCH/x86_64"
KEY_ID="${SIGMAOS_REPO_KEY:?SIGMAOS_REPO_KEY must be set}"

# ---------------------------------------------------------------------------
# Lockfile — prevent concurrent runs
# ---------------------------------------------------------------------------
LOCK_FILE="${TMPDIR:-/tmp}/sigmaos-repo-update-${BRANCH}.lock"

acquire_lock() {
    exec 9>"$LOCK_FILE"
    if ! flock -n 9; then
        echo "Another repo-update is already running for branch '$BRANCH' (lock: $LOCK_FILE)." >&2
        exit 1
    fi
}

release_lock() {
    flock -u 9
    rm -f "$LOCK_FILE"
}

# ---------------------------------------------------------------------------
# Dry-run helper
# ---------------------------------------------------------------------------
dry_echo() {
    echo "[dry-run] $*"
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
if [[ "$DRY_RUN" -eq 0 ]]; then
    acquire_lock
    trap release_lock EXIT
fi

if [[ "$DRY_RUN" -eq 1 ]]; then
    dry_echo "Branch:   $BRANCH"
    dry_echo "Repo dir: $REPO_DIR"
    dry_echo "Key ID:   $KEY_ID"
fi

# Prepare a temporary staging area for atomic update
STAGING_DIR=""
if [[ "$DRY_RUN" -eq 0 ]]; then
    mkdir -p "$REPO_DIR"
    STAGING_DIR="$(mktemp -d "${REPO_DIR}.staging.XXXXXX")"
    trap 'release_lock; rm -rf "$STAGING_DIR"' EXIT
    # Seed staging dir with current repo contents so we do incremental update
    if [[ -d "$REPO_DIR" ]]; then
        cp -a "$REPO_DIR/." "$STAGING_DIR/"
    fi
fi

# Copy new packages into the staging dir (skip duplicates).
shopt -s nullglob

for d in "${PKG_DIRS[@]+"${PKG_DIRS[@]}"}"; do
    if [[ ! -d "$d" ]]; then
        echo "not a directory: $d" >&2
        exit 1
    fi
    for pkg in "$d"/*.pkg.tar.*; do
        [[ -e "$pkg" ]] || continue
        [[ "$pkg" == *.sig ]] && continue
        # Debug packages belong in a separate debug repo (Arch convention).
        if [[ "$(basename "$pkg")" == *-debug-*.pkg.tar.* ]]; then
            echo "skip (debug pkg): $(basename "$pkg")"
            continue
        fi
        base="$(basename "$pkg")"
        dest_pkg="${STAGING_DIR:-$REPO_DIR}/$base"
        # Skip true duplicates; refresh when content differs.
        if [[ -e "$dest_pkg" ]] && cmp -s "$pkg" "$dest_pkg"; then
            echo "skip (identical): $base"
        else
            if [[ "$DRY_RUN" -eq 1 ]]; then
                dry_echo "would add: $base"
            else
                install -m644 "$pkg" "$dest_pkg"
                echo "added: $base"
            fi
        fi
        # Detached package signatures are required by SigLevel = Required.
        if [[ -f "$pkg.sig" ]]; then
            if [[ "$DRY_RUN" -eq 0 ]]; then
                install -m644 "$pkg.sig" "${STAGING_DIR}/${base}.sig"
            else
                dry_echo "would add sig: ${base}.sig"
            fi
        else
            echo "missing package signature: ${pkg}.sig" >&2
            exit 1
        fi
    done
done

shopt -u nullglob

# Collect packages for repo-add
DB_NAME="${SIGMAOS_REPO_NAME:-sigmaos}"

shopt -s nullglob
pkgs=()
src_dir="${STAGING_DIR:-$REPO_DIR}"
for pkg in "$src_dir"/*.pkg.tar.*; do
    if [[ "$pkg" != *.sig && "$(basename "$pkg")" != *-debug-*.pkg.tar.* ]]; then
        pkgs+=("$pkg")
    fi
done
shopt -u nullglob

if [[ "${#pkgs[@]}" -eq 0 ]]; then
    if [[ "$DRY_RUN" -eq 1 ]]; then
        dry_echo "No packages in staging — nothing to add."
        exit 0
    fi
    echo "No packages in $REPO_DIR — nothing to add." >&2
    exit 1
fi

# Verify all packages have signatures
missing_sigs=0
for pkg in "${pkgs[@]}"; do
    if [[ ! -f "$pkg.sig" ]]; then
        echo "missing repo signature for $(basename "$pkg")" >&2
        missing_sigs=1
    fi
done
[[ "$missing_sigs" -eq 0 ]] || exit 1

if [[ "$DRY_RUN" -eq 1 ]]; then
    dry_echo "would run: repo-add --sign --include-sigs -k $KEY_ID $src_dir/$DB_NAME.db.tar.gz [${#pkgs[@]} packages]"
    dry_echo "would materialize symlinks: $DB_NAME.db, $DB_NAME.files, $DB_NAME.db.sig, $DB_NAME.files.sig"
    dry_echo "would rename $src_dir -> $REPO_DIR (atomic)"
    echo "Dry-run complete for branch '$BRANCH'."
    exit 0
fi

# Rebuild the db from scratch in staging (stale db files cause verify failures)
rm -f "$STAGING_DIR"/*.db "$STAGING_DIR"/*.db.tar.gz* "$STAGING_DIR"/*.files \
      "$STAGING_DIR"/*.files.tar.gz* "$STAGING_DIR"/*.db.sig "$STAGING_DIR"/*.files.sig

repo-add --sign --include-sigs -k "$KEY_ID" "$STAGING_DIR/$DB_NAME.db.tar.gz" "${pkgs[@]}"

# Materialize symlinks for static hosting (raw.githubusercontent.com does not
# resolve in-repo symlinks reliably).
for link in "$STAGING_DIR/$DB_NAME.db" "$STAGING_DIR/$DB_NAME.files" \
            "$STAGING_DIR/$DB_NAME.db.sig" "$STAGING_DIR/$DB_NAME.files.sig"; do
    if [[ -L "$link" ]]; then
        target="$(readlink "$link")"
        rm -f "$link"
        if [[ -f "$STAGING_DIR/$target" ]]; then
            cp -f "$STAGING_DIR/$target" "$link"
        fi
    fi
done

# Atomic swap: rename staging dir over the live repo dir
OLD_DIR="${REPO_DIR}.old.$$"
if [[ -d "$REPO_DIR" ]]; then
    mv "$REPO_DIR" "$OLD_DIR"
fi
mv "$STAGING_DIR" "$REPO_DIR"
rm -rf "$OLD_DIR"
STAGING_DIR=""  # prevent cleanup trap from removing the now-live dir

echo "Repo '$BRANCH' updated at $REPO_DIR (db: $DB_NAME)"
echo "Signatures produced with key: $KEY_ID"
