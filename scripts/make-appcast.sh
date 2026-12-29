#!/bin/bash
# Usage: scripts/make-appcast.sh <version>
# Signs build/Tahiti.dmg and writes build/appcast.xml, which tells installed copies about the new version.
# Needs the private key in SPARKLE_PRIVATE_KEY.
set -euo pipefail
cd "$(dirname "$0")/.."

version="$1"
download="${DOWNLOAD_URL:-https://github.com/Ander-tsx/Tahiti/releases/download/v$version/Tahiti.dmg}"
info=build/Build/Products/Release/Tahiti.app/Contents/Info.plist
sparkle=build/SourcePackages/artifacts/sparkle/Sparkle/bin
value() { /usr/libexec/PlistBuddy -c "Print :$1" "$info"; }

if [[ "$(value CFBundleShortVersionString)" != "$version" ]]; then
    echo "error: the app in build is not version $version" >&2
    exit 1
fi
# Prints the signature and the length, as attributes.
signature="$(printf '%s' "${SPARKLE_PRIVATE_KEY:?}" | "$sparkle/sign_update" --ed-key-file - build/Tahiti.dmg)"
english="$(scripts/release-notes.sh "$version" en)"
spanish="$(scripts/release-notes.sh "$version" es)"

cat > build/appcast.xml <<XML
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
    <channel>
        <title>Tahiti</title>
        <link>https://tahiti.kyloo.com.mx</link>
        <item>
            <title>$version</title>
            <link>https://github.com/Ander-tsx/Tahiti/releases/tag/v$version</link>
            <pubDate>$(LC_ALL=C date -u '+%a, %d %b %Y %H:%M:%S +0000')</pubDate>
            <sparkle:version>$(value CFBundleVersion)</sparkle:version>
            <sparkle:shortVersionString>$version</sparkle:shortVersionString>
            <sparkle:minimumSystemVersion>$(value LSMinimumSystemVersion)</sparkle:minimumSystemVersion>
            <description xml:lang="en" sparkle:format="markdown"><![CDATA[$english]]></description>
            <description xml:lang="es" sparkle:format="markdown"><![CDATA[$spanish]]></description>
            <enclosure url="$download" $signature type="application/octet-stream"/>
        </item>
    </channel>
</rss>
XML
xmllint --noout build/appcast.xml
