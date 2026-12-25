#!/usr/bin/env bash
# release.sh: build the .dmg that people download from GitHub Releases.
# Output: build/release/Mendo-<version>.dmg, the version being MARKETING_VERSION in Xcode.
# It publishes nothing: it prints the command that does.
#
# Constraint: the app is signed ad hoc (identity "-"), not notarized, because notarization needs
# a paid Apple developer account. macOS therefore blocks the first launch, which README.md and
# docs/release-notes.md explain. Ad hoc also keeps the developer's name and Team ID out of the
# public download, which an "Apple Development" signature would include.
#
# The window of the .dmg is laid out by dmgbuild, which uvx downloads the first time. It was chosen
# over create-dmg because it writes the layout itself, without controlling Finder.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

OUT="build/release"
DERIVED="$OUT/DerivedData"
APP="$DERIVED/Build/Products/Release/Mendo.app"
# Pinned, so that a new version cannot change the download unnoticed.
DMGBUILD="dmgbuild==2.0.0"

# Checked first, so that a missing tool does not show up only after the long build.
if ! command -v uvx >/dev/null; then
    echo "[release] FAILED: uvx is missing, install it with: brew install uv" >&2
    exit 1
fi

# Start clean, so that no file from an earlier build ends up in the download.
rm -rf "$OUT"
mkdir -p "$OUT"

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

# The disk image shows the app next to a link to Applications, to drag one onto the other, over a
# picture that says so.
echo "[release] drawing the background"
swift scripts/dmg-background.swift "$OUT/background.png"
echo "[release] packaging version $VERSION with $DMGBUILD"
uvx --from "$DMGBUILD" dmgbuild -s scripts/dmg-settings.py \
    -D app="$APP" -D background="$OUT/background.png" "Mendo" "$DMG"
hdiutil verify -quiet "$DMG"

echo "[release] ready: $DMG ($(du -h "$DMG" | cut -f1 | tr -d ' '))"
echo "[release] to publish, once the code is pushed:"
echo "gh release create v$VERSION $DMG --title \"Mendo $VERSION\" --notes-file docs/release-notes.md"
