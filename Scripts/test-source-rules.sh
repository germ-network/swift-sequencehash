#!/usr/bin/env bash
# Checks the source rules: every planted violation in a copy of the package must be
# rejected under its rule and at the planted file, and look-alike code must pass.
# Rules enforced by Scripts/source-rules.sh are checked through it; the force-unwrap
# rules are checked through `swift format lint` with Sources/.swift-format.
# shellcheck disable=SC2016 # planted Swift is literal text
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
rules="$root/Scripts/source-rules.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
pkg="$work/pkg"
src="Sources/SequenceHashing"
planted=""
failures=0

fresh_copy() {
  rm -rf "$pkg"
  mkdir -p "$pkg"
  cp -R "$root/Sources" "$root/Package.swift" "$pkg/"
  planted=""
}

# Appends the text $2 to the file $1, creating it and its directory if needed.
plant() {
  fresh_copy
  planted=$1
  mkdir -p "$(dirname "$pkg/$1")"
  printf '\n%s\n' "$2" >>"$pkg/$1"
}

# Replaces the first occurrence of the literal text $2 in the file $1 with $3.
plant_replacing() {
  fresh_copy
  planted=$1
  local content
  content=$(cat "$pkg/$1")
  case $content in
    *"$2"*) ;;
    *)
      echo "setup: '$2' not found in $1" >&2
      exit 1
      ;;
  esac
  printf '%s\n' "${content%%"$2"*}$3${content#*"$2"}" >"$pkg/$1"
}

fail() {
  echo "FAIL $1: $2" >&2
  if [ -n "${3:-}" ]; then printf '%s\n' "$3" >&2; fi
  failures=$((failures + 1))
}

# The rules script must exit 1, and every line it prints must name the rule $2 and
# the planted file.
expect_violation() {
  local name=$1 rule=$2 out status=0 line
  out=$("$rules" "$pkg" 2>&1) || status=$?
  if [ "$status" -ne 1 ] || [ -z "$out" ]; then
    fail "$name" "exit $status, expected 1 with $rule" "$out"
    return
  fi
  while IFS= read -r line; do
    case $line in
      "$rule: $planted:"*) ;;
      *)
        fail "$name" "expected only '$rule: $planted:' lines" "$out"
        return
        ;;
    esac
  done <<<"$out"
  echo "ok   $name"
}

# `swift format lint` must reject the copy's Sources under the format rule $2.
expect_format_violation() {
  local name=$1 rule=$2 out status=0
  out=$(swift format lint --strict -r "$pkg/Sources" 2>&1) || status=$?
  if [ "$status" -eq 0 ]; then
    fail "$name" "accepted by swift format, expected $rule"
  elif ! grep -qF "[$rule]" <<<"$out"; then
    fail "$name" "rejected without $rule" "$out"
  else
    echo "ok   $name"
  fi
}

expect_pass() {
  local name=$1 out status=0
  out=$("$rules" "$pkg" 2>&1) || status=$?
  if [ "$status" -ne 0 ]; then
    fail "$name" "exit $status, expected 0" "$out"
    return
  fi
  out=$(swift format lint --strict -r "$pkg/Sources" 2>&1) || status=$?
  if [ "$status" -ne 0 ]; then
    fail "$name" "rejected by swift format" "$out"
    return
  fi
  echo "ok   $name"
}

# wrapping-arithmetic
plant "$src/Encoding.swift" 'func plantedAdd(_ a: UInt64, _ b: UInt64) -> UInt64 { a &+ b }'
expect_violation wrapping-add wrapping-arithmetic
plant "$src/Encoding.swift" 'func plantedSub(_ a: UInt64, _ b: UInt64) -> UInt64 { a &- b }'
expect_violation wrapping-sub wrapping-arithmetic
plant "$src/Encoding.swift" 'func plantedMul(_ a: UInt64, _ b: UInt64) -> UInt64 { a &* b }'
expect_violation wrapping-mul wrapping-arithmetic
plant "$src/Encoding.swift" 'func plantedCompound(_ a: inout UInt64) { a &+= 1 }'
expect_violation wrapping-compound wrapping-arithmetic
plant "$src/Encoding.swift" 'func plantedUnspaced(_ a: UInt64, _ b: UInt64) -> UInt64 { a&+b }'
expect_violation wrapping-unspaced wrapping-arithmetic
plant "$src/Encoding.swift" 'func plantedTruncate(_ a: UInt64) -> UInt32 { UInt32(truncatingIfNeeded: a) }'
expect_violation truncating-conversion wrapping-arithmetic
plant "$src/Encoding.swift" 'let plantedURL = "https://example.com"; let plantedSum: UInt8 = 1 &+ 2'
expect_violation wrapping-after-string-slashes wrapping-arithmetic
plant "Sources/Planted/Nested/Planted.swift" 'func plantedElsewhere(_ a: UInt64) -> UInt64 { a &+ 1 }'
expect_violation wrapping-in-new-directory wrapping-arithmetic

# byte-equality: every comparison must be an allow-listed expression in its file.
plant "$src/SequenceMAC.swift" 'func plantedEq(_ a: [UInt8], _ b: [UInt8]) -> Bool { a == b }'
expect_violation equality-bytes byte-equality
plant "$src/SequenceMAC.swift" 'func plantedNe(_ a: [UInt8], _ b: [UInt8]) -> Bool { a != b }'
expect_violation inequality-bytes byte-equality
plant "$src/SequenceMAC.swift" 'func plantedIdentity(_ a: AnyObject, _ b: AnyObject) -> Bool { a === b }'
expect_violation identity byte-equality
plant "$src/SequenceMAC.swift" 'func plantedElements(_ a: [UInt8], _ b: [UInt8]) -> Bool { a.elementsEqual(b) }'
expect_violation elements-equal byte-equality
plant "$src/SequenceMAC.swift" 'func plantedPrefix(_ a: [UInt8], _ b: [UInt8]) -> Bool { a.starts(with: b) }'
expect_violation starts-with byte-equality
plant "$src/SequenceMAC.swift" 'func plantedSpaced(_ a: [UInt8], _ b: [UInt8]) -> Bool { a.starts (with: b) }'
expect_violation starts-with-spaced byte-equality
plant "$src/SequenceMAC.swift" 'func plantedSplit(_ a: [UInt8], _ b: [UInt8]) -> Bool { a.starts(
  with: b) }'
expect_violation starts-with-split byte-equality
plant "$src/SequenceMAC.swift" 'func plantedMatch(_ a: [UInt8], _ b: [UInt8]) -> Bool { a ~= b }'
expect_violation pattern-match byte-equality
plant_replacing "$src/Encoding.swift" 'remainder == 0' 'remainder == 0 && bytes == bytes'
expect_violation equality-beside-allowed-text byte-equality
plant "$src/Encoding.swift" 'func plantedAgain(remainder: Int) -> Bool { remainder == 0 }'
expect_violation allowed-text-a-second-time byte-equality
plant "$src/SequenceMAC.swift" 'func plantedMoved(remainder: Int) -> Bool { remainder == 0 }'
expect_violation allowed-text-in-other-file byte-equality
plant_replacing "$src/Encoding.swift" 'remainder == 0' 'xremainder == 0'
expect_violation allowed-text-as-suffix byte-equality
plant_replacing "$src/Encoding.swift" 'remainder == 0' 'remainder == 0x10'
expect_violation allowed-text-as-prefix byte-equality
plant_replacing "$src/Encoding.swift" 'remainder == 0' 'self.remainder == 0'
expect_violation allowed-text-as-member byte-equality
plant_replacing "$src/Encoding.swift" 'remainder == 0' '$remainder == 0'
expect_violation allowed-text-after-dollar byte-equality

# Force unwraps, through swift-format.
plant "$src/Encoding.swift" 'func plantedFirst(_ a: [UInt8]) -> UInt8 { a.first! }'
expect_format_violation postfix-unwrap NeverForceUnwrap
plant "$src/Encoding.swift" 'func plantedCall(_ f: () -> Int?) -> Int { f()! }'
expect_format_violation call-result-unwrap NeverForceUnwrap
plant "$src/Encoding.swift" 'func plantedSubscript(_ a: [Int?]) -> Int { a[0]! }'
expect_format_violation subscript-unwrap NeverForceUnwrap
plant "$src/Encoding.swift" 'func plantedChain(_ a: [UInt8]?) -> Int { a!.count }'
expect_format_violation chained-unwrap NeverForceUnwrap
plant "$src/Encoding.swift" 'func plantedCast(_ x: Any) -> Int { x as! Int }'
expect_format_violation forced-cast NeverForceUnwrap
plant "$src/Encoding.swift" 'func plantedTry(_ f: () throws -> Int) -> Int { try! f() }'
expect_format_violation forced-try NeverUseForceTry
plant "$src/Encoding.swift" 'var plantedOptional: Int!'
expect_format_violation implicitly-unwrapped NeverUseImplicitlyUnwrappedOptionals
plant "$src/Encoding.swift" 'var plantedGenericOptional: [Int]!'
expect_format_violation implicitly-unwrapped-generic NeverUseImplicitlyUnwrappedOptionals
# The Sources configuration must keep the default rules too.
plant "$src/Encoding.swift" 'let plantedSemicolon = 0;'
expect_format_violation default-rules-kept DoNotUseSemicolons

# unsafe-api: only withUnsafeBytes, UnsafeRawBufferPointer and the `unsafe` marker.
plant "$src/Encoding.swift" 'func plantedMutable(_ p: UnsafeMutableRawBufferPointer) {}'
expect_violation mutable-pointer unsafe-api
plant "$src/Encoding.swift" 'func plantedTyped(_ p: UnsafeBufferPointer<UInt8>) {}'
expect_violation typed-pointer unsafe-api
plant "$src/Encoding.swift" 'func plantedRaw(_ p: UnsafeRawPointer) {}'
expect_violation raw-pointer unsafe-api
plant "$src/Encoding.swift" 'func plantedMutableBytes(_ a: inout [UInt8]) { a.withUnsafeMutableBytes { _ in } }'
expect_violation mutable-bytes unsafe-api
plant "$src/Encoding.swift" 'func plantedBitCast(_ x: Int) -> UInt { unsafe unsafeBitCast(x, to: UInt.self) }'
expect_violation bit-cast unsafe-api
plant "$src/Encoding.swift" 'func plantedBind(_ p: UnsafeRawBufferPointer) { _ = unsafe p.bindMemory(to: UInt8.self) }'
expect_violation bind-memory unsafe-api
plant "$src/Encoding.swift" 'func plantedAssume(_ p: UnsafeRawBufferPointer) { _ = unsafe p.baseAddress?.assumingMemoryBound(to: UInt8.self) }'
expect_violation assume-bound unsafe-api
plant "$src/Encoding.swift" 'func plantedRebound(_ p: UnsafeRawBufferPointer) { unsafe p.withMemoryRebound(to: UInt8.self) { _ in } }'
expect_violation memory-rebound unsafe-api
plant "$src/Encoding.swift" 'func plantedLoad(_ p: UnsafeRawBufferPointer) -> UInt64 { unsafe p.load(as: UInt64.self) }'
expect_violation load-as unsafe-api
plant "$src/Encoding.swift" 'func plantedUnaligned(_ p: UnsafeRawBufferPointer) -> UInt64 { unsafe p.loadUnaligned(as: UInt64.self) }'
expect_violation load-unaligned unsafe-api
plant "$src/Encoding.swift" 'func plantedOffset(_ p: UnsafeRawBufferPointer) -> UInt64 { unsafe p.load(fromByteOffset: 8, as: UInt64.self) }'
expect_violation load-from-offset unsafe-api
plant "$src/Encoding.swift" 'func plantedUnapplied(_ p: UnsafeRawBufferPointer) { _ = unsafe p.load }'
expect_violation load-unapplied unsafe-api
plant "$src/Encoding.swift" 'func plantedContiguous(_ a: [UInt8]) { _ = a.withContiguousStorageIfAvailable { _ in 0 } }'
expect_violation contiguous-storage unsafe-api
plant "$src/Encoding.swift" 'func plantedContiguousMutable(_ a: inout [UInt8]) { _ = a.withContiguousMutableStorageIfAvailable { _ in 0 } }'
expect_violation contiguous-mutable-storage unsafe-api
plant "$src/Encoding.swift" 'func plantedCString(_ s: String) { _ = s.withCString { _ in 0 } }'
expect_violation with-c-string unsafe-api
plant "$src/Encoding.swift" 'func plantedUTF8(_ s: inout String) { _ = s.withUTF8 { _ in 0 } }'
expect_violation with-utf8 unsafe-api
plant "$src/Encoding.swift" 'func plantedOpaque(_ p: OpaquePointer) {}'
expect_violation opaque-pointer unsafe-api
plant "$src/Encoding.swift" 'func plantedMutating(_ p: UnsafeRawBufferPointer) { _ = unsafe wrap(mutating: p) }'
expect_violation mutating-label unsafe-api
plant "$src/Encoding.swift" 'func plantedReference(_ o: AnyObject) { _ = Unmanaged.passUnretained(o) }'
expect_violation unmanaged unsafe-api
plant "$src/Encoding.swift" '@safe func plantedOptOut(_ p: UnsafeRawBufferPointer) {}'
expect_violation safe-attribute unsafe-api
plant "$src/Encoding.swift" '@unsafe func plantedAttribute() {}'
expect_violation unsafe-attribute unsafe-api
plant "$src/Encoding.swift" 'nonisolated(unsafe) var plantedGlobal = 0'
expect_violation nonisolated-unsafe unsafe-api
plant "$src/Encoding.swift" 'nonisolated( unsafe ) var plantedSpacedGlobal = 0'
expect_violation nonisolated-unsafe-spaced unsafe-api
plant "$src/Encoding.swift" 'final class PlantedBox: @unchecked Sendable {}'
expect_violation unchecked-sendable unsafe-api

# unscannable-syntax: constructs a line scan cannot see into are rejected outright.
plant "$src/Encoding.swift" '/* a block comment */'
expect_violation block-comment unscannable-syntax
plant "$src/Encoding.swift" 'let plantedText = """
  text
  """'
expect_violation multiline-string unscannable-syntax
plant "$src/Encoding.swift" 'let plantedRaw = #"raw"#'
expect_violation raw-string unscannable-syntax
plant "$src/Encoding.swift" 'let plantedRegex = #/a+/#'
expect_violation regex-literal unscannable-syntax
plant "$src/Encoding.swift" "// a comment"$'\r'"let plantedAfterReturn: UInt8 = 1 &+ 2"
expect_violation bare-carriage-return unscannable-syntax
fresh_copy
planted="$src/Encoding.swift"
printf 'let plantedNul = 0\0 + 1\n' >>"$pkg/$planted"
expect_violation nul-byte unscannable-syntax
plant Package.swift '/* .package(url: "https://example.com/x.git", from: "1.0.0") */'
expect_violation manifest-block-comment unscannable-syntax

# Root manifest.
plant_replacing Package.swift \
  '.package(url: "https://github.com/apple/swift-crypto.git", "5.1.0"..<"6.0.0")' \
  '.package(url: "https://github.com/apple/swift-crypto.git", "5.1.0"..<"6.0.0"),
    .package(url: "https://github.com/apple/swift-log.git", from: "1.0.0")'
expect_violation second-dependency manifest-dependency
plant_replacing Package.swift \
  '.package(url: "https://github.com/apple/swift-crypto.git", "5.1.0"..<"6.0.0")' ''
expect_violation no-dependency manifest-dependency
plant_replacing Package.swift 'apple/swift-crypto.git' 'example/swift-crypto.git'
expect_violation replaced-dependency manifest-dependency
plant_replacing Package.swift \
  '.package(url: "https://github.com/apple/swift-crypto.git", "5.1.0"..<"6.0.0")' \
  '.package(url: "https://github.com/apple/swift-crypto.git", "5.1.0"..<"6.0.0"),
    .package (path: "../other")'
expect_violation spaced-path-dependency manifest-dependency
plant_replacing Package.swift \
  '.package(url: "https://github.com/apple/swift-crypto.git", "5.1.0"..<"6.0.0")' \
  '.package(url: "https://github.com/apple/swift-crypto.git", "5.1.0"..<"6.0.0"), .package(path: "../other")'
expect_violation two-dependencies-one-line manifest-dependency
plant_replacing Package.swift \
  '.package(url: "https://github.com/apple/swift-crypto.git", "5.1.0"..<"6.0.0")' \
  '.package(url: "https://github.com/apple/swift-crypto.git", "5.1.0"..<"6.0.0"),
    .package(url: "https://github.com/apple/swift-crypto.git", "5.1.0"..<"6.0.0")'
expect_violation duplicate-dependency manifest-dependency
plant Package.swift 'let plantedCapability = Target.PluginCapability.buildTool()'
expect_violation plugin-capitalized manifest-plugin
plant_replacing Package.swift \
  '.package(url: "https://github.com/apple/swift-crypto.git", "5.1.0"..<"6.0.0")' \
  '.package(path: "../other"),  // "https://github.com/apple/swift-crypto.git",'
expect_violation url-in-trailing-comment manifest-dependency
plant Package.swift 'let plantedAlias = package'
expect_violation package-alias manifest-mutation
plant Package.swift 'let `package` = 1'
expect_violation package-backticks manifest-mutation
plant_replacing Package.swift '.strictMemorySafety(),' '.strictMemorySafety(),
        .unsafeFlags(["-Ounchecked"]),'
expect_violation unsafe-flags unsafe-api
plant_replacing Package.swift '.testTarget(' '.plugin(name: "Planted", capability: .buildTool()),
    .testTarget('
expect_violation plugin-target manifest-plugin
plant Package.swift 'package.targets[0].swiftSettings = []'
expect_violation settings-reassigned manifest-mutation
plant Package.swift 'let plantedPackage = Package(name: "planted")'
expect_violation second-package-value manifest-mutation
plant Package.swift 'let plantedInit = Package.init(name: "planted")'
expect_violation second-package-init manifest-mutation
plant Package.swift 'let plantedBinary = Target.binaryTarget(name: "Planted", path: "Planted.xcframework")'
expect_violation binary-target manifest-dependency
plant Package.swift 'let plantedSystem = Target.systemLibrary(name: "CPlanted")'
expect_violation system-library manifest-dependency
plant_replacing Package.swift '.strictMemorySafety(),' ''
expect_violation strict-safety-removed manifest-strict-safety
plant_replacing Package.swift '.strictMemorySafety(),' '// .strictMemorySafety(),'
expect_violation strict-safety-commented manifest-strict-safety
plant_replacing Package.swift '.strictMemorySafety(),' '.strictMemorySafety(.when(platforms: [.linux])),'
expect_violation strict-safety-conditional manifest-strict-safety
plant_replacing Package.swift '"StrictMemorySafety", as: .error' '"StrictMemorySafety", as: .warning'
expect_violation strict-safety-downgraded manifest-strict-safety

# Look-alikes that must pass.
plant "$src/Encoding.swift" '// a &+ b, x!, UnsafeMutablePointer, a == b, """, /* and #"
/// Doc text that says unsafe, try! and @safe.'
expect_pass comments-are-ignored
plant "$src/Encoding.swift" 'func plantedInout(_ x: inout Int) {}
func plantedCaller() {
  var v = 0
  plantedInout(&v)
}'
expect_pass inout-ampersand
plant "$src/Encoding.swift" 'func plantedNot(_ b: Bool) -> Bool { !b }'
expect_pass prefix-not

# Bad usage and a scan that cannot read a file exit 2.
status=0
"$rules" "$work/missing" >/dev/null 2>&1 || status=$?
if [ "$status" -ne 2 ]; then fail missing-root "exit $status, expected 2"; else echo "ok   missing-root"; fi
status=0
"$rules" "$pkg" "$pkg" >/dev/null 2>&1 || status=$?
if [ "$status" -ne 2 ]; then fail extra-argument "exit $status, expected 2"; else echo "ok   extra-argument"; fi
fresh_copy
ln -s missing.swift "$pkg/$src/Dangling.swift"
status=0
"$rules" "$pkg" >/dev/null 2>&1 || status=$?
if [ "$status" -ne 2 ]; then fail unreadable-file "exit $status, expected 2"; else echo "ok   unreadable-file"; fi

if [ "$failures" -ne 0 ]; then
  echo "$failures source-rules check(s) failed" >&2
  exit 1
fi
