"""Resolve the active Odin bindings to pinned, project-local native sources."""
from pathlib import Path
import re
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
PINS = {
    ("SDL_image", "3.4.8"): ("libsdl-org/SDL_image", "release-3.4.8", "0891fc30428b518e7d018677bd6fa95c1a50f4c6"),
    ("SDL_ttf", "3.2.2"): ("libsdl-org/SDL_ttf", "release-3.2.2", "a1ce3670aec736ecbf0936c43f2f0cc53aa61e5b"),
    ("SDL_mixer", "3.2.4"): ("libsdl-org/SDL_mixer", "release-3.2.4", "72a81869b45e249e8e67102db4e98dd2441f05a1"),
    ("raylib", "6.2.0"): ("raysan5/raylib", "6.2", "02566453880e06bec97f5b8160fa6fe1e98397ca"),
    ("SDL", "3.4.18"): ("libsdl-org/SDL", "release-3.4.18", "829a65d769d935c4852f8159e964312c0957260a"),
}


def version(path, names, define=False):
    text = path.read_text()
    parts = []
    for name in names:
        pattern = rf"^#define\s+{name}\s+(\d+)" if define else rf"^{name}\s*::\s*(\d+)"
        match = re.search(pattern, text, re.M)
        if not match:
            sys.exit(f"Cannot find {name} in {path}")
        parts.append(match[1])
    return ".".join(parts)


def resolve(name):
    vendor = Path(subprocess.check_output(["odin", "root"], text=True).strip()) / "vendor"
    if name == "raylib":
        binding = vendor / "raylib/raylib.odin"
        fields = ["VERSION_MAJOR", "VERSION_MINOR", "VERSION_PATCH"]
        header, prefix = "src/raylib.h", "RAYLIB_"
    elif name in ("SDL_image", "SDL_ttf"):
        binding = vendor / ("sdl3/image/sdl_image.odin" if name == "SDL_image" else "sdl3/ttf/sdl3_ttf.odin")
        fields = ["MAJOR_VERSION", "MINOR_VERSION", "PATCHLEVEL"]
        header, prefix = "include/SDL3_" + name[4:] + "/" + name + ".h", name.upper() + "_"
    elif name == "SDL_mixer":
        binding = vendor / "sdl3/mixer/sdl3_mixer.odin"
        fields = ["MAJOR_VERSION", "MINOR_VERSION", "MICRO_VERSION"]
        header, prefix = "include/SDL3_mixer/SDL_mixer.h", "SDL_MIXER_"
    else:
        binding = vendor / "sdl3/sdl3_version.odin"
        fields = ["MAJOR_VERSION", "MINOR_VERSION", "MICRO_VERSION"]
        header, prefix = "include/SDL3/SDL_version.h", "SDL_"
    wanted = version(binding, fields)
    if (name, wanted) not in PINS:
        sys.exit(f"Odin targets {name} {wanted}. Add its verified release to scripts/dependency.py.")
    repo, tag, pin = PINS[name, wanted]
    target = ROOT / "build/deps" / f"{name}-{wanted}"
    target.parent.mkdir(parents=True, exist_ok=True)
    if not target.exists():
        print(f"Fetching {repo} {tag}", file=sys.stderr)
        with tempfile.TemporaryDirectory(dir=target.parent) as work:
            tmp = Path(work) / "source"
            subprocess.run(["git", "-c", "advice.detachedHead=false", "clone", "--quiet", "--depth", "1", "--branch", tag,
                            f"https://github.com/{repo}.git", str(tmp)], check=True)
            if subprocess.check_output(["git", "-C", tmp, "rev-parse", "HEAD"], text=True).strip() != pin:
                sys.exit(f"Unexpected commit for {repo} {tag}")
            tmp.rename(target)
    if name in ("SDL_image", "SDL_ttf"):
        fields[2] = "MICRO_VERSION"
    actual = version(target / header, [prefix + f for f in fields], True)
    if actual != wanted or subprocess.check_output(["git", "-C", target, "rev-parse", "HEAD"], text=True).strip() != pin:
        sys.exit(f"Unexpected {name} checkout at {target}. Move it aside and rebuild.")
    print(f"Odin bindings and native sources: {name} {wanted}", file=sys.stderr)
    return target


if __name__ == "__main__":
    print(resolve(sys.argv[1]))
