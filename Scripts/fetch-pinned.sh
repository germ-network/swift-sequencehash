#!/usr/bin/env bash
# Fetches one pinned upstream source at its full commit SHA. Never vendored.
# Usage: fetch-pinned.sh <spec|py|go> <dest-dir>
#        fetch-pinned.sh --sha <spec|py|go>    print the pinned commit SHA; fetch nothing
#   spec  C2SP/C2SP (sequencehash.md)
#   py    trailofbits/sequencehash-py (Apache-2.0)
#   go    trailofbits/sequencehash-go (Apache-2.0)
set -euo pipefail
# Git must act only on the destination repository, never one named by the caller's environment.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR

print_sha=0
if [[ "${1:-}" == "--sha" ]]; then
    print_sha=1
    shift
fi

if [[ $# -ne $((2 - print_sha)) ]]; then
    echo "usage: $0 <spec|py|go> <dest-dir> | $0 --sha <spec|py|go>" >&2
    exit 2
fi

kind="$1"
dest="${2:-}"

case "$kind" in
    spec)
        repo="https://github.com/C2SP/C2SP.git"
        sha="3bc97b2329fee167f7ff39efbbbc316c84876105"
        ;;
    py)
        repo="https://github.com/trailofbits/sequencehash-py.git"
        sha="e64f2026bc9698c5ec032101f2ff4e54ec3f7cec"
        ;;
    go)
        repo="https://github.com/trailofbits/sequencehash-go.git"
        sha="c288092019acd53ad083d9a8865d76e1c6e27a58"
        ;;
    *)
        echo "fetch-pinned.sh: unknown target '$kind' (expected spec, py or go)" >&2
        exit 2
        ;;
esac

if [[ $print_sha -eq 1 ]]; then
    echo "$sha"
    exit 0
fi

if [[ -e "$dest" ]]; then
    if [[ ! -d "$dest" ]] || (shopt -s nullglob dotglob; files=("$dest"/*); [[ ${#files[@]} -ne 0 ]]); then
        echo "fetch-pinned.sh: destination '$dest' exists and is not an empty directory" >&2
        exit 2
    fi
else
    mkdir -p "$dest"
fi

git -C "$dest" init -q
git -C "$dest" remote add origin "$repo"
git -C "$dest" fetch -q --depth 1 origin "$sha"
git -C "$dest" checkout -q FETCH_HEAD
