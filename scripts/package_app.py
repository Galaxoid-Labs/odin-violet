"""Stage explicit application inputs and let VioletOS write the VBDL."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import sys
import tempfile

EXAMPLES = {'clock': 'Clock', 'orbit': 'Orbit', 'sensors': 'Motion Lab', 'postcard': 'Postcard', 'sqlnotes': 'SQL Notes', 'notes': 'Notes', 'audio': 'Sound Lab', 'hello': 'SDK Hello', 'tiles': 'SDK Tiles', 'studio': 'SDK Studio', 'files': 'SDK Tally', 'online': 'SDK Online', 'gallery': 'Components', 'cards': 'Practice', 'native': 'SDK Water', 'probe': 'SDK Probe'}
CAPS = set("net audio-out mic camera bluetooth location llm jit install-apps".split())
CHUNK = 65536
MAX_SIZE = 512 << 20
MAX_FILES = 16384


def check(condition, message):
    if not condition:
        raise ValueError(message)


def label(value, field, limit):
    check(isinstance(value, str) and value.strip() and value.isprintable()
          and len(value.encode()) <= limit and "\\" not in value,
          f"{field} must be printable text of at most {limit} UTF-8 bytes")
    return value


def manifest(src, cfg):
    path = src / "manifest.txt"
    check(not path.is_symlink(), "manifest.txt must not be a symlink")
    if "capabilities" not in cfg and "why" not in cfg:
        return path.read_text("utf-8") if path.is_file() else ""
    check(not path.exists(), "Use manifest.txt or capabilities/why in violet.json, not both")
    caps = cfg.get("capabilities", [])
    check(isinstance(caps, list) and all(isinstance(c, str) and c in CAPS for c in caps),
          "Invalid or privileged capability. Available: " + ", ".join(sorted(CAPS)))
    check(len(set(caps)) == len(caps), "Duplicate capability")
    text = "caps: " + " ".join(caps) + "\n" if caps else ""
    if "why" in cfg:
        why = label(cfg["why"], "why", 512)
        check("#" not in why, "why cannot contain a manifest comment")
        text += f"why: {why}\n"
    return text


def resources(root):
    check(not root.is_symlink(), "resources must not be a symlink")
    if not root.exists():
        return []
    check(root.is_dir(), "resources must be a directory")
    def walk(folder):
        for f in sorted(folder.iterdir()):
            if f.name.startswith(".") or f.name.endswith("~"):
                continue
            name = f.relative_to(root).as_posix()
            check(not f.is_symlink(), f"Resource symlink rejected: {name}")
            check(name.isprintable() and "\\" not in name and len(name.encode()) <= 502,
                  f"Invalid resource path: {name!r}")
            if f.is_dir():
                yield from walk(f)
            else:
                check(f.is_file(), f"Invalid resource: {name}")
                yield name
    files = list(walk(root))
    check(len(files) + 2 <= MAX_FILES, "Too many resource files")
    return files


def plan(src, name, backend):
    check(re.fullmatch(r"[a-z0-9][a-z0-9_-]{0,11}", name), "Invalid package ID")
    config = src / "violet.json"
    check(not config.is_symlink(), "violet.json must not be a symlink")
    cfg = json.loads(config.read_text("utf-8")) if config.exists() else {}
    check(isinstance(cfg, dict) and cfg.get("id", name) == name
          and cfg.get("backend", backend) == backend, "Project ID or backend mismatch")
    example = src.parent == Path(__file__).resolve().parents[1] / "examples"
    default_title = EXAMPLES.get(src.name, name) if example else name
    info = dict(id=name, backend=backend,
                title=label(cfg.get("title", default_title), "title", 23),
                version=label(cfg.get("version", "1.0.0"), "version", 64))
    for key in ("description", "author"):
        if key in cfg:
            info[key] = label(cfg[key], key, 1024)
    root = src / "resources"
    files = resources(root)
    if "icon" in cfg:
        icon = cfg["icon"]
        check(icon in files, "icon must name an included file relative to resources/")
        with (root / icon).open("rb") as f:
            header = f.read(24)
        check(len(header) == 24 and header[:16] == b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR",
              "icon must have a PNG header")
        w, h = struct.unpack(">II", header[16:])
        check(w == h and 0 < w <= 4096, "Use a square PNG icon up to 4096 pixels")
        info["icon"] = icon
    info["resources"] = files
    return info, manifest(src, cfg)


def checksum(bundle):
    digest = hashlib.sha256()
    with bundle.open("rb") as stream:
        for block in iter(lambda: stream.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


def verify(bundle):
    record = json.loads(bundle.with_suffix(".json").read_text("utf-8"))
    check(bundle.stat().st_size == record["bytes"] and checksum(bundle) == record["sha256"],
          "Bundle and catalog differ. Rebuild before using this bundle.")
    return record


def pack(src, name, backend, elf, output, tool):
    info, text = plan(src, name, backend)
    entry = "bin/" + name
    metadata = (json.dumps(info, ensure_ascii=False, indent=2) + "\n").encode()
    root = src / "resources"
    sizes = [elf.stat().st_size, len(metadata)] + [(root / f).stat().st_size for f in info["resources"]]
    payload = sum((n + CHUNK - 1) // CHUNK * CHUNK for n in sizes)
    check(payload < MAX_SIZE, "Padded bundle exceeds VioletOS's 512 MiB limit")
    with tempfile.TemporaryDirectory(prefix="stage.", dir=output.parent) as tmp:
        stage = Path(tmp) / "app"
        (stage / "bin").mkdir(parents=True)
        shutil.copyfile(elf, stage / entry)
        (stage / entry).chmod(0o755)
        (stage / "info.json").write_bytes(metadata)
        (stage / "info.json").chmod(0o644)
        for rel in info["resources"]:
            target = stage / "resources" / rel
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(root / rel, target)
            target.chmod(0o644)
        bundle = Path(tmp) / "app.vbdl"
        args = [sys.executable, "-EB", str(tool), "--dir", str(stage), "--entry", entry, "-o", str(bundle)]
        if text:
            mf = Path(tmp) / "manifest.txt"
            mf.write_text(text, encoding="utf-8")
            args.extend(["--manifest", str(mf)])
        subprocess.run(args, check=True, stdout=subprocess.PIPE)
        with bundle.open("rb") as f:
            header = f.read(64)
        table, length = struct.unpack_from("<II", header, 48)
        check(table + length <= 4 << 20 and bundle.stat().st_size <= MAX_SIZE,
              "VioletOS metadata or bundle size limit exceeded")
        catalog = Path(tmp) / "package.json"
        catalog.write_text(json.dumps(dict(info, manifest=text, sha256=checksum(bundle),
                                            bytes=bundle.stat().st_size), indent=2, ensure_ascii=False) + "\n",
                           encoding="utf-8")
        os.replace(bundle, output)
        os.replace(catalog, output.with_suffix(".json"))
        print(f"Packaged {output} ({output.stat().st_size} bytes, {len(info['resources'])} resources)")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("src", type=Path)
    parser.add_argument("name")
    parser.add_argument("backend")
    parser.add_argument("elf", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("tool", type=Path)
    try:
        pack(**vars(parser.parse_args()))
    except (ValueError, OSError, subprocess.CalledProcessError) as exc:
        sys.exit(str(exc))
