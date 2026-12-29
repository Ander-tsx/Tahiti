#!/bin/bash
# Fails when the code uses a string that App/Localizable.xcstrings does not translate into Spanish.
# With --sync it first adds new strings to the catalog and drops the ones the code no longer uses.
set -euo pipefail
cd "$(dirname "$0")/.."

catalog=App/Localizable.xcstrings
derived_data=build

xcodebuild -project Tahiti.xcodeproj -scheme Tahiti -configuration Release \
    -destination 'generic/platform=macOS' -derivedDataPath "$derived_data" -quiet \
    SWIFT_EMIT_LOC_STRINGS=YES build

/usr/bin/python3 scripts/check-localization.py "$catalog" "$derived_data" "$@"
