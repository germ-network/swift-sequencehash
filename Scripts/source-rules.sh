#!/usr/bin/env bash
# Enforces the package's source rules on Sources/ and the root Package.swift of the
# package at $1 (default: this repository). Each violation is printed as
# "<rule>: <path from the package root>:<line>: <code>" and makes the script exit 1.
#
# Rules: wrapping-arithmetic, byte-equality, unsafe-api,
# unscannable-syntax, manifest-dependency, manifest-plugin, manifest-mutation,
# manifest-strict-safety. Force unwraps are enforced by swift-format (Sources/.swift-format)
# and banned conformances by the test suite.
set -euo pipefail

root=${1:-$(cd "$(dirname "$0")/.." && pwd)}
[ -d "$root/Sources" ] && [ -f "$root/Package.swift" ] || {
  echo "usage: $0 [package-root]" >&2
  exit 2
}
