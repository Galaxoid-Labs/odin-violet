#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
source scripts/environment.sh

if [[ "$(uname -s)-$(uname -m)" != Darwin-arm64 ]]; then
    echo "Automated setup supports Apple Silicon Macs. Run from a native arm64 shell." >&2
    exit 1
fi
if ! xcrun --find clang >/dev/null 2>&1 || ! xcrun --find git >/dev/null 2>&1; then
    echo "Install Apple Command Line Tools with xcode-select --install and retry." >&2
    exit 1
fi
for tool in clang ld.lld python3; do
    if [[ ! -x "$VIOLET_TOOLCHAIN/bin/$tool" ]]; then
        echo "Install Violet Agent or set VIOLET_TOOLCHAIN. Missing $VIOLET_TOOLCHAIN/bin/$tool" >&2
        exit 1
    fi
done
for file in tools/vbundle.py tools/violet_emu.py tools/emulator_push.py runtime/open/abi.rs; do
    if [[ ! -f "$VIOLET_OS/$file" ]]; then
        echo "Finish Quick Start in Violet Agent or set VIOLET_OS to a VioletOS checkout. Missing $VIOLET_OS/$file" >&2
        exit 1
    fi
done

mkdir -p build/tools
if ! command -v odin >/dev/null; then
    version=dev-2026-11a
    dest="$PWD/build/tools/odin"
    [[ ! -e "$dest" ]] || { echo "Check incomplete installation at $dest" >&2; exit 1; }
    stage="$(mktemp -d "$PWD/build/tools/stage.XXXXXX")"
    echo "Installing Odin $version locally under build/tools"
    curl --fail --silent --show-error --location --retry 2 \
        "https://github.com/odin-lang/Odin/releases/download/$version/odin-macos-arm64-$version.tar.gz" \
        -o "$stage/odin.tar.gz"
    digest="$(shasum -a 256 "$stage/odin.tar.gz" | cut -d' ' -f1)"
    [[ "$digest" == fa10eee280c8786758e3ff0b8fdd9355e1c9447b1f0b8c72764e25ee4ebc3e22 ]] || {
        echo "Odin archive checksum mismatch" >&2; exit 1
    }
    mkdir "$stage/odin"
    tar -xzf "$stage/odin.tar.gz" --strip-components=1 -C "$stage/odin"
    mv "$stage/odin" "$dest"
    unlink "$stage/odin.tar.gz"
    rmdir "$stage"
    source scripts/environment.sh
fi
odin version
scripts/python.sh --version
cmake --version
./test.sh
for app in clock orbit postcard sensors sqlnotes notes audio studio native cards gallery files online probe hello tiles; do
    ./build.sh "$app"
done
if [[ "${ODIN_VIOLET_SKIP_SKILLS:-0}" != 1 ]]; then
    scripts/python.sh scripts/install_skills.py
fi
echo "Ready. Open Violet Agent Preview and run ./preview.sh studio"
