import Crypto

#if canImport(FoundationEssentials)
  import FoundationEssentials
#else
  import Foundation
#endif

/// The spec's function indicators; no other value may be used.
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
  /// Callers guarantee the spec's pairing: an empty key with `.sequenceHash`, a key of at
  /// least 32 bytes with `.sequenceMAC`. `K_I` and `K_O` are absorbed straight from `key`
  /// with `SequenceHashSpec.absorbDerivedBlock(from:tweak:into:)`, so no block-sized copy of
  /// the key is made (a key longer than a block leaves an un-zeroized `H(K)`). The customization
  /// is copied once, so `len(S)` and `S'` come from the same bytes.
  init(key: UnsafeRawBufferPointer, customization: some DataProtocol, function: FunctionIndicator) {
    fatalError("not implemented")
  }

  /// Absorbs `Encode(item)`, taking the length from the bytes absorbed in one pass.
  mutating func append(_ item: some DataProtocol) {
    fatalError("not implemented")
  }

  /// The inner hash over the items so far. It does not bind the customization.
  func innerDigest() -> H.Digest {
    fatalError("not implemented")
  }

  /// Completes the outer hash with `EncodeMSBF(n) || EncodeMSBF(L) || innerDigest()`.
  func finalize() -> H.Digest {
    fatalError("not implemented")
  }
}
