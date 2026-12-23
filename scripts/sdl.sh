#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
source scripts/environment.sh
T="${VIOLET_TOOLCHAIN:-/Applications/Violet Agent.app/Contents/Resources/toolchain}"
R="$T/sysroot/aarch64-unknown-linux-musl"
src="$(scripts/python.sh scripts/dependency.py SDL)"
version="${src##*/SDL-}"
if [[ "${1:-}" == mac ]]; then
    if ! cmake --version | awk 'NR==1 {split($3,v,"."); exit !(v[1]>3 || (v[1]==3 && v[2]>=24))}'; then
        local_cmake="$(scripts/mac-cmake.sh)"
        cmake() { "$local_cmake" "$@"; }
    fi
    dir="build/mac-sdl-$version"
    cmake -S "$src" -B "$dir" -DSDL_SHARED=ON -DSDL_STATIC=OFF -DSDL_TEST_LIBRARY=OFF -DSDL_INSTALL_CPACK=OFF -DCMAKE_BUILD_TYPE=Release >&2
    cmake --build "$dir" -j 6 >&2
    echo "$dir"
    exit
fi
dir="build/musl-sdl-audio-$version"
if [[ ! -f "$dir/Makefile" ]]; then
cmake -S "$src" -B "$dir" \
 -DCMAKE_SYSTEM_NAME=Linux -DCMAKE_SYSTEM_PROCESSOR=aarch64 -DCMAKE_C_COMPILER="$T/bin/clang" -DCMAKE_C_COMPILER_TARGET=aarch64-linux-musl -DCMAKE_SYSROOT="$R" \
 -DCMAKE_EXE_LINKER_FLAGS="-fuse-ld=lld" -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY -DCMAKE_BUILD_TYPE=Release -DCMAKE_AR="$T/bin/ar" \
 -DSDL_SHARED=OFF -DSDL_STATIC=ON -DSDL_TEST_LIBRARY=OFF -DSDL_INSTALL_CPACK=OFF -DSDL_X11=OFF -DSDL_WAYLAND=OFF -DSDL_KMSDRM=OFF -DSDL_UNIX_CONSOLE_BUILD=ON -DSDL_OPENGL=OFF -DSDL_OPENGLES=OFF -DSDL_VULKAN=OFF -DSDL_GPU=OFF -DSDL_LIBUDEV=OFF -DSDL_HIDAPI=OFF -DSDL_AUDIO=ON -DSDL_DUMMYAUDIO=ON -DSDL_DISKAUDIO=OFF -DSDL_JOYSTICK=OFF -DSDL_HAPTIC=OFF -DSDL_CAMERA=OFF -DSDL_SENSOR=OFF -DSDL_DBUS=OFF -DSDL_IBUS=OFF -DSDL_PIPEWIRE=OFF -DSDL_ROCKCHIP=OFF -DSDL_RPI=OFF -DSDL_PULSEAUDIO=OFF -DSDL_ALSA=OFF -DSDL_LIBURING=OFF -DSDL_LIBUSB=OFF -DSDL_PTHREADS=ON >&2
fi
cmake --build "$dir" -j 8 >&2
echo "$dir/libSDL3.a"
