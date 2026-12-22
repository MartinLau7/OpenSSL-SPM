#!/usr/bin/env bash
# Download and verify the OpenSSL source tarball used by all platform build scripts.
set -euo pipefail

OPENSSL_VERSION="${OPENSSL_VERSION:-3.6.5}"
OPENSSL_SHA256="${OPENSSL_SHA256:-a2157c2830efdec3788939b00c9b0638306d3f0bbb76dc4832ee503bb397df98}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
CACHE_DIR="${ROOT_DIR}/build/cache"
TARBALL="${CACHE_DIR}/openssl-${OPENSSL_VERSION}.tar.gz"
URL="https://github.com/openssl/openssl/releases/download/openssl-${OPENSSL_VERSION}/openssl-${OPENSSL_VERSION}.tar.gz"

mkdir -p "${CACHE_DIR}"
if [ ! -f "${TARBALL}" ]; then
  echo "Downloading ${URL}" >&2
  if command -v curl >/dev/null 2>&1; then
    curl -fL --retry 3 "${URL}" -o "${TARBALL}"
  elif command -v wget >/dev/null 2>&1; then
    wget -q -O "${TARBALL}" "${URL}"
  elif command -v python3 >/dev/null 2>&1; then
    python3 - "${URL}" "${TARBALL}" <<'PY'
import sys, urllib.request
url, out = sys.argv[1], sys.argv[2]
with urllib.request.urlopen(url, timeout=120) as resp, open(out, "wb") as f:
    while chunk := resp.read(1 << 20):
        f.write(chunk)
PY
  else
    echo "error: no downloader available (curl, wget or python3 required)" >&2
    exit 1
  fi
fi

if command -v sha256sum >/dev/null 2>&1; then
  ACTUAL="$(sha256sum "${TARBALL}" | awk '{print $1}')"
else
  ACTUAL="$(shasum -a 256 "${TARBALL}" | awk '{print $1}')"
fi
if [ "${ACTUAL}" != "${OPENSSL_SHA256}" ]; then
  echo "Checksum mismatch for openssl-${OPENSSL_VERSION}.tar.gz" >&2
  echo "  expected: ${OPENSSL_SHA256}" >&2
  echo "  actual:   ${ACTUAL}" >&2
  exit 1
fi

echo "${TARBALL}"
