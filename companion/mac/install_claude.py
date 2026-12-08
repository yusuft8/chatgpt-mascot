"""Install the mascots and the Claude Code hooks on macOS.

Called by Install-Claude-Mac.command. Copies every sprite sheet into the Codex pets
folder, copies claude-event.sh next to the companion app, and adds the hooks to
~/.claude/settings.json while keeping (and backing up) the user's other settings.
"""

import argparse
import datetime
import json
import os
import shlex
import shutil
import stat
import struct
import sys
import uuid
from pathlib import Path

HOME = Path.home()
DEFAULT_PETS = Path(os.environ["CODEX_HOME"]) / "pets" if os.environ.get("CODEX_HOME") else HOME / ".codex" / "pets"
DEFAULT_SUPPORT = HOME / "Library" / "Application Support" / "AnimeMascot"
DEFAULT_SETTINGS = HOME / ".claude" / "settings.json"

# Each Claude Code event is mapped to a mascot animation. Async hooks never slow Claude down.
MAPPINGS = [
    ("UserPromptSubmit", None, "working"),
    ("PostToolUse", None, "working"),
    ("Notification", "permission_prompt", "waiting"),
    ("Notification", "idle_prompt", "idle"),
    ("Stop", None, "celebrate"),
    ("StopFailure", None, "failed"),
]


def stamp() -> str:
    return datetime.datetime.now(datetime.timezone.utc).strftime("%Y%m%d-%H%M%S-%f")


def atomic_write(path: Path, data: bytes) -> None:
    temporary = path.with_name(f".{path.name}.{uuid.uuid4().hex}.tmp")
    temporary.write_bytes(data)
    os.replace(temporary, path)


def install_pets(repo: Path, destination: Path) -> int:
    catalog = json.loads((repo / "pets.json").read_text(encoding="utf-8"))
    if not catalog:
        raise SystemExit("The mascot catalog is empty.")
    # Validate every bundled image before updating any installed mascot.
    for pet in catalog:
        slug = pet["slug"]
        if not slug or not all(c.isdigit() or c == "-" or ("a" <= c <= "z") for c in slug):
            raise SystemExit("Invalid mascot folder name.")
        header = (repo / "assets" / "pets" / f"{slug}.png").read_bytes()[:24]
        if header[:8] != b"\x89PNG\r\n\x1a\n" or struct.unpack(">II", header[16:24]) != (1536, 2288):
            raise SystemExit(f"Invalid sprite sheet for {pet['name']}. Download and extract the complete ZIP again.")
    backup_root = destination.parent / "pet-backups" / stamp()
    for pet in catalog:
        folder = destination / pet["slug"]
        folder.mkdir(parents=True, exist_ok=True)
        sprite, manifest = folder / "spritesheet.png", folder / "pet.json"
        for existing in (sprite, manifest):
            if existing.exists():
                (backup_root / pet["slug"]).mkdir(parents=True, exist_ok=True)
                shutil.copy2(existing, backup_root / pet["slug"] / existing.name)
        atomic_write(sprite, (repo / "assets" / "pets" / f"{pet['slug']}.png").read_bytes())
        metadata = {"displayName": pet["name"], "spriteVersionNumber": 2, "spritesheetPath": "spritesheet.png"}
        atomic_write(manifest, json.dumps(metadata, indent=2).encode("utf-8"))
        print(f"Installed {pet['name']}")
    if backup_root.exists():
        print(f"Previous versions saved in {backup_root}")
    return len(catalog)


def install_hooks(settings_path: Path, script: Path) -> None:
    settings_path.parent.mkdir(parents=True, exist_ok=True)
    if settings_path.exists():
        settings = json.loads(settings_path.read_text(encoding="utf-8") or "{}")
        if not isinstance(settings, dict):
            raise SystemExit("Claude settings must be a JSON object.")
        shutil.copy2(settings_path, settings_path.with_name(f"{settings_path.name}.anime-mascot-backup-{stamp()}"))
    else:
        settings = {}
    hooks = settings.setdefault("hooks", {})
    if not isinstance(hooks, dict):
        raise SystemExit("Claude hooks must be a JSON object.")
    quoted = shlex.quote(str(script))

    def ours(hook) -> bool:
        return isinstance(hook, dict) and str(script) in str(hook.get("command", ""))

    for event in dict.fromkeys(name for name, _, _ in MAPPINGS):
        preserved = []
        for group in hooks.get(event, []):
            entries = group.get("hooks", []) if isinstance(group, dict) else []
            if not any(ours(hook) for hook in entries):
                preserved.append(group)
                continue
            group["hooks"] = [hook for hook in entries if not ours(hook)]
            if group["hooks"]:
                preserved.append(group)
        for name, matcher, state in MAPPINGS:
            if name != event:
                continue
            hook = {"type": "command", "command": f"{quoted} {state}", "timeout": 5, "async": True}
            preserved.append({"matcher": matcher, "hooks": [hook]} if matcher else {"hooks": [hook]})
        hooks[event] = preserved
    atomic_write(settings_path, (json.dumps(settings, indent=2, ensure_ascii=False) + "\n").encode("utf-8"))


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("repo", type=Path)
    parser.add_argument("--pets", type=Path, default=DEFAULT_PETS)
    parser.add_argument("--support", type=Path, default=DEFAULT_SUPPORT)
    parser.add_argument("--settings", type=Path, default=DEFAULT_SETTINGS)
    args = parser.parse_args()

    count = install_pets(args.repo, args.pets)
    print(f"\nInstalled all {count} mascots.")
    args.support.mkdir(parents=True, exist_ok=True)
    script = args.support / "claude-event.sh"
    shutil.copyfile(args.repo / "companion" / "mac" / "claude-event.sh", script)
    script.chmod(script.stat().st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)
    install_hooks(args.settings, script)
    print(f"Claude Code hooks added to {args.settings}")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, KeyError) as error:
        sys.exit(f"Installation stopped: {error}")
