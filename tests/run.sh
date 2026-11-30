#!/usr/bin/env bash
# Runs the pure-logic tests with the standalone Luau runtime (no Roblox needed).
# Usage: tests/run.sh [path/to/luau]
# Roblox-only bits are stubbed: Color3, Vector3, Enum, and game:GetService/require lines.
set -euo pipefail
LUAU="${1:-luau}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

STUB='local Color3 = { fromRGB = function(r,g,b) return {R=r/255,G=g/255,B=b/255} end, new = function(r,g,b) return {R=r,G=g,B=b} end }; local Vector3 = { new = function(x,y,z) return {x,y,z} end }; local Enum = { Material = setmetatable({}, { __index = function(_, k) return k end }) }'
strip() { # remove Roblox service lines, point Config at the local copy, typeof -> type
  sed -e 's/^local [A-Za-z]*Service = game:GetService.*$//' -e 's/^local Players = game:GetService.*$//' \
      -e 's/^local ReplicatedStorage = .*$//' \
      -e 's/^local Config = require(.*$/local Config = require(".\/Config")/' \
      -e 's/typeof(/type(/g' "$1"
}
{ echo "$STUB"; cat "$ROOT/src/shared/Config.luau"; } > "$WORK/Config.luau"
{ echo "$STUB"; strip "$ROOT/src/shared/Creations.luau"; } > "$WORK/Creations.luau"
for m in Gathering Trading GelMixer SessionLock; do strip "$ROOT/src/server/$m.luau" > "$WORK/$m.luau"; done
cp "$ROOT"/tests/*.test.luau "$WORK/"

cd "$WORK"
fail=0
for t in *.test.luau; do
  echo "== $t"
  if ! "$LUAU" "$t"; then fail=1; echo "!! $t FAILED"; fi
done
exit $fail
