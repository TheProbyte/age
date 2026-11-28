#!/usr/bin/env bash
# Runs the headless tests: simulation (determinism, economy, combat counters,
# a full AI-vs-AI match) and the UI flow (taps -> commands).
# Pass --quick to skip the long AI match.
set -euo pipefail
GODOT="${GODOT:-godot}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
"$GODOT" --headless --path "$ROOT/game" --import >/dev/null 2>&1 || true
"$GODOT" --headless --path "$ROOT/game" -s res://tests/run_tests.gd -- "$@"
"$GODOT" --headless --path "$ROOT/game" -s res://tests/ui_flow_test.gd
