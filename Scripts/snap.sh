#!/bin/bash
# Captures SnapshotScenes windows in light and dark into build/snapshots/.
set -euo pipefail
cd "$(dirname "$0")/.."
OUT="${1:-build/snapshots}"
swift build
mkdir -p "$OUT"
".build/debug/DavisApp" --snapshot "$OUT"
