#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "$0")" && pwd)"
V="${VIOLET_OS:-$HOME/Developer/VioletOS}"
S="${VIOLET_AGENT_SUPPORT_DIR:-$HOME/Library/Application Support/Violet Agent}"
case "${1:-}" in
  hello) name=sdkhello; title="SDK Hello" ;;
  tiles) name=sdktiles; title="SDK Tiles" ;;
  studio) name=sdkstudio; title="SDK Studio" ;;
  probe) name=sdkprobe; title="SDK Probe" ;;
  *) name="${2:?provide an app id}"; title="$name" ;;
esac
bash "$root/build.sh" "$@"
ram=("$S"/emulator/sessions/*/guest.ram)
if [[ ${#ram[@]} != 1 || ! -f "${ram[0]}" ]]; then
  echo "Expected one active Violet Preview session" >&2; exit 1
fi
ctl_violet() { python3 "$V/tools/violet_emu.py" ctl --support-dir "$S" "$@"; }
ctl_violet status | python3 -c 'import json,sys; sys.exit(0 if json.load(sys.stdin).get("running") else 1)'
python3 "$V/tools/emulator_push.py" "${ram[0]}" "bundle/$name\t$title" "$root/build/$name/$name.vbdl"
ctl_violet apps launch "$name"
