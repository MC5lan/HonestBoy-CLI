#!/usr/bin/env bash
# Real upgrade smoke: install an older published binary in a temp dir,
# run its own `hb upgrade`, then assert the new version and residue.
set -euo pipefail

from="${1:?from version, e.g. v0.3.1}"
to="${2:?to version, e.g. v0.4.0}"
platform="${3:?platform, e.g. linux_amd64}"

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
work="$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/hb-upgrade.XXXXXX")"
trap 'rm -rf "$work"' EXIT

asset="hb_${from#v}_${platform}.zip"
base="https://github.com/MC5lan/HonestBoy-CLI/releases/download/${from}"

echo "== old release $from / $asset =="
curl -fsSL "$base/checksums.txt" -o "$work/checksums.txt"
curl -fsSL "$base/$asset" -o "$work/$asset"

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
echo "old SHA256 OK"

unzip -q "$work/$asset" -d "$work/pkg"
oldbin="$(find "$work/pkg" -type f -name hb -print -quit)"
if [[ -z "$oldbin" ]]; then
  echo "hb binary not found in $asset" >&2
  exit 1
fi

install="$work/install"
home="$work/home"
mkdir -p "$install" "$home"
dest="$install/hb"
cp "$oldbin" "$dest"
chmod +x "$dest"
export XDG_CONFIG_HOME="$home"

echo "== before =="
"$dest" --version
if ! "$dest" --version | grep -q "${from#v}"; then
  echo "old binary is not $from" >&2
  exit 1
fi

echo "== upgrade $from -> $to =="
"$dest" upgrade --dest "$dest" --timeout 5m
echo "== after =="
"$dest" --version
if ! "$dest" --version | grep -q "${to#v}"; then
  echo "upgrade did not produce $to" >&2
  exit 1
fi

echo "== residual =="
find "$install" -maxdepth 1 -type f -printf '%f\n' | sort
if find "$install" -maxdepth 1 -type f -name '*.old' | grep -q .; then
  echo "residual .old left after upgrade" >&2
  exit 1
fi
echo "home files:"
find "$home" -type f -printf '%P\n' | sort | head -20

# Uninstall means removing these temp dirs; the trap does that.
echo "UPGRADE SMOKE OK: $from -> $to"
