#!/usr/bin/env bash
# Enforces the package's source rules on Sources/ and the root Package.swift of the
# package at $1 (default: this repository). Each violation is printed as
# "<rule>: <path from the package root>:<line>: <code>" and makes the script exit 1.
#
# Rules: wrapping-arithmetic, byte-equality, unsafe-api,
# unscannable-syntax, manifest-dependency, manifest-plugin, manifest-mutation,
# manifest-strict-safety. Force unwraps are enforced by swift-format (Sources/.swift-format)
# and banned conformances by the test suite.
#
# The scan is line based. Lines whose first non-blank characters are `//` are skipped;
# every other line is scanned whole, so rule text in a trailing comment or a string is
# a violation. Constructs a line scan cannot see into (block comments, multi-line and
# raw strings, regex literals, bare carriage returns) are reported as
# unscannable-syntax and not scanned further.
#
# Accepted limits: there is no type checking, so byte-equality is an allow-list of
# (file, expression text) pairs, each usable once and matched as text, so an operator
# of higher precedence beside an entry is a review item. Implicit pattern matching
# (`switch` over bytes), `contains`, `ReportingOverflow` arithmetic, C functions and
# pointer subscripts used under an `unsafe` marker are not restricted, nor are
# manifest `path:`/`sources:` settings; a pointer escaping its closure is a review item.
set -euo pipefail

root=${1:-$(cd "$(dirname "$0")/.." && pwd)}
[ $# -le 1 ] && [ -d "$root/Sources" ] && [ -f "$root/Package.swift" ] || {
  echo "usage: $0 [package-root]" >&2
  exit 2
}

read -r -d '' scan <<'AWK' || true
function report(rule, text) {
  printf "%s: %s:%d: %s\n", rule, rel, FNR, text
}

function fill(n,   s) {
  s = ""
  while (length(s) < n) s = s "_"
  return s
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
    if (allow_file[i] != rel || used[i]) continue
    p = find_entry(s, allow_text[i])
    if (p) {
      used[i] = 1
      s = substr(s, 1, p - 1) fill(length(allow_text[i])) substr(s, p + length(allow_text[i]))
    }
  }
  return s
}

function has_unsafe_api(s,   rest, t) {
  if (s ~ /@(un)?safe([^A-Za-z0-9_]|$)|\([[:space:]]*unsafe[[:space:]]*\)|@unchecked|Unmanaged|bindMemory|assumingMemoryBound|withMemoryRebound|\.load(Unaligned)?[[:space:]]*\(/) return 1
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
  crypto_seen = 0
  bad_entry = 0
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
    n = 0
    rest = line
    while (match(rest, /\.package[[:space:]]*\(/)) { n++; rest = substr(rest, RSTART + RLENGTH) }
    if (n > 0) {
      if (n == 1 && line ~ /\.package[[:space:]]*\([[:space:]]*url:[[:space:]]*"https:\/\/github\.com\/apple\/swift-crypto\.git"[[:space:]]*,/ && !crypto_seen) crypto_seen = 1
      else { report("manifest-dependency", text); bad_entry = 1 }
    }
    if (index(tolower(line), "plugin")) report("manifest-plugin", text)
    if (line ~ /(^|[^A-Za-z0-9_.])package([^A-Za-z0-9_:]|$)/ && text !~ /^let package = Package\($/) report("manifest-mutation", text)
    if (has_unsafe_api(line)) report("unsafe-api", text)
    next
  }
  if (line ~ /(^|[^&])&[-+*]/ || index(line, "truncatingIfNeeded")) report("wrapping-arithmetic", text)
  if (strip_allowed(line) ~ /==|!=|~=|elementsEqual|starts[[:space:]]*\([[:space:]]*with[[:space:]]*:/) report("byte-equality", text)
  if (has_unsafe_api(line)) report("unsafe-api", text)
}

END {
  if (!manifest) exit
  if (!crypto_seen && !bad_entry) printf "manifest-dependency: %s:0: no swift-crypto dependency\n", rel
  if (!index(scanned, ".strictMemorySafety(),")) printf "manifest-strict-safety: %s:0: missing .strictMemorySafety(),\n", rel
  if (!index(scanned, ".treatWarning(\"StrictMemorySafety\", as: .error),")) printf "manifest-strict-safety: %s:0: missing .treatWarning(\"StrictMemorySafety\", as: .error),\n", rel
}
AWK

violations=""
add() {
  violations="$violations$1"$'\n'
}

cd "$root"
files=$(find Sources -name '*.swift' | LC_ALL=C sort)
while IFS= read -r file; do
  out=$(LC_ALL=C awk -v rel="$file" -f <(printf '%s\n' "$scan") "$file")
  if [ -n "$out" ]; then add "$out"; fi
done <<<"$files"
out=$(LC_ALL=C awk -v rel=Package.swift -v manifest=1 -f <(printf '%s\n' "$scan") Package.swift)
if [ -n "$out" ]; then add "$out"; fi

if [ -n "$violations" ]; then
  printf '%s' "$violations"
  exit 1
fi
