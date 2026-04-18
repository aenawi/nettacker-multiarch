#!/usr/bin/env bash
# sync-upstream.sh — clone or update the upstream Nettacker repo, check out the
# requested version tag, and apply our Dockerfile patch.
#
# Usage: sync-upstream.sh <UPSTREAM_REPO> <UPSTREAM_DIR> <VERSION> <PATCH_FILE>
#
# Idempotent: safe to run multiple times. If the patch is already applied it
# reports that and exits 0. If the upstream Dockerfile changed enough that the
# patch no longer applies, it exits non-zero with a clear message.

set -euo pipefail

UPSTREAM_REPO="${1:?UPSTREAM_REPO required}"
UPSTREAM_DIR="${2:?UPSTREAM_DIR required}"
VERSION="${3:?VERSION required}"
PATCH_FILE="${4:?PATCH_FILE required}"

# Run from the orchestrator root (one level up from this script)
cd "$(dirname "$0")/.."

if [[ ! -d "$UPSTREAM_DIR/.git" ]]; then
  echo "=== Cloning upstream: $UPSTREAM_REPO ==="
  git clone --quiet "$UPSTREAM_REPO" "$UPSTREAM_DIR"
else
  echo "=== Fetching latest tags from upstream ==="
  git -C "$UPSTREAM_DIR" fetch --quiet --tags --prune
fi

# Clean any previous patch residue so checkout is guaranteed to succeed
git -C "$UPSTREAM_DIR" reset --quiet --hard HEAD 2>/dev/null || true

# Pin to the requested tag
if ! git -C "$UPSTREAM_DIR" rev-parse --verify --quiet "refs/tags/$VERSION" >/dev/null; then
  echo "ERROR: tag '$VERSION' not found in upstream. Available recent tags:"
  git -C "$UPSTREAM_DIR" tag --sort=-v:refname | head -10
  exit 1
fi
git -C "$UPSTREAM_DIR" checkout --quiet "$VERSION"
echo "    pinned to upstream tag: $VERSION ($(git -C "$UPSTREAM_DIR" rev-parse --short HEAD))"

# Apply our Dockerfile patch
if [[ ! -f "$PATCH_FILE" ]]; then
  echo "ERROR: patch file missing: $PATCH_FILE"
  exit 1
fi

# Check whether the patch applies cleanly. --check makes no changes.
if git -C "$UPSTREAM_DIR" apply --check "../../$PATCH_FILE" 2>/dev/null; then
  git -C "$UPSTREAM_DIR" apply "../../$PATCH_FILE"
  echo "    applied patch: $PATCH_FILE"
elif git -C "$UPSTREAM_DIR" apply --reverse --check "../../$PATCH_FILE" 2>/dev/null; then
  echo "    patch already applied (reverse check succeeded) — skipping"
else
  echo ""
  echo "ERROR: patch does not apply cleanly to upstream $VERSION."
  echo "       Upstream Dockerfile probably changed. Inspect with:"
  echo "         diff -u $UPSTREAM_DIR/Dockerfile $UPSTREAM_DIR/Dockerfile.orig 2>/dev/null || true"
  echo ""
  echo "       To regenerate the patch manually:"
  echo "         1. cd $UPSTREAM_DIR"
  echo "         2. Edit Dockerfile: convert CMD -> ENTRYPOINT on the final line"
  echo "         3. Edit Dockerfile: add LICENSE to the COPY line (for Apache-2.0 attribution)"
  echo "         4. git diff Dockerfile > ../../$PATCH_FILE"
  echo "         5. Re-run 'make sync'"
  exit 1
fi
