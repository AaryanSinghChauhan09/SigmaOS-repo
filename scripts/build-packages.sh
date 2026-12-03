#!/usr/bin/env bash
# build-packages.sh — build all pkgs/* packages in an archlinux Docker
# container and publish them into repo.sigmaos/<branch> (default: unstable).
# Usage: build-packages.sh [stable|unstable]
set -euo pipefail

BRANCH="${1:-unstable}"
SIGMAOS_BASE="${SIGMAOS_REPO_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

# Release signing: if a secret key export exists at ~/.sigmaos-secrets/
# sigmaos-repo-sec.gpg (or SIGMAOS_GPG_KEY_FILE points elsewhere), mount it
# read-only and have docker-build.sh import it instead of generating an
# ephemeral key.
EXTRA_MOUNTS=()
if [[ -z "${SIGMAOS_GPG_KEY_FILE:-}" && -f "$HOME/.sigmaos-secrets/sigmaos-repo-sec.gpg" ]]; then
    SIGMAOS_GPG_KEY_FILE="$HOME/.sigmaos-secrets/sigmaos-repo-sec.gpg"
fi
if [[ -n "${SIGMAOS_GPG_KEY_FILE:-}" ]]; then
    keydir="$(dirname "$SIGMAOS_GPG_KEY_FILE")"
    EXTRA_MOUNTS=(-v "$keydir:/secrets:ro" -e "SIGMAOS_GPG_KEY_FILE=/secrets/$(basename "$SIGMAOS_GPG_KEY_FILE")")
fi

exec docker run --rm \
    -v "$SIGMAOS_BASE:/repo" \
    "${EXTRA_MOUNTS[@]}" \
    -w /repo \
    archlinux bash /repo/scripts/docker-build.sh "$BRANCH"
