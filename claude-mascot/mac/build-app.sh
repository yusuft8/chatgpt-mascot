#!/bin/bash
# Builds "Claude Mascot.app" into ~/Applications from Mascot.swift (needs the Apple Command Line Tools).
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
build=$(mktemp -d)
bundle="$build/Claude Mascot.app"
mkdir -p "$bundle/Contents/MacOS"
xcrun swiftc -O -o "$bundle/Contents/MacOS/ClaudeMascot" "$here/Mascot.swift"
cat > "$bundle/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>Claude Mascot</string>
    <key>CFBundleIdentifier</key><string>io.github.yusuft8.claude-mascot</string>
    <key>CFBundleExecutable</key><string>ClaudeMascot</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>1.0</string>
    <key>LSMinimumSystemVersion</key><string>11.0</string>
    <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST
codesign --force --sign - "$bundle" >/dev/null 2>&1 || true
mkdir -p "$HOME/Applications"
app="$HOME/Applications/Claude Mascot.app"
pkill -x ClaudeMascot 2>/dev/null || true
rm -rf "$app"
mv "$bundle" "$app"
rm -rf "$build"
