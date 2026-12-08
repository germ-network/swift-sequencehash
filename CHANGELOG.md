# Changelog

## 0.1.0 - 2026-12-08

First release. While the version is 0.x, the API may still change.

- `SequenceHash` and `SequenceMAC` over SHA-256, implementing [C2SP SequenceHash v1.0.0](https://github.com/C2SP/C2SP/blob/3bc97b2329fee167f7ff39efbbbc316c84876105/sequencehash.md). Both have a one-shot API (`hash`, `authenticationCode`) and an incremental one (`init`, `appendItem`, `finalize`), and both require a customization string.
- `SequenceMAC` rejects keys shorter than 32 bytes with `SequenceMACError.keyTooShort`, and adds `isValidAuthenticationCode(_:)`.
- Tests match 640 CCTV SHA-256 vectors, check that 128 more are rejected, and match 47 known answers at length and count boundaries.
- DocC documentation, including a conformance statement that lists every limit, deviation and piece of evidence.
- Requires Swift 6.2 or later and swift-crypto 5.1 or a later 5.x release. Minimum platforms: macOS 10.15, iOS 13.2, watchOS 6.1, tvOS 13.2, Mac Catalyst 13.2.
