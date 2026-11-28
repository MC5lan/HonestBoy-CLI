#!/usr/bin/env bash
# Linux binary smoke: real process, no model/network required.
set -euo pipefail

hb="${1:-}"
if [[ -z "$hb" || ! -x "$hb" ]]; then
  echo "usage: $0 /path/to/hb" >&2
  exit 2
fi

echo "== version =="
"$hb" --version

echo "== probe (offline Gate) =="
"$hb" probe

echo "== doctor (non-TTY) =="
"$hb" doctor

echo "== no args, non-TTY: must print help, not start init/TUI =="
out="$(mktemp)"
trap 'rm -f "$out"' EXIT
"$hb" >"$out" 2>&1
if ! grep -q "hb - Honest Boy CLI" "$out"; then
  echo "no-args output did not contain help header:" >&2
  cat "$out" >&2
  exit 1
fi
echo "no-args help OK ($(wc -l < "$out") lines)"

echo "SMOKE OK"
