#!/usr/bin/env bash
# No network or live mode. Exercise normal UI inputs, then recompile the
# recorded plan for a second run with the same seed and pilot.
set -euo pipefail
cd "$(dirname "$0")/.."
export LUNA_KEY_VARIABLE=UNANSWERED_OFFLINE_TEST
temporary=$(mktemp -d)
label="test-$(basename "$temporary" | tr -dc 'a-zA-Z0-9_')"
receipt="$PWD/.godot/journey/combat/$label.json"
test ! -e "$receipt"
trap 'rm -f -- "$receipt" "$temporary"/{record,replay,negative,duplicate,aim}.log "$temporary"/{changed,aim}.json; rmdir "$temporary"' EXIT
base=(godot --headless --path .)
record() {
  UNANSWERED_COMBAT_LABEL="$label" timeout 180 "$@" res://tests/Journey.tscn -- --two-waves-open
}
play() {
  timeout 180 "${base[@]}" --fixed-fps 120 --script res://tests/CombatReplay.gd -- "$@"
}
# The shop returns on a presentation frame. At 30 FPS two physics ticks
# can pass before the next one. A replay at 120 FPS must still match.
record "${base[@]}" --fixed-fps 30 >"$temporary/record.log" 2>&1 || { cat "$temporary/record.log"; exit 1; }
grep '^END .* PASS' "$temporary/record.log"
grep '^CAPTURE ' "$temporary/record.log"
grep '^OFFLINE .*api_requests=0' "$temporary/record.log"
grep '^WISH ' "$temporary/record.log"
grep '^RESOLVED ' "$temporary/record.log"
grep '^COMPARISON .*"unconfirmed":\[\]' "$temporary/record.log"
grep '^EVIDENCE wish_payoffs=.*"unconfirmed":\[\]' "$temporary/record.log"
grep '^CHECKED .*"verified_parts":\[1\]' "$temporary/record.log"
grep '^EVIDENCE causal_payoffs=.*"unverified":\[\].*"verified_parts":\[1\]' "$temporary/record.log"
test -s "$receipt"
if record "${base[@]}" >"$temporary/duplicate.log" 2>&1; then exit 1; fi
grep '^BLOCKED .*requests=0' "$temporary/duplicate.log"
play "$receipt" >"$temporary/replay.log" 2>&1 || { cat "$temporary/replay.log"; exit 1; }
grep '^REPLAY MATCH origin=OFFLINE .*replay_requests=0' "$temporary/replay.log"
python3 - "$receipt" "$temporary/changed.json" <<'PY'
import json
import sys
from pathlib import Path
src, dest = map(Path, sys.argv[1:])
data = json.loads(src.read_bytes())
assert data["requests"] == 0 and data["model"] == "OFFLINE"
assert set(data["source"]) == {"version", "cast", "drawings", "bodies", "payloads", "channels", "rules", "style", "copy"}
assert data["stats"]["damage"] > 0 and data["stats"]["slow"] > 0
assert "frost bolt" not in src.read_text() and "Launch it automatically" not in src.read_text()
assert data["format"] == 4 and len(data["aims"]) == 64
dest.with_name("aim.json").write_text(json.dumps(dict(data, aims="0"*64)))
data["event_counts"]["slow"] += 1
dest.write_text(json.dumps(data))
PY
if play "$temporary/changed.json" >"$temporary/negative.log" 2>&1; then exit 1; fi
grep '^REPLAY FAILED event_counts' "$temporary/negative.log"
if play "$temporary/aim.json" >"$temporary/aim.log" 2>&1; then exit 1; fi
grep '^REPLAY FAILED aims' "$temporary/aim.log"
if grep -E '^(SCRIPT ERROR|ERROR|WARNING:.*leaked)' "$temporary"/*.log; then exit 1; fi
echo "MATCH 30 to 120 FPS replay and negative check, zero API requests"
