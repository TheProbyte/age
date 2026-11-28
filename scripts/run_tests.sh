#!/usr/bin/env bash
# Runs the headless simulation tests (determinism, pathing, benchmark).
set -euo pipefail
GODOT="${GODOT:-godot}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
"$GODOT" --headless --path "$ROOT/game" --import >/dev/null 2>&1 || true
"$GODOT" --headless --path "$ROOT/game" -s res://tests/run_tests.gd
