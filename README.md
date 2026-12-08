# swift-sequencehash

A Swift implementation of [SequenceHash](https://github.com/C2SP/C2SP/blob/3bc97b2329fee167f7ff39efbbbc316c84876105/sequencehash.md),
an unambiguous hash of a sequence of byte strings, and its keyed variant SequenceMAC.

This provides a safe way to hash items without risk of item boundary collision:
`["ab"]`, `["a", "b"]`, `[]` and `[""]` all produce different digests.
This API also requires a customization string for domain separation.

## Status

Version 0.x: the API may still change. Only SequenceHash and SequenceMAC over SHA-256 are supported.

No release is tagged yet.

Specification pins:

- Spec: `C2SP/C2SP` `sequencehash.md` @ `3bc97b2329fee167f7ff39efbbbc316c84876105` (v1.0.0)
- Test vectors: `C2SP/CCTV` @ `50a8ecf2a220f4c8bdc4f085789b8e85c26829e7`

The suite runs CCTV's `sequencehash/hash/vectors_sha256.json` and `sequencehash/mac/vectors_sha256.json`. It does not run the SHA-1, SHA-512, SHA3-256 and SHA3-512 files (`hash/vectors_sha1.json`, `hash/vectors_sha512.json`, `hash/vectors_sha3_256.json`, `hash/vectors_sha3_512.json`, `mac/vectors_sha512.json`, `mac/vectors_sha3_256.json`, `mac/vectors_sha3_512.json`), which are outside the supported hash set, or the BLAKE2b and BLAKE2s files (`hash/vectors_blake2b.json`, `hash/vectors_blake2s.json`, `mac/vectors_blake2b.json`, `mac/vectors_blake2s.json`), because swift-crypto has no BLAKE2.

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

## Hash Support

This package currently only wraps swift-crypto's `SHA-256`. To permit future adoption of other swift-crypto `HashFunction` conformers such
as SHA-3, `SequenceHash` and `SequenceMAC` are generic over `SequenceHashFunction`.

`SequenceHashFunction` and `SequenceHashSupport` are public only because Swift
requires them to be. It's not intended for an adopter to create the
`SequenceHashSupport` that an outside conformer needs.

## Input limits

Lengths and the item count are encoded in the spec's 16-byte `EncodeMSBF`/`EncodeLSBF` fields.
The spec is defined for 128 bit width but permits smaller upper bounds.
- Our implementation is bounded at 64-bit.
- An item, the customization and a SequenceMAC key are each at most `Int.max` bytes: 2^63 - 1 on 64-bit platforms, 2^31 - 1 on 32-bit ones such as watchOS on `arm64_32`.
- A hash or MAC takes at most 2^64 - 1 items; appending past that traps.
- SHA-256 limits its total input to 2^61 - 1 bytes (spec "Input lengths" table). This package does not track the total, which the spec allows.

The spec's encoder examples at or above 2^64, and its error examples for -1 and 2^128, can't be expressed at this width. The tests check the low 8 bytes of the two wide examples instead.

## Key material

The spec ("SequenceMAC") states: "Implementations SHOULD zeroize `K`, `K_I`, and `K_O` when no longer needed for computations."
The key stays in your `SymmetricKey`, which swift-crypto (CryptoKit on Apple platforms) wipes on release, and `K_I` and `K_O` go straight into the hasher without being copied into a block. The hasher states which a `SequenceMAC` holds, and copies of it, are key-equivalent and are not zeroized. Deviations: the first byte of `K_I` and of `K_O` passes through a local variable, which is not zeroized. And for a key longer than the hash's block size (64 bytes for SHA-256), the spec ("Derive") states "Inputs that are longer than the block size of the underlying hash are hashed", and that digest, and the hasher that computes it, are held briefly and not zeroized. A 32-byte key, as in the example above, avoids the second.

## License

MIT. See [LICENSE](LICENSE).
