#!/usr/bin/env bash
# check.sh: the "done" check for every task: core unit tests, app build (typecheck), lint.
# The three parts are independent, so they run at the same time. Each writes its own log, printed
# only if that part fails. Exits non-zero if any part fails.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
mkdir -p build/logs

# Runs the unit tests of the core rules.
core_tests() { swift test --package-path Packages/MendoCore; }

# Typechecks the app. Ad-hoc signing, so it does not depend on the Team chosen in Xcode.
app_build() {
    xcodebuild -project Mendo.xcodeproj -scheme Mendo -configuration Debug \
        -destination "platform=macOS,arch=arm64" -derivedDataPath build/DerivedData \
        -quiet build CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM=
}

# Checks formatting and style.
lint() {
    swift format lint --recursive --strict Mendo Packages/MendoCore/Sources Packages/MendoCore/Tests
}

parts=(core_tests app_build lint)
pids=()
for part in "${parts[@]}"; do
    "$part" >"build/logs/$part.log" 2>&1 &
    pids+=($!)
done

status=0
for i in "${!parts[@]}"; do
    if wait "${pids[$i]}"; then
        echo "[check] ${parts[$i]}: ok"
    else
        echo "[check] ${parts[$i]}: FAILED"
        cat "build/logs/${parts[$i]}.log"
        status=1
    fi
done
exit $status
