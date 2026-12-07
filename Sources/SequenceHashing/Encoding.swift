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
    [UInt8](repeating: 0, count: 8) + withUnsafeBytes(of: value.bigEndian) { Array($0) }
  }

  /// `EncodeLSBF`: 16 bytes, least significant first, zero-padded on the right.
  static func encodeLSBF(_ value: UInt64) -> [UInt8] {
    withUnsafeBytes(of: value.littleEndian) { Array($0) } + [UInt8](repeating: 0, count: 8)
  }

  /// `Pad`: zero-pads on the right to the smallest positive multiple of `blockSize`;
  /// the empty string pads to one full block. Used for public data only (headers); key
  /// material goes through `absorbDerivedBlock(from:tweak:into:)`.
  static func pad(_ bytes: [UInt8], toMultipleOf blockSize: Int) -> [UInt8] {
    precondition(blockSize > 0, "blockSize must be positive")
    let remainder = bytes.count % blockSize
    if !bytes.isEmpty && remainder == 0 {
      return bytes
    }
    return bytes + [UInt8](repeating: 0, count: blockSize - remainder)
  }

  /// `Derive`: absorbs `Derive(input, H, tweak)`, exactly one block, into `hasher`.
  ///
  /// The block is absorbed in pieces (the tweaked first byte, the rest of `input` or of
  /// `H(input)`, then the zero padding) so no block-sized copy of `input` is made; wiping
  /// the hasher's own buffer is left to the Crypto implementation. For an input longer
  /// than a block, the `H(input)` digest and the hasher that computes it are held briefly
  /// and not zeroized. An empty input still absorbs the tweak byte, and a block-length
  /// input gets no padding.
  static func absorbDerivedBlock<H: HashFunction>(
    from input: UnsafeRawBufferPointer,
    tweak: UInt8,
    into hasher: inout H
  ) {
    let blockByteCount = H.blockByteCount
    precondition(H.Digest.byteCount <= blockByteCount, "digest exceeds block size")

    func absorb(_ source: UnsafeRawBufferPointer) {
      let tweakedFirst = (source.first ?? 0) ^ tweak
      withUnsafeBytes(of: tweakedFirst) { hasher.update(bufferPointer: $0) }
      if source.count > 1 {
        hasher.update(bufferPointer: UnsafeRawBufferPointer(rebasing: source.dropFirst()))
      }
      let zeroCount = blockByteCount - max(source.count, 1)
      if zeroCount > 0 {
        hasher.update(data: [UInt8](repeating: 0, count: zeroCount))
      }
    }

    if input.count <= blockByteCount {
      absorb(input)
    } else {
      var digestHasher = H()
      digestHasher.update(bufferPointer: input)
      let digest = digestHasher.finalize()
      digest.withUnsafeBytes { absorb($0) }
    }
  }

  /// `HeaderI(b, F, K)`.
  static func innerHeader(
    blockSize: Int,
    function: FunctionIndicator,
    keyLength: UInt64
  ) -> [UInt8] {
    pad(
      Array("SEQHSH_I".utf8) + encodeMSBF(function.rawValue) + encodeMSBF(keyLength),
      toMultipleOf: blockSize
    )
  }

  /// `HeaderO(b, F, S, K)`; field order is `F`, `len(S)`, `len(K)`.
  static func outerHeader(
    blockSize: Int,
    function: FunctionIndicator,
    customizationLength: UInt64,
    keyLength: UInt64
  ) -> [UInt8] {
    pad(
      Array("SEQHSH_O".utf8) + encodeMSBF(function.rawValue) + encodeMSBF(customizationLength)
        + encodeMSBF(keyLength),
      toMultipleOf: blockSize
    )
  }
}
