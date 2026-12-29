#!/bin/bash
# Usage: scripts/release-notes.sh <version> <en|es>
# Prints the section of the changelog for a version in one language.
set -euo pipefail
cd "$(dirname "$0")/.."

notes="$(awk -v version="$1" -v language="$2" '
    /^## / { inside = ($2 == version); current = "en"; next }
    /^### Español/ { current = "es"; next }
    inside && current == language
' CHANGELOG.md | sed -e '/./,$!d')"
if [[ -z "$notes" ]]; then
    echo "error: CHANGELOG.md has no notes for $1 in $2" >&2
    exit 1
fi
printf '%s\n' "$notes"
