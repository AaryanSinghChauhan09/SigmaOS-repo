# Changelog

All notable changes to SigmaOS-repo are documented here.
This project follows a rolling-release model — no version tags.

## [Unreleased]
- Added COMPONENT.toml with cross_references governance
- Fixed shellcheck findings in scripts/
- Made repo-update.sh atomic with lockfile and --dry-run flag
- Added scripts/key-rotation.sh for GPG key lifecycle management
- Added GitHub Actions CI (shellcheck/dry-run/gpg-validation)
- Added wiki/ directory with Home, Architecture, Development, Key-Management, Changelog
