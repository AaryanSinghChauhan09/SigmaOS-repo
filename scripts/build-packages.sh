#!/usr/bin/env bash
# build-packages.sh — build all pkgs/* packages in an archlinux Docker
# container and publish them into repo.sigmaos/<branch> (default: unstable).
# Usage: build-packages.sh [stable|unstable]
set -euo pipefail

BRANCH="${1:-unstable}"
SIGMAOS_BASE="${SIGMAOS_REPO_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

exec docker run --rm \
    -v "$SIGMAOS_BASE:/repo" \
    -w /repo \
    archlinux bash /repo/scripts/docker-build.sh "$BRANCH"
