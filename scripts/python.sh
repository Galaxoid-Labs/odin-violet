#!/bin/bash
set -eu
toolchain="${VIOLET_TOOLCHAIN:-/Applications/Violet Agent.app/Contents/Resources/toolchain}"
if [[ -x "$toolchain/bin/python3" ]]; then
    exec "$toolchain/bin/python3" -EB "$@"
fi
exec python3 -EB "$@"
