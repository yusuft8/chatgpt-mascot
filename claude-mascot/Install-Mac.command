#!/bin/bash
# Installs Claude Mascot on macOS: the mascots, the Claude Code hooks and the "Claude Mascot" app.
# Double-click in Finder, or run: bash claude-mascot/Install-Mac.command
set -euo pipefail
cd "$(dirname "$0")/.."

finish() {
    echo
    read -r -p "Press Return to close / Kapatmak icin Enter'a bas..." _ || true
}
trap finish EXIT

if [ "$(uname)" != "Darwin" ]; then
    echo "This installer is for macOS. On Windows use Install-Windows.cmd."
    exit 1
fi
if ! xcode-select -p >/dev/null 2>&1 || ! xcrun --find swiftc >/dev/null 2>&1; then
    echo "The Apple Command Line Tools are needed to build the mascot window."
    echo "Komut satiri araclari gerekli. Kurulum penceresi aciliyor; bitince bu dosyayi tekrar calistir."
    xcode-select --install 2>/dev/null || true
    exit 1
fi

support="$HOME/Library/Application Support/ClaudeMascot"
python3 -I claude-mascot/mac/install.py "$PWD" --support "$support"

echo
echo "Building the mascot app..."
build=$(mktemp -d)
bundle="$build/Claude Mascot.app"
mkdir -p "$bundle/Contents/MacOS"
xcrun swiftc -O -o "$bundle/Contents/MacOS/ClaudeMascot" claude-mascot/mac/Mascot.swift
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

echo
echo "Claude Mascot installed: $app"
echo "Restart Claude Code. Right-click (or Control-click) the mascot to choose a character."
echo "Claude Code'u yeniden baslat. Karakter secmek icin maskota sag tikla."
open "$app"
