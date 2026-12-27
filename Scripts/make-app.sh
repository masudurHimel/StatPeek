#!/bin/bash
# Builds build/StatPeek.app with Swift Package Manager and signs it on this Mac.
#   bash Scripts/make-app.sh               build and check
#   bash Scripts/make-app.sh --universal   arm64 and x86_64 in one app
#   bash Scripts/make-app.sh --install     also copy to /Applications and open it
set -euo pipefail
cd "$(dirname "$0")/.."

UNIVERSAL=0
INSTALL=0
for arg in "$@"; do
    case "$arg" in
        --universal) UNIVERSAL=1 ;;
        --install) INSTALL=1 ;;
        *) echo "Unknown option: $arg" >&2; exit 1 ;;
    esac
done

VERSION="$(tr -d '[:space:]' < VERSION)"
APP="build/StatPeek.app"
HELPER="$APP/Contents/XPCServices/StatPeekUpdater.xpc"

if [[ "$UNIVERSAL" == 1 ]]; then
    # One slice at a time, joined with lipo. Passing both to a single
    # `swift build` needs full Xcode.
    swift build -c release --arch arm64
    swift build -c release --arch x86_64
    ARM="$(swift build -c release --arch arm64 --show-bin-path)"
    INTEL="$(swift build -c release --arch x86_64 --show-bin-path)"
    BIN=".build/universal"
    mkdir -p "$BIN"
    for name in StatPeek StatPeekUpdater; do
        lipo -create "$ARM/$name" "$INTEL/$name" -output "$BIN/$name"
    done
else
    swift build -c release
    BIN="$(swift build -c release --show-bin-path)"
fi

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$HELPER/Contents/MacOS"
cp "$BIN/StatPeek" "$APP/Contents/MacOS/StatPeek"
cp "$BIN/StatPeekUpdater" "$HELPER/Contents/MacOS/StatPeekUpdater"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/Updater-Info.plist "$HELPER/Contents/Info.plist"
cp Resources/StatPeek.icns "$APP/Contents/Resources/StatPeek.icns"
for plist in "$APP/Contents/Info.plist" "$HELPER/Contents/Info.plist"; do
    /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$plist"
    /usr/libexec/PlistBuddy -c "Set :CFBundleVersion ${GITHUB_RUN_NUMBER:-1}" "$plist"
done

xattr -cr "$APP"
codesign --force --options runtime --entitlements Resources/Updater.entitlements --sign - "$HELPER"
codesign --force --options runtime --entitlements Resources/StatPeek.entitlements --sign - "$APP"
bash Scripts/check-network-policy.sh "$APP"
echo "Built $APP ($VERSION)"

if [[ "$INSTALL" == 1 ]]; then
    pkill -x StatPeek 2>/dev/null || true
    rm -rf /Applications/StatPeek.app
    ditto "$APP" /Applications/StatPeek.app
    open /Applications/StatPeek.app
    echo "Installed and opened /Applications/StatPeek.app"
fi
