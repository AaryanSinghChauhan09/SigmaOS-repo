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

pacman -Syu --noconfirm --needed base-devel pacman-contrib gnupg sudo >/dev/null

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

# Share the keyring with the unprivileged build user. Passwordless sudo lets
# `makepkg -s` install depends/makedepends (e.g. Qt for calamares) into the
# throwaway build container.
id -u builder >/dev/null 2>&1 || useradd -m builder
echo 'builder ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/builder
chmod 440 /etc/sudoers.d/builder
chmod 755 "$GNUPGHOME"
chown -R builder:builder "$REPO_ROOT" "$GNUPGHOME"

# Local staging repo: packages built earlier in this run are published here
# immediately so later packages can resolve them as dependencies (e.g.
# sigmaos-calamares depends on calamares). Unsigned — SigLevel Never.
# The repo must not be named "local": that name is already taken by ALPM's
# installed-packages database and pacman refuses to register it.
DEP_REPO=/tmp/sigmaos-dep-repo
SIGMADEPS_DB=sigmadeps.db.tar.gz
mkdir -p "$DEP_REPO"
if ! grep -q '^\[sigmadeps\]' /etc/pacman.conf; then
    printf '\n[sigmadeps]\nSigLevel = Never\nServer = file://%s\n' "$DEP_REPO" >> /etc/pacman.conf
fi
# Seed an empty db and install it into the sync dir: pacman -S (run by
# makepkg -s) refuses to run while any configured repo has no local db.
repo-add "$DEP_REPO/$SIGMADEPS_DB" >/dev/null 2>&1 || true
install -m644 "$DEP_REPO/$SIGMADEPS_DB" /var/lib/pacman/sync/sigmadeps.db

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
    su builder -c "export GNUPGHOME=$GNUPGHOME; \
        export PACKAGER='SigmaOS Team <sigmaos@sigmaos.local>'; \
        cd /repo/pkgs/$name && makepkg -f -s --noconfirm --sign --key '$KEY_ID'"
    # Publish the artifact into the local dep repo so later packages in this
    # run can depend on it.
    shopt -s nullglob
    for artifact in "/repo/pkgs/$name"/*.pkg.tar.zst; do
        [[ -e "$artifact" ]] || continue
        install -m644 "$artifact" "$DEP_REPO/"
    done
    shopt -u nullglob
    repo-add "$DEP_REPO/$SIGMADEPS_DB" "$DEP_REPO"/*.pkg.tar.zst >/dev/null 2>&1 || true
    # Sync dbs are stored as the downloaded .tar.gz verbatim, so copying the
    # repo-add output into the sync dir is equivalent to `pacman -Sy` for
    # this one repo (which `pacman -Sy <name>` cannot do anyway).
    install -m644 "$DEP_REPO/$SIGMADEPS_DB" /var/lib/pacman/sync/sigmadeps.db
    BUILT+=("/repo/pkgs/$name")
done

# --- Populate the repo branch
su builder -c "export GNUPGHOME=$GNUPGHOME; /repo/scripts/repo-update.sh $BRANCH ${BUILT[*]}"

echo "=== done: repo.sigmaos/$BRANCH populated under $REPO_ROOT ==="
ls -la "$REPO_ROOT/repo.sigmaos/$BRANCH/x86_64/"
