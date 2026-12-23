#!/bin/bash
set -eu
cd "$(dirname "$0")"
source scripts/environment.sh
mkdir -p build
odin test violet -out:build/sdk-tests
scripts/python.sh scripts/check_abi.py
scripts/python.sh scripts/test_skills.py
odin check violet -no-entry-point -target:linux_arm64 -vet
for example in studio native online hello tiles probe; do
    odin check "examples/$example" -target:linux_arm64
done
odin check adapters/studio -target:linux_arm64 -no-entry-point -vet
odin check tests/studio -target:linux_arm64
for package in async net http websocket; do
    odin check "violet/$package" -target:linux_arm64 -no-entry-point -vet
done
odin check tests/network -target:linux_arm64
