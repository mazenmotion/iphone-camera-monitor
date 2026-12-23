#!/bin/bash
# Builds "Shooting Monitor.app" next to this file. Needs only the Xcode Command Line Tools.
# KEEP_PERMISSION=1 keeps the macOS permission across rebuilds (development only: it makes
# macOS trust any app that uses the same identifier, not just this exact build).
set -euo pipefail; cd "$(dirname "$0")"
ID=com.mazenmotion.shooting-monitor; A="Shooting Monitor.app"; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
for arch in arm64 x86_64; do swiftc -target $arch-apple-macosx15.0 -swift-version 5 -O main.swift ui.swift tour.swift -o "$T/$arch"; done
rm -rf "$A"; mkdir -p "$A/Contents/MacOS" "$A/Contents/Resources"
lipo -create "$T/arm64" "$T/x86_64" -output "$A/Contents/MacOS/monitor"
cp Info.plist "$A/Contents/"; cp AppIcon.icns "$A/Contents/Resources/"
if [ "${KEEP_PERMISSION:-0}" = 1 ]; then codesign --force --sign - -r="designated => identifier \"$ID\"" "$A"
else codesign --force --sign - "$A"; fi
codesign --verify --strict "$A"; echo "Built: $PWD/$A"
