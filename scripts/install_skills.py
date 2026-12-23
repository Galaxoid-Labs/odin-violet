"""Link this checkout's skill for detected agents without replacing user files."""
import os
from pathlib import Path
import shutil
import sys

SKILL = Path(__file__).resolve().parents[1] / "skills" / "odin-violet"
AGENTS = (
    ("Codex", "codex", "CODEX_HOME", ".codex"),
    ("Claude Code", "claude", "CLAUDE_CONFIG_DIR", ".claude"),
)


def install():
    if not (SKILL / "SKILL.md").is_file():
        sys.exit(f"Missing skill in {SKILL}")
    detected = False
    for name, executable, variable, default in AGENTS:
        configured = os.environ.get(variable)
        root = Path(configured).expanduser() if configured else Path.home() / default
        if not root.is_dir() and not shutil.which(executable):
            continue
        detected = True
        link = root / "skills" / SKILL.name
        try:
            link.parent.mkdir(parents=True, exist_ok=True)
            if link.is_symlink() and link.exists() and link.samefile(SKILL):
                print(f"{name} skill already linked at {link}")
                continue
            if link.is_symlink() or link.exists():
                print(f"Skipped {name} skill. Existing path preserved at {link}", file=sys.stderr)
                continue
            link.symlink_to(SKILL, target_is_directory=True)
            print(f"Linked {name} skill at {link}")
        except OSError as exc:
            print(f"Could not link {name} skill at {link} ({exc})", file=sys.stderr)
    if not detected:
        print("No Codex or Claude Code installation detected. Skipping skill links.")


if __name__ == "__main__":
    install()
