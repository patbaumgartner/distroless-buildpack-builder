#!/usr/bin/env bash
# tests/integration/test_builder.sh
#
# Integration tests for the distroless buildpack builder.
# Builds each sample application using 'pack' and verifies the resulting
# container starts and responds correctly.
#
# Prerequisites:
#   - pack CLI installed and on PATH
#   - docker daemon running
#   - BUILDER image available locally or pullable
#
# Usage:
#   ./tests/integration/test_builder.sh
#   BUILDER=distroless-builder ./tests/integration/test_builder.sh

set -euo pipefail

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"

# shellcheck source=tests/lib/retry.sh
source "${REPO_ROOT}/tests/lib/retry.sh"

REGISTRY="${REGISTRY:-ghcr.io/patbaumgartner/distroless-buildpack-builder}"
BUILDER="${BUILDER:-${REGISTRY}:${TAG:-latest}}"
REGISTRY_PREFIX="${REGISTRY_PREFIX:-distroless-test}"
APP_PORT=8080
PASS=0
FAIL=0
WORK_DIR=$(mktemp -d)
APP_TAG="test-${WORK_DIR##*.}"
container=""
image=""

# ---------------------------------------------------------------------------
# Helper functions
# ---------------------------------------------------------------------------
info()  { echo "ℹ  $*"; }
pass()  { echo "✔  $*"; PASS=$((PASS + 1)); }
fail()  { echo "✘  $*"; FAIL=$((FAIL + 1)); }

cleanup_sample() {
  if [[ -n "${container}" ]]; then
    docker rm -f "${container}" >/dev/null 2>&1 || true
    container=""
  fi
  if [[ -n "${image}" ]]; then
    docker image rm "${image}" >/dev/null 2>&1 || true
    image=""
  fi
}

trap 'cleanup_sample; rm -rf "${WORK_DIR}"' EXIT

resolve_host_port() {
  local container="$1"
  local mapping

  mapping=$(docker port "${container}" "${APP_PORT}/tcp" 2>/dev/null | head -n1 || true)
  if [[ -z "${mapping}" ]]; then
    return 1
  fi

  echo "${mapping##*:}"
}

wait_for_http() {
  local url="$1"
  local max_attempts=30
  local attempt=0
  while [[ ${attempt} -lt ${max_attempts} ]]; do
    if curl -sf --max-time 2 "${url}" >/dev/null 2>&1; then
      return 0
    fi
    attempt=$((attempt + 1))
    sleep 1
  done
  return 1
}

check_root_endpoint() {
  local lang="$1"
  local port="$2"
  local body

  if ! body=$(curl -fsS --max-time 5 "http://localhost:${port}/"); then
    fail "${lang}: root request failed"
  elif grep -qi "hello" <<<"${body}"; then
    pass "${lang}: root endpoint returned expected response"
  else
    fail "${lang}: unexpected response body: ${body}"
  fi
}

check_health_endpoint() {
  local lang="$1"
  local port="$2"
  local body

  if ! body=$(curl -fsS --max-time 5 "http://localhost:${port}/health"); then
    fail "${lang}: health request failed"
  elif [[ "${body}" == OK ]] || grep -Eq '^\{[[:space:]]*"status"[[:space:]]*:[[:space:]]*"OK"[[:space:]]*\}$' <<<"${body}"; then
    pass "${lang}: health endpoint returned expected response"
  else
    fail "${lang}: unexpected health response body: ${body}"
  fi
}

# Wrapped in a function so retry() can re-run it; the log is truncated per
# attempt so only the last attempt is reported on failure.
pack_build_sample() {
  local image="$1"
  local src_dir="$2"
  local log_file="$3"
  local build_tmp status=0
  build_tmp=$(mktemp -d "${WORK_DIR}/pack.XXXXXXXX") || return 1

  TMPDIR="${build_tmp}" pack build "${image}" \
    --path "${src_dir}" \
    --builder "${BUILDER}" \
    --pull-policy if-not-present \
    --trust-builder >"${log_file}" 2>&1 || status=$?
  rm -rf "${build_tmp}"
  return "${status}"
}

test_sample() {
  local lang="$1"
  local src_dir="${REPO_ROOT}/samples/${lang}"
  local build_log="${WORK_DIR}/build.log"
  image="${REGISTRY_PREFIX}/${lang}:${APP_TAG}"

  info "Testing sample: ${lang}"

  info "  → Building image with pack..."
  if ! retry pack_build_sample "${image}" "${src_dir}" "${build_log}"; then
    fail "${lang}: pack build failed"
    cat "${build_log}"
    cleanup_sample
    return
  fi

  info "  → Starting container..."
  # No --rm: a crashed container must survive so its logs can be printed; cleanup_sample removes it.
  if ! container=$(docker run -d -p "127.0.0.1::${APP_PORT}" "${image}"); then
    fail "${lang}: container failed to start"
    cleanup_sample
    return
  fi

  local host_port
  if ! host_port=$(resolve_host_port "${container}"); then
    fail "${lang}: failed to resolve mapped host port"
    cleanup_sample
    return
  fi

  info "  → Waiting for HTTP response on host port :${host_port}..."
  if wait_for_http "http://localhost:${host_port}/"; then
    check_root_endpoint "${lang}" "${host_port}"
    check_health_endpoint "${lang}" "${host_port}"
  else
    fail "${lang}: container did not become ready in time"
    docker logs "${container}" >&2 || true
  fi

  cleanup_sample

  # CI owns its Docker daemon and needs to reclaim disk space between samples.
  if [[ "${GITHUB_ACTIONS:-}" == "true" ]]; then
    docker image prune -f >/dev/null 2>&1 || true
  fi
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
info "Builder: ${BUILDER}"
info "Running integration tests against sample applications..."
echo

if [[ $# -gt 0 ]]; then
  samples=("$@")
else
  samples=(nodejs go python ruby dotnet-core php web-servers)
  if [[ "${INCLUDE_JAVA:-0}" == "1" ]]; then
    samples+=(java java-native-image)
  fi
fi

for lang in "${samples[@]}"; do
  test_sample "${lang}"
  echo
done

echo "-------------------------------"
echo "Results: ${PASS} passed, ${FAIL} failed"
echo "-------------------------------"

if [[ "${FAIL}" -gt 0 ]]; then
  exit 1
fi
