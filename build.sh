#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "$0")" && pwd)"
case "${1:-}" in
  hello) src="$root/examples/hello"; name=sdkhello; backend=raylib ;;
  studio) src="$root/examples/studio"; name=sdkstudio; backend=core ;;
  probe) src="$root/examples/probe"; name=sdkprobe; backend=core ;;
  tiles) src="$root/examples/tiles"; name=sdktiles; backend=sdl3 ;;
  *) src="$(cd "${1:?use hello, probe, studio, tiles or an app directory}" && pwd)"
     name="${2:?provide an app id}"; backend="${3:-core}" ;;
esac
[[ "$name" =~ ^[a-z0-9][a-z0-9_-]{0,11}$ ]] || { echo "Invalid package name" >&2; exit 1; }
cd "$root"
T="${VIOLET_TOOLCHAIN:-/Applications/Violet Agent.app/Contents/Resources/toolchain}"
R="$T/sysroot/aarch64-unknown-linux-musl"
V="${VIOLET_OS:-$HOME/Developer/VioletOS}"
dir="build/$name"
mkdir -p "$dir"
odin build "$src" -target:linux_arm64 -build-mode:obj -o:size -out:"$dir/main.o"
objects=("$dir/main.o")
case "$backend" in
  core) ;;
  raylib)
    "$T/bin/clang" --target=aarch64-linux-musl --sysroot="$R" -Os -ffunction-sections -fdata-sections -c "${RAYLIB_SRC:-$HOME/Development/raylib/src}/rtextures.c" -o "$dir/ray.o"
    objects+=("$dir/ray.o") ;;
  sdl3)
    if [[ ! -f build/sdl/libSDL3.a ]]; then bash scripts/sdl.sh; fi
    objects+=(build/sdl/libSDL3.a) ;;
  *) echo "Expected core, raylib or sdl3" >&2; exit 1 ;;
esac
builtins=("$T"/lib/clang/*/lib/linux/libclang_rt.builtins-aarch64.a)
elf="$dir/$name-aarch64.elf"
"$T/bin/ld.lld" -static --gc-sections -s -o "$elf" "$R/lib/crt1.o" "$R/lib/crti.o" "${objects[@]}" "$R/lib/libc.a" "${builtins[0]}" "$R/lib/crtn.o"
stage="$(mktemp -d "$dir/stage.XXXXXX")"
mkdir "$stage/bin"
cp "$elf" "$stage/bin/$name"
args=(--dir "$stage" --entry "bin/$name" -o "$dir/$name.vbdl")
if [[ -f "$src/manifest.txt" ]]; then args+=(--manifest "$src/manifest.txt"); fi
python3 "$V/tools/vbundle.py" "${args[@]}"
unlink "$stage/bin/$name"
rmdir "$stage/bin" "$stage"
