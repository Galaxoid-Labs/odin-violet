#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "$0")" && pwd)"
case "${1:-}" in
  orbit) src="$root/examples/orbit"; name=sdkorbit; backend=native ;;
  sensors) src="$root/examples/sensors"; name=sdksensors; backend=native ;;
  postcard) src="$root/examples/postcard"; name=sdkpost; backend=native ;;
  sqlnotes) src="$root/examples/sqlnotes"; name=sdksqlnotes; backend=native ;;
  notes) src="$root/examples/notes"; name=sdknotes; backend=native ;;
  audio) src="$root/examples/audio"; name=sdkaudio; backend=core ;;
  hello) src="$root/examples/hello"; name=sdkhello; backend=raylib ;;
  studio) src="$root/examples/studio"; name=sdkstudio; backend=core ;;
  files) src="$root/examples/files"; name=sdktally; backend=native ;;
  online) src="$root/examples/online"; name=sdkonline; backend=native ;;
  gallery) src="$root/examples/gallery"; name=sdkgallery; backend=native ;;
  cards) src="$root/examples/cards"; name=sdkcards; backend=native ;;
  native) src="$root/examples/native"; name=sdkwater; backend=native ;;
  probe) src="$root/examples/probe"; name=sdkprobe; backend=core ;;
  tiles) src="$root/examples/tiles"; name=sdktiles; backend=sdl3 ;;
  *) src="$(cd "${1:?use orbit, postcard, sensors, sqlnotes, notes, audio, hello, probe, studio, cards, gallery, native, files, online, tiles or an app directory}" && pwd)"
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
watch_flag=""
if [[ -n "${ODIN_VIOLET_WATCH:-}" ]]; then
    [[ "$ODIN_VIOLET_WATCH" =~ ^r[0-9a-f]{16}$ ]] || exit 1
    watch_flag="-define:VIOLET_WATCH=$name.ov:$ODIN_VIOLET_WATCH"
fi
odin build "$src" ${watch_flag:+"$watch_flag"} -target:linux_arm64 -build-mode:obj -o:size -out:"$dir/main.o"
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
if [[ "$symbols" == *sqlite3_* ]]; then
    objects+=("$(scripts/python.sh scripts/sqlite.py "${cc[@]}")")
fi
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
    "$T/bin/clang" --target=aarch64-linux-musl --sysroot="$R" -Os -ffunction-sections -fdata-sections -DSUPPORT_TRACELOG=0 \
        -DLoadRenderTexture=unused_LoadRenderTexture -DLoadRenderTextureEx=unused_LoadRenderTextureEx \
        -DIsRenderTextureValid=unused_IsRenderTextureValid -DUnloadRenderTexture=unused_UnloadRenderTexture \
        -c "$ray/src/rtextures.c" -o "$dir/ray.o"
    objects+=("$dir/ray.o")
    if grep -Eq ' (.*Audio.*|.*Music.*|.*Wave.*|.*Sound.*|.*MasterVolume|ov_audio_frames)$' <<<"$symbols"; then
        "${cc[@]}" -I"$ray/src" -c adapters/raylib/audio.c -o "$dir/raudio.o"
        objects+=("$dir/raudio.o")
    fi
    ;;
  sdl3) ;;
  *) echo "Expected core, native, raylib or sdl3" >&2; exit 1 ;;
esac
if [[ "$backend" == sdl3 || "$symbols" == *ov_ray_* ]]; then
    sdl_lib="$(bash scripts/sdl.sh)"
    sdl="$(scripts/python.sh scripts/dependency.py SDL)"
    sdl_dir="${sdl_lib%/*}"
    sdl_cc=("${cc[@]}" -DUSING_GENERATED_CONFIG_H -DSDL_STATIC_LIB -DNDEBUG
        -I"$sdl_dir/include-config-release/build_config" -I"$sdl_dir/include-revision"
        -I"$sdl/include" -I"$sdl/src")
    if [[ "$backend" == sdl3 ]]; then
        "${sdl_cc[@]}" -c adapters/sdl3/audio.c -o "$dir/sound.o"
        objects+=("$dir/sound.o")
        if [[ "$symbols" == *IMG_* ]]; then
            image_dir="$(bash scripts/sdl-addon.sh "$sdl_dir" SDL_image)"
            objects+=("$image_dir/libSDL3_image.a")
        fi
        if [[ "$symbols" == *TTF_* ]]; then
            ttf_dir="$(bash scripts/sdl-addon.sh "$sdl_dir" SDL_ttf)"
            objects+=("$ttf_dir/libSDL3_ttf.a" "$ttf_dir/external/freetype/libfreetype.a")
        fi
        if [[ "$symbols" == *MIX_* ]]; then
            objects+=("$(bash scripts/mixer.sh "$sdl_dir")")
        fi
    fi
    if [[ "$symbols" == *ov_renderer_* || "$symbols" == *ov_ray_* ]]; then
        scripts/python.sh scripts/gpu_template.py "$V" "$dir/a610_template.h"
        "${cc[@]}" -I"$dir" -c adapters/graphics/a610.c -o "$dir/a610.o"
        "${sdl_cc[@]}" -c adapters/graphics/queue.c -o "$dir/queue.o"
        scripts/python.sh scripts/shaders.py "$src" "$dir/programs.h"
        "${sdl_cc[@]}" -O3 -I"$dir" -c adapters/graphics/shader.c -o "$dir/shader.o"
        objects+=("$dir/a610.o" "$dir/queue.o" "$dir/shader.o")
        if [[ "$backend" == raylib ]]; then
            "${cc[@]}" -DSUPPORT_TRACELOG=0 -I"$ray/src" -c "$ray/src/rshapes.c" -o "$dir/shapes.o"
            "${cc[@]}" -I"$ray/src" -I"$sdl/include" -Iadapters/graphics -c adapters/raylib/draw.c -o "$dir/draw.o"
            "${cc[@]}" -DSUPPORT_TRACELOG=0 -I"$ray/src" -c "$ray/src/rtext.c" -o "$dir/text.o"
            objects+=("$dir/shapes.o" "$dir/draw.o" "$dir/text.o")
        fi
    fi
    objects+=("$sdl_lib")
fi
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
