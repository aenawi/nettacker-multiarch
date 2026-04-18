# Release Log

## Upstream PR Log

### 2026-04-18 — Dockerfile LICENSE inclusion (pending submission)

- **Fork branch**: `aenawi/Nettacker:fix/dockerfile-include-license-in-runtime-image`
- **Fork commit**: `4b390d6f`
- **Scope**: add `COPY LICENSE ./` to the runtime stage of the upstream multi-stage Dockerfile so Apache-2.0 section 4(c) attribution is preserved in every built image.
- **Notable**: upstream `master` already fixed the `CMD` → `ENTRYPOINT` issue that was present in 0.4.0 (multi-stage Dockerfile refactor), so the originally-intended ENTRYPOINT part of this PR was dropped.
- **Pyproject route investigated and rejected**: tried `include = ["LICENSE"]` and `include = [{ path = "LICENSE", format = ["sdist", "wheel"] }]` against current `poetry-core`. Neither placed LICENSE into the nettacker wheel's `dist-info/`. A packaging-layer fix would require migrating to PEP 621 `[project]` style with `license-files`, or switching build backends — a much larger change than warranted for a single compliance gap.
- **PR URL**: _pending_ — see `docs/UPSTREAM_PR.md` for the ready-to-run `gh pr create` command.

---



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
