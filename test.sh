#!/bin/bash
set -eu
cd "$(dirname "$0")"
mkdir -p build
odin test violet -out:build/sdk-tests
python3 scripts/check_abi.py
odin check violet -no-entry-point -target:linux_arm64 -vet
for example in studio hello tiles probe; do
    odin check "examples/$example" -target:linux_arm64
done
