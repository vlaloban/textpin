#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
python3 Tests/mock.py > "$tmp/port" &
server=$!
trap 'kill "$server"; rm -rf "$tmp"' EXIT
sed '/^@main struct Main/,$d' TextPin.swift > "$tmp/App.swift"
swiftc -parse-as-library Paths.swift API.swift Style.swift Connection.swift Shortcut.swift "$tmp/App.swift" Tests/APITest.swift -o "$tmp/TextPinMockTest"
"$tmp/TextPinMockTest" "$(cat "$tmp/port")"
