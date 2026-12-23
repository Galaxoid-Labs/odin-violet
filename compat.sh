#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
source scripts/environment.sh
odin version
./test.sh
bash scripts/bridge.sh test
scripts/python.sh scripts/check_core.py
scripts/python.sh scripts/run_compat.py
