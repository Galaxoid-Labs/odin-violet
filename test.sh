#!/bin/bash
set -eu
cd "$(dirname "$0")"
source scripts/environment.sh
mkdir -p build
scripts/python.sh scripts/gpu_template.py "$VIOLET_OS" build/a610_template.h
cc -Ibuild tests/graphics/mock.c -o build/graphics-mock
build/graphics-mock
odin test tests/timing -out:build/timing-tests
odin check tests/timing -target:linux_arm64
odin test violet -out:build/sdk-tests
odin test violet/sensors -out:build/sensor-tests
odin test violet/animation -out:build/animation-tests
scripts/python.sh scripts/check_abi.py
scripts/python.sh scripts/test_skills.py
scripts/python.sh scripts/test_project.py
scripts/python.sh scripts/test_package.py
scripts/python.sh scripts/test_distribution.py
scripts/python.sh scripts/test_shaders.py
odin check violet -no-entry-point -target:linux_arm64 -vet
for example in clock orbit postcard sensors sqlnotes notes audio studio native cards gallery files online hello tiles probe; do
    odin check "examples/$example" -target:linux_arm64
done
odin check adapters/studio -target:linux_arm64 -no-entry-point -vet
odin check tests/studio -target:linux_arm64
for package in notifications background timers charts cache datetime resources permissions preferences location haptics wifi bluetooth camera images agent sensors animation debug sqlite app gesture assets audio async net http websocket fs; do
    odin check "violet/$package" -target:linux_arm64 -no-entry-point -vet
done
odin check tests/network -target:linux_arm64
for probe in tests/app tests/audio tests/fs tests/async tests/compat tests/compat/{native,compositor,raylib,sdl3}; do
    odin check "$probe" -target:linux_arm64 -vet
done
odin check tests/sql-recovery -target:linux_arm64 -vet
