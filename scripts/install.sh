#!/usr/bin/env bash
# install.sh: build the Release app, copy it to /Applications and launch it.
# Launch at login only works from there, because the build folder is temporary.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

xcodebuild -project Mendo.xcodeproj -scheme Mendo -configuration Release -destination "platform=macOS,arch=arm64" \
    -derivedDataPath build/DerivedData -quiet build
./scripts/quit.sh
# Replaces the whole app. Copying over the old one would keep files that the new one does not have,
# which breaks its signature. The new copy is complete before the old one is removed.
NEW="/Applications/.Mendo-new.app"
rm -rf "$NEW"
ditto build/DerivedData/Build/Products/Release/Mendo.app "$NEW"
rm -rf /Applications/Mendo.app
mv "$NEW" /Applications/Mendo.app
codesign --verify --deep --strict /Applications/Mendo.app
echo "[install] replaced the app, signature ok"
# ditto keeps the app folder's old date, and macOS uses that date to decide whether
# its cached icon is still good. Without this, a new icon may never show up.
touch /Applications/Mendo.app
echo "[install] refreshed the app's date so macOS reloads its icon"
open /Applications/Mendo.app
echo "[install] launched /Applications/Mendo.app"
