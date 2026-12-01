#!/bin/bash
set -euo pipefail
evaluation="$(cd "$(dirname "$0")" && pwd)"
temporary="$(mktemp -d)"
trap 'rm -rf "$temporary"' EXIT
binary="/tmp/zuvano-benchmark-before"
if (( $# > 0 )); then binary="$1"; fi
cp -R "$evaluation/../Zuvano/Zuvano" "$temporary/app"
/usr/bin/patch -s -d "$temporary/app" -p1 -i "$evaluation/semantic-baseline.patch"
case "${2:-original}" in
  original) /usr/bin/patch -s -d "$temporary/app" -p1 -i "$evaluation/baseline.patch" ;;
  pre-semantic) ;;
  *) echo "Unknown baseline revision $2" >&2; exit 64 ;;
esac
"$evaluation/build.sh" "$temporary/app" "$binary"
