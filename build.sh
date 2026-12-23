#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "$0")" && pwd)"
case "${1:-}" in
  orbit) src="$root/examples/orbit"; name=sdkorbit; backend=native ;;
  notes) src="$root/examples/notes"; name=sdknotes; backend=native ;;
  audio) src="$root/examples/audio"; name=sdkaudio; backend=core ;;
  hello) src="$root/examples/hello"; name=sdkhello; backend=raylib ;;
  studio) src="$root/examples/studio"; name=sdkstudio; backend=core ;;
  files) src="$root/examples/files"; name=sdktally; backend=native ;;
  online) src="$root/examples/online"; name=sdkonline; backend=native ;;
  native) src="$root/examples/native"; name=sdkwater; backend=native ;;
  probe) src="$root/examples/probe"; name=sdkprobe; backend=core ;;
  tiles) src="$root/examples/tiles"; name=sdktiles; backend=sdl3 ;;
  *) src="$(cd "${1:?use orbit, notes, audio, hello, probe, studio, native, files, online, tiles or an app directory}" && pwd)"
     name="${2:?provide an app id}"; backend="${3:-core}" ;;
esac
[[ "$name" =~ ^[a-z0-9][a-z0-9_-]{0,11}$ ]] || { echo "Invalid package name" >&2; exit 1; }
cd "$root"
source scripts/environment.sh
T="${VIOLET_TOOLCHAIN:-/Applications/Violet Agent.app/Contents/Resources/toolchain}"
R="$T/sysroot/aarch64-unknown-linux-musl"
V="${VIOLET_OS:-$HOME/Developer/VioletOS}"
dir="build/$name"
mkdir -p "$dir"
odin build "$src" -target:linux_arm64 -build-mode:obj -o:size -out:"$dir/main.o"
objects=("$dir/main.o")
# Network calls are pulled in on demand for any graphics backend.
symbols="$("$T/bin/llvm-nm" --undefined-only "$dir/main.o")"
features=""
if [[ "$symbols" == *ovh_* ]]; then features=http; fi
if [[ "$symbols" == *ovw_* ]]; then features="${features:+$features,}websocket"; fi
if [[ -n "$features" ]]; then
    if [[ "$src" == "$root/tests/network" ]]; then features="$features,fixture"; fi
    if [[ "$backend" == native ]]; then features="$features,studio"; fi
    bash scripts/bridge.sh "$features"
    objects+=("build/violet-bridge/target/aarch64-unknown-linux-musl/release/libviolet_bridge.a" "$T/lib/rustlib/aarch64-unknown-linux-musl/lib/self-contained/libunwind.a")
fi
cc=("$T/bin/clang" --target=aarch64-linux-musl --sysroot="$R" -Os -ffunction-sections -fdata-sections -Iviolet/audio)
if [[ "$symbols" == *ova_* ]]; then
    codecs="$(scripts/python.sh scripts/dependency.py raylib)"
    "${cc[@]}" -I"$codecs/src/external" -c violet/audio/decoder.c -o "$dir/decoder.o"
    "$T/bin/llvm-objcopy" -G ova_open -G ova_close -G ova_read -G ova_seek -G ova_length "$dir/decoder.o"
    objects+=("$dir/decoder.o")
fi
case "$backend" in
  core) ;;
  native)
    if [[ -z "$features" ]]; then
      bash scripts/studio.sh
      objects+=("build/studio-bridge/target/aarch64-unknown-linux-musl/release/libstudio_bridge.a" "$T/lib/rustlib/aarch64-unknown-linux-musl/lib/self-contained/libunwind.a")
    fi ;;
  raylib)
    ray="$(scripts/python.sh scripts/dependency.py raylib)"
    "$T/bin/clang" --target=aarch64-linux-musl --sysroot="$R" -Os -ffunction-sections -fdata-sections -DSUPPORT_TRACELOG=0 -c "$ray/src/rtextures.c" -o "$dir/ray.o"
    objects+=("$dir/ray.o")
    if grep -Eq ' (.*Audio.*|.*Music.*|.*Wave.*|.*Sound.*|.*MasterVolume|ov_audio_frames)$' <<<"$symbols"; then
        "${cc[@]}" -I"$ray/src" -c adapters/raylib/audio.c -o "$dir/raudio.o"
        objects+=("$dir/raudio.o")
    fi ;;
  sdl3)
    sdl_lib="$(bash scripts/sdl.sh)"
    sdl="$(scripts/python.sh scripts/dependency.py SDL)"
    sdl_dir="${sdl_lib%/*}"
    "${cc[@]}" -DUSING_GENERATED_CONFIG_H -DSDL_STATIC_LIB -DNDEBUG \
        -I"$sdl_dir/include-config-release/build_config" -I"$sdl_dir/include-revision" \
        -I"$sdl/include" -I"$sdl/src" -c adapters/sdl3/audio.c -o "$dir/sound.o"
    objects+=("$dir/sound.o")
    if [[ "$symbols" == *MIX_* ]]; then
        objects+=("$(bash scripts/mixer.sh "$sdl_dir")")
    fi
    objects+=("$sdl_lib") ;;
  *) echo "Expected core, native, raylib or sdl3" >&2; exit 1 ;;
esac
builtins=("$T"/lib/clang/*/lib/linux/libclang_rt.builtins-aarch64.a)
elf="$dir/$name-aarch64.elf"
"$T/bin/ld.lld" -static --gc-sections -s -o "$elf" "$R/lib/crt1.o" "$R/lib/crti.o" "${objects[@]}" "$R/lib/libc.a" "${builtins[0]}" "$R/lib/crtn.o"
stage="$(mktemp -d "$dir/stage.XXXXXX")"
mkdir "$stage/bin"
cp "$elf" "$stage/bin/$name"
args=(--dir "$stage" --entry "bin/$name" -o "$dir/$name.vbdl")
if [[ -f "$src/manifest.txt" ]]; then args+=(--manifest "$src/manifest.txt"); fi
scripts/python.sh "$V/tools/vbundle.py" "${args[@]}"
unlink "$stage/bin/$name"
rmdir "$stage/bin" "$stage"
