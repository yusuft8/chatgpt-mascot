---
name: mascot
description: Set up or adjust the Claude Mascot desktop mascot from the anime-mascot plugin. Use when the user asks to turn on the token or usage bar, open or restart the mascot, change the character, turn sound or always-on-top on or off, or remove an older manual mascot install.
argument-hint: "[usage-bar | start | character <name> | sound on|off | cleanup]"
---

# Claude Mascot

The plugin's hooks already drive the mascot: it opens when a Claude Code session starts, thinks while Claude works, waits when Claude asks for permission, celebrates when Claude finishes and looks sad on an API error. This skill covers the settings the hooks can't change.

Reply in the user's language. Before you edit `settings.json` or `prefs.json`, tell the user what you will change.

## Where things are

| | Windows | macOS |
| --- | --- | --- |
| Mascot folder | `%LOCALAPPDATA%\ClaudeMascot` | `~/Library/Application Support/ClaudeMascot` |
| Status line script | `Claude-Status.ps1` in that folder | `claude-status.py` in that folder |
| Preferences | `prefs.json` in that folder (`pet`, `sound`, `topmost`, `usage`, `left`, `top`) | the app's user defaults, domain `io.github.yusuft8.claude-mascot` (`pet`, `sound`, `topmost`, `usage`) |
| Start the mascot | run `ClaudeMascot.exe` in that folder | `open -g "$HOME/Applications/Claude Mascot.app"` |
| Plugin files | `${CLAUDE_PLUGIN_ROOT}/claude-mascot/windows/` | `${CLAUDE_PLUGIN_ROOT}/claude-mascot/mac/` |

If the mascot folder doesn't exist yet, the first session start is still setting it up (on macOS it compiles the app, which can take a minute). Check `session-start.log` in that folder for errors.

## Turn on the usage bar (`usage-bar`)

The bar under the mascot shows context usage, the 5-hour and weekly plan limits and their reset times, or the session cost when there are no plan limits. A plugin can't set the status line, so it is added to the user's `~/.claude/settings.json`:

1. Read `~/.claude/settings.json` (create `{}` if missing).
2. If `statusLine.command` exists and doesn't already point at the mascot's status script, save that command, unchanged, to `statusline-previous.txt` in the mascot folder. The script runs it and prints its output, so the user's own status line keeps showing.
3. Set `statusLine` to `{"type": "command", "command": <command>}`, keeping any other keys such as `padding`:
   - Windows: `powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File '<mascot folder with forward slashes>/Claude-Status.ps1'`
   - macOS: `/usr/bin/python3 -I '<mascot folder>/claude-status.py'`
4. Tell the user the bar fills after the next Claude response in a new or restarted session. Usage in claude.ai chats isn't included.

## Start or restart (`start`)

Start the mascot as shown above. Only one mascot window runs at a time, so starting it again does nothing when it is open. To restart it, close it from its right-click menu first (Close / Kapat, or Quit on macOS) or stop the process.

## Change the character (`character <name>`)

The characters are listed in `${CLAUDE_PLUGIN_ROOT}/pets.json`; match the user's name loosely. The quickest way is the mascot's right-click menu. To do it for them, set `pet` to the character's display name in the preferences (Windows: `prefs.json`; macOS: `defaults write io.github.yusuft8.claude-mascot pet "<name>"`) while the mascot is closed, then start it again.

## Sound and always on top (`sound on|off`)

Both are in the right-click menu. To change them for the user, set `sound` or `topmost` to true or false in the preferences while the mascot is closed, then start it. Custom sounds go in the `sounds` folder of the mascot folder, named `celebrate`, `waiting` or `failed` (`.wav` on Windows; `.wav`, `.aiff`, `.mp3` or `.m4a` on macOS).

## Remove an older manual install (`cleanup`)

Someone who ran `Install-Windows.cmd` or `Install-Mac.command` before installing the plugin has the same hooks in `~/.claude/settings.json`, so every event would fire twice. Remove from its `hooks` every hook whose command contains `ClaudeMascot/Claude-Event.ps1`, `ClaudeMascot/claude-event.sh` or `AnimeMascot/Claude-Event.ps1`, drop matcher groups and events left empty, and keep everything else. Keep `statusLine`; the usage bar needs it.
