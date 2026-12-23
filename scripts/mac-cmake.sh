#!/bin/bash
# SDL's native Apple build requires CMake >=3.24 for framework linking.
set -eu
cd "$(dirname "$0")/.."
dest="$PWD/build/tools/cmake-3.31.6"
if [[ ! -x "$dest/bin/cmake" ]]; then
    mkdir -p build/tools
    stage="$(mktemp -d "$PWD/build/tools/cmake.XXXXXX")"
    echo "Downloading CMake 3.31.6 for native SDL3" >&2
    curl -fsSL --retry 2 -o "$stage/cmake.whl" \
        'https://files.pythonhosted.org/packages/7f/09/516b0d709672bc430eb13278f0316acd34869269447744f5d136daeef689/cmake-3.31.6-py3-none-macosx_10_10_universal2.whl'
    digest="$(shasum -a 256 "$stage/cmake.whl" | cut -d' ' -f1)"
    [[ "$digest" == da9d4fd9abd571fd016ddb27da0428b10277010b23bb21e3678f8b9e96e1686e ]] || {
        echo "CMake checksum mismatch" >&2; exit 1
    }
    unzip -q "$stage/cmake.whl" 'cmake/data/*' -d "$stage"
    chmod +x "$stage/cmake/data/bin/cmake"
    mv "$stage/cmake/data" "$dest"
    unlink "$stage/cmake.whl"
    rmdir "$stage/cmake" "$stage"
fi
echo "$dest/bin/cmake"
