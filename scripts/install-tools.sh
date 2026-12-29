#!/bin/bash
set -euo pipefail

destination="${1:-$HOME/.local/bin}"
workdir="$(mktemp -d)"
trap 'rm -rf "$workdir"' EXIT
mkdir -p "$destination"

install_tool() {
    local name="$1" url="$2" checksum="$3"
    curl -fsSL "$url" -o "$workdir/$name.zip"
    echo "$checksum  $workdir/$name.zip" | shasum -a 256 -c -
    unzip -oq "$workdir/$name.zip" "$name" -d "$workdir/$name"
    install -m 755 "$workdir/$name/$name" "$destination/$name"
}

install_tool swiftlint \
    https://github.com/realm/SwiftLint/releases/download/0.65.1/portable_swiftlint.zip \
    c1e429b0599cf1b516f369a2d9ec04eaf0e436f3c12b637df8851fa52ff694d0
install_tool swiftformat \
    https://github.com/nicklockwood/SwiftFormat/releases/download/0.64.8/swiftformat.zip \
    0e72c4bbd35c795723fcb1d9baf672eecac1a9569fed1bd8afc2f79f0c0ce67b
