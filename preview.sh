#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "$0")" && pwd)"
source "$root/scripts/environment.sh"
V="${VIOLET_OS:-$HOME/Developer/VioletOS}"
S="${VIOLET_AGENT_SUPPORT_DIR:-$HOME/Library/Application Support/Violet Agent}"
case "${1:-}" in
  clock) name=sdkclock ;;
  orbit) name=sdkorbit ;;
  sensors) name=sdksensors ;;
  postcard) name=sdkpost ;;
  sqlnotes) name=sdksqlnotes ;;
  notes) name=sdknotes ;;
  audio) name=sdkaudio ;;
  hello) name=sdkhello ;;
  tiles) name=sdktiles ;;
  studio) name=sdkstudio ;;
  files) name=sdktally ;;
  online) name=sdkonline ;;
  gallery) name=sdkgallery ;;
  cards) name=sdkcards ;;
  native) name=sdkwater ;;
  probe) name=sdkprobe ;;
  *) name="${2:?provide an app id}" ;;
esac
bash "$root/build.sh" "$@"
title=$("$root/scripts/python.sh" -c 'import json,sys; print(json.load(open(sys.argv[1],encoding="utf-8"))["title"])' "$root/build/$name/$name.json")
ram=("$S"/emulator/sessions/*/guest.ram)
if [[ ${#ram[@]} != 1 || ! -f "${ram[0]}" ]]; then
  echo "Expected one active Violet Preview session" >&2; exit 1
fi
ctl_violet() { "$root/scripts/python.sh" "$V/tools/violet_emu.py" ctl --support-dir "$S" "$@"; }
ctl_violet status | "$root/scripts/python.sh" -c 'import json,sys; sys.exit(0 if json.load(sys.stdin).get("running") else 1)'
"$root/scripts/python.sh" "$V/tools/emulator_push.py" "${ram[0]}" "bundle/$name\t$title" "$root/build/$name/$name.vbdl"
if [[ -z "${ODIN_VIOLET_WATCH:-}" ]]; then
    ctl_violet apps launch "$name"
    exit
fi
token="$root/build/$name/watch-token"
printf '%s' "$ODIN_VIOLET_WATCH" > "$token"
"$root/scripts/python.sh" "$V/tools/emulator_push.py" "${ram[0]}" "data/$name.ov" "$token"
sleep 0.5
for attempt in 1 2; do
    ctl_violet apps launch "$name"
    for tick in {1..10}; do
        sleep 0.2
        if tail -n 200 "$S/emulator/logs/runtime.log" | grep -F "ODWATCH $name.ov:$ODIN_VIOLET_WATCH" >/dev/null; then
            echo "Preview started the new build."
            exit 0
        fi
    done
done
echo 'No new app.run startup marker. Close any older non-watch instance and save again.' >&2
exit 1
