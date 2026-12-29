#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

swiftformat --lint .
swiftlint lint --strict --quiet

swift test --package-path TahitiKit &
tests=$!
xcodebuild -project Tahiti.xcodeproj -scheme Tahiti -configuration Release \
    -destination 'generic/platform=macOS' -derivedDataPath build -quiet build &
build=$!

status=0
wait "$tests" || status=1
wait "$build" || status=1
exit "$status"
