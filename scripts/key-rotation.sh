#!/usr/bin/env bash
# key-rotation.sh — rotate the GPG signing key for the SigmaOS pacman repo.
# Usage: key-rotation.sh --new-key-id <KEYID> --old-key-id <KEYID>
#
# Steps performed:
#   1. Verify both key IDs are present in the keyring.
#   2. Export the new public key to the keys/ directory.
#   3. Import the new public key on the local keyring (idempotent).
#   4. Re-sign the repo database with the new key (atomic staging-then-rename).
#   5. Print a reminder to revoke / archive the old key.
set -euo pipefail

NEW_KEY_ID=""
OLD_KEY_ID=""

# ---------------------------------------------------------------------------
# Argument parsing
# ---------------------------------------------------------------------------
while [[ "$#" -gt 0 ]]; do
    case "$1" in
        --new-key-id)
            NEW_KEY_ID="${2:?--new-key-id requires a value}"
            shift 2
            ;;
        --old-key-id)
            OLD_KEY_ID="${2:?--old-key-id requires a value}"
            shift 2
            ;;
        *)
            echo "Unknown argument: $1" >&2
            echo "Usage: $0 --new-key-id <KEYID> --old-key-id <KEYID>" >&2
            exit 1
            ;;
    esac
done

if [[ -z "$NEW_KEY_ID" || -z "$OLD_KEY_ID" ]]; then
    echo "Both --new-key-id and --old-key-id are required." >&2
    echo "Usage: $0 --new-key-id <KEYID> --old-key-id <KEYID>" >&2
    exit 1
fi

SIGMAOS_BASE="${SIGMAOS_REPO_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
KEYS_DIR="$SIGMAOS_BASE/keys"
BRANCH="${SIGMAOS_REPO_BRANCH:-stable}"
REPO_DIR="$SIGMAOS_BASE/repo.sigmaos/$BRANCH/x86_64"
DB_NAME="${SIGMAOS_REPO_NAME:-sigmaos}"

echo "==> SigmaOS repo key rotation"
echo "    Old key: $OLD_KEY_ID"
echo "    New key: $NEW_KEY_ID"
echo ""

# ---------------------------------------------------------------------------
# Step 1: Verify both keys exist in the keyring
# ---------------------------------------------------------------------------
echo "[1/5] Verifying keys are present in GPG keyring..."
if ! gpg --list-keys "$NEW_KEY_ID" > /dev/null 2>&1; then
    echo "ERROR: New key '$NEW_KEY_ID' not found in keyring." >&2
    echo "       Import or generate it before running this script." >&2
    exit 1
fi
if ! gpg --list-keys "$OLD_KEY_ID" > /dev/null 2>&1; then
    echo "WARNING: Old key '$OLD_KEY_ID' not found in keyring — skipping old-key checks." >&2
fi
echo "    OK — new key verified in keyring."
echo ""

# ---------------------------------------------------------------------------
# Step 2: Export the new public key to keys/
# ---------------------------------------------------------------------------
echo "[2/5] Exporting new public key to $KEYS_DIR/..."
mkdir -p "$KEYS_DIR"
NEW_KEY_FILE="$KEYS_DIR/sigmaos-repo-${NEW_KEY_ID}.gpg"
gpg --armor --export "$NEW_KEY_ID" > "$NEW_KEY_FILE"
echo "    Exported: $NEW_KEY_FILE"
echo ""

# ---------------------------------------------------------------------------
# Step 3: Import the new public key (idempotent — safe to re-run)
# ---------------------------------------------------------------------------
echo "[3/5] Importing new public key into local keyring (idempotent)..."
gpg --import "$NEW_KEY_FILE"
echo "    Import complete."
echo ""

# ---------------------------------------------------------------------------
# Step 4: Re-sign the repo database with the new key (atomic staging-then-rename)
# ---------------------------------------------------------------------------
echo "[4/5] Re-signing repo database with new key (via atomic staging area)..."
DB_TAR="$REPO_DIR/$DB_NAME.db.tar.gz"

if [[ ! -f "$DB_TAR" ]]; then
    echo "WARNING: Repo database not found at $DB_TAR" >&2
    echo "         Run repo-update.sh first to build the database." >&2
    echo "         Skipping re-sign step." >&2
else
    # Build a staging directory so the live repo is never left without a valid
    # signature (same pattern as repo-update.sh).
    STAGING_DIR="$(mktemp -d "${REPO_DIR}.rotation.XXXXXX")"
    cleanup_staging() { rm -rf "$STAGING_DIR"; }
    trap cleanup_staging EXIT

    # Seed staging from the live repo
    cp -a "$REPO_DIR/." "$STAGING_DIR/"

    # Remove old .sig files from staging so repo-add regenerates them
    rm -f "$STAGING_DIR/$DB_NAME.db.sig" "$STAGING_DIR/$DB_NAME.files.sig" \
          "$STAGING_DIR/$DB_NAME.db.tar.gz.sig" "$STAGING_DIR/$DB_NAME.files.tar.gz.sig"

    # Collect packages from staging (live dir is untouched until atomic swap)
    shopt -s nullglob
    pkgs=()
    for pkg in "$STAGING_DIR"/*.pkg.tar.*; do
        if [[ "$pkg" != *.sig && "$(basename "$pkg")" != *-debug-*.pkg.tar.* ]]; then
            pkgs+=("$pkg")
        fi
    done
    shopt -u nullglob

    if [[ "${#pkgs[@]}" -eq 0 ]]; then
        echo "No packages found in $REPO_DIR — cannot re-sign an empty repo." >&2
        exit 1
    fi

    repo-add --sign --include-sigs -k "$NEW_KEY_ID" "$STAGING_DIR/$DB_NAME.db.tar.gz" "${pkgs[@]}"

    # Materialize symlinks for static hosting in staging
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

    # Atomic swap: replace the live repo with the re-signed staging directory
    OLD_DIR="${REPO_DIR}.old.$$"
    mv "$REPO_DIR" "$OLD_DIR"
    mv "$STAGING_DIR" "$REPO_DIR"
    rm -rf "$OLD_DIR"
    STAGING_DIR=""  # prevent cleanup trap from removing the now-live dir
    trap - EXIT

    echo "    Re-sign complete (atomic swap performed)."
fi
echo ""

# ---------------------------------------------------------------------------
# Step 5: Reminders for the operator
# ---------------------------------------------------------------------------
echo "[5/5] Post-rotation checklist:"
echo "    [ ] Update SIGMAOS_REPO_KEY in CI/CD secrets to: $NEW_KEY_ID"
echo "    [ ] Publish the new public key: $NEW_KEY_FILE"
echo "    [ ] Update pacman.conf on SigmaOS systems to trust the new key"
echo "    [ ] Run: gpg --edit-key $OLD_KEY_ID  (then 'revuid' or 'expire')"
echo "    [ ] Archive the old key backup securely before removing it"
echo ""
echo "Key rotation complete. New signing key: $NEW_KEY_ID"
