#!/usr/bin/env bash
# repo-publish.sh — rsync a built repo branch to the public mirror.
# Usage: repo-publish.sh <stable|unstable> <user@host:/srv/repo/> [extra rsync args]
set -euo pipefail

BRANCH="${1:-}"
DEST="${2:-}"

if [[ "$BRANCH" != "stable" && "$BRANCH" != "unstable" ]]; then
    echo "Usage: $0 <stable|unstable> <user@host:/srv/repo/> [rsync args]" >&2
    exit 1
fi
if [[ -z "$DEST" ]]; then
    echo "Missing destination." >&2
    exit 1
fi

SIGMAOS_BASE="${SIGMAOS_REPO_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
SRC="$SIGMAOS_BASE/repo.sigmaos/$BRANCH/x86_64/"

# Publish under repo.sigmaos/$BRANCH/x86_64 on the mirror.
rsync -avz --delete "${@:3}" "$SRC" "${DEST%/}/$BRANCH/x86_64/"
echo "Published $BRANCH -> $DEST$BRANCH/x86_64/"
