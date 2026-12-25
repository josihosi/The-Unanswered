#!/usr/bin/env bash
# Explicit, one-shot smoke through the production game's native Luna provider.
# No retries, no model substitution, no raw API inputs/outputs or key copies.
set -eu
cd "$(dirname "$0")/.."
if [ "$#" != 1 ] || [ "$1" != "--live-smoke" ]; then
  printf '%s\n' 'Use tools/verify-live.sh --live-smoke only with authorized OpenAI access. This submits one game prayer and one counter, up to 16 billable gpt-6-luna requests in total. No other requests.'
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
exec timeout 660 godot --headless --path . res://tests/Journey.tscn -- --live-smoke
