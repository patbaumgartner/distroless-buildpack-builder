REGISTRY       ?= ghcr.io/patbaumgartner/distroless-buildpack-builder
TAG            ?= latest
PLATFORMS      ?= linux/amd64,linux/arm64
PACK           ?= pack
DOCKER         ?= docker
PYTHON         ?= python3
BUILDER        ?= $(REGISTRY):$(TAG)
BUILD_IMAGE    ?= $(REGISTRY)/build:$(TAG)
RUN_IMAGE      ?= $(REGISTRY)/run:$(TAG)
BUILDER_IMAGE  ?= $(BUILDER)
export REGISTRY TAG BUILDER BUILD_IMAGE RUN_IMAGE BUILDER_IMAGE

# Local builds load a single-arch image into the Docker daemon so that
# `make test` works without registry credentials. Publishing the multi-arch
# images requires pushing, because buildx cannot --load a multi-platform
# result: use `make PUSH=1 build-stack`.
ifeq ($(PUSH),1)
BUILDX_OUTPUT := --platform $(PLATFORMS) --push --provenance=false --sbom=false
BUILDX_TARGET := $(PLATFORMS), pushed to $(REGISTRY)
else
BUILDX_OUTPUT := --load
BUILDX_TARGET := local daemon
endif

.PHONY: all build build-stack build-stack-build build-stack-run build-builder \
        push-builder test test-unit test-smoke test-integration \
        lint lint-dockerfiles lint-shell clean help

all: build

build: build-stack
	$(MAKE) build-builder

build-stack: build-stack-build build-stack-run

build-stack-build:
	$(DOCKER) buildx build \
	  $(BUILDX_OUTPUT) \
	  --tag "$(BUILD_IMAGE)" \
	  ./stack/build
	@echo "✔ Build stack image: $(BUILD_IMAGE) [$(BUILDX_TARGET)]"

build-stack-run:
	$(DOCKER) buildx build \
	  $(BUILDX_OUTPUT) \
	  --tag "$(RUN_IMAGE)" \
	  ./stack/run
	@echo "✔ Run stack image:   $(RUN_IMAGE) [$(BUILDX_TARGET)]"

build-builder: builder_flags = --pull-policy if-not-present
push-builder: builder_flags = --publish

# Apply image overrides without changing builder.toml.
build-builder push-builder:
	@set -eu; scratch=$$(mktemp -d); trap 'rm -rf "$$scratch"' EXIT; \
	  awk '/^[[:space:]]*image[[:space:]]*=[[:space:]]*"[^"]*\/build:latest"[[:space:]]*$$/ { sub(/"[^"]*"/, "\"" ENVIRON["BUILD_IMAGE"] "\""); build++ } \
	       /^[[:space:]]*image[[:space:]]*=[[:space:]]*"[^"]*\/run:latest"[[:space:]]*$$/ { sub(/"[^"]*"/, "\"" ENVIRON["RUN_IMAGE"] "\""); run++ } \
	       { print } END { exit !(build == 1 && run == 1) }' builder.toml > "$$scratch/builder.toml"; \
	  TMPDIR="$$scratch" $(PACK) builder create "$$BUILDER" --config "$$scratch/builder.toml" $(builder_flags)

test: test-unit test-smoke test-integration

test-unit:
	$(PYTHON) -m unittest discover --start-directory tests/smoke

test-smoke:
	bash ./tests/smoke/smoke_test.sh

test-integration:
	bash ./tests/integration/test_builder.sh

lint: lint-dockerfiles lint-shell

lint-dockerfiles:
	@command -v hadolint >/dev/null 2>&1 || { \
	  echo "hadolint not found – see https://github.com/hadolint/hadolint" >&2; \
	  exit 1; \
	}
	hadolint stack/build/Dockerfile stack/run/Dockerfile

lint-shell:
	@command -v shellcheck >/dev/null 2>&1 || { \
	  echo "shellcheck not found – see https://www.shellcheck.net" >&2; \
	  exit 1; \
	}
	find stack tests -type f -name '*.sh' -exec shellcheck {} +

clean:
	-$(DOCKER) rmi "$(BUILD_IMAGE)"
	-$(DOCKER) rmi "$(RUN_IMAGE)"
	-$(DOCKER) rmi "$(BUILDER)"
	@echo "✔ Cleaned local images"

help:
	@echo ""
	@echo "Distroless Buildpack Builder"
	@echo ""
	@echo "  make build-stack       Build stack images (add PUSH=1 for multi-arch publish)"
	@echo "  make build-builder     Assemble the CNB builder image"
	@echo "  make push-builder      Push builder to registry via pack"
	@echo "  make test              Run unit + smoke + integration tests"
	@echo "  make test-unit         Validate builder.toml tooling (no Docker needed)"
	@echo "  make test-smoke        Check stack image contract (needs stack images)"
	@echo "  make test-integration  Build and probe sample apps"
	@echo "  make lint              Lint Dockerfiles (hadolint) and shell scripts"
	@echo "  make clean             Remove local Docker images"
	@echo ""
	@echo "  REGISTRY=$(REGISTRY)"
	@echo "  TAG=$(TAG)"
	@echo "  PLATFORMS=$(PLATFORMS)   (only used with PUSH=1)"
	@echo "  PUSH=$(if $(PUSH),$(PUSH),0)"
	@echo ""
