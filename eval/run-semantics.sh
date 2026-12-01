#!/bin/bash
# Reproduce the semantic revision comparison, using a fresh output directory.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
if [[ $# != 1 || -e "$1" ]]; then
  echo "Usage: eval/run-semantics.sh NEW_OUTPUT_DIRECTORY" >&2
  exit 64
fi
mkdir -p "$1"
output="$(cd "$1" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cd "$root"
shasum -a 256 -c eval/held-out.sha256 eval/semantic-blind.sha256 eval/semantic-release.sha256 eval/semantic-final.sha256
eval/build-baseline.sh "$work/before" pre-semantic
eval/build.sh Zuvano/Zuvano "$work/after"
for corpus in semantic-final semantic-release semantic-blind held-out; do
  case "$corpus" in
    held-out) engines=(fallback foundationModels) ;;
    semantic-blind) engines=(fallback foundationModels composite) ;;
    *) engines=(composite) ;;
  esac
  mkdir "$output/$corpus"
  for revision in before after; do
    for engine in "${engines[@]}"; do
      prefix="$output/$corpus/$revision-$engine"
      TZ=UTC "$work/$revision" "eval/$corpus" "$engine" all > "$prefix.partial.jsonl"
      python3 -B eval/score.py "eval/$corpus" "$prefix.partial.jsonl" --require-all > "$prefix.json"
      mv "$prefix.partial.jsonl" "$prefix.jsonl"
    done
  done
done
python3 -B eval/semantic_report.py "$output" > "$output/METRICS.md"
