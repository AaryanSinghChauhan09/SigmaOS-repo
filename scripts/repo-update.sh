#!/usr/bin/env bash
# repo-update.sh — rebuild and sign a pacman repo branch (stable|unstable).
# Run on an Arch (or Arch-chroot) build host with pacman-contrib installed.
# Usage: repo-update.sh <stable|unstable> [pkg-dir ...]
set -euo pipefail

BRANCH="${1:-}"
shift || true
PKG_DIRS=("$@")

if [[ "$BRANCH" != "stable" && "$BRANCH" != "unstable" ]]; then
    echo "Usage: $0 <stable|unstable> [pkg-dir ...]" >&2
    exit 1
fi

SIGMAOS_BASE="${SIGMAOS_REPO_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
REPO_DIR="$SIGMAOS_BASE/repo.sigmaos/$BRANCH/x86_64"
KEY_ID="${SIGMAOS_REPO_KEY:-sigmaos@sigmaos.local}"

mkdir -p "$REPO_DIR"

# Copy new packages into the repo dir (skip duplicates).
for d in "${PKG_DIRS[@]}"; do
    [[ -d "$d" ]] || { echo "not a directory: $d" >&2; exit 1; }
    for pkg in "$d"/*.pkg.tar.*; do
        [[ -e "$pkg" ]] || continue
        base="$(basename "$pkg")"
        if [[ -e "$REPO_DIR/$base" ]]; then
            echo "skip (exists): $base"
            continue
        fi
        install -m644 "$pkg" "$REPO_DIR/$base"
        echo "added: $base"
    done
done

# Regenerate the repo database. pacman fetches <reponame>.db, so the db
# file must be named after the pacman section (default: sigmaos), not the
# generic repo.db — repo-add emits <name>.db.tar.gz plus <name>.db and
# <name>.files symlinks automatically.
DB_NAME="${SIGMAOS_REPO_NAME:-sigmaos}"
shopt -s nullglob
pkgs=("$REPO_DIR"/*.pkg.tar.*)
if [[ ${#pkgs[@]} -eq 0 ]]; then
    echo "No packages in $REPO_DIR — nothing to add." >&2
    exit 1
fi
repo-add --verify --sign -k "$KEY_ID" "$REPO_DIR/$DB_NAME.db.tar.gz" "${pkgs[@]}"

echo "Repo '$BRANCH' updated at $REPO_DIR (db: $DB_NAME)"
echo "Signatures produced with key: $KEY_ID"
