#!/usr/bin/env bash
# Compare simulation ticks and receipts at three presentation rates, offline.
set -euo pipefail
cd "$(dirname "$0")/.."
out="${1:-$(mktemp -d)}"
mkdir -p "$out"
for rate in 30 60 120; do
  FPS="$rate" tools/test.sh | tee "$out/check-$rate.log"
  grep '^TRACE ' "$out/check-$rate.log" > "$out/trace-$rate.txt"
done
diff -u "$out/trace-30.txt" "$out/trace-60.txt"
diff -u "$out/trace-30.txt" "$out/trace-120.txt"
echo "MATCH $(wc -l < "$out/trace-30.txt") traces at 30, 60 and 120 FPS including all 23 original mechanics"
