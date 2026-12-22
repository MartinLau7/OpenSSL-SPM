#!/usr/bin/env bash
# Build static OpenSSL 3.6.5 libraries for Linux (x86_64 and aarch64) and
# stage them for SE-0482 artifact bundle packaging.
#
# Run natively on Linux, or inside the same image used in CI:
#   docker run --rm -v "$PWD:/work" -w /work swift:6.2-jammy ./scripts/build-linux.sh
set -euo pipefail

OPENSSL_VERSION="${OPENSSL_VERSION:-3.6.5}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
TARBALL="$("${SCRIPT_DIR}/download-source.sh")"
WORK_DIR="${ROOT_DIR}/build/linux"
STAGING_DIR="${ROOT_DIR}/build/staging"

HOST_ARCH="$(uname -m)"
ARCHS=("$@")
if [ ${#ARCHS[@]} -eq 0 ]; then
  ARCHS=(aarch64 x86_64)
fi

NPROCS="$(nproc 2>/dev/null || sysctl -n hw.ncpu)"
mkdir -p "${WORK_DIR}" "${STAGING_DIR}"

# Official Swift Linux images ship clang/perl but omit `make`.
if ! command -v make >/dev/null 2>&1 || ! command -v gcc >/dev/null 2>&1; then
  if [ "$(id -u)" -eq 0 ] && command -v apt-get >/dev/null 2>&1; then
    apt-get update -qq
    DEBIAN_FRONTEND=noninteractive apt-get install -y -qq build-essential
  else
    echo "error: make and gcc are required to build OpenSSL" >&2
    exit 1
  fi
fi

ensure_cross_toolchain() {
  local PREFIX="$1" ARCH="$2"
  if command -v "${PREFIX}gcc" >/dev/null 2>&1; then
    return 0
  fi
  if [ "$(id -u)" -eq 0 ] && command -v apt-get >/dev/null 2>&1; then
    apt-get update -qq
    if [ "${ARCH}" = "aarch64" ]; then
      DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
        gcc-aarch64-linux-gnu g++-aarch64-linux-gnu libc6-dev-arm64-cross
    else
      DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
        gcc-x86-64-linux-gnu g++-x86-64-linux-gnu libc6-dev-amd64-cross
    fi
  fi
  command -v "${PREFIX}gcc" >/dev/null 2>&1 || {
    echo "error: cross compiler ${PREFIX}gcc not available" >&2
    exit 1
  }
}

build_arch() {
  local ARCH="$1"
  local TRIPLE CONFIG_TARGET CROSS_PREFIX=""
  case "${ARCH}" in
    aarch64|arm64)
      TRIPLE="aarch64-unknown-linux-gnu"
      CONFIG_TARGET="linux-aarch64"
      [ "${HOST_ARCH}" != "aarch64" ] && CROSS_PREFIX="aarch64-linux-gnu-"
      ;;
    x86_64|amd64)
      TRIPLE="x86_64-unknown-linux-gnu"
      CONFIG_TARGET="linux-x86_64"
      [ "${HOST_ARCH}" != "x86_64" ] && CROSS_PREFIX="x86_64-linux-gnu-"
      ;;
    *)
      echo "Unsupported Linux architecture: ${ARCH}" >&2
      exit 1
      ;;
  esac

  [ -n "${CROSS_PREFIX}" ] && ensure_cross_toolchain "${CROSS_PREFIX}" "${ARCH}"

  local SRC_DIR="${WORK_DIR}/src-${TRIPLE}"
  local PREFIX="${WORK_DIR}/prefix-${TRIPLE}"
  local STAGE="${STAGING_DIR}/linux/${TRIPLE}"
  rm -rf "${SRC_DIR}" "${PREFIX}" "${STAGE}"
  mkdir -p "${SRC_DIR}" "${STAGE}"
  tar xzf "${TARBALL}" -C "${SRC_DIR}" --strip-components=1

  echo "Configuring OpenSSL ${OPENSSL_VERSION} for ${TRIPLE}"
  (
    cd "${SRC_DIR}"
    ./Configure "${CONFIG_TARGET}" \
      ${CROSS_PREFIX:+--cross-compile-prefix=${CROSS_PREFIX}} \
      no-shared no-tests no-docs no-engine \
      --prefix="${PREFIX}" --openssldir="${PREFIX}/ssl" \
      -fPIC
    make -j"${NPROCS}" build_sw
    make -j"${NPROCS}" install_sw
  )

  # Debian-style targets install 64-bit archives into lib64 rather than lib.
  local LIBDIR="${PREFIX}/lib"
  [ -d "${PREFIX}/lib64" ] && LIBDIR="${PREFIX}/lib64"

  # SE-0482 declares a single static library per variant; merge libcrypto + libssl.
  (cd "${STAGE}" && printf 'CREATE %s\nADDLIB %s\nADDLIB %s\nSAVE\nEND\n' \
    "${STAGE}/libOpenSSL.a" \
    "${LIBDIR}/libcrypto.a" \
    "${LIBDIR}/libssl.a" | ar -M)

  cp "${SRC_DIR}/include/openssl/configuration.h" "${STAGE}/configuration.h"
  cp "${SRC_DIR}/include/openssl/opensslconf.h" "${STAGE}/opensslconf.h"
  # OpenSSL generates 28 headers (*.h.in templates) during Configure; stage them for packaging.
  mkdir -p "${STAGING_DIR}/headers"
  cp "${SRC_DIR}/include/openssl/"*.h "${STAGING_DIR}/headers/"
  echo "Staged ${STAGE}/libOpenSSL.a"
}

for arch in "${ARCHS[@]}"; do
  build_arch "${arch}"
done
