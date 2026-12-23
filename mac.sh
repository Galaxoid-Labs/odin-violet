#!/bin/bash
set -eu
cd "$(dirname "$0")"
mkdir -p build
odin build examples/studio -minimum-os-version:"$(sw_vers -productVersion)" -extra-linker-flags:"-L$(brew --prefix sdl3)/lib" -out:build/studio "$@"
./build/studio
