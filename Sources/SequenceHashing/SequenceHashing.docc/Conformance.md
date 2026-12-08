# Conformance

What this package implements of C2SP SequenceHash v1.0.0, and the evidence for it.

## Spec and vectors

This package implements [C2SP SequenceHash v1.0.0](https://github.com/C2SP/C2SP/blob/3bc97b2329fee167f7ff39efbbbc316c84876105/sequencehash.md) at commit `3bc97b2329fee167f7ff39efbbbc316c84876105`, and checks itself against the [CCTV SequenceHash vectors](https://github.com/C2SP/CCTV/tree/50a8ecf2a220f4c8bdc4f085789b8e85c26829e7/sequencehash) at commit `50a8ecf2a220f4c8bdc4f085789b8e85c26829e7`. The spec has no section numbers, so quotes below name the section heading they come from.

## Supported and excluded hashes

The only supported hash function is SHA-256, with block size and output length `(b, L) = (64, 32)`. The spec ("Hash function support") permits excluding hashes: "Implementations MAY reject hash functions with known security issues or short outputs. Implementations that do so MUST document excluded hash functions (either by hash function name or by criteria used for rejection)."

This package excludes every hash function other than SHA-256. By name and criterion:

- SHA-1: known weaknesses.
- Any hash with an output shorter than 32 bytes (the spec's "short hash", `L < 32`): prohibited.
- SHA-512, SHA-512/256 and SHA-3: not supported by this release.
- BLAKE2: swift-crypto has no BLAKE2.

The exclusion is enforced by ``SequenceHashFunction``, which other modules cannot conform to without unsafe code or a `@testable` import of a debug build. It is a compile-time seal, not a runtime check.

The spec ("SequenceMAC") states: "Implementations MAY prohibit short hashes." This package does. The spec's short-hash SHOULDs (emit warnings, document the risks) do not arise, because a short hash cannot be selected.

## Input length limits

The spec ("`Encode`") states: "Implementation documentation MUST document input length limits." These are the limits. The spec ("EncodeMSBF" and "EncodeLSBF") permits them: "Implementations MAY impose upper bounds smaller than (2^128) - 1."

| Input | Limit | Notes |
|---|---|---|
| Encoded values: lengths and the item count | at most `UInt64.max` | Encodings are 16 bytes with the high 8 bytes zero. |
| Items in one hash or MAC | at most `UInt64.max` (2^64 - 1) | Appending past it traps. |
| One item | at most `Int.max` bytes: 2^63 - 1 on 64-bit platforms, 2^31 - 1 on 32-bit ones | Exceeding it traps. |
| Customization | at most `Int.max` bytes: 2^63 - 1 on 64-bit platforms, 2^31 - 1 on 32-bit ones | |
| Key | at most ⌊`Int.max` / 8⌋ bytes: 2^60 - 1 on 64-bit platforms, 2^28 - 1 on 32-bit ones | The key's bit count is an `Int` in swift-crypto (assumed the same in CryptoKit); a longer key traps in `bitCount`. |
| Total input | not tracked | The spec ("Input lengths") allows this: "Implementations MAY track aggregated input lengths". SHA-256 itself limits its input to 2^61 - 1 bytes (spec "Input lengths" table). The inner hash absorbs 128 bytes, plus each item and 16 bytes per item. |

Because encoded values are bounded by `UInt64`, the spec's `EncodeMSBF` and `EncodeLSBF` examples of 170141183460469231731687303715884105728 and 82056233853955569762636142348112307994 cannot be expressed, and neither can the two error cases of each encoder (`-1` and 340282366920938463463374607431768211456). Within the limits, the output equals that of an implementation using the full 128-bit range.

The full test suite builds and runs on a 32-bit target (wasm32, a 4-byte `Int`) in CI. No platform width is silently assumed.

## Deviations from SHOULD guidance

The spec ("Notation and terms") states that "implementers are strongly encouraged to clearly document such deviations from SHOULD/SHOULD NOT guidance". The only SHOULD this package does not fully meet is zeroization. The spec ("SequenceMAC") states: "Implementations SHOULD zeroize `K`, `K_I`, and `K_O` when no longer needed for computations."

This package zeroizes nothing itself. What it does and does not keep:

- `K` is never copied: it stays in the caller's `SymmetricKey`. `K_I` and `K_O` are fed to the hasher in pieces and never assembled into a block.
- A ``SequenceMAC`` holds two hasher states derived from the key. They, and every copy of the value, are key-equivalent. For a key longer than the hash's block size (64 bytes for SHA-256), the spec ("Derive") states "Inputs that are longer than the block size of the underlying hash are hashed", and the hasher that computes that digest is held briefly during `init`.
- Off Apple platforms, swift-crypto wipes hasher states and `SymmetricKey` storage when they are released (swift-crypto 5.2.0: `DigestContext` in `Digest_boring.swift`, and `SecureBytes`). On Apple platforms these are CryptoKit's, which is closed source, so whether it wipes them is unknown.
- Nobody wipes the tweaked first byte of `K_I` and of `K_O`, which passes through a local variable, or, for a key longer than 64 bytes, the `H(K)` digest value.

The MAC key type is swift-crypto's `SymmetricKey`. The package has no other secret-storage dependency. A 32-byte key avoids the over-64-byte case.

## Additions and choices beyond the spec

- ``SequenceMAC/isValidAuthenticationCode(_:)`` is this package's addition. It rejects any code that is not exactly 32 bytes, then compares with the hash's `Digest ==` (swift-crypto's off Apple platforms, CryptoKit's on Apple platforms).
- A customization is required: the API has no default. An empty customization is accepted and is the spec's default: "Customization strings are optional: if not specified by a user, the empty string is used." ("Customization strings")
- The spec ("SequenceMAC keys and hash function selection") permits warnings when the key length differs from the hash's output length: "Implementations MAY emit warnings when `len(K) != L`." This package emits none.

## Security properties and limits

- Constant time covers the tag comparison only, and this package implements none of its own: it is the hash's `Digest ==`. At swift-crypto 5.2.0, off Apple platforms, that is a Swift loop that XORs every byte pair and tests the accumulated result. On Apple platforms it is CryptoKit's, which is closed source. In both cases constant time is the dependency's property and is not verified here.
- No other operation is claimed to be constant time. The key's length is not hidden.
- Keys shorter than 32 bytes are rejected, as the spec ("SequenceMAC") requires: "Implementations MUST reject `K` if `len(K) < 32`; initialization of SequenceMAC MUST fail." See ``SequenceMACError/keyTooShort``.

## Not implemented

- Hashes other than SHA-256, including BLAKE2 (see above).
- Extendable-output functions. The spec ("Function indicators") mentions XOF only as a possible future addition ("say, a future version adds XOF support"); v1.0.0 does not define it. The package uses only the two function indicators the spec allows: "Function indicators other than `F_SEQHSH` and `F_SEQMAC` MUST NOT be used."
- Reusing the inner hash across customizations. The spec ("Multiple customization strings") notes that "the inner hash value can be reused each time"; each hash or MAC here hashes its items again.
- Streaming within one item. An item must be complete when it is appended, although it can be a non-contiguous `DataProtocol` value. The spec ("Standard streaming APIs") offers guidance: "implementers should consider expected usage patterns and provide clear documentation." See <doc:Usage>.

## Evidence

Sources of evidence besides this package's own tests are three other implementations: a reference model written from the spec in this repository (`Scripts/reference-model/`), and the pinned Python and Go implementations ([sequencehash-py](https://github.com/trailofbits/sequencehash-py) at `e64f2026bc9698c5ec032101f2ff4e54ec3f7cec` and [sequencehash-go](https://github.com/trailofbits/sequencehash-go) at `c288092019acd53ad083d9a8865d76e1c6e27a58`). The model is this repository's own, not a third party's. The peers are cross-checks, not authority: no result here rests on a peer behavior the spec does not mandate.

SHA-256 is the only hash with evidence.

- **CCTV vectors:** `hash/vectors_sha256.json` has 384 vectors, all matched: each checks the final output, the inner hash, the inner header and the outer header. `mac/vectors_sha256.json` has 384 vectors: 256 are matched the same way, and 128 flagged `must_fail` are rejected with ``SequenceMACError/keyTooShort`` both at `init` and in the one-shot ``SequenceMAC/authenticationCode(for:using:customization:)``. Vectors flagged `may_warn` are matched, not skipped. That is 640 vectors matched and 128 expected rejections.
- **CCTV files not run:** 11 of the 13 files. `hash/vectors_sha1.json`, `hash/vectors_sha512.json`, `hash/vectors_sha3_256.json`, `hash/vectors_sha3_512.json`, `mac/vectors_sha512.json`, `mac/vectors_sha3_256.json` and `mac/vectors_sha3_512.json` are outside the supported hash set. `hash/vectors_blake2b.json`, `hash/vectors_blake2s.json`, `mac/vectors_blake2b.json` and `mac/vectors_blake2s.json` are not run because swift-crypto has no BLAKE2.
- **Boundary known answers:** 47 cases at length and count boundaries (item lengths, item counts, customization lengths, key lengths, and cross products). 44 are expected outputs (18 hash, 26 MAC) and 3 are expected key rejections (keys of 0, 1 and 31 bytes). The three implementations above agree on every case, and this package matches all 47.
- **Differential testing:** CI compares four voters (those three implementations and this package) on 100,000 random cases per run.
- **Encoders:** known answers for 255, 256, 2^32 and `UInt64.max` through both encoders. For the two spec examples at or above 2^64, the tests check the example's low 8 bytes instead, derived from the example and labelled as such.
- **Spec worked examples:** the SequenceHash and SequenceMAC worked examples are checked, with every intermediate value.
- **Pre-image structure:** the tests that check what each hasher absorbs derive their expected bytes from the engine's own spec model, so they check assembly only. The pieces are checked against the spec's examples and vectors elsewhere.

## Status and reporting

The package stays at 0.x until an external cryptographer has reviewed it, and it is not independently audited. Report suspected vulnerabilities through the repository's [private vulnerability reporting](https://github.com/germ-network/swift-sequencehash/security/advisories/new), as [SECURITY.md](https://github.com/germ-network/swift-sequencehash/blob/main/SECURITY.md) describes.
