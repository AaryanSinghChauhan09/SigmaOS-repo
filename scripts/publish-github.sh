#!/usr/bin/env bash
# publish-github.sh — commit and push the built repo.sigmaos/ content to
# the SigmaOS-repo GitHub repo so raw.githubusercontent.com can serve it
# to pacman clients.
# Usage: publish-github.sh [commit-message]
set -euo pipefail

SIGMAOS_BASE="${SIGMAOS_REPO_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
cd "$SIGMAOS_BASE"

MSG="${1:-chore(repo): publish repo.sigmaos $(date -u +%Y-%m-%dT%H:%M:%SZ)}"

git add repo.sigmaos/
git diff --cached --quiet && { echo "Nothing to publish."; exit 0; }
git commit -m "$MSG"
git push origin HEAD

echo "Published to $(git remote get-url origin)"
