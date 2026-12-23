"""Create and run Odin Violet projects using the local SDK."""
import argparse
import json
import os
from pathlib import Path
import re
import secrets
import shlex
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[1]
TEMPLATES = {"core": "studio", "native": "native", "raylib": "hello", "sdl3": "tiles"}


def validate(name, backend):
    if not isinstance(name, str) or not re.fullmatch(r"[a-z0-9][a-z0-9_-]{0,11}", name):
        raise ValueError("Use a 1-12 character lowercase app ID starting with a letter or digit.")
    if backend not in TEMPLATES:
        raise ValueError("Unknown project backend")


def create(path, name, backend):
    validate(name, backend)
    path.mkdir(parents=True, exist_ok=False)
    sdk = Path(os.path.relpath(ROOT, path.resolve())).as_posix()
    if '"' in sdk or '\\' in sdk or '\n' in sdk:
        raise ValueError("Unsupported characters in SDK path")
    for src in (ROOT / "examples" / TEMPLATES[backend]).glob("*.odin"):
        if src.name.endswith("_darwin.odin"):
            continue
        text = src.read_text().replace('"../../violet', f'"{sdk}/violet').replace(
            '"../../adapters/', f'"{sdk}/adapters/')
        (path / src.name).write_text(text)
    if backend in ("sdl3", "raylib"):
        shader = ROOT / "adapters/graphics/shaders/prism.frag"
        (path / shader.name).write_bytes(shader.read_bytes())
    (path / "violet.json").write_text(json.dumps(dict(id=name, backend=backend), indent=2) + "\n")
    run = path / "run.sh"
    run.write_text('#!/bin/bash\nset -eu\ncd "$(dirname "$0")"\nexec ' +
                   shlex.quote(sdk + "/violet.sh") + ' "${1:-build}" .\n')
    run.chmod(0o755)
    first_edit = {
        "native": 'In `main_linux.odin`, change the Water title in `draw`. Tap Add a glass to see 250 ml, then Undo.',
        "core": 'Edit the switch scene in `main.odin` and tap the switch to check both states.',
        "raylib": 'Change WORLD! in `main.odin` and tap the planet to test the shader.',
        "sdl3": 'Edit `draw.odin` for rendering and `game.odin` for game rules. Tap the score to test the shader.',
    }[backend]
    (path / "README.md").write_text(f"""# {name}

This Odin app uses the **{backend}** backend. {first_edit}

Run `./run.sh build` to compile or `./run.sh preview` to launch once.
Start Violet Agent Preview and run `./run.sh watch` to rebuild on save.
Use a unique app ID in violet.json. Watch reserves /data/{name}.ov.
Keep this directory in the same relative location as the SDK.
""")
    (path / "AGENTS.md").write_text(f"""# Working on {name}

Read README.md and violet.json here first. Use the odin-violet skill.
The SDK is at `{sdk}` relative to this folder. Its local guide is
`{sdk}/skills/odin-violet/SKILL.md`. Read its API.md and PROJECTS.md.
For native screens see adapters/studio/WIDGETS.md and examples/gallery in the SDK.

Edit this project and preserve its ID and relative imports. Build with
`./run.sh build`. For Preview use `./run.sh preview` and verify the interaction
described in README.md or the current app's main action. Use only one watcher.
Request only capabilities the app uses, in manifest.txt alongside violet.json.
""")
    (path / "CLAUDE.md").write_text("@AGENTS.md\n")
    print(f"Created {path}. Run ./run.sh watch from that directory.")


def snapshot(path):
    result = {}
    for base, dirs, files in os.walk(path):
        dirs[:] = [d for d in dirs if not d.startswith(".") and d not in ("build", "node_modules")]
        for name in files:
            if name.startswith(".") or name.endswith("~"):
                continue
            file = Path(base) / name
            try:
                stat = file.stat()
            except FileNotFoundError:
                continue
            result[file] = stat.st_mtime_ns, stat.st_size, stat.st_ino
    return result


def run(path, action):
    cfg = json.loads((path / "violet.json").read_text())
    name, backend = cfg["id"], cfg["backend"]
    validate(name, backend)
    script = "build.sh" if action == "build" else "preview.sh"
    env = os.environ.copy()
    env.pop("ODIN_VIOLET_WATCH", None)
    if action == "watch":
        env["ODIN_VIOLET_WATCH"] = "r" + secrets.token_hex(8)
    subprocess.run([ROOT / script, path, name, backend], check=True, env=env)


def watch(path):
    last = None
    while True:
        state = snapshot(path)
        if state != last:
            time.sleep(.25)
            if snapshot(path) != state:
                continue
            last = state
            print("Rebuilding", path, flush=True)
            try:
                run(path, "watch")
                print("Watching for changes. Ctrl-C stops the watcher.", flush=True)
            except (OSError, ValueError, KeyError, TypeError, subprocess.CalledProcessError) as exc:
                print(f"{exc}\nSave again to retry.", file=sys.stderr, flush=True)
        time.sleep(.3)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="action", required=True)
    new = sub.add_parser("new")
    new.add_argument("directory", type=Path)
    new.add_argument("--id")
    new.add_argument("--backend", choices=TEMPLATES, default="core")
    for command in ("build", "preview", "watch"):
        sub.add_parser(command).add_argument("directory", nargs="?", type=Path, default=Path.cwd())
    args = parser.parse_args()
    path = args.directory.resolve()
    if args.action == "new":
        create(path, args.id or path.name, args.backend)
    elif args.action == "watch":
        watch(path)
    else:
        run(path, args.action)


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        pass
    except (ValueError, KeyError, TypeError, OSError, subprocess.CalledProcessError) as exc:
        sys.exit(str(exc))
