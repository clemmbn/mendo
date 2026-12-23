#!/usr/bin/env bash
# run.sh — build the Debug app and launch it (quits a running copy first).
# Watch logs in another terminal:
#   log stream --predicate 'subsystem == "dev.mendo"' --level debug
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

xcodebuild -project Mendo.xcodeproj -scheme Mendo -configuration Debug -destination "platform=macOS,arch=arm64" \
    -derivedDataPath build/DerivedData -quiet build
pkill -x Mendo || true
open build/DerivedData/Build/Products/Debug/Mendo.app
echo "[run] launched build/DerivedData/Build/Products/Debug/Mendo.app"
