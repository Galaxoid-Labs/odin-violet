"""Local distribution artifacts. No GitHub writes or device transfers by default."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile

import package_app as pkg
from package_app import check

ROOT = Path(__file__).resolve().parents[1]
OS = Path(os.getenv("VIOLET_OS") or Path.home() / "Developer/VioletOS").resolve()
RESERVED = {"home", "store", "settings", "python", "agent"}


def store_id(repo):
    check(isinstance(repo, str) and re.fullmatch(r"[A-Za-z0-9-]+/[A-Za-z0-9._-]+", repo),
          "Specify --repo OWNER/REPOSITORY or repository in violet.json")
    slug = repo.lower().split("/")[1]
    check(slug not in {".", ".."} and not slug.endswith(".git"), "Use the repository name without .git")
    if repo.lower() == "ladybirdbrowser/ladybird":
        return "ladybird"
    if slug in {"skybreak-arena", "violet-app-store"}:
        return {"skybreak-arena": "skybreak", "violet-app-store": "app-store"}[slug]
    slug = re.sub("^violet(?:os)?-", "", slug)
    result = ""
    for char in slug:
        if char != ".":
            result += char
        elif result and not result.endswith("-"):
            result += "-"
        if len(result) == 12:
            break
    return result.strip("-_")


def validate(path, cfg, repo=None):
    name = cfg["id"]
    info, manifest = pkg.plan(path, name, cfg["backend"])
    check(isinstance(name, str) and re.fullmatch(r"[a-z0-9][a-z0-9_-]{0,11}", name), "Invalid ID")
    check(name not in RESERVED, "Reserved Store ID")
    check(re.fullmatch(r"[0-9A-Za-z][0-9A-Za-z._-]{0,63}", info["version"]),
          "Use a release version with letters, numbers, dots, underscores or hyphens")
    generated = path / "project.odin"
    check(not generated.is_symlink(), "project.odin must not be a symlink")
    if generated.is_file():
        for key, value in (("APP_ID", name), ("APP_TITLE", info["title"])):
            match = re.search(r'(?m)^\s*' + key + r'\s*::\s*("(?:[^"\\]|\\.)*")', generated.read_text())
            if match:
                check(json.loads(match[1]) == value, f"{key} differs from violet.json")
    if repo is not None:
        derived = store_id(repo)
        check("repository" not in cfg or str(cfg["repository"]).lower() == repo.lower(),
              "Repository differs from violet.json")
        check(name == derived, f"Store derives {derived!r} from {repo}, expected {name!r}")
    catalog = OS / "apps/open/store/src/catalogue.rs"
    known = catalog.read_text() if catalog.exists() else ""
    ids = re.findall(r'ids:\s*&\[([^\]]+)\]', known)
    check(not (OS / "apps/open" / name).is_dir() and not any(f'"{name}"' in row for row in ids),
          "ID already used in this VioletOS checkout. Choose a distinct ID.")
    if manifest.strip():
        fields = {}
        for line in manifest.splitlines():
            line = line.split("#", 1)[0].strip()
            if not line:
                continue
            key, sep, val = line.partition(":")
            check(sep and key in ("caps", "why") and key not in fields,
                  "Distribution supports one caps and one why directive")
            fields[key] = val.strip()
        caps = fields.get("caps", "").split()
        check(set(caps) <= pkg.CAPS and len(set(caps)) == len(caps), "Unsupported or duplicate capability")
        if caps:
            pkg.label(fields.get("why", ""), "permission rationale", 512)
    return info


def verify_asset(bundle, info):
    check(bundle.stat().st_size == info["bytes"] and pkg.checksum(bundle) == info["sha256"],
          "Release size or SHA-256 mismatch")
    result = subprocess.run([sys.executable, "-EB", OS / "tools/vbundle.py", "--inspect", bundle],
                            check=True, text=True, stdout=subprocess.PIPE)
    check(re.search(r"(?m)^chunked: .*; 0 bad$", result.stdout)
          and "entrypoint: bin/" + info["id"] in result.stdout.splitlines(),
          "Invalid VBDL chunks or entry point")
    print(result.stdout.splitlines()[1])


def fixture(repo, asset, version):
    url = f"https://github.com/{repo}/releases/download/v{version}/{asset.name}"
    return [dict(tag_name="v" + version, draft=False, prerelease=False,
                 assets=[dict(name=asset.name, size=asset.stat().st_size, browser_download_url=url)])]


def preview(asset, info, replace):
    support = Path(os.getenv("VIOLET_AGENT_SUPPORT_DIR") or Path.home() / "Library/Application Support/Violet Agent")
    sessions = list(support.glob("emulator/sessions/*/guest.ram"))
    check(len(sessions) == 1, "Start exactly one Preview session")
    cmd = [sys.executable, "-EB", OS / "tools/violet_emu.py", "ctl", "--support-dir", support]
    apps = json.loads(subprocess.check_output(cmd + ["apps", "list"]))["apps"]
    name = info["id"]
    for app in apps:
        if app["name"] == name:
            check(not app["builtIn"], "Cannot replace a built-in app")
            check(replace, "Preview ID already installed. Verify ownership before using --replace")
    subprocess.run([sys.executable, "-EB", OS / "tools/emulator_push.py", sessions[0],
                    f"bundle/{name}\t{info['title']}", asset], check=True)
    subprocess.run(cmd + ["apps", "launch", name], check=True)


def store(bundle, repo, options):
    info = pkg.verify(bundle)
    name, version = info["id"], info["version"]
    base = bundle.parent / "store"
    base.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=base) as temp:
        stage = Path(temp)
        asset = stage / f"{name}-aarch64.vbdl"
        shutil.copyfile(bundle, asset)
        verify_asset(asset, info)
        listing = fixture(repo, asset, version)
        if options.probe:
            import store_probe
            store_probe.probe(ROOT, OS, repo, name, listing, asset, info["sha256"])
        (stage / "SHA256SUMS").write_text(f"{info['sha256']}  {asset.name}\n")
        (stage / "release.json").write_text(json.dumps(dict(info, repository=repo,
                    asset=asset.name, tag="v" + version, topic="violetos"), indent=2) + "\n")
        target = base / version
        if target.exists():
            check(not target.is_symlink() and target.is_dir() and
                  {f.name for f in target.iterdir()} == {f.name for f in stage.iterdir()} and
                  all(not (target / f.name).is_symlink() and
                      pkg.checksum(f) == pkg.checksum(target / f.name) for f in stage.iterdir()),
                  "Different release already exists here. Bump version or move the old directory.")
        else:
            stage.rename(target)
        final = target / asset.name
    print(f"Store asset for {repo} v{version}: {final}\nSHA-256 {info['sha256']}")
    if options.preview:
        preview(final, info, options.replace)


def phone(bundle, options):
    info = pkg.verify(bundle)
    verify_asset(bundle, info)
    check(re.fullmatch(r"0x[0-9A-Fa-f]{1,8}", options.location), "Use an explicit USB location like 0x04100000")
    check(":" not in info["title"], "USB titles cannot contain ':'")
    host = os.getenv("FOGONA_HOST") or shutil.which("fogona-host") or str(OS / "build/sel4/fogona/fogona-host")
    cmd = [host, "--location", options.location, f"bundle-push={info['id']}:{info['title']}"]
    print("USB transfer" if options.send else "Dry run only", cmd, "input", bundle, info["sha256"])
    if options.send:
        with bundle.open("rb") as stream:
            subprocess.run(cmd, stdin=stream, check=True, timeout=300)


def source_files(path, cfg):
    # Include only project code, explicit bundled assets and build inputs.
    assets = set(pkg.resources(path / "resources"))
    for file in sorted(path.rglob("*")):
        rel = file.relative_to(path)
        if rel.parts[0] in ("build", "dist", "vendor") or any(s.startswith(".") for s in rel.parts):
            continue
        check(not file.is_symlink(), f"Source links unsupported: {rel}")
        if not file.is_file():
            continue
        if rel.parts[0] == "resources":
            if rel.as_posix()[10:] not in assets:
                continue
        elif rel.as_posix() not in ("violet.json", "manifest.txt", "LICENSE", "LICENSE.md") and file.suffix not in (
                ".odin", ".frag", ".vert", ".glsl", ".spvasm"):
            continue
        data = file.read_bytes()
        if file.suffix == ".odin":
            text = data.decode()
            def rewrite(match):
                raw = match[2]
                if ":" in raw:
                    return match[0]
                dest = (file.parent / raw).resolve()
                if dest.is_relative_to(path) and not dest.is_relative_to(path / "vendor/odin-violet"):
                    return match[0]
                check(any(dest.is_relative_to(ROOT / d) for d in ("violet", "adapters")),
                      f"External import in {rel}: {raw}")
                target = Path("odin-violet") / dest.relative_to(ROOT)
                return match[1] + '"' + Path(os.path.relpath(target, Path("app") / rel.parent)).as_posix() + '"'
            text = re.sub(r'(?m)^(\s*import\s+(?:\w+\s+)?)"([^"]+)"', rewrite, text)
            data = text.encode()
        yield "app/" + rel.as_posix(), data, False
    for section in ("adapters", "violet", "scripts"):
        for file in sorted((ROOT / section).rglob("*")):
            if (file.is_symlink() or not file.is_file() or file.name.startswith("test_")
                    or any(part.startswith(".") for part in file.relative_to(ROOT).parts)):
                continue
            if file.suffix in (".c", ".h", ".rs", ".py", ".sh", ".odin", ".frag", ".spvasm", ".lock"):
                yield "odin-violet/" + file.relative_to(ROOT).as_posix(), file.read_bytes(), os.access(file, os.X_OK)
    for name in ("build.sh", "preview.sh", "violet.sh"):
        yield "odin-violet/" + name, (ROOT / name).read_bytes(), True
    yield "app/run.sh", b'#!/bin/bash\nset -eu\ncd "$(dirname "$0")"\nexec ../odin-violet/violet.sh "${1:-build}" . "${@:2}"\n', True
    yield "README.md", (
        "# Build this VioletOS app\n\nInstall Odin and Violet Agent on macOS. Prepare a matching VioletOS checkout "
        "at ~/Developer/VioletOS or set VIOLET_OS. Run \x60cd app && ./run.sh package\x60. "
        "The SDK build sources are bundled. External dependencies may require network access. "
        "Review all source and licenses before running or sharing.\n").encode(), False


def source(path, cfg):
    directory = ROOT / "build" / cfg["id"]
    directory.mkdir(parents=True, exist_ok=True)
    output = directory / f"{cfg['id']}-{cfg.get('version', '1.0.0')}-source.zip"
    with tempfile.TemporaryDirectory(dir=directory) as tmp:
        archive = Path(tmp) / "source.zip"
        with zipfile.ZipFile(archive, "w") as z:
            for name, data, executable in source_files(path, cfg):
                entry = zipfile.ZipInfo(name)
                entry.create_system = 3
                entry.external_attr = (0o100755 if executable else 0o100644) << 16
                z.writestr(entry, data, compress_type=zipfile.ZIP_DEFLATED)
        os.replace(archive, output)
    print("Review before sharing", output, pkg.checksum(output))

def github_json(path):
    import urllib.request
    request = urllib.request.Request("https://api.github.com/repos/" + path,
                                     headers={"User-Agent": "odin-violet", "Accept": "application/vnd.github+json"})
    with urllib.request.urlopen(request, timeout=20) as response:
        raw = response.read(8 * 1024 * 1024 + 1)
    check(len(raw) <= 8 * 1024 * 1024, "GitHub response too large")
    return json.loads(raw)


def live_listing(repo, asset, info):
    metadata = github_json(repo)
    check(metadata["full_name"].lower() == repo.lower() and not metadata["private"],
          "Repository must be public and match the requested name")
    check("violetos" in metadata.get("topics", []), "Missing violetos repository topic")
    releases = github_json(repo + "/releases?per_page=3")
    tag = "v" + info["version"]
    for release in releases[:3]:
        if release.get("draft") or release.get("prerelease"):
            continue
        if release.get("tag_name") != tag:
            raise ValueError("Expected tag is not the first stable release. Check the selected version.")
        matches = [a for a in release["assets"] if a["name"] == asset.name]
        check(len(matches) == 1, "Upload exactly one matching ARM64 VBDL")
        remote = matches[0]
        check(remote["size"] == info["bytes"] and remote["state"] == "uploaded", "Incomplete upload")
        check(remote.get("digest") == "sha256:" + info["sha256"],
              "GitHub digest unavailable or different from local release")
        return releases[:3]
    raise ValueError("No stable release in the first three GitHub releases")


def verify_store(cfg, live=False):
    name = cfg["id"]
    version = pkg.label(cfg.get("version", "1.0.0"), "version", 64)
    check(re.fullmatch(r"[0-9A-Za-z][0-9A-Za-z._-]{0,63}", version), "Invalid version")
    directory = ROOT / "build" / name / "store" / version
    info = json.loads((directory / "release.json").read_text())
    repo = info["repository"]
    asset = directory / f"{name}-aarch64.vbdl"
    check(info["id"] == name == store_id(repo) and info["version"] == version and
          info["tag"] == "v" + version and info["asset"] == asset.name and
          info["topic"] == "violetos" and info["backend"] == cfg["backend"] and
          str(cfg.get("repository", repo)).lower() == repo.lower(), "Release identity mismatch")
    check((directory / "SHA256SUMS").read_text() == f"{info['sha256']}  {asset.name}\n",
          "SHA256SUMS mismatch")
    verify_asset(asset, info)
    listing = live_listing(repo, asset, info) if live else fixture(repo, asset, version)
    import store_probe
    store_probe.probe(ROOT, OS, repo, name, listing, asset, info["sha256"])
    print("Verified public metadata and local asset" if live else "Verified local release", asset)
