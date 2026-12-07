import Crypto
import Foundation

@testable import SequenceHashing

/// SHA-256 that also records every byte it absorbs, so tests can compare a hasher's
/// input stream with the spec formula.
struct RecordingHash: HashFunction {
  static var blockByteCount: Int { SHA256.blockByteCount }

  private var hash = SHA256()
  private(set) var absorbed: [UInt8] = []

  init() {}

  mutating func update(bufferPointer: UnsafeRawBufferPointer) {
    absorbed.append(contentsOf: bufferPointer)
    hash.update(bufferPointer: bufferPointer)
  }

  func finalize() -> SHA256Digest {
    hash.finalize()
  }
}

extension SequenceFunction {
  /// The SequenceHash instantiation: empty key, `F_SEQHSH`.
  init(hashCustomization customization: some DataProtocol) {
    self.init(
      key: UnsafeRawBufferPointer(start: nil, count: 0),
      customization: customization,
      function: .sequenceHash
    )
  }
}

/// The bytes `SequenceHashSpec.absorbDerivedBlock(from:tweak:into:)` feeds a hasher for
/// `Derive(input, H, tweak)`.
func deriveBlock(_ input: [UInt8], tweak: UInt8) -> [UInt8] {
  var hasher = RecordingHash()
  input.withUnsafeBytes {
    SequenceHashSpec.absorbDerivedBlock(from: $0, tweak: tweak, into: &hasher)
  }
  return hasher.absorbed
}
