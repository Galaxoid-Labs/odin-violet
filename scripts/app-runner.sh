#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
sdk=vendor/odin-violet
if [[ ! -f "$sdk/violet.sh" ]]; then
    git submodule update --init --recursive -- "$sdk"
fi
if [[ "${1:-}" == update-sdk ]]; then
    if [[ -n "$(git -C "$sdk" status --porcelain --untracked-files=normal)" ]]; then
        echo "Save your SDK edits before updating." >&2
        exit 1
    fi
    current=$(git -C "$sdk" rev-parse HEAD)
    pinned=$(git rev-parse ":$sdk")
    if [[ "$current" != "$pinned" ]]; then
        echo "The SDK checkout differs from the staged pin. Review git status first." >&2
        exit 1
    fi
    git -C "$sdk" fetch origin refs/heads/main
    target=$(git -C "$sdk" rev-parse FETCH_HEAD)
    if [[ "$target" == "$current" ]]; then
        echo "SDK already current at $current"
        exit 0
    fi
    if ! git -C "$sdk" merge-base --is-ancestor "$current" "$target"; then
        echo "SDK update is not a fast-forward. Review the two revisions manually." >&2
        exit 1
    fi
    git -C "$sdk" checkout --detach "$target"
    git -C "$sdk" submodule update --init --recursive
    git add -- "$sdk"
    echo "Staged SDK update $current -> $target. Test the app before committing."
    exit 0
fi
exec "$sdk/violet.sh" "${1:-build}" . "${@:2}"
