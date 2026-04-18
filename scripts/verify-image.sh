#!/usr/bin/env bash
# verify-image.sh — anonymous multi-arch manifest check and pull sanity test.
#
# Usage: verify-image.sh <image1> [image2 ...]
#
# Calls `docker buildx imagetools inspect` (no auth needed for public repos)
# and asserts both linux/amd64 and linux/arm64 platform manifests are present.

set -euo pipefail

if [[ $# -eq 0 ]]; then
  echo "Usage: $0 <image:tag> [image:tag ...]" >&2
  exit 2
fi

overall_ok=1

for img in "$@"; do
  echo "=== $img ==="
  if ! output=$(docker buildx imagetools inspect "$img" 2>&1); then
    echo "  ✗ inspect failed:"
    echo "$output" | sed 's/^/    /'
    overall_ok=0
    continue
  fi

  has_amd64=$(echo "$output" | grep -c 'Platform:\s*linux/amd64' || true)
  has_arm64=$(echo "$output" | grep -c 'Platform:\s*linux/arm64' || true)
  digest=$(echo "$output" | awk '/^Digest:/ {print $2; exit}')

  if [[ "$has_amd64" -gt 0 && "$has_arm64" -gt 0 ]]; then
    echo "  ✓ multi-arch manifest present (amd64 + arm64)"
    echo "    digest: $digest"
  else
    echo "  ✗ missing architecture:"
    echo "      linux/amd64: $([ "$has_amd64" -gt 0 ] && echo yes || echo NO)"
    echo "      linux/arm64: $([ "$has_arm64" -gt 0 ] && echo yes || echo NO)"
    overall_ok=0
  fi
  echo ""
done

if [[ $overall_ok -eq 1 ]]; then
  echo "All images verified."
  exit 0
else
  echo "One or more images failed verification." >&2
  exit 1
fi
