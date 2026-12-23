#!/bin/bash
set -eu
root="$(cd "$(dirname "$0")" && pwd)"
exec "$root/scripts/python.sh" "$root/scripts/project.py" "$@"
