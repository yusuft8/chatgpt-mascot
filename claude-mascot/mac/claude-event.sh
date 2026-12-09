#!/bin/sh
# Claude Code hook: tells the Claude Mascot window which animation to play.
# Hooks must never block Claude if the companion is unavailable, so every failure exits 0.
[ "$(uname)" = "Darwin" ] || [ -n "${CLAUDE_MASCOT_HOME:-}" ] || exit 0
case "$1" in
    idle|working|waiting|celebrate|failed) state="$1" ;;
    *) exit 0 ;;
esac
folder="${CLAUDE_MASCOT_HOME:-$HOME/Library/Application Support/ClaudeMascot}"
mkdir -p "$folder" 2>/dev/null || exit 0
id=$(uuidgen 2>/dev/null || echo "$(date +%s)-$$")
event="$folder/event-$id.json"
time=$(date -u +%Y-%m-%dT%H:%M:%SZ)
printf '{"state":"%s","time":"%s"}' "$state" "$time" > "$event.tmp" 2>/dev/null &&
    mv -f "$event.tmp" "$event" 2>/dev/null
find "$folder" -name 'event-*.json' -mtime +1 -exec rm -f {} + 2>/dev/null
exit 0
