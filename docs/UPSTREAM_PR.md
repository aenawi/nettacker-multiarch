# Upstream PR payload: OWASP/Nettacker

Everything you need to offer the two-line Dockerfile fix back to the OWASP/Nettacker project. Copy-paste workflow below.

## 1. Fork the upstream repo

Browser: <https://github.com/OWASP/Nettacker> → click **Fork** → fork to your personal account (`aenawi`). Skip this step if already forked.

## 2. Create the feature branch and commit

Done in a **throwaway clone** — separate from this orchestrator's `upstream/Nettacker/`, which is pinned to a release tag and managed by `scripts/sync-upstream.sh`. Mixing the two would confuse future `make sync` runs.

```bash
set -e
WORK=/tmp/nettacker-pr-$(date +%s)
git clone --quiet https://github.com/OWASP/Nettacker.git "$WORK"
cd "$WORK"

# Add your fork as a second remote
git remote add fork https://github.com/aenawi/Nettacker.git

# Branch from the default branch (NOT from a release tag)
DEFAULT_BRANCH=$(git symbolic-ref refs/remotes/origin/HEAD | sed 's@^refs/remotes/origin/@@')
echo "Default branch: $DEFAULT_BRANCH"
git switch "$DEFAULT_BRANCH"
git switch -c fix/dockerfile-entrypoint-and-license-attribution

# Apply the two-line patch
sed -i '' 's|COPY nettacker.py poetry.lock pyproject.toml README.md ./|COPY nettacker.py poetry.lock pyproject.toml README.md LICENSE ./|' Dockerfile
sed -i '' 's|^CMD \[ "poetry", "run", "python", "./nettacker.py" \]|ENTRYPOINT [ "poetry", "run", "python", "./nettacker.py" ]|' Dockerfile

# Sanity check — confirm both lines changed
echo "--- Modified lines ---"
grep -E '^(COPY|ENTRYPOINT|CMD)' Dockerfile

# Commit
git add Dockerfile
git commit -m "fix(docker): use ENTRYPOINT and include LICENSE in image

The Dockerfile uses CMD to invoke nettacker.py, which causes any
docker run argument to replace the command entirely instead of
appending. This makes the intuitive invocation fail:

    \$ docker run owasp/nettacker --help
    exec: \"--help\": executable file not found in \$PATH

Switching to ENTRYPOINT fixes this so arguments append as expected.
Also add LICENSE to the COPY layer so the Apache-2.0 license text
is present inside the image under /usr/src/owaspnettacker/LICENSE,
making attribution-compliant image republication straightforward
(matters for downstream multi-arch rebuilds like
ghcr.io/aenawi/nettacker-multiarch)."

# Push to your fork
git push -u fork fix/dockerfile-entrypoint-and-license-attribution
```

## 3. Open the PR via `gh`

```bash
cd "$WORK"  # still in the throwaway clone from step 2

gh pr create \
  --repo OWASP/Nettacker \
  --base "$DEFAULT_BRANCH" \
  --head aenawi:fix/dockerfile-entrypoint-and-license-attribution \
  --title "fix(docker): use ENTRYPOINT and include LICENSE in image" \
  --body-file /Users/aenawi/Workspaces/Development/side-projects/nettacker-multiarch/docs/UPSTREAM_PR_BODY.md
```

## 4. Clean up the throwaway clone

After the PR is opened (or if you need to revise and push a fixup), the throwaway clone at `$WORK` can be removed:

```bash
rm -rf "$WORK"
```

If you later need to revise the PR (address review comments), re-run steps 1–3 from a fresh clone. Much easier than keeping long-lived state around.
