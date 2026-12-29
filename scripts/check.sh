#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

swiftformat --lint .
swiftlint lint --strict
swift test --package-path TahitiKit
xcodebuild -project Tahiti.xcodeproj -scheme Tahiti -configuration Release -destination 'generic/platform=macOS' \
    -derivedDataPath build -quiet build
