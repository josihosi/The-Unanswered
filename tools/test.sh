#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
log=$(mktemp)
trap 'rm -f "$log"' EXIT
engine=$(command -v godot)
timeout 240 "$engine" --headless --path . --fixed-fps 60 --script res://tests/run.gd "$@" 2>&1 | tee "$log"
grep -q '^RESULT .*failures=0$' "$log"
! grep -E '^(SCRIPT ERROR|ERROR|FAIL|WARNING:.*leaked)' "$log"
