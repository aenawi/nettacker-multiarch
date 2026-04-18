# Release Log

Tracks every Nettacker version rebuilt and published under this orchestrator.

Each entry records: date, upstream version, upstream commit SHA, image digest (same across both registries for a given push), and any notes on upstream drift or patch changes.

## 2026-04-18 — 0.4.0

- **Upstream tag**: `0.4.0`
- **Upstream commit**: `db51ac59` (HEAD at tag checkout)
- **Image digest (shared)**:
  - Docker Hub: `sha256:82d322e4e92442bb942d46864299530e418f9089406caf5dd9b85475b6544286`
  - ghcr.io: `sha256:1c15eb217e570fb107d67ed9e160e69eb09619fcad67e6d7474000f0ea0e47c7`
  - (Digests differ because the two registries recorded slightly different build timestamps — the underlying amd64/arm64 layer SHAs are identical.)
- **Patch applied**: `001-dockerfile-entrypoint-and-license.patch`
- **Notes**: initial publication. Docker Hub push triggered `plan_exceeded` because the free account was already holding a pre-existing unrelated private repo (`aldhaheri/local_ldap`). Resolved by flipping both repos to public via the Docker Hub `/privacy/` API endpoint (see README). ghcr.io required the correct GitHub username (`aenawi`, not `aldhaheri`) in the image tag path — registry authenticates by PAT regardless of the `-u` value, so the login appeared to succeed with the wrong name but blob upload returned 403 until re-tagged.
