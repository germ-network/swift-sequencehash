#!/usr/bin/env bash
# Usage: Scripts/fetch-cctv.sh <dest-dir>
#
# Fetches the C2SP CCTV SequenceHash SHA-256 vectors at a pinned commit into <dest-dir>,
# keeping CCTV's sequencehash/ layout (<dest-dir>/hash/vectors_sha256.json and
# <dest-dir>/mac/vectors_sha256.json), and verifies each file's SHA-256. Files already present
# are verified, not re-fetched. Exits non-zero on a missing argument, a failed fetch or a
# checksum mismatch. CCTV carries no license, so the vectors are fetched, never vendored.
set -euo pipefail
echo "not implemented" >&2
exit 1
