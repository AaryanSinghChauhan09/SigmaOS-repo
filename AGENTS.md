# AGENTS.md — SigmaOS-repo

Binary package overlay repository (`repo.sigmaos`) for SigmaOS — the
EndeavourOS-style curated package layer on top of Arch Linux.

## Rules

- **Overlay only.** Never commit or repackage upstream Arch packages —
  `repo.sigmaos` carries SigmaOS's own `sigmaos-*` packages only.
- **No private key material.** GPG secret keys live outside the repo
  (maintainer keyring / secrets manager). `keys/` holds public keys only;
  `.gitignore` enforces this — do not weaken it.
- Packages are built via `scripts/build-packages.sh` (Docker `makepkg`),
  added with `scripts/repo-update.sh`, published with
  `scripts/repo-publish.sh`. Do not hand-edit repo db files.
- Debug packages (`*-debug-*`) are excluded from the repo — they bloat the
  git history and belong in a separate debug repo.
- Large source tarballs must not be committed; PKGBUILDs fetch sources at
  build time.
- GPL-3.0-or-later. SigmaOS identity only.
- Component manifest: `COMPONENT.toml`.

## Verification

- `bash -n` on every script before committing.
- After `repo-update.sh`, verify `sigmaos.db` signature with `gpg --verify`.

## Repository Skill

- Read `.agents/skills/sigmaos-repo-maintenance/SKILL.md` before changing code, tests, manifests, or documentation.
- Also load `~/.agents/skills/sigmaos-universal-component-maintenance/SKILL.md` (universal rules for all SigmaOS repos).
- Also load `~/.agents/skills/sigmaos-engineering-principles-extended/SKILL.md` (domain-specific rules).
- Also load `.agents/skills/sigmaos-debian-mint-parity/SKILL.md`, `.agents/skills/sigmaos-testing-and-verification/SKILL.md`, and `.agents/skills/sigmaos-docs-wiki-and-security/SKILL.md`.
