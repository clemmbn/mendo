#!/usr/bin/env bash
# install.sh: build the Release app, copy it to /Applications and launch it.
# Launch at login only works from there, because the build folder is temporary.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

xcodebuild -project Mendo.xcodeproj -scheme Mendo -configuration Release -destination "platform=macOS,arch=arm64" \
    -derivedDataPath build/DerivedData -quiet build
pkill -x Mendo || true
ditto build/DerivedData/Build/Products/Release/Mendo.app /Applications/Mendo.app
open /Applications/Mendo.app
echo "[install] launched /Applications/Mendo.app"
