#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
source scripts/environment.sh
dir="$(bash scripts/sdl.sh mac)"
odin build examples/studio -build-mode:obj -o:size -minimum-os-version:"$(sw_vers -productVersion)" -out:build/studio.o "$@"
clang build/studio.o "$dir/libSDL3.dylib" -Wl,-rpath,"@executable_path/${dir#build/}" -o build/studio
./build/studio
