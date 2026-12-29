#!/bin/bash
# Usage: scripts/package-dmg.sh [version] [build number]
set -euo pipefail
cd "$(dirname "$0")/.."

settings=(CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO ONLY_ACTIVE_ARCH=NO "ARCHS=arm64 x86_64")
[[ -n "${1:-}" ]] && settings+=("MARKETING_VERSION=$1")
[[ -n "${2:-}" ]] && settings+=("CURRENT_PROJECT_VERSION=$2")

app=build/Build/Products/Release/Tahiti.app
dmg=build/Tahiti.dmg
stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
chmod 755 "$stage"

rm -rf "$app" "$dmg" "$dmg.sha256"
xcodebuild -project Tahiti.xcodeproj -scheme Tahiti -configuration Release \
    -destination 'generic/platform=macOS' -derivedDataPath build -quiet ${XCODEBUILD_JOBS:+-jobs "$XCODEBUILD_JOBS"} \
    "${settings[@]}" build

ditto "$app" "$stage/Tahiti.app"
codesign --force --sign - --options runtime --entitlements Config/Tahiti.entitlements "$stage/Tahiti.app"
codesign --verify --deep --strict "$stage/Tahiti.app"
if codesign --display --entitlements - --xml "$stage/Tahiti.app" 2>/dev/null | grep -q get-task-allow; then
    echo "error: the app is signed for debugging" >&2
    exit 1
fi
lipo "$stage/Tahiti.app/Contents/MacOS/Tahiti" -verify_arch arm64 x86_64
# Without this path the app can't find Sparkle and doesn't open.
if ! otool -l "$stage/Tahiti.app/Contents/MacOS/Tahiti" | grep '@executable_path/../Frameworks' > /dev/null; then
    echo "error: the app would not load its frameworks" >&2
    exit 1
fi

ln -s /Applications "$stage/Applications"
# hdiutil sometimes reports a busy volume on shared runners.
for attempt in 1 2 3; do
    if hdiutil create -volname Tahiti -srcfolder "$stage" -fs HFS+ -format ULFO -ov -quiet "$dmg"; then break; fi
    [[ $attempt == 3 ]] && exit 1
    sleep 5
done
(cd build && shasum -a 256 Tahiti.dmg | tee Tahiti.dmg.sha256)
