#!/usr/bin/env bash
# Enforces the package's source rules on Sources/ and the root Package.swift of the
# package at $1 (default: this repository). Each violation is printed as
# "<rule>: <path from the package root>:<line>: <code>" and makes the script exit 1.
#
# Force unwraps are enforced by swift-format (Sources/.swift-format) and banned
# conformances by the test suite.
#
# The scan is line based. Lines whose first non-blank characters are `//` are skipped;
# every other line is scanned whole, so rule text in a trailing comment or a string is
# a violation. Constructs a line scan cannot see into (block comments, multi-line and
# raw strings, regex literals, bare carriage returns) are reported as unscannable-syntax
# and not scanned further; so is a file with a NUL byte, which some awks stop reading at.
#
# Accepted limits: there is no type checking, so byte-equality is an allow-list of
# (file, expression text) pairs, each usable once and matched as text, so an operator
# of higher precedence beside an entry is a review item. Equality spelled as ordering or
# lookup (`lexicographicallyPrecedes`, `firstIndex(of:)`, set or dictionary lookup,
# XOR-and-compare), implicit pattern matching (`switch` over bytes), `contains`,
# `ReportingOverflow` arithmetic, masking shifts (`&<<`, `&>>`), C functions and pointer
# subscripts used under an `unsafe` marker are not restricted, nor are manifest
# `path:`/`sources:` settings or the version requirement of the dependency; a pointer
# escaping its closure is a review item.
set -euo pipefail
export LC_ALL=C

root=${1:-$(cd "$(dirname "$0")/.." && pwd)}
if [ $# -gt 1 ] || [ ! -d "$root/Sources" ] || [ ! -f "$root/Package.swift" ]; then
  echo "usage: $0 [package-root]" >&2
  exit 2
fi

read -r -d '' scan <<'AWK' || true
function report(rule, text) {
  printf "%s: %s:%d: %s\n", rule, FILENAME, FNR, text
}

function find_entry(s, e,   pos, i, abs, before, after) {
  pos = 1
  while ((i = index(substr(s, pos), e)) > 0) {
    abs = pos + i - 1
    before = abs > 1 ? substr(s, abs - 1, 1) : ""
    after = substr(s, abs + length(e), 1)
    if (before !~ /[A-Za-z0-9_.$]/ && after !~ /[A-Za-z0-9_.$]/) return abs
    pos = abs + 1
  }
  return 0
}

function strip_allowed(s,   i, p) {
  for (i = 1; i <= nallow; i++) {
    if (allow_file[i] != FILENAME || used[i]) continue
    p = find_entry(s, allow_text[i])
    if (p) {
      used[i] = 1
      s = substr(s, 1, p - 1) "_" substr(s, p + length(allow_text[i]))
    }
  }
  return s
}

function has_unsafe_api(s,   rest, t) {
  if (s ~ /@(un)?safe([^A-Za-z0-9_]|$)|\([[:space:]]*unsafe[[:space:]]*\)|@unchecked|Unmanaged|bindMemory|assumingMemoryBound|withMemoryRebound|\.load(Unaligned)?([^A-Za-z0-9_]|$)|withContiguousStorageIfAvailable|withContiguousMutableStorageIfAvailable|withCString|withUTF8|OpaquePointer|mutating:/) return 1
  rest = s
  while (match(rest, /[A-Za-z0-9_]+/)) {
    t = substr(rest, RSTART, RLENGTH)
    rest = substr(rest, RSTART + RLENGTH)
    if (index(tolower(t), "unsafe") && t != "unsafe" && t != "withUnsafeBytes" && t != "UnsafeRawBufferPointer") return 1
  }
  return 0
}

BEGIN {
  nallow = 3
  allow_file[1] = "Sources/SequenceHashing/Encoding.swift"
  allow_text[1] = "remainder == 0"
  allow_file[2] = "Sources/SequenceHashing/SequenceMAC.swift"
  allow_text[2] = "$0.count == H.Digest.byteCount"
  allow_file[3] = "Sources/SequenceHashing/SequenceMAC.swift"
  allow_text[3] = "finalize() == $0"
}

{
  line = $0
  text = line
  sub(/^[[:space:]]+/, "", text)
  if (index(line, "\r")) { report("unscannable-syntax", "carriage return"); next }
  if (substr(text, 1, 2) == "//") next
  if (index(line, "\"\"\"") || index(line, "/*") || index(line, "#\"") || index(line, "#/")) {
    report("unscannable-syntax", text)
    next
  }
  if (manifest) {
    scanned = scanned "\n" line
    t = line
    n = gsub(/\.package[[:space:]]*\(/, "&", t)
    if (n == 1 && line ~ /\.package[[:space:]]*\([[:space:]]*url:[[:space:]]*"https:\/\/github\.com\/apple\/swift-crypto\.git"[[:space:]]*,/ && !crypto_seen) crypto_seen = 1
    else if (n > 0) report("manifest-dependency", text)
    if (line ~ /binaryTarget|systemLibrary/) report("manifest-dependency", text)
    if (index(tolower(line), "plugin")) report("manifest-plugin", text)
    if (text !~ /^let package = Package\($/ && (line ~ /(^|[^A-Za-z0-9_.])package([^A-Za-z0-9_:]|$)/ || line ~ /Package[[:space:]]*[(.]/)) report("manifest-mutation", text)
    if (has_unsafe_api(line)) report("unsafe-api", text)
    next
  }
  if (line ~ /(^|[^&])&[-+*]/ || index(line, "truncatingIfNeeded")) report("wrapping-arithmetic", text)
  if (strip_allowed(line) ~ /==|!=|~=|elementsEqual|starts[[:space:]]*\(/) report("byte-equality", text)
  if (has_unsafe_api(line)) report("unsafe-api", text)
}

END {
  if (!manifest) exit
  if (!crypto_seen) printf "manifest-dependency: %s:0: no swift-crypto dependency\n", FILENAME
  if (!index(scanned, ".strictMemorySafety(),")) printf "manifest-strict-safety: %s:0: missing .strictMemorySafety(),\n", FILENAME
  if (!index(scanned, ".treatWarning(\"StrictMemorySafety\", as: .error),")) printf "manifest-strict-safety: %s:0: missing .treatWarning(\"StrictMemorySafety\", as: .error),\n", FILENAME
}
AWK

cd "$root"
# shellcheck disable=SC2016 # expanded by the inner shell
nul_check='for f; do [ "$(wc -c <"$f")" -eq "$(tr -d "\000" <"$f" | wc -c)" ] || echo "unscannable-syntax: $f:0: NUL byte"; done'
violations=$(
  find Sources Package.swift -name '*.swift' -exec sh -c "$nul_check" sh {} + &&
    find Sources -name '*.swift' -exec awk "$scan" {} + &&
    awk -v manifest=1 "$scan" Package.swift
) || {
  echo "$0: scan failed" >&2
  exit 2
}

if [ -n "$violations" ]; then
  printf '%s\n' "$violations"
  exit 1
fi
