"""Create and run Odin Violet projects using the local SDK."""
import argparse
import json
import os
from pathlib import Path
import re
import secrets
import zipfile
import package_app
import distribution
import shlex
import shutil
import subprocess
import sys
import time
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SDK_URL = "https://github.com/Galaxoid-Labs/odin-violet.git"
SDK_DIR = "vendor/odin-violet"
TEMPLATES = {"core": "studio", "native": "native", "raylib": "hello", "sdl3": "tiles"}


STARTERS = {
    "blank": "Add your first control in draw. This starter deliberately has no buttons.",
    "navigation": "Open details, choose Options and save the walk. Return to the Saved tab.",
    "database": "Tap a row to edit it, save, and search for the new name. Records live in SQLite.",
    "network": "Tap Fetch to request a JSONPlaceholder record over HTTPS. Allow internet in Preview.",
    "dashboard": "Switch metrics, tap a point, then pull down to refresh the local sample.",
    "settings": "Change the language or compact rows, then relaunch to verify the saved preference.",
}


def validate(name, backend):
    if not isinstance(name, str) or not re.fullmatch(r"[a-z0-9][a-z0-9_-]{0,11}", name):
        raise ValueError("Use a 1-12 character lowercase app ID starting with a letter or digit.")
    if backend not in TEMPLATES:
        raise ValueError("Unknown project backend")


def create(path, name, backend=None, title=None, template=None, repository=None, shared_sdk=False):
    if template is not None and (template not in STARTERS or backend not in (None, "native")):
        raise ValueError("Application templates require the native backend")
    backend = backend or ("native" if template else "core")
    validate(name, backend)
    title = package_app.label(name if title is None else title, "title", 23)
    if repository is not None:
        check_id = distribution.store_id(repository)
        if name != check_id or name in distribution.RESERVED:
            raise ValueError(f"Choose a non-reserved ID matching the Store repository ({check_id})")
    path.mkdir(parents=True, exist_ok=False)
    try:
        if not shared_sdk:
            subprocess.run(["git", "init", "-q", "-b", "main"], cwd=path, check=True)
            subprocess.run(["git", "submodule", "add", "-b", "main", "--", SDK_URL, SDK_DIR],
                           cwd=path, check=True)
        scaffold(path, name, backend, title, template, repository, shared_sdk)
    except (OSError, ValueError, subprocess.CalledProcessError):
        # This invocation created the previously absent directory.
        shutil.rmtree(path)
        raise
    print(f"Created {path}. Run ./run.sh watch from that directory.")


def scaffold(path, name, backend, title, template, repository, shared_sdk):
    (path / "resources").mkdir()
    checkout = ROOT if shared_sdk else path / SDK_DIR
    sdk = Path(os.path.relpath(checkout.resolve(), path.resolve())).as_posix()
    if '"' in sdk or '\\' in sdk or '\n' in sdk:
        raise ValueError("Unsupported characters in SDK path")
    origin = checkout / "templates" / template if template else checkout / "examples" / TEMPLATES[backend]
    if template:
        (path / "project.odin").write_text(
            f'package main\n\nAPP_ID :: "{name}"\nAPP_TITLE :: {json.dumps(title, ensure_ascii=False)}\n',
            encoding="utf-8")
    if not origin.is_dir() or not any(origin.glob("*.odin")):
        raise ValueError(f"Starter missing from selected SDK: {origin}")
    for src in origin.glob("*.odin"):
        if src.name.endswith("_darwin.odin"):
            continue
        text = src.read_text().replace('"../../violet', f'"{sdk}/violet').replace(
            '"../../adapters/', f'"{sdk}/adapters/')
        (path / src.name).write_text(text)
    if backend in ("sdl3", "raylib"):
        shader = checkout / "adapters/graphics/shaders/prism.frag"
        (path / shader.name).write_bytes(shader.read_bytes())
    config = dict(id=name, backend=backend, title=title, version="1.0.0")
    if repository:
        config["repository"] = repository
    if template == "network":
        config.update(capabilities=["net"], why="Fetch and periodically refresh the sample task.")
    (path / "violet.json").write_text(json.dumps(config, indent=2) + "\n")
    run = path / "run.sh"
    if shared_sdk:
        run.write_text('#!/bin/bash\nset -eu\ncd "$(dirname "$0")"\nexec ' +
                       shlex.quote(sdk + "/violet.sh") + ' "${1:-build}" . "${@:2}"\n')
        sdk_note = "Keep this directory in the same relative location as the shared SDK."
    else:
        shutil.copyfile(ROOT / "scripts/app-runner.sh", run)
        sdk_note = ("The SDK is pinned in `vendor/odin-violet`. Clone with `--recurse-submodules` "
                    "or run `git submodule update --init --recursive`. Run `./run.sh update-sdk` "
                    "to stage the latest SDK main. Review and test before committing the pin. "
                    "Build output is under `vendor/odin-violet/build/`.")
    run.chmod(0o755)
    first_edit = {
        "native": 'In `main_linux.odin`, change the Water title in `draw`. Tap Add a glass to see 250 ml, then Undo.',
        "core": 'Edit the switch scene in `main.odin` and tap the switch to check both states.',
        "raylib": 'Change WORLD! in `main.odin` and tap the planet to test the shader.',
        "sdl3": 'Edit `draw.odin` for rendering and `game.odin` for game rules. Tap the score to test the shader.',
    }[backend]
    if template:
        first_edit = STARTERS[template] + f" Keep project.odin ID and title aligned with violet.json. See [the template guide](<{sdk}/TEMPLATES.md>)."
    store_repo = repository or f"OWNER/violetos-{name}"
    (path / "README.md").write_text(f"""# {name}

This Odin app uses the **{backend}** backend. {first_edit}

Run `./run.sh build` to compile or `./run.sh preview` to launch once.
Start Violet Agent Preview and run `./run.sh watch` to rebuild on save.
Put runtime assets under resources/. See [Packaging](<{sdk}/PACKAGING.md>).
Run `./run.sh package` to export a release or `./run.sh inspect` to check a built bundle.
For Store distribution read [the release guide](<{sdk}/DISTRIBUTION.md>).
Run `./run.sh store --repo {store_repo} --probe` to prepare local assets.
Use a unique app ID in violet.json. Watch reserves /data/{name}.ov.
{sdk_note}
""")
    (path / "AGENTS.md").write_text(f"""# Working on {name}

{sdk_note}

Read README.md and violet.json here first. Use the odin-violet skill.
The SDK is at `{sdk}` relative to this folder. Its local guide is
`{sdk}/skills/odin-violet/SKILL.md`. Read its API.md and PROJECTS.md.
For native screens see adapters/studio/WIDGETS.md and examples/gallery in the SDK.

Edit this project and preserve its ID and relative imports. Build with
`./run.sh build`. For Preview use `./run.sh preview` and verify the interaction
described in README.md or the current app's main action. Use only one watcher.
Read PACKAGING.md and DISTRIBUTION.md in the SDK. Use resources/ for bundled files. Request only
needed capabilities, in manifest.txt or violet.json, never both.
""")
    (path / "CLAUDE.md").write_text("@AGENTS.md\n")


def snapshot(path):
    result = {}
    for base, dirs, files in os.walk(path):
        dirs[:] = [d for d in dirs if not d.startswith(".") and d not in ("build", "node_modules")
                   and Path(base) / d != path / SDK_DIR]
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


def run(path, action, options=None):
    cfg = json.loads((path / "violet.json").read_text())
    name, backend = cfg["id"], cfg["backend"]
    validate(name, backend)
    directory = ROOT / "build" / name
    bundle = directory / (name + ".vbdl")
    if action == "verify-store":
        return distribution.verify_store(cfg, options.live)
    if action == "inspect":
        os_root = Path(os.environ.get("VIOLET_OS") or Path.home() / "Developer/VioletOS")
        if not bundle.is_file():
            raise ValueError("Build the project first")
        package_app.verify(bundle)
        subprocess.run([sys.executable, "-EB", os_root / "tools/vbundle.py",
                        "--inspect", bundle], check=True)
        return
    if action in ("store", "phone", "source"):
        repo = (options.repo or cfg.get("repository") or "") if action == "store" else None
        distribution.validate(path, cfg, repo)
        if action == "source":
            return distribution.source(path, cfg)
    package_app.plan(path, name, backend)
    script = "build.sh" if action in ("build", "package", "store", "phone") else "preview.sh"
    env = os.environ.copy()
    env.pop("ODIN_VIOLET_WATCH", None)
    if action == "watch":
        env["ODIN_VIOLET_WATCH"] = "r" + secrets.token_hex(8)
    subprocess.run([ROOT / script, path, name, backend], check=True, env=env)
    if action == "store":
        return distribution.store(bundle, repo, options)
    if action == "phone":
        return distribution.phone(bundle, options)
    if action == "package":
        catalog = bundle.with_suffix(".json")
        info = package_app.verify(bundle)
        version = re.sub(r"[^A-Za-z0-9._-]", "_", info["version"])
        release = directory / f"{name}-{version}.zip"
        with tempfile.TemporaryDirectory(dir=directory) as tmp:
            archive = Path(tmp) / "release.zip"
            with zipfile.ZipFile(archive, "w", compression=zipfile.ZIP_DEFLATED) as z:
                z.write(bundle, bundle.name)
                z.write(catalog, catalog.name)
                if "icon" in info:
                    z.write(path / "resources" / info["icon"], "icon.png")
            os.replace(archive, release)
        print(f"Release: {release}")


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
    new.add_argument("--template", choices=STARTERS)
    new.add_argument("--id")
    new.add_argument("--title")
    new.add_argument("--repo", help="Save a matching GitHub owner/repository for Store builds")
    new.add_argument("--shared-sdk", action="store_true", help="Use this local checkout without creating a Git repo or submodule")
    new.add_argument("--backend", choices=TEMPLATES)
    for command in ("build", "preview", "watch", "inspect", "package"):
        sub.add_parser(command).add_argument("directory", nargs="?", type=Path, default=Path.cwd())
    verify = sub.add_parser("verify-store", help="Recheck staged Store files without rebuilding")
    verify.add_argument("directory", nargs="?", type=Path, default=Path.cwd())
    verify.add_argument("--live", action="store_true", help="Also read public GitHub metadata")
    store = sub.add_parser("store", help="Prepare a local GitHub Store release")
    store.add_argument("directory", nargs="?", type=Path, default=Path.cwd())
    store.add_argument("--repo", help="GitHub owner/repo")
    store.add_argument("--preview", action="store_true", help="Install the exact asset in Preview")
    store.add_argument("--replace", action="store_true", help="Allow replacing an existing Preview app")
    store.add_argument("--probe", action="store_true", help="Run the checkout's Store selector and stream reader")
    sub.add_parser("source").add_argument("directory", nargs="?", type=Path, default=Path.cwd())
    phone = sub.add_parser("phone", help="Prepare a USB transfer, dry run unless --send")
    phone.add_argument("directory", nargs="?", type=Path, default=Path.cwd())
    phone.add_argument("--location", required=True)
    phone.add_argument("--send", action="store_true")
    args = parser.parse_args()
    path = args.directory.resolve()
    if args.action == "new":
        create(path, args.id or path.name, args.backend, args.title, args.template, args.repo, args.shared_sdk)
    elif (path / SDK_DIR / ".git").exists() and (path / SDK_DIR).resolve() != ROOT:
        launcher = path / SDK_DIR / "violet.sh"
        subprocess.run([launcher, *sys.argv[1:]], check=True)
    elif args.action == "watch":
        watch(path)
    else:
        run(path, args.action, args)


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        pass
    except (ValueError, KeyError, TypeError, OSError, subprocess.CalledProcessError) as exc:
        sys.exit(str(exc))
