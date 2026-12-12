# Build image for the CNB lifecycle.
# Ubuntu 24.04 provides the full toolchain; a Jammy stage supplies ICU 70
# libraries required by Paketo buildpacks compiled against Ubuntu 22.04.

# Stage 1: ICU 70 compatibility libraries from Ubuntu 22.04
# Dependabot: do NOT bump this past 22.04 — libicu70 is only available in Jammy.
# Extract the .deb directly: apt-get install runs the libc-bin/ldconfig trigger,
# which segfaults under QEMU when this stage is built for linux/arm64.
FROM ubuntu:22.04@sha256:b000e69a50ff940390233025e7a337fb8469b509e2334fa4d018ac30f3e18cdb AS icu-compat
ARG APT_OPTIONS="-o Acquire::Retries=5 -o Acquire::http::Timeout=30 -o Acquire::https::Timeout=30"
WORKDIR /tmp/icu-deb
RUN set -eu; \
    DEBIAN_FRONTEND=noninteractive apt-get ${APT_OPTIONS} update; \
    mkdir -p /tmp/icu-root /staging; \
    DEBIAN_FRONTEND=noninteractive apt-get ${APT_OPTIONS} download libicu70; \
    dpkg-deb -x ./libicu70_*.deb /tmp/icu-root; \
    ARCH="$(uname -m)"; \
    cp -a "/tmp/icu-root/usr/lib/${ARCH}-linux-gnu"/libicu*.so.70* /staging/; \
    rm -rf /tmp/icu-root /var/lib/apt/lists/*

# Stage 2: Main build image
FROM ubuntu:24.04@sha256:168a88cc61bdd95c8f871e3903d4e0a525e340c2b28a70dadd6d1503ecc7c391

ARG CNB_USER_ID=1000
ARG CNB_GROUP_ID=1000
ARG CNB_STACK_ID="io.buildpacks.stacks.jammy"

LABEL io.buildpacks.stack.id="${CNB_STACK_ID}"
LABEL io.buildpacks.base.distro.name="ubuntu"
LABEL io.buildpacks.base.distro.version="24.04"
LABEL maintainer="patbaumgartner"
LABEL org.opencontainers.image.source="https://github.com/patbaumgartner/distroless-buildpack-builder"
LABEL org.opencontainers.image.description="Build image for the Distroless Buildpack Builder (Ubuntu 24.04 Noble)"

# Install build-time dependencies mirroring the official Paketo build stack.
ARG APT_OPTIONS="-o Acquire::Retries=5 -o Acquire::http::Timeout=30 -o Acquire::https::Timeout=30"
# hadolint ignore=DL3008
RUN DEBIAN_FRONTEND=noninteractive apt-get ${APT_OPTIONS} update \
    && DEBIAN_FRONTEND=noninteractive apt-get ${APT_OPTIONS} install -y --no-install-recommends \
    build-essential \
    ca-certificates \
    curl \
    fontconfig \
    git \
    jq \
    libexpat1 \
    libffi-dev \
    libgmp-dev \
    libicu-dev \
    libreadline-dev \
    libsqlite3-dev \
    libssl-dev \
    libxml2-dev \
    libxslt-dev \
    libyaml-dev \
    netbase \
    openssl \
    pkg-config \
    tzdata \
    unzip \
    xz-utils \
    zip \
    zlib1g-dev \
    && rm -rf /var/lib/apt/lists/*

# Inject ICU 70 libs; coexist with Noble's .so.74 files.
COPY --from=icu-compat /staging/ /usr/lib/
RUN ldconfig

# Create the CNB user/group (remove default 'ubuntu' user if present).
RUN if getent passwd ubuntu >/dev/null 2>&1; then userdel --remove ubuntu; fi \
    && if getent group ubuntu >/dev/null 2>&1; then groupdel ubuntu; fi \
    && groupadd --gid "${CNB_GROUP_ID}" cnb \
    && useradd \
    --uid  "${CNB_USER_ID}" \
    --gid  cnb \
    --shell /bin/bash \
    --create-home \
    cnb

# Create CNB working directories.
RUN mkdir -p /workspace /cnb/buildpacks /platform /layers \
    && chown -R cnb:cnb /workspace /cnb /platform /layers

# Older buildpacks still read the stack ID and user settings from the build image.
ENV CNB_STACK_ID="${CNB_STACK_ID}"
ENV CNB_USER_ID="${CNB_USER_ID}"
ENV CNB_GROUP_ID="${CNB_GROUP_ID}"

USER cnb
