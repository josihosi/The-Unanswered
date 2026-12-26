#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
log=$(mktemp)
trap 'rm -f "$log"' EXIT
engine=$(command -v godot)
# Full runs include hundreds of priced encounters and UI visits. The
# 15-minute watchdog for focused checks cannot cover all of them on a
# shared machine. This only changes the outer test process watchdogs.
seconds=900
frames=120000
if [ "$#" -eq 0 ]; then
    seconds=3600
    frames=480000
fi
timeout "$seconds" "$engine" --headless --path . --fixed-fps "${FPS:-60}" --quit-after "$frames" --script res://tests/run.gd "$@" 2>&1 | tee "$log" || {
    status=$?
    if [ "$status" = 124 ]; then
        echo "Test process exceeded $seconds seconds before completing the selected suites." >&2
    fi
    exit "$status"
}
grep -q '^RESULT .*failures=0$' "$log"
if grep -Eq '^(SCRIPT ERROR|ERROR|FAIL|WARNING:.*leaked)' "$log"; then exit 1; fi
