#!/usr/bin/env bash
# docker-build.sh — runs INSIDE an archlinux container.
# Builds every pkgs/*/PKGBUILD, generates an ephemeral repo signing key if
# none is provided, and publishes packages into repo.sigmaos/<branch>.
# Never run on the host directly.
set -euo pipefail

BRANCH="${1:-unstable}"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
KEY_ID="${SIGMAOS_REPO_KEY:-sigmaos@sigmaos.local}"
export GNUPGHOME=/tmp/sigmaos-gnupg
mkdir -p "$GNUPGHOME" && chmod 700 "$GNUPGHOME"

pacman -Syu --noconfirm --needed base-devel pacman-contrib gnupg >/dev/null

# --- Signing key (release builds inject a real key via SIGMAOS_GPG_KEY_FILE)
if [[ -n "${SIGMAOS_GPG_KEY_FILE:-}" ]]; then
    gpg --batch --import "$SIGMAOS_GPG_KEY_FILE"
else
    gpg --batch --pinentry-mode loopback --passphrase '' --gen-key <<EOF
Key-Type: RSA
Key-Length: 4096
Name-Real: SigmaOS Repo (ephemeral CI key)
Name-Email: $KEY_ID
Expire-Date: 0
%commit
EOF
fi

# Share the keyring with the unprivileged build user.
id -u builder >/dev/null 2>&1 || useradd -m builder
chmod 755 "$GNUPGHOME"
chown -R builder:builder "$REPO_ROOT" "$GNUPGHOME"

# --- Build each package
BUILT=()
for pkgdir in "$REPO_ROOT"/pkgs/*/; do
    name="$(basename "$pkgdir")"
    echo "=== building $name ==="
    # Always re-export the public key: the signing key may differ between
    # runs (ephemeral CI keys), and a stale sigmaos-repo.gpg would ship a
    # pubkey that doesn't match the repo.db signature.
    if [[ "$name" == "sigmaos-repo-keyring" ]]; then
        gpg --batch --yes --export "$KEY_ID" > "$pkgdir/sigmaos-repo.gpg"
    fi
    su builder -c "export GNUPGHOME=$GNUPGHOME; cd /repo/pkgs/$name && makepkg -f --noconfirm"
    BUILT+=("/repo/pkgs/$name")
done

# --- Populate the repo branch
su builder -c "export GNUPGHOME=$GNUPGHOME; /repo/scripts/repo-update.sh $BRANCH ${BUILT[*]}"

echo "=== done: repo.sigmaos/$BRANCH populated under $REPO_ROOT ==="
ls -la "$REPO_ROOT/repo.sigmaos/$BRANCH/x86_64/"
