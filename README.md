# swift-sequencehash

A Swift implementation of [SequenceHash](https://github.com/C2SP/C2SP/blob/3bc97b2329fee167f7ff39efbbbc316c84876105/sequencehash.md), an unambiguous hash of a sequence of byte strings, and its keyed variant SequenceMAC. Item boundaries are part of the hashed input, so `["ab"]`, `["a", "b"]`, `[]` and `[""]` all produce different digests, and this API requires a customization string for domain separation.

## Status

Version 0.x: the API may still change, and the package has **not been independently audited**. Only SequenceHash and SequenceMAC over SHA-256 are supported.

Specification pins:

- Spec: `C2SP/C2SP` `sequencehash.md` @ `3bc97b2329fee167f7ff39efbbbc316c84876105` (v1.0.0)
- Test vectors: `C2SP/CCTV` @ `50a8ecf2a220f4c8bdc4f085789b8e85c26829e7`

## Installation

Add the package and the `SequenceHashing` product to your manifest:

```swift
dependencies: [
  .package(url: "https://github.com/germ-network/swift-sequencehash.git", from: "0.1.0")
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

`SHA256` comes from [swift-crypto](https://github.com/apple/swift-crypto) (CryptoKit on Apple platforms), so your target depends on swift-crypto directly on Linux. This package requires swift-crypto 5.x.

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

`SequenceHash` and `SequenceMAC` are generic over `SequenceHashFunction`, a protocol that outside code cannot conform to, so only the SHA-256 conformance in this package can be used. The seal is enforced by the compiler only. Unsafe code, or a `@testable import` of a debug build, can bypass it; do not rely on it as a runtime guarantee.

## License

MIT. See [LICENSE](LICENSE).
