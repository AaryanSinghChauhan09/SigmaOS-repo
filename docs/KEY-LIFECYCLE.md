# SigmaOS repo signing key — lifecycle

This document records the trust anchor for `repo.sigmaos` and the procedures
for its use, rotation, revocation, and recovery. It is the operator-facing
companion to `keys/README.md` (public keys only).

## Key identity

| Field | Value |
|---|---|
| UID | SigmaOS Repo Signing Key `<sigmaos@sigmaos.local>` |
| Type | RSA 4096, certify + sign (`[SC]`) |
| Fingerprint | `5D84 C58B A312 2A43 7E37  D03A 88FE 92B1 F887 1302` |
| Short ID | `88FE92B1F8871302` |
| Created | 2026-12-03 |
| Public key shipped in | `sigmaos-repo-keyring` → `/usr/share/pacman/keyrings/sigmaos-repo.gpg` |

Verify the fingerprint before trusting any artifact:

```sh
gpg --show-keys --with-fingerprint /usr/share/pacman/keyrings/sigmaos-repo.gpg
```

The fingerprint above is the value to compare against out-of-band
(release notes, this repo's git history, maintainer communication).

## Private key handling

- The private key is **never committed**. `keys/` holds public material only.
- Signing happens offline or in a secret-managed environment, never in CI
  logs or shared workspaces. `scripts/docker-build.sh` uses an ephemeral
  `GNUPGHOME=/tmp/sigmaos-gnupg`; release builds inject the real private key
  via `SIGMAOS_GPG_KEY_FILE`, and `SIGMAOS_REPO_KEY` selects the key UID
  (default `sigmaos@sigmaos.local`). `scripts/repo-update.sh` signs with the
  same `SIGMAOS_REPO_KEY` identity.
- Back up the private key + revocation certificate to at least two
  maintainer-controlled offline locations immediately after generation.

## What is signed

- Every `*.pkg.tar.zst` in `repo.sigmaos/{stable,unstable}/x86_64/`
  (`makepkg --sign` / `repo-add --sign`).
- `sigmaos.db`, `sigmaos.files`, and their `.tar.gz` variants
  (`repo-add --sign --include-sigs`), so package `%PGPSIG%` entries are
  embedded in the database.
- Clients keep `SigLevel = Required DatabaseOptional` (see
  `pkgs/sigmaos-repo-keyring/pacman.conf.snippet`).

## Enrollment

1. Install `sigmaos-repo-keyring` from the ISO or overlay.
2. The `.INSTALL` scriptlet imports `sigmaos-repo.gpg` into pacman's keyring,
   locally signs it (`lsign`), and appends the managed `[sigmaos]` block to
   `/etc/pacman.conf`.
3. `post_remove` deletes the managed block; the keyring file remains but is
   inert without the repo config.

## Rotation

Rotate when: key expiry approaches, maintainer turnover, suspected exposure,
or on a documented cadence (recommend ≤ 2 years for a rolling overlay).

1. Generate the successor key offline; record its fingerprint in this file
   and in release notes **before** first use.
2. Sign the new key with the old key (`--sign-key`) and ship the
   cross-certification so existing clients can transition.
3. Publish packages/db signed by the new key to `unstable` first; soak, then
   promote to `stable`.
4. Ship an updated `sigmaos-repo-keyring` containing **both** public keys.
   Clients `pacman -Sy` pick up the new signatures automatically once both
   keys are trusted.
5. Retire the old key only after all supported clients have upgraded; keep
   it valid (not revoked) for verifying old releases.

## Revocation

- Generate a revocation certificate at key-generation time and store it
  separately from the private key.
- If the private key is compromised: revoke immediately, publish the
  revocation + new key via a `sigmaos-repo-keyring` hotfix, freeze
  `stable`, and audit which packages were signed during the exposure
  window. Rebuild and re-sign affected packages.
- If only the revocation certificate leaks: no action needed; it cannot sign.

## Recovery

- Lost private key, no suspected compromise: rotate per above; old packages
  remain verifiable because their signatures are already embedded in the
  published db and clients hold the public key.
- Lost private key **and** revocation certificate: treat as compromise —
  rotate, audit signing history, and document the gap.

## Open items

- [ ] Move signing to a dedicated offline/HSM-backed workflow; today signing
      uses the maintainer's local GPG keyring via docker scripts.
- [ ] Publish the revocation certificate fingerprint (not the cert itself)
      alongside the public key.
- [ ] Add a `sigmaos-keyring` client-side verification doc page (Wiki).
