#!/usr/bin/env bash
# release.sh: build the .dmg that people download from GitHub Releases.
# Output: build/release/Mendo-<version>.dmg, the version being MARKETING_VERSION in Xcode.
# It publishes nothing: it prints the command that does.
#
# Constraint: the app is signed ad hoc (identity "-"), not notarized, because notarization needs
# a paid Apple developer account. macOS therefore blocks the first launch, which README.md and
# docs/release-notes.md explain. Ad hoc also keeps the developer's name and Team ID out of the
# public download, which an "Apple Development" signature would include.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

OUT="build/release"
DERIVED="$OUT/DerivedData"
APP="$DERIVED/Build/Products/Release/Mendo.app"

# Start clean, so that no file from an earlier build ends up in the download.
rm -rf "$OUT"
mkdir -p "$OUT/dmg"

echo "[release] building"
# CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO leaves out the entitlement that lets debuggers attach.
xcodebuild -project Mendo.xcodeproj -scheme Mendo -configuration Release \
    -destination "platform=macOS,arch=arm64" -derivedDataPath "$DERIVED" -quiet build \
    ARCHS=arm64 CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO

# Debug symbols hold the full paths of the build folder, so the user name too: remove them.
# This breaks the signature, so the app is signed again, with the same hardened runtime.
echo "[release] removing debug symbols and signing"
strip -S -x "$APP/Contents/MacOS/Mendo"
codesign --force --options runtime --sign - "$APP"
codesign --verify --deep --strict "$APP"
# Safety net: the download is public, so stop if the home folder still shows up anywhere.
if grep -raqF "$HOME" "$APP"; then
    echo "[release] FAILED: the app contains the path of your home folder" >&2
    exit 1
fi

VERSION="$(plutil -extract CFBundleShortVersionString raw "$APP/Contents/Info.plist")"
DMG="$OUT/Mendo-$VERSION.dmg"

# The disk image shows the app next to a link to Applications, to drag one onto the other.
echo "[release] packaging version $VERSION"
ditto "$APP" "$OUT/dmg/Mendo.app"
ln -s /Applications "$OUT/dmg/Applications"
hdiutil create -volname "Mendo" -srcfolder "$OUT/dmg" -format UDZO -quiet "$DMG"
hdiutil verify -quiet "$DMG"

echo "[release] ready: $DMG ($(du -h "$DMG" | cut -f1 | tr -d ' '))"
echo "[release] to publish, once the code is pushed:"
echo "gh release create v$VERSION $DMG --title \"Mendo $VERSION\" --notes-file docs/release-notes.md"
