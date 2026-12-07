import Crypto

#if canImport(FoundationEssentials)
  import FoundationEssentials
#else
  import Foundation
#endif

// Spec values are bounded by UInt64 here, which the spec permits ("Implementations MAY
// impose upper bounds smaller than (2^128) - 1"); the 16-byte width is kept.

/// The spec's named operations; each comment gives the spec's name.
enum SequenceHashSpec {
  /// `EncodeMSBF`: 16 bytes, most significant first, zero-padded on the left.
  static func encodeMSBF(_ value: UInt64) -> [UInt8] {
    fatalError("not implemented")
  }

  /// `EncodeLSBF`: 16 bytes, least significant first, zero-padded on the right.
  static func encodeLSBF(_ value: UInt64) -> [UInt8] {
    fatalError("not implemented")
  }

  /// `Pad`: zero-pads on the right to the smallest positive multiple of `blockSize`;
  /// the empty string pads to one full block. Used for public data only (headers); key
  /// material goes through `derive(_:tweak:using:into:)`.
  static func pad(_ bytes: [UInt8], toMultipleOf blockSize: Int) -> [UInt8] {
    fatalError("not implemented")
  }

  /// `Derive`: writes `input` (or `H(input)` if longer than a block), zero-padded to one
  /// block, into `block`, then XORs its first byte with `tweak`.
  ///
  /// Writes into a caller-owned buffer so key-derived blocks never live in an `Array` that
  /// cannot be zeroized. `block.count` must equal `H.blockByteCount`.
  static func derive<H: HashFunction>(
    _ input: UnsafeRawBufferPointer,
    tweak: UInt8,
    using _: H.Type,
    into block: UnsafeMutableRawBufferPointer
  ) {
    fatalError("not implemented")
  }

  /// `HeaderI(b, F, K)`.
  static func innerHeader(
    blockSize: Int,
    function: FunctionIndicator,
    keyLength: UInt64
  ) -> [UInt8] {
    fatalError("not implemented")
  }

  /// `HeaderO(b, F, S, K)`; field order is `F`, `len(S)`, `len(K)`.
  static func outerHeader(
    blockSize: Int,
    function: FunctionIndicator,
    customizationLength: UInt64,
    keyLength: UInt64
  ) -> [UInt8] {
    fatalError("not implemented")
  }
}
