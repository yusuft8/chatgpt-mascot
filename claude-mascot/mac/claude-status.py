"""Claude Code status line for Claude Mascot on macOS.

Saves the usage data (context, plan limits, cost) for the mascot's usage bar, then prints
the user's previous status line, or a short summary if there was none.
"""

import json
import os
import subprocess
import sys
import uuid
from pathlib import Path

folder = Path(os.environ.get("CLAUDE_MASCOT_HOME") or Path.home() / "Library" / "Application Support" / "ClaudeMascot")
raw = sys.stdin.buffer.read()
try:
    folder.mkdir(parents=True, exist_ok=True)
    temporary = folder / f".usage.{uuid.uuid4().hex}.tmp"
    temporary.write_bytes(raw)
    os.replace(temporary, folder / "usage.json")
except OSError:
    pass

previous_file = folder / "statusline-previous.txt"
previous = previous_file.read_text(encoding="utf-8").strip() if previous_file.exists() else ""
if previous:
    try:
        result = subprocess.run(["/bin/sh", "-c", previous], input=raw, capture_output=True, timeout=10)
        sys.stdout.buffer.write(result.stdout)
    except (OSError, subprocess.SubprocessError):
        pass
    sys.exit(0)

try:
    data = json.loads(raw or b"{}")
except ValueError:
    sys.exit(0)
parts = []
if (data.get("model") or {}).get("display_name"):
    parts.append(data["model"]["display_name"])
context = (data.get("context_window") or {}).get("used_percentage")
if context is not None:
    parts.append(f"Bağlam %{round(context)}")
limits = data.get("rate_limits") or {}
for key, label in (("five_hour", "5 saat"), ("seven_day", "Hafta")):
    used = (limits.get(key) or {}).get("used_percentage")
    if used is not None:
        parts.append(f"{label} %{round(used)}")
print(" · ".join(parts))
