#!/bin/zsh
# Builds a universal Twofold.app and zips it for a GitHub release: build/Twofold-<version>.zip
set -euo pipefail
cd "${0:A:h}/.."

./scripts/build.sh --universal
version=$(sed -n 's/.*marketing = "\(.*\)".*/\1/p' Sources/Twofold/Version.swift)
zip=build/Twofold-$version.zip
rm -f "$zip"
ditto -c -k --keepParent build/Twofold.app "$zip"
lipo -archs build/Twofold.app/Contents/MacOS/Twofold
shasum -a 256 "$zip"
echo "$zip"
