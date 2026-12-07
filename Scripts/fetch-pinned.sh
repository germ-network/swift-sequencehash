#!/usr/bin/env bash
# Fetches one pinned upstream source at its full commit SHA. Never vendored.
# Usage: fetch-pinned.sh <spec|py|go> <dest-dir>
#   spec  C2SP/C2SP (sequencehash.md)
#   py    trailofbits/sequencehash-py (Apache-2.0)
#   go    trailofbits/sequencehash-go (Apache-2.0)
set -euo pipefail

if [[ $# -ne 2 ]]; then
    echo "usage: $0 <spec|py|go> <dest-dir>" >&2
    exit 2
fi

kind="$1"
dest="$2"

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

mkdir -p "$dest"
git -C "$dest" init -q
if git -C "$dest" remote get-url origin >/dev/null 2>&1; then
    git -C "$dest" remote set-url origin "$repo"
else
    git -C "$dest" remote add origin "$repo"
fi
git -C "$dest" -c protocol.version=2 fetch -q --depth 1 origin "$sha"
git -C "$dest" checkout -q --force FETCH_HEAD
git -C "$dest" clean -qfdx

head_sha="$(git -C "$dest" rev-parse HEAD)"
if [[ "$head_sha" != "$sha" ]]; then
    echo "fetch-pinned.sh: expected $sha, got $head_sha" >&2
    exit 1
fi
