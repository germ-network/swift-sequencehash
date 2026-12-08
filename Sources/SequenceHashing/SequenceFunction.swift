import Crypto

#if canImport(FoundationEssentials)
  import FoundationEssentials
#else
  import Foundation
#endif

/// Function indicators (spec "Function indicators":
/// "Function indicators other than `F_SEQHSH` and `F_SEQMAC` MUST NOT be used.").
enum FunctionIndicator: UInt64 {
  case sequenceMAC = 1
  case sequenceHash = 2
}

/// The spec's SequenceFunction: the engine behind SequenceHash and SequenceMAC.
///
/// Generic over `H` for the supported hash set; tests also instantiate it with a hasher that
/// records the exact bytes it absorbs. It stores no key bytes: the key blocks are absorbed
/// at `init`, so only the hasher states carry key-equivalent data.
struct SequenceFunction<H: HashFunction>: Sendable {
  /// Absorbs `K_I || HeaderI || Encode(M_1) || ...`.
  private(set) var inner: H
  /// Absorbs `K_O || HeaderO || S'`; the rest is added at finalization.
  let outer: H
  /// The number of items appended (`n`).
  private(set) var count: UInt64

  /// Absorbs the key and customizer blocks and headers. `key` is read only for the duration
  /// of this call; SequenceHash passes an empty buffer.
  ///
  /// Callers guarantee the spec's pairing: an empty key with `.sequenceHash` (spec
  /// "SequenceHash and SequenceMAC specification > SequenceHash":
  /// "SequenceFunction(H, '', S, F_SEQHSH; M_1, ..., M_n)"), and a key of at least 32 bytes
  /// with `.sequenceMAC` (spec "SequenceMAC": "IFF len(K) >= 32"). `K_I` and `K_O` are
  /// absorbed straight from `key` with `SequenceHashSpec.absorbDerivedBlock(from:tweak:into:)`,
  /// so no block-sized copy of the key is made. A key longer than a block leaves `H(K)`, and
  /// the hasher that computed it, un-zeroized. The customization is copied once, so `len(S)`
  /// and `S'` come from the same bytes.
  init(key: UnsafeRawBufferPointer, customization: some DataProtocol, function: FunctionIndicator) {
    var customizationBytes: [UInt8] = []
    for region in customization.regions {
      unsafe region.withUnsafeBytes { unsafe customizationBytes.append(contentsOf: $0) }
    }
    let keyLength = UInt64(key.count)
    let blockByteCount = H.blockByteCount

    var innerHasher = H()
    unsafe SequenceHashSpec.absorbDerivedBlock(from: key, tweak: 0x55, into: &innerHasher)
    innerHasher.update(
      data: SequenceHashSpec.innerHeader(
        blockSize: blockByteCount,
        function: function,
        keyLength: keyLength
      )
    )

    var outerHasher = H()
    unsafe SequenceHashSpec.absorbDerivedBlock(from: key, tweak: 0xaa, into: &outerHasher)
    outerHasher.update(
      data: SequenceHashSpec.outerHeader(
        blockSize: blockByteCount,
        function: function,
        customizationLength: UInt64(customizationBytes.count),
        keyLength: keyLength
      )
    )
    customizationBytes.withUnsafeBytes {
      unsafe SequenceHashSpec.absorbDerivedBlock(from: $0, tweak: 0x00, into: &outerHasher)
    }

    inner = innerHasher
    outer = outerHasher
    count = 0
  }

  /// Absorbs `Encode(item)`, taking the length from the bytes absorbed in one pass.
  mutating func append(_ item: some DataProtocol) {
    var total = 0
    for region in item.regions {
      unsafe region.withUnsafeBytes {
        unsafe inner.update(bufferPointer: $0)
        total += $0.count
      }
    }
    inner.update(data: SequenceHashSpec.encodeLSBF(UInt64(total)))
    count += 1
  }

  /// The inner hash over the items so far. It does not bind the customization.
  func innerDigest() -> H.Digest {
    inner.finalize()
  }

  /// Completes the outer hash with `EncodeMSBF(n) || EncodeMSBF(L) || innerDigest()`.
  func finalize() -> H.Digest {
    var result = outer
    result.update(data: SequenceHashSpec.encodeMSBF(count))
    result.update(data: SequenceHashSpec.encodeMSBF(UInt64(H.Digest.byteCount)))
    unsafe innerDigest().withUnsafeBytes { unsafe result.update(bufferPointer: $0) }
    return result.finalize()
  }
}
