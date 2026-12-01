#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
if (( $# != 1 )); then
  printf 'Usage: %s NEW_OUTPUT_DIRECTORY\n' "$0" >&2
  exit 64
fi
if [[ -e "$1" ]]; then
  printf 'Choose a new output directory: %s\n' "$1" >&2
  exit 64
fi
mkdir -p "$1"
output="$(cd "$1" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cd "$root"
shasum -a 256 -c eval/held-out.sha256
eval/build-baseline.sh "$work/before"
eval/build.sh Zuvano/Zuvano "$work/after"

for phase in before after; do
  for kind in fallback foundation; do
    engine="$kind"
    if [[ "$kind" == foundation ]]; then engine=foundationModels; fi
    record="$output/$phase-$kind"
    printf 'Running %s %s\n' "$phase" "$engine" >&2
    TZ=UTC "$work/$phase" eval/held-out "$engine" all > "$record.partial.jsonl"
    python3 eval/score.py eval/held-out "$record.partial.jsonl" --require-complete > "$record.json"
    mv "$record.partial.jsonl" "$record.jsonl"
  done
done
python3 eval/report.py "$output" > "$output/METRICS.md"
