#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
source scripts/environment.sh
T="${VIOLET_TOOLCHAIN:-/Applications/Violet Agent.app/Contents/Resources/toolchain}"
src="$(scripts/python.sh scripts/dependency.py SDL_mixer)"
dir="build/musl-${src##*/}-${1##*/}"
if [[ ! -f "$dir/Makefile" ]]; then
    cmake -S "$src" -B "$dir" -DSDL3_DIR="$PWD/$1" \
        -DCMAKE_SYSTEM_NAME=Linux -DCMAKE_SYSTEM_PROCESSOR=aarch64 \
        -DCMAKE_C_COMPILER="$T/bin/clang" -DCMAKE_C_COMPILER_TARGET=aarch64-linux-musl \
        -DCMAKE_SYSROOT="$T/sysroot/aarch64-unknown-linux-musl" -DCMAKE_AR="$T/bin/ar" \
        -DCMAKE_EXE_LINKER_FLAGS="-fuse-ld=lld" -DLINKER_SUPPORTS_VERSION_SCRIPT=ON -DCMAKE_BUILD_TYPE=Release \
        -DBUILD_SHARED_LIBS=OFF -DSDLMIXER_EXAMPLES=OFF -DSDLMIXER_TESTS=OFF \
        -DSDLMIXER_INSTALL=OFF -DSDLMIXER_FLAC_LIBFLAC=OFF -DSDLMIXER_GME=OFF \
        -DSDLMIXER_MP3_MPG123=OFF -DSDLMIXER_MOD=OFF -DSDLMIXER_MIDI=OFF \
        -DSDLMIXER_OPUS=OFF -DSDLMIXER_VORBIS_VORBISFILE=OFF -DSDLMIXER_WAVPACK=OFF >&2
fi
cmake --build "$dir" -j 8 >&2
echo "$dir/libSDL3_mixer.a"
