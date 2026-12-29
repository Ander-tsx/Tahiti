#!/bin/bash
# Usage: scripts/stamp-website.sh <folder> <version>
# Adds the version to every local file the website loads, so that browsers never mix files from two releases.
set -euo pipefail

folder=$1
version=$2

find "$folder" \( -name '*.html' -o -name '*.css' -o -name '*.js' \) -print0 | xargs -0 perl -pi -e '
  s{(["\x27])((?!https?:)[\w./-]+\.(?:js|css|jpg|png|mp4|woff2))\1}{$1$2?v='"$version"'$1}g
'
