# Sourced by the build scripts. Resolve the checkout even when called from outside it.
export VIOLET_TOOLCHAIN="${VIOLET_TOOLCHAIN:-/Applications/Violet Agent.app/Contents/Resources/toolchain}"
export VIOLET_OS="${VIOLET_OS:-$HOME/Developer/VioletOS}"
local_odin="$(cd "$(dirname "${BASH_SOURCE[0]:-scripts/environment.sh}")/.." && pwd)/build/tools/odin"
if ! command -v odin >/dev/null && [[ -x "$local_odin/odin" ]]; then
    unset ODIN_ROOT
    export PATH="$local_odin:$PATH"
fi
unset local_odin
if ! command -v cmake >/dev/null; then
    cmake() { "$VIOLET_TOOLCHAIN/bin/cmake" "$@"; }
fi
