# swift-sequencehash

A Swift implementation of [SequenceHash](https://github.com/C2SP/C2SP/blob/3bc97b2329fee167f7ff39efbbbc316c84876105/sequencehash.md), an unambiguous hash of a sequence of byte strings, and its keyed variant SequenceMAC. Item boundaries are part of the hashed input, so `["ab"]`, `["a", "b"]`, `[]` and `[""]` all produce different digests, and this API requires a customization string for domain separation.

## Status

Version 0.x: the API may still change, and the package has **not been independently audited**. Only SequenceHash and SequenceMAC over SHA-256 are supported.

No release is tagged yet.

Specification pins:

- Spec: `C2SP/C2SP` `sequencehash.md` @ `3bc97b2329fee167f7ff39efbbbc316c84876105` (v1.0.0)
- Test vectors: `C2SP/CCTV` @ `50a8ecf2a220f4c8bdc4f085789b8e85c26829e7`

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

Give each distinct use its own customization string. The API has no default; pass an empty one explicitly if you mean it.

## The supported hash set is sealed at compile time only

`SequenceHash` and `SequenceMAC` are generic over `SequenceHashFunction`, a protocol that outside code cannot usefully conform to: a conformance needs a support value only this package can create, and a faked one traps when a hash or MAC is created. Only the SHA-256 conformance in this package can be used. The seal is enforced by the compiler only. Unsafe code, or a `@testable import` of a debug build, can bypass it; do not rely on it as a runtime guarantee.

## Input limits

Lengths and the item count are encoded in the spec's 16-byte `EncodeMSBF`/`EncodeLSBF` fields, but this package accepts only values that fit in 64 bits. The spec permits this: "EncodeMSBF" and "EncodeLSBF" each state "Implementations MAY impose upper bounds smaller than (2^128) - 1", and "Encode" states "Implementations MAY limit bytestrings to lengths below (2^128) - 1". The upper 8 bytes of every field are therefore zero, and for any input within these limits the output is byte-for-byte what an implementation using the full 128-bit range produces.

- An item, the customization and a SequenceMAC key are each at most `Int.max` bytes: 2^63 - 1 on 64-bit platforms, 2^31 - 1 on 32-bit ones such as watchOS on `arm64_32`.
- A hash or MAC takes at most 2^64 - 1 items; appending past that traps.
- SHA-256 limits its total input to 2^61 - 1 bytes (spec "Input lengths" table). This package does not track the total, which the spec allows ("Implementations MAY track aggregated input lengths").

The spec's encoder examples at or above 2^64, and its error examples for -1 and 2^128, can't be expressed at this width. The tests check the low 8 bytes of the two wide examples instead.

## Key material

The spec ("SequenceMAC") states: "Implementations SHOULD zeroize `K`, `K_I`, and `K_O` when no longer needed for computations." The key stays in your `SymmetricKey`, which swift-crypto (CryptoKit on Apple platforms) wipes on release, and `K_I` and `K_O` go straight into the hasher without being copied into a block. The hasher states a `SequenceMAC` holds, and copies of it, are key-equivalent and are not zeroized. Deviation: for a key longer than the hash's block size (64 bytes for SHA-256), the spec ("Derive") states "Inputs that are longer than the block size of the underlying hash are hashed", and that digest, and the hasher that computes it, are held briefly and not zeroized. A 32-byte key, as in the example above, avoids this.

## License

MIT. See [LICENSE](LICENSE).
