#!/usr/bin/env bash
# Usage: Scripts/fetch-cctv.sh <dest-dir>
#
# Fetches the C2SP CCTV SequenceHash SHA-256 vectors at a pinned commit into <dest-dir>,
# keeping CCTV's sequencehash/ layout (<dest-dir>/hash/vectors_sha256.json and
# <dest-dir>/mac/vectors_sha256.json), and verifies each file's SHA-256. Files already present
# are verified, not re-fetched. Exits non-zero on a missing argument, a failed fetch or a
# checksum mismatch. CCTV carries no license, so the vectors are fetched, never vendored.
set -euo pipefail

dest=${1:?usage: Scripts/fetch-cctv.sh <dest-dir>}

# Re-pinning: also update Sources/SequenceHashing/SequenceHashing.docc/Conformance.md (pin, excluded files and counts), the README status summary, and the counts in the CCTV tests.
pin=50a8ecf2a220f4c8bdc4f085789b8e85c26829e7
checksums='9c150328405629693e3be91dd8913753f3e6f20d76cb615d926574c2e0cc0c8b  hash/vectors_sha256.json
28ef1fcb263e4880b4b76152319963f7312717f8a03efd7daac1944f2cc82caa  mac/vectors_sha256.json'

while read -r _ path; do
  [ -e "$dest/$path" ] && continue
  mkdir -p "$dest/$(dirname "$path")"
  # Download beside the final name so an interrupted fetch is never mistaken for a present file.
  curl -fsSL --retry 3 -o "$dest/$path.part" \
    "https://raw.githubusercontent.com/C2SP/CCTV/$pin/sequencehash/$path"
  mv "$dest/$path.part" "$dest/$path"
done <<<"$checksums"

if ! (cd "$dest" && sha256sum -c --quiet - <<<"$checksums"); then
  echo "fetch-cctv: checksum verification failed; delete $dest and re-run" >&2
  exit 1
fi
