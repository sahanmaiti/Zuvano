#!/bin/bash
set -euo pipefail
evaluation="$(cd "$(dirname "$0")" && pwd)"
source_root="$evaluation/../Zuvano/Zuvano"
binary="/tmp/zuvano-benchmark"
if (( $# > 0 )); then source_root="$1"; fi
if (( $# > 1 )); then binary="$2"; fi
/usr/bin/swiftc -swift-version 6 -O -module-name ZuvanoBenchmark \
  -sdk "$(/usr/bin/xcrun --sdk macosx --show-sdk-path)" \
  -target "$(uname -m)-apple-macos26.0" \
  "$source_root"/{Domain,Extraction,Intelligence,Orchestration,Persistence,Shared,Validation}/*.swift \
  "$evaluation/main.swift" -o "$binary"
