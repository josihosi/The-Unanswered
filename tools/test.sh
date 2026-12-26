#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
log=$(mktemp)
trap 'rm -f "$log"' EXIT
engine=$(command -v godot)
# A full run also evaluates each draft in several simulated encounters.
# Allow slow and shared workers more wall time without changing tick limits.
timeout 900 "$engine" --headless --path . --fixed-fps "${FPS:-60}" --quit-after 120000 --script res://tests/run.gd "$@" 2>&1 | tee "$log" || {
    status=$?
    if [ "$status" = 124 ]; then
        echo "Test process exceeded 900 seconds before completing the selected suites." >&2
    fi
    exit "$status"
}
grep -q '^RESULT .*failures=0$' "$log"
if grep -Eq '^(SCRIPT ERROR|ERROR|FAIL|WARNING:.*leaked)' "$log"; then exit 1; fi
