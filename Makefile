# nettacker-multiarch — build and publish OWASP Nettacker as a native multi-arch image.
#
# Common workflows:
#   make release VERSION=0.4.0    # sync + build + push + verify (the whole thing)
#   make sync VERSION=0.4.0       # just refresh the upstream clone to a tag
#   make build VERSION=0.4.0      # local native-arch build only, no push (for testing)
#   make push VERSION=0.4.0       # multi-arch build + push to both registries
#   make verify VERSION=0.4.0     # anonymous-pull sanity check (no local auth)
#   make smoke                    # run --help against the :latest local build
#   make clean                    # remove cached clone
#
# Override registries/usernames via environment or command line:
#   make push VERSION=0.5.0 DH_NAMESPACE=aldhaheri GHCR_NAMESPACE=aenawi REPO=nettacker-multiarch

SHELL := bash
.SHELLFLAGS := -o pipefail -c
.DEFAULT_GOAL := help

# --- Configuration -----------------------------------------------------------
VERSION         ?= 0.4.0
REPO            ?= nettacker-multiarch
DH_NAMESPACE    ?= aldhaheri
GHCR_NAMESPACE  ?= aenawi
PLATFORMS       ?= linux/amd64,linux/arm64
BUILDER         ?= mybuilder
UPSTREAM_REPO   ?= https://github.com/OWASP/Nettacker.git

# Derived
UPSTREAM_DIR    := upstream/Nettacker
PATCH_FILE      := patches/001-dockerfile-entrypoint-and-license.patch
DH_TAGS         := --tag docker.io/$(DH_NAMESPACE)/$(REPO):$(VERSION) --tag docker.io/$(DH_NAMESPACE)/$(REPO):latest
GHCR_TAGS       := --tag ghcr.io/$(GHCR_NAMESPACE)/$(REPO):$(VERSION) --tag ghcr.io/$(GHCR_NAMESPACE)/$(REPO):latest
ALL_TAGS        := $(DH_TAGS) $(GHCR_TAGS)
LABELS          := \
	--label "org.opencontainers.image.title=OWASP Nettacker (multi-arch rebuild)" \
	--label "org.opencontainers.image.source=https://github.com/OWASP/Nettacker" \
	--label "org.opencontainers.image.version=$(VERSION)" \
	--label "org.opencontainers.image.licenses=Apache-2.0" \
	--label "org.opencontainers.image.description=Multi-arch (amd64+arm64) rebuild of OWASP Nettacker $(VERSION). Minimal Dockerfile patches: CMD->ENTRYPOINT so 'docker run image --help' works, and embedded LICENSE for Apache-2.0 attribution. No source code modifications. Upstream: https://github.com/OWASP/Nettacker" \
	--label "org.opencontainers.image.vendor=$(GHCR_NAMESPACE)"

# --- Targets -----------------------------------------------------------------
.PHONY: help
help: ## Show this help
	@awk 'BEGIN {FS = ":.*?## "} /^[a-zA-Z_-]+:.*?## / {printf "  \033[36m%-18s\033[0m %s\n", $$1, $$2}' $(MAKEFILE_LIST)
	@echo ""
	@echo "  Current config: VERSION=$(VERSION)  REPO=$(REPO)"
	@echo "                  docker.io/$(DH_NAMESPACE)/$(REPO)"
	@echo "                  ghcr.io/$(GHCR_NAMESPACE)/$(REPO)"

.PHONY: sync
sync: ## Clone/update upstream Nettacker and check out VERSION tag
	@bash scripts/sync-upstream.sh "$(UPSTREAM_REPO)" "$(UPSTREAM_DIR)" "$(VERSION)" "$(PATCH_FILE)"

.PHONY: build
build: sync ## Native-arch local build (no push). For smoke-testing the patched Dockerfile.
	@echo "=== Local build: $(REPO):local ($(shell docker version --format '{{.Server.Arch}}')) ==="
	docker buildx build \
		--tag $(REPO):local \
		--load \
		$(UPSTREAM_DIR)

.PHONY: push
push: sync builder ## Multi-arch build + push to Docker Hub AND ghcr.io
	@echo "=== Multi-arch build + push ($(PLATFORMS)) ==="
	@echo "    docker.io/$(DH_NAMESPACE)/$(REPO):$(VERSION)"
	@echo "    ghcr.io/$(GHCR_NAMESPACE)/$(REPO):$(VERSION)"
	docker buildx build \
		--builder $(BUILDER) \
		--platform $(PLATFORMS) \
		$(ALL_TAGS) \
		$(LABELS) \
		--push \
		$(UPSTREAM_DIR)

.PHONY: push-ghcr
push-ghcr: sync builder ## Push only to ghcr.io (useful when DH quota is full)
	docker buildx build --builder $(BUILDER) --platform $(PLATFORMS) $(GHCR_TAGS) $(LABELS) --push $(UPSTREAM_DIR)

.PHONY: push-dh
push-dh: sync builder ## Push only to Docker Hub
	docker buildx build --builder $(BUILDER) --platform $(PLATFORMS) $(DH_TAGS) $(LABELS) --push $(UPSTREAM_DIR)

.PHONY: verify
verify: ## Anonymous manifest inspect + pull sanity check on both registries
	@bash scripts/verify-image.sh docker.io/$(DH_NAMESPACE)/$(REPO):$(VERSION) ghcr.io/$(GHCR_NAMESPACE)/$(REPO):$(VERSION)

.PHONY: smoke
smoke: ## Run --help against the local build to confirm entrypoint works
	@docker run --rm $(REPO):local --help | head -20

.PHONY: release
release: push verify ## Full release: sync + push + verify in one
	@echo ""
	@echo "✓ Release complete: $(VERSION)"
	@echo "  docker pull docker.io/$(DH_NAMESPACE)/$(REPO):$(VERSION)"
	@echo "  docker pull ghcr.io/$(GHCR_NAMESPACE)/$(REPO):$(VERSION)"
	@echo ""
	@echo "Remember to flip new repos to public via:"
	@echo "  DH:   https://hub.docker.com/repository/docker/$(DH_NAMESPACE)/$(REPO)/general"
	@echo "  GHCR: https://github.com/users/$(GHCR_NAMESPACE)/packages/container/$(REPO)/settings"

.PHONY: builder
builder: ## Ensure a multi-platform-capable buildx builder is active
	@if ! docker buildx inspect $(BUILDER) >/dev/null 2>&1; then \
		echo "=== Creating buildx builder: $(BUILDER) ==="; \
		docker buildx create --name $(BUILDER) --driver docker-container --bootstrap; \
	fi
	@docker buildx use $(BUILDER)
	@docker buildx inspect --bootstrap >/dev/null 2>&1 || docker buildx inspect --bootstrap

.PHONY: clean
clean: ## Remove cached upstream clone (next sync will re-clone)
	rm -rf $(UPSTREAM_DIR)

.PHONY: list-versions
list-versions: ## Show last 10 release tags from upstream
	@git ls-remote --tags $(UPSTREAM_REPO) | awk -F/ '{print $$NF}' | grep -vE '\^{}|^v?0\.0\.' | sort -V | tail -10
