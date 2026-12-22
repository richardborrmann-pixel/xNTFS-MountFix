#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ "$(uname -s)" != Darwin ]]; then
  echo "macOS and Xcode or Command Line Tools are required." >&2
  exit 1
fi
# Build in a unique directory. Do not replace or install the user's current app.
out="$(mktemp -d "$PWD/build.XXXXXXXX")"
app="$out/xNTFS MountFix Review.app"
mkdir -p "$app/Contents/MacOS"
cp Info.plist "$app/Contents/Info.plist"
/usr/bin/plutil -lint "$app/Contents/Info.plist"
/usr/bin/xcrun swiftc -parse-as-library -O -framework AppKit main.swift -o "$app/Contents/MacOS/MountFix"
/usr/bin/codesign --force --sign - "$app"
/usr/bin/codesign --verify --deep --strict "$app"
printf 'Built: %s\n' "$app"
