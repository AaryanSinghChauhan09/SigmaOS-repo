# Key Management

GPG keys are the trust anchor of SigmaOS-repo. Every package and every
database file is signed; pacman rejects unsigned or unverifiable content.
This page describes the full key lifecycle.

## Generating a new signing key

```bash
gpg --full-generate-key
# Select: RSA and RSA (default)
# Keysize: 4096
# Expiry: 2y  (rotate before it expires)
# Name: SigmaOS Repo Signing Key
# Email: repo@sigmaos.local
# Comment: (leave blank)
```

Export the key ID for use in scripts:

```bash
gpg --list-keys repo@sigmaos.local
# Note the 16-character key fingerprint suffix, e.g. ABCD1234ABCD1234
export SIGMAOS_REPO_KEY=ABCD1234ABCD1234
```

## Signing the repo database

`repo-update.sh` calls `repo-add --sign --include-sigs -k "$KEY_ID"` to sign
both the database and to embed per-package signatures. The `SIGMAOS_REPO_KEY`
environment variable must be set to the key ID before running the script.

```bash
export SIGMAOS_REPO_KEY=ABCD1234ABCD1234
bash scripts/repo-update.sh stable /path/to/new-packages/
```

The script will fail with a clear error if `SIGMAOS_REPO_KEY` is unset.

## Exporting the public key for pacman clients

Installed SigmaOS systems need the public key to verify packages:

```bash
gpg --armor --export ABCD1234ABCD1234 > keys/sigmaos-repo.gpg
```

Distribute this file to SigmaOS systems, typically via the ISO or the
`sigmaos-keyring` package:

```bash
# On the target system
sudo pacman-key --add keys/sigmaos-repo.gpg
sudo pacman-key --lsign-key ABCD1234ABCD1234
```

## Rotating keys with key-rotation.sh

When a key expires or is compromised, use `scripts/key-rotation.sh` to
perform a controlled rotation:

```bash
# Generate or import the new key first (see above), then:
bash scripts/key-rotation.sh \
    --old-key-id ABCD1234ABCD1234 \
    --new-key-id EFGH5678EFGH5678
```

The script:
1. Verifies both keys are present in the GPG keyring.
2. Exports the new public key to `keys/`.
3. Imports the new public key (idempotent).
4. Re-signs the repo database with the new key.
5. Prints a post-rotation checklist.

After rotation:
- Update the `SIGMAOS_REPO_KEY` CI/CD secret to the new key ID.
- Publish the new `keys/sigmaos-repo-<KEYID>.gpg` file.
- Update installed SigmaOS systems to trust the new key (via `sigmaos-keyring`
  package update or manual `pacman-key` commands).
- Revoke or expire the old key once all systems have transitioned.

## Backing up private keys

The private signing key must be backed up offline. If it is lost, the repo
database cannot be updated without breaking verification on existing installs.

```bash
# Export private key (keep this file offline and encrypted)
gpg --armor --export-secret-keys ABCD1234ABCD1234 > sigmaos-repo-secret-ABCD1234.gpg.asc
# Encrypt the backup
gpg --symmetric --cipher-algo AES256 sigmaos-repo-secret-ABCD1234.gpg.asc
# Store sigmaos-repo-secret-ABCD1234.gpg.asc.gpg in a secure offline location
```

**Never commit private key material to this repository.**

## Key storage in this repo

The `keys/` directory holds only **public** keys (`.gpg` or `.asc` files).
Private keys are never stored here. The `keys/` directory is safe to commit.
