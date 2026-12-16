#!/bin/bash
set -eu
cd "$(dirname "$0")"
bash sparkle.sh
version=${VERSION:-$(cat VERSION)}
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 2
dest="${BUILD_DIR:-$PWD/.build/local}/TextPin.app"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
app="$stage/TextPin.app"
identity=${TEXTPIN_SIGN_IDENTITY:--}
automatic=false
if [[ "${TEXTPIN_RELEASE:-0}" == 1 ]]; then automatic=true; fi
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$stage/TextPin.iconset"
mkdir -p "$app/Contents/Frameworks"
ditto .build/sparkle/Sparkle.framework "$app/Contents/Frameworks/Sparkle.framework"
cp .build/sparkle/LICENSE "$app/Contents/Resources/Sparkle-LICENSE.txt"
bash sign-framework.sh "$app" "$identity"
swift Design/Icon.swift "$stage"
iconutil -c icns "$stage/TextPin.iconset" -o "$app/Contents/Resources/TextPin.icns"
cp "$stage/Mark.png" "$stage/TextPin.iconset/icon_128x128.png" "$app/Contents/Resources/"
cat > "$app/Contents/Info.plist" <<PLIST
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>TextPin</string>
<key>CFBundleIdentifier</key><string>local.vladimir.TextPin</string>
<key>CFBundleName</key><string>TextPin</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>$version</string>
<key>CFBundleShortVersionString</key><string>$version</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>SUFeedURL</key><string>https://github.com/vlaloban/textpin/releases/latest/download/appcast.xml</string>
<key>SUPublicEDKey</key><string>+BdhQ2z+KYVYkfRgiJpS3jJdami92KsqdqAO//ewPqc=</string>
<key>SUEnableAutomaticChecks</key><$automatic/>
<key>SUAutomaticallyUpdate</key><$automatic/>
<key>SUScheduledCheckInterval</key><integer>86400</integer>
<key>SUVerifyUpdateBeforeExtraction</key><true/>
<key>SURequireSignedFeed</key><true/>
<key>SURequireFeedBundleIdentifier</key><true/>
<key>CFBundleIconFile</key><string>TextPin.icns</string>
<key>LSUIElement</key><true/>
<key>NSPrincipalClass</key><string>NSApplication</string>
</dict></plist>
PLIST
swiftc -whole-module-optimization -F .build/sparkle -framework Sparkle -Xlinker -rpath -Xlinker @executable_path/../Frameworks -target "$(uname -m)-apple-macosx14.0" -swift-version 5 -parse-as-library Paths.swift API.swift Style.swift Connection.swift Shortcut.swift TextPin.swift -o "$app/Contents/MacOS/TextPin"
codesign --force --sign "$identity" "$app"
codesign --verify --strict "$app"
codesign -dr - "$app"
mkdir -p "$(dirname "$dest")"
ditto "$app" "$dest"
codesign --verify --strict "$dest"
