#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
source scripts/environment.sh
T="$VIOLET_TOOLCHAIN"
src="$(scripts/python.sh scripts/dependency.py "$2")"
dir="build/musl-${src##*/}-${1##*/}"
case "$2" in
SDL_image)
    opts=(-DSDLIMAGE_INSTALL=OFF -DSDLIMAGE_SAMPLES=OFF -DSDLIMAGE_TESTS=OFF
          -DSDLIMAGE_BACKEND_STB=ON -DSDLIMAGE_AVIF=OFF -DSDLIMAGE_TIF=OFF
          -DSDLIMAGE_WEBP=OFF -DSDLIMAGE_JXL=OFF -DSDLIMAGE_VENDORED=OFF
          -DSDLIMAGE_PNG_LIBPNG=OFF -DSDLIMAGE_JPG_LIBJPEG=OFF
          -DSDLIMAGE_BACKEND_IMAGEIO=OFF -DSDLIMAGE_BACKEND_WIC=OFF)
    ;;
SDL_ttf)
    ft="$src/external/freetype"
    pin=9973564cfa63763a3e4ac67c09147899539b1e07
    if [[ ! -e "$ft/.git" ]]; then
        git -C "$src" submodule update --init --depth 1 external/freetype >&2
    fi
    [[ "$(git -C "$ft" rev-parse HEAD)" == "$pin" ]] || exit 1
    opts=(-DSDLTTF_INSTALL=OFF -DSDLTTF_SAMPLES=OFF -DSDLTTF_HARFBUZZ=OFF
          -DSDLTTF_PLUTOSVG=OFF -DSDLTTF_VENDORED=ON -DFT_DISABLE_BZIP2=ON
          -DFT_DISABLE_BROTLI=ON -DFT_DISABLE_PNG=ON -DFT_DISABLE_ZLIB=ON)
    ;;
*) exit 1 ;;
esac
if [[ ! -f "$dir/Makefile" || "$0" -nt "$dir/Makefile" ]]; then
    cmake -S "$src" -B "$dir" -DSDL3_DIR="$PWD/$1" \
        -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY -DCMAKE_SYSTEM_NAME=Linux -DCMAKE_SYSTEM_PROCESSOR=aarch64 \
        -DCMAKE_C_COMPILER="$T/bin/clang" -DCMAKE_C_COMPILER_TARGET=aarch64-linux-musl \
        -DCMAKE_SYSROOT="$T/sysroot/aarch64-unknown-linux-musl" -DCMAKE_AR="$T/bin/ar" \
        -DCMAKE_EXE_LINKER_FLAGS="-fuse-ld=lld" -DLINKER_SUPPORTS_VERSION_SCRIPT=ON \
        -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=OFF "${opts[@]}" >&2
fi
cmake --build "$dir" -j 8 >&2
echo "$dir"
