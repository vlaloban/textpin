#!/bin/bash
set -euo pipefail
framework="$1/Contents/Frameworks/Sparkle.framework"
identity="$2"
flags=(--force --options runtime --sign "$identity")
if [[ "$identity" == "Developer ID Application:"* ]]; then flags+=(--timestamp); fi
for item in XPCServices/Downloader.xpc XPCServices/Installer.xpc Autoupdate Updater.app; do
    codesign "${flags[@]}" "$framework/Versions/B/$item"
done
codesign "${flags[@]}" "$framework"
