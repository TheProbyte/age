#!/usr/bin/env bash
# Builds the Windows (PC) version of Iron Frontier.
#   scripts/build_windows.sh   -> build/iron-frontier-windows.zip (IronFrontier.exe inside)
# Env:
#   GODOT   path to the Godot 4.7.2 editor binary (default: godot)
# Needs the Godot export templates (windows_release_x86_64.exe) installed.
set -euo pipefail
GODOT="${GODOT:-godot}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/build/windows"
rm -rf "$OUT"
mkdir -p "$OUT"
cd "$ROOT/game"
"$GODOT" --headless --import >/dev/null 2>&1 || true
"$GODOT" --headless --export-release "Windows" "$OUT/IronFrontier.exe"
cd "$ROOT/build"
rm -f iron-frontier-windows.zip
(cd windows && zip -q -r ../iron-frontier-windows.zip .)
echo "Built $ROOT/build/iron-frontier-windows.zip ($(du -h iron-frontier-windows.zip | cut -f1))"
