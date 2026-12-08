# swift-sequencehash

A Swift implementation of [SequenceHash](https://github.com/C2SP/C2SP/blob/3bc97b2329fee167f7ff39efbbbc316c84876105/sequencehash.md),
an unambiguous hash of a sequence of byte strings, and its keyed variant SequenceMAC.

This provides a safe way to hash items without risk of item boundary collision:
`["ab"]`, `["a", "b"]`, `[]` and `[""]` all produce different digests.
This API also requires a customization string for domain separation.

## Status

Version 0.x: the API may still change, and it stays 0.x until an external cryptographer has reviewed it. The package is not independently audited. Only SequenceHash and SequenceMAC over SHA-256 are supported.

No release is tagged yet.

Specification pins:

- Spec: `C2SP/C2SP` `sequencehash.md` @ `3bc97b2329fee167f7ff39efbbbc316c84876105` (v1.0.0)
- Test vectors: `C2SP/CCTV` @ `50a8ecf2a220f4c8bdc4f085789b8e85c26829e7`

The suite matches 640 CCTV SHA-256 vectors and checks that 128 more are rejected as the spec requires. It does not run the other 11 CCTV files (other hashes, and BLAKE2). It also matches 47 known answers at length and count boundaries, on which three other implementations agree. [Conformance](Sources/SequenceHashing/SequenceHashing.docc/Conformance.md) lists every limit and deviation from the spec, and the evidence; [Usage](Sources/SequenceHashing/SequenceHashing.docc/Usage.md) says how to build an unambiguous input.

## Installation

Once 0.1.0 is tagged, add the package, swift-crypto and the `SequenceHashing` product to your manifest:

```swift
dependencies: [
  .package(url: "https://github.com/germ-network/swift-sequencehash.git", from: "0.1.0"),
  .package(url: "https://github.com/apple/swift-crypto.git", from: "5.0.0"),
],
targets: [
  .target(
    name: "YourTarget",
    dependencies: [
      .product(name: "SequenceHashing", package: "swift-sequencehash"),
      .product(name: "Crypto", package: "swift-crypto"),
    ]
  )
]
```

`SHA256` comes from [swift-crypto](https://github.com/apple/swift-crypto) (CryptoKit on Apple platforms), so your target depends on swift-crypto directly. This package requires swift-crypto 5.x.

Minimum platforms: macOS 10.15, iOS 13.2, watchOS 6.1, tvOS 13.2, Mac Catalyst 13.2. Swift 6.2 or later.

## Usage

```swift
import Crypto  // SHA256: swift-crypto, or CryptoKit on Apple platforms
import Foundation
import SequenceHashing

let context = Data("com.example.receipt.v1".utf8)

// One shot
let digest = SequenceHash<SHA256>.hash([header, body], customization: context)

// Incremental
var hash = SequenceHash<SHA256>(customization: context)
hash.appendItem(header)
hash.appendItem(body)
let sameDigest = hash.finalize()

// Keyed: the key must be at least 32 bytes
let key = SymmetricKey(size: .bits256)
var mac = try SequenceMAC<SHA256>(key: key, customization: context)
mac.appendItem(header)
mac.appendItem(body)
let code = mac.finalize()
// Receiver: rebuild `mac` over the received items, then verify.
if !mac.isValidAuthenticationCode(received) { /* reject */ }
```

Give each distinct use its own customization string; the API has no default.

- One `appendItem` call is one item; calls do not concatenate.
- Optional fields need a fixed position and an explicit presence marker.
- Pass keys only through `SequenceMAC`, never as an item or customization of `SequenceHash`.

See [Usage](Sources/SequenceHashing/SequenceHashing.docc/Usage.md) for the reasoning.

## Hash Support

Only SHA-256 is supported; every other hash function is excluded, as [Conformance](Sources/SequenceHashing/SequenceHashing.docc/Conformance.md) lists. `SequenceHashFunction` and `SequenceHashSupport` are public only because Swift requires them to be; an adopter cannot create the `SequenceHashSupport` that an outside conformer needs without unsafe code or a `@testable` import of a debug build.

## Input limits

Lengths and the item count are encoded in the spec's 16-byte `EncodeMSBF`/`EncodeLSBF` fields. The spec is defined for 128-bit width but permits smaller upper bounds; this package's limits are:

| Input | Limit | Notes |
|---|---|---|
| Encoded values: lengths and the item count | at most `UInt64.max` | Encodings are 16 bytes with the high 8 bytes zero. |
| Items in one hash or MAC | at most `UInt64.max` (2^64 - 1) | Appending past it traps. |
| One item | at most `Int.max` bytes: 2^63 - 1 on 64-bit platforms, 2^31 - 1 on 32-bit ones | Exceeding it traps. |
| Customization | at most `Int.max` bytes: 2^63 - 1 on 64-bit platforms, 2^31 - 1 on 32-bit ones | |
| Key | at most ⌊`Int.max` / 8⌋ bytes: 2^60 - 1 on 64-bit platforms, 2^28 - 1 on 32-bit ones | The key's bit count is an `Int` in swift-crypto (assumed the same in CryptoKit); a longer key traps in `bitCount`. |
| Total input | not tracked | The spec ("Input lengths") allows this: "Implementations MAY track aggregated input lengths". SHA-256 itself limits its input to 2^61 - 1 bytes (spec "Input lengths" table). The inner hash absorbs 128 bytes, plus each item and 16 bytes per item. |

## Key material

This package zeroizes no key material itself; what the underlying libraries wipe depends on the platform. [Conformance](Sources/SequenceHashing/SequenceHashing.docc/Conformance.md) states what is and is not zeroized.

## License

MIT. See [LICENSE](LICENSE).
