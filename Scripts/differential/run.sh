#!/usr/bin/env bash
# Differential run: one seeded case set through every requested voter.
# Usage: run.sh --seed N --count M [--voters model,py,go,swift] [--detail]
# Runs every voter even if one fails, compares those that completed, and exits
# non-zero if any voter failed or any case diverged. Without --detail (public
# CI), output is aggregate only: no voter names, outputs or stderr. --detail
# names failed voters with their stderr and prints each voter's outcome per
# divergent case.
# Peers are fetched with fetch-pinned.sh into a temporary directory, removed on exit.
set -euo pipefail
echo "run.sh: not implemented" >&2
exit 1
