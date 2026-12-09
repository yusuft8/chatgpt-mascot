#!/bin/bash
# Claude Code plugin SessionStart hook: keeps the installed mascot in step with the plugin and opens it.
# Runs in the background (async), so it never slows Claude down; every failure is logged and ignored.
[ "$(uname)" = "Darwin" ] || exit 0
here="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$here/../.." && pwd)"
support="$HOME/Library/Application Support/ClaudeMascot"
app="$HOME/Applications/Claude Mascot.app"
mkdir -p "$support" || exit 0
log="$support/session-start.log"
{
    # Reinstall only when the plugin's files changed (a plugin update) or the app is missing.
    stamp=$(cat "$here/Mascot.swift" "$here/claude-event.sh" "$here/claude-status.py" "$here/install.py" "$repo/pets.json" | shasum -a 256 | cut -d' ' -f1)
    if [ "$stamp" != "$(cat "$support/plugin-version.txt" 2>/dev/null)" ] || [ ! -d "$app" ]; then
        if ! xcode-select -p >/dev/null 2>&1; then
            echo "The Apple Command Line Tools are missing. Run: xcode-select --install"
            exit 0
        fi
        python3 -I "$here/install.py" "$repo" --support "$support" --no-settings &&
            bash "$here/build-app.sh" &&
            echo "$stamp" > "$support/plugin-version.txt"
    fi
    pgrep -x ClaudeMascot >/dev/null || open -g "$app"
} >"$log" 2>&1
exit 0
