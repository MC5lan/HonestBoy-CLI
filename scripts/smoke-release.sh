#!/usr/bin/env bash
# Download a published release zip, verify SHA256, unpack, and run the
# same binary smoke used for source builds. This tests the artifact users
# actually download, not a locally built binary.
set -euo pipefail

version="${1:-}"
platform="${2:-}"
if [[ -z "$version" || -z "$platform" ]]; then
  echo "usage: $0 v0.4.0 linux_amd64" >&2
  exit 2
fi

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
asset="hb_${version#v}_${platform}.zip"
base="https://github.com/MC5lan/HonestBoy-CLI/releases/download/${version}"
# Prefer RUNNER_TEMP on CI; some hardened /tmp mounts are noexec.
work="$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/hb-release.XXXXXX")"
trap 'rm -rf "$work"' EXIT

echo "== release $version / $asset =="
curl -fsSL "$base/checksums.txt" -o "$work/checksums.txt"
curl -fsSL "$base/$asset" -o "$work/$asset"

# checksums.txt is generated on Windows and may use CRLF; strip CR before matching.
expected="$(tr -d '\r' < "$work/checksums.txt" | awk -v a="$asset" '$2 == a { print $1; exit }')"
if [[ -z "$expected" ]]; then
  echo "checksum entry not found for $asset" >&2
  exit 1
fi
actual="$(sha256sum "$work/$asset" | awk '{print $1}')"
if [[ "$actual" != "$expected" ]]; then
  echo "SHA256 mismatch for $asset: expected $expected got $actual" >&2
  exit 1
fi
echo "SHA256 OK: $actual"

unzip -q "$work/$asset" -d "$work/unpacked"
bin="$(find "$work/unpacked" -type f -name hb -print -quit)"
if [[ -z "$bin" ]]; then
  echo "hb binary not found in $asset" >&2
  exit 1
fi
chmod +x "$bin"
echo "binary: $bin"
bash "$root/scripts/smoke-linux.sh" "$bin"
