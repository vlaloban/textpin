#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
dir=.build/sparkle
version=2.11.0
archive="Sparkle-$version.tar.xz"
mkdir -p "$dir"
cd "$dir"
if [[ ! -f "$archive" ]]; then
    curl -fLSs "https://github.com/sparkle-project/Sparkle/releases/download/$version/$archive" -o "$archive.tmp"
    mv "$archive.tmp" "$archive"
fi
echo "34940e60a4f8a0b1c3bcbb8a6ecc15a0708b55d0b667e9a3bfc732df354bb89e  $archive" | shasum -a 256 -c -
if [[ ! -x bin/generate_appcast || ! -d Sparkle.framework ]]; then tar xf "$archive"; fi
