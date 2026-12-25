#!/usr/bin/env bash
# Explicit, one-shot smoke through the production game's native Luna provider.
# No retries, no model substitution, no raw API inputs/outputs or key copies.
set -eu
cd "$(dirname "$0")/.."
if [ "$#" != 1 ] || { [ "$1" != "--live-smoke" ] && [ "$1" != "--live-prayer" ]; }; then
  printf '%s\n' 'Requires authorized paid OpenAI access. Use --live-smoke for the web and one change. Use --live-prayer for a custom prayer and optional change from standard input. At most 12 requests for a custom prayer alone or 16 combined, including up to two clarification replies.'
  exit 2
fi
python3 - <<'PY'
import os
import sys
from urllib.parse import urlsplit

name = os.environ.get("LUNA_KEY_VARIABLE", "OPENAI_API_KEY")
if not os.environ.get(name):
    print("BLOCKED no configured credential | requests=0")
    sys.exit(3)
proxy = os.getenv("HTTPS_PROXY") or os.getenv("https_proxy")
if proxy:
    try:
        p = urlsplit(proxy)
        safe = p.scheme == "http" and p.hostname and p.port and not p.username and not p.password and p.path in ("", "/") and not p.query and not p.fragment
    except ValueError:
        safe = False
    if not safe:
        print("BLOCKED unsupported proxy | requests=0")
        sys.exit(4)
print("HTTPS route configured | proxy=%s | destination=api.openai.com | max_requests=16" % bool(proxy))
PY
exec timeout 780 godot --headless --path . res://tests/Journey.tscn -- "$1"
