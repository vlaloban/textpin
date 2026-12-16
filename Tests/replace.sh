#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
sed '/^@main struct Main/,$d' TextPin.swift > "$tmp/App.swift"
swiftc Tests/Field.swift -o "$tmp/Field"
swiftc -parse-as-library Paths.swift API.swift Style.swift Connection.swift Shortcut.swift "$tmp/App.swift" Tests/Replace.swift -o "$tmp/Replace"
"$tmp/Replace" "$tmp/Field"
