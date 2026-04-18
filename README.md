# nettacker-multiarch

Native multi-arch (`linux/amd64` + `linux/arm64`) rebuild of [OWASP Nettacker](https://github.com/OWASP/Nettacker), published to:

- `docker.io/aldhaheri/nettacker-multiarch`
- `ghcr.io/aenawi/nettacker-multiarch`

Exists because the official `owasp/nettacker` image on Docker Hub ships amd64-only. On Apple Silicon that forces Rosetta/qemu emulation and roughly triples scan time.

**Not a fork.** This repo only contains build orchestration. The actual Nettacker source lives upstream; we apply a two-line Dockerfile patch at build time and republish the image under our names.

## Repo layout

```
.
├── Makefile                         # all workflows
├── patches/
│   └── 001-dockerfile-*.patch       # our minimal fix
├── scripts/
│   ├── sync-upstream.sh             # clone/fetch + checkout tag + apply patch
│   └── verify-image.sh              # anonymous multi-arch manifest check
├── upstream/Nettacker/              # git-ignored; refreshed by `make sync`
└── CHANGELOG.md                     # release log: which version, when, digest
```

## What the patch does

The upstream Dockerfile uses `CMD`, not `ENTRYPOINT`. That means `docker run owasp/nettacker --help` silently fails because the args replace the CMD entirely. Same Dockerfile also doesn't include the Apache-2.0 LICENSE in the image, which complicates republishing.

Two lines change — see [`patches/001-dockerfile-entrypoint-and-license.patch`](patches/001-dockerfile-entrypoint-and-license.patch):

1. Final `CMD […]` → `ENTRYPOINT […]`
2. Add `LICENSE` to the `COPY` line (so `/usr/src/owaspnettacker/LICENSE` exists in the image for attribution)

The plan is to upstream both changes to OWASP/Nettacker; until then, this patch lives here.

## Publishing a new version

### One-shot release

```bash
make release VERSION=0.4.0
```

Runs `sync` → `push` (multi-arch, both registries) → `verify`. Takes ~10–15 min on a warm buildx cache, more on a cold one.

### Step-by-step

```bash
make list-versions         # show recent upstream tags
make sync VERSION=0.4.0    # refresh clone to the target tag + apply patch
make build VERSION=0.4.0   # local native-arch build (no push) — for testing
make smoke                 # run --help against the local build
make push VERSION=0.4.0    # multi-arch build + push to both registries
make verify VERSION=0.4.0  # anonymous pull + manifest check
```

### Authentication (one-time per machine)

Both registries need `docker login`. The Makefile does not handle auth — use the CLI directly:

```bash
# Docker Hub (Docker Desktop may have stored this already)
docker login docker.io
# Username: aldhaheri
# Password: <Docker Hub access token from https://hub.docker.com/settings/security>

# GitHub Container Registry
docker login ghcr.io -u aenawi
# Password: <GitHub PAT with write:packages scope from https://github.com/settings/tokens>
```

## Rebuilding when upstream ships a new version

```bash
make list-versions                 # find the new tag
make release VERSION=0.5.0         # do everything

# If the patch no longer applies (upstream changed Dockerfile surrounding lines),
# sync-upstream.sh will error with a clear message. Then:
#   1. Manually edit upstream/Nettacker/Dockerfile: apply the two fixes
#   2. cd upstream/Nettacker && git diff Dockerfile > ../../patches/001-dockerfile-entrypoint-and-license.patch
#   3. Retry `make release`
```

## Flipping new images to public

Both registries default new repos to private.

- **Docker Hub**: <https://hub.docker.com/repository/docker/aldhaheri/nettacker-multiarch/general> → Visibility → Public. (Free plan allows only 1 private repo; see note below.)
- **ghcr.io**: <https://github.com/users/aenawi/packages/container/nettacker-multiarch/settings> → Danger Zone → Change package visibility → Public.

### Docker Hub free-plan quota workaround

If Docker Hub returns `plan_exceeded` on the first push (happens when the account is over its private-repo quota), the `/privacy/` API endpoint can flip existing repos to public:

```bash
# Get the Docker Hub credential from macOS keychain via Docker Desktop helper
DH_CRED=$(echo "https://index.docker.io/v1/" | docker-credential-desktop get)
DH_USER=$(echo "$DH_CRED" | python3 -c 'import json,sys;print(json.load(sys.stdin)["Username"])')
DH_PAT=$(echo "$DH_CRED" | python3 -c 'import json,sys;print(json.load(sys.stdin)["Secret"])')
DH_JWT=$(curl -s -X POST -H "Content-Type: application/json" \
  -d "{\"username\":\"$DH_USER\",\"password\":\"$DH_PAT\"}" \
  https://hub.docker.com/v2/users/login/ | python3 -c 'import json,sys;print(json.load(sys.stdin)["token"])')

# Flip a repo to public
curl -s -X POST -H "Authorization: JWT $DH_JWT" -H "Content-Type: application/json" \
  -d '{"is_private":false}' \
  "https://hub.docker.com/v2/repositories/aldhaheri/<repo-name>/privacy/"
```

## Consuming the image

```bash
# Docker Hub (no rate limit for anonymous pulls ≤100/6hr/IP)
docker pull docker.io/aldhaheri/nettacker-multiarch:0.4.0

# ghcr.io (no anonymous pull limits for public packages)
docker pull ghcr.io/aenawi/nettacker-multiarch:0.4.0

# Example DAST scan invocation
docker run --rm \
  -v /tmp/reports:/reports \
  --add-host=host.docker.internal:host-gateway \
  ghcr.io/aenawi/nettacker-multiarch:0.4.0 \
  -i http://host.docker.internal:3100 \
  -m port_scan,subdomain_scan,content_security_policy_vuln,content_type_options_vuln,clickjacking_vuln,strict_transport_security_vuln \
  -o /reports/scan.html
```

### Notes on module names

Nettacker 0.4.0 does **not** have a module named `http_methods_vuln` (present in older versions or forks). Use the `content_security_policy_vuln`, `content_type_options_vuln`, `clickjacking_vuln`, and `strict_transport_security_vuln` modules for HTTP security-header checks instead.

`make list-versions` + `docker run <image> --show-all-modules` is the best way to discover valid module names for a specific Nettacker version.

## License & attribution

- **Upstream source (OWASP Nettacker)**: Apache License 2.0 — see `upstream/Nettacker/LICENSE` after a sync.
- **This orchestrator** (Makefile, scripts, patch): Apache License 2.0 to match upstream.
- **Published images**: contain the upstream source unmodified plus the two Dockerfile fixes documented above. The image's `/usr/src/owaspnettacker/LICENSE` preserves the upstream Apache-2.0 notice.
