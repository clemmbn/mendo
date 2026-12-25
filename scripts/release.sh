#!/usr/bin/env bash
# release.sh: build the two files of a GitHub release.
# Output, in build/release/publish:
# - Mendo-<version>.dmg, for new users and for updates, the version being MARKETING_VERSION in Xcode
# - appcast.xml, the signed feed that installed copies read to find the update
# It publishes nothing: it prints the command that does.
#
# Usage: ./scripts/release.sh [BUILD_SETTING=value ...]
# The settings go to xcodebuild. FEED_URL and DOWNLOAD_URL replace the public addresses, to test an
# update without publishing it to everyone.
#
# Needs the private key that signs updates, in the Keychain under the account "mendo". README.md
# says how to back it up and restore it.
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
REPO_URL="https://github.com/clemmbn/mendo"
# GitHub always redirects this address to the latest release, so it never changes.
FEED_URL="${FEED_URL:-$REPO_URL/releases/latest/download/appcast.xml}"
KEY_ACCOUNT="mendo"
# Sparkle's tools come with the package, so they always match the version inside the app.
SPARKLE="$DERIVED/SourcePackages/artifacts/sparkle/Sparkle/bin"

# Checked first, so that a missing tool does not show up only after the long build.
if ! command -v uvx >/dev/null; then
    echo "[release] FAILED: uvx is missing, install it with: brew install uv" >&2
    exit 1
fi

# Installed copies compare build numbers, not versions: without a higher one, nobody gets the update.
BUILD="$(xcodebuild -project Mendo.xcodeproj -scheme Mendo -configuration Release -showBuildSettings "$@" \
    2>/dev/null | awk '$1 == "CURRENT_PROJECT_VERSION" { print $3; exit }')"
OLD_FEED="$(mktemp)"
# Without a connection, curl fails and gives the status 000: go on, to stop below with a clear message.
STATUS="$(curl -sSL -o "$OLD_FEED" -w '%{http_code}' "$FEED_URL" || true)"
case "$STATUS" in
    200) PUBLISHED="$(sed -n 's:.*<sparkle\:version>\([0-9]*\)</sparkle\:version>.*:\1:p' "$OLD_FEED" | head -1)" ;;
    404) PUBLISHED=0 ;; # No feed yet: this is the first release that has one.
    *) PUBLISHED="" ;;
esac
rm -f "$OLD_FEED"
if [[ -z "$PUBLISHED" ]]; then
    echo "[release] FAILED: cannot read the published build number (HTTP $STATUS from $FEED_URL)" >&2
    exit 1
fi
if ((BUILD <= PUBLISHED)); then
    echo "[release] FAILED: build $BUILD is not higher than the published build $PUBLISHED." >&2
    echo "[release] Raise CURRENT_PROJECT_VERSION in Xcode." >&2
    exit 1
fi
echo "[release] build $BUILD, published build $PUBLISHED"

# Start clean, so that no file from an earlier build ends up in the download.
rm -rf "$OUT"
mkdir -p "$OUT/publish"

echo "[release] building"
# CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO leaves out the entitlement that lets debuggers attach.
xcodebuild -project Mendo.xcodeproj -scheme Mendo -configuration Release \
    -destination "platform=macOS,arch=arm64" -derivedDataPath "$DERIVED" -quiet build \
    ARCHS=arm64 CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO \
    MENDO_FEED_URL="$FEED_URL" "$@"

# With another key, installed copies would refuse every later update.
if [[ "$(plutil -extract SUPublicEDKey raw "$APP/Contents/Info.plist")" \
    != "$("$SPARKLE/generate_keys" --account "$KEY_ACCOUNT" -p)" ]]; then
    echo "[release] FAILED: the key in Config/Info.plist is not the one in the Keychain" >&2
    exit 1
fi

# Debug symbols hold the full paths of the build folder, so the user name too: remove them.
# This breaks the signature, so the app is signed again, with the same hardened runtime.
echo "[release] removing debug symbols and signing"
strip -S -x "$APP/Contents/MacOS/Mendo"
# From the inside out, because each signature covers what is inside. Xcode signs Sparkle itself but not
# the helper programs in it, which install the update.
FRAMEWORK="$APP/Contents/Frameworks/Sparkle.framework"
for part in "$FRAMEWORK"/Versions/B/XPCServices/*.xpc "$FRAMEWORK/Versions/B/Autoupdate" \
    "$FRAMEWORK/Versions/B/Updater.app" "$FRAMEWORK"; do
    codesign --force --options runtime --preserve-metadata=entitlements --sign - "$part"
done
codesign --force --options runtime --entitlements Config/Mendo.entitlements --sign - "$APP"
codesign --verify --deep --strict "$APP"
# Safety net: the download is public, so stop if the home folder still shows up anywhere.
if grep -raqF "$HOME" "$APP"; then
    echo "[release] FAILED: the app contains the path of your home folder" >&2
    exit 1
fi

VERSION="$(plutil -extract CFBundleShortVersionString raw "$APP/Contents/Info.plist")"
DMG="$OUT/publish/Mendo-$VERSION.dmg"

# The disk image shows the app next to a link to Applications, to drag one onto the other, over a
# picture that says so.
echo "[release] drawing the background"
swift scripts/dmg-background.swift "$OUT/background.png"
echo "[release] packaging version $VERSION with $DMGBUILD"
uvx --from "$DMGBUILD" dmgbuild -s scripts/dmg-settings.py \
    -D app="$APP" -D background="$OUT/background.png" "Mendo" "$DMG"
hdiutil verify -quiet "$DMG"

# The feed embeds the notes shown by "Check Now". Only what is new: the rest is about installing.
echo "[release] signing the update and its feed"
NOTES="$OUT/publish/Mendo-$VERSION.md"
awk '/^## / { keep = /^## What.s new/ } keep' docs/release-notes.md >"$NOTES"
if [[ ! -s "$NOTES" ]]; then
    echo "[release] FAILED: docs/release-notes.md has no \"What's new\" section" >&2
    exit 1
fi
"$SPARKLE/generate_appcast" --account "$KEY_ACCOUNT" --embed-release-notes --link "$REPO_URL" \
    --download-url-prefix "${DOWNLOAD_URL:-$REPO_URL/releases/download/v$VERSION}/" "$OUT/publish"
rm "$NOTES"
FEED="$OUT/publish/appcast.xml"
"$SPARKLE/sign_update" --account "$KEY_ACCOUNT" --verify "$FEED"

echo "[release] ready: $DMG ($(du -h "$DMG" | cut -f1 | tr -d ' '))"
echo "[release] to publish, once the code is pushed:"
echo "gh release create v$VERSION $DMG $FEED --title \"Mendo $VERSION\" --notes-file docs/release-notes.md"
