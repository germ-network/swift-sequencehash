import Crypto
import Testing

@testable import SequenceHashing

struct EncodingTests {
  /// EncodeMSBF(0) and EncodeMSBF(1) equal the spec's examples.
  @Test(.disabled("not implemented"))
  func encodeMSBFMatchesSpecExamples() {
    _ = (SequenceHashSpec.encodeMSBF(0), SequenceHashSpec.encodeMSBF(1))
    Issue.record("not implemented")
  }

  /// EncodeLSBF(0) and EncodeLSBF(1) equal the spec's examples.
  @Test(.disabled("not implemented"))
  func encodeLSBFMatchesSpecExamples() {
    _ = (SequenceHashSpec.encodeLSBF(0), SequenceHashSpec.encodeLSBF(1))
    Issue.record("not implemented")
  }

  /// Both encoders match independently computed values at 255, 256, 2^32 and UInt64.max.
  @Test(.disabled("not implemented"))
  func encodersMatchReferenceAtWidthBoundaries() {
    _ = (SequenceHashSpec.encodeMSBF(.max), SequenceHashSpec.encodeLSBF(.max))
    Issue.record("not implemented")
  }

  /// For the spec's two examples at or above 2^64, the encoders match the example's low
  /// 8 bytes (derived from the spec examples, not a spec example itself).
  @Test(.disabled("not implemented"))
  func encodersMatchLowBytesOfWideSpecExamples() {
    Issue.record("not implemented")
  }

  /// Pad matches the spec's examples for '', 'JJJ', 64 x 'W' and 65 x 'W'; the empty string
  /// pads to one full zero block.
  @Test(.disabled("not implemented"))
  func padMatchesSpecExamples() {
    _ = SequenceHashSpec.pad([], toMultipleOf: SHA256.blockByteCount)
    Issue.record("not implemented")
  }

  /// An appended item is absorbed as Encode(item): the spec's examples for '', 'AAA' and
  /// 'SEQUENCEHASH'.
  @Test(.disabled("not implemented"))
  func encodeMatchesSpecExamples() {
    var function = SequenceFunction<RecordingHash>(hashCustomization: [UInt8]())
    function.append(Array("AAA".utf8))
    _ = function.inner.absorbed
    Issue.record("not implemented")
  }

  /// The bytes absorbed for Derive match the spec's three SHA-256 examples (empty, 64-byte
  /// with no padding, 65-byte hashed then padded) and an empty input with a non-zero tweak;
  /// each absorbs exactly one block.
  @Test(.disabled("not implemented"))
  func deriveMatchesSpecExamples() {
    let input = [UInt8](repeating: 0x57, count: 65)
    var hasher = RecordingHash()
    input.withUnsafeBytes {
      SequenceHashSpec.absorbDerivedBlock(from: $0, tweak: 0x5a, into: &hasher)
    }
    _ = hasher.absorbed
    Issue.record("not implemented")
  }

  /// HeaderI and HeaderO match both spec worked examples, which between them set the
  /// function indicator, len(S) and len(K) to distinct values.
  @Test(.disabled("not implemented"))
  func headersMatchSpecExamples() {
    _ = SequenceHashSpec.innerHeader(
      blockSize: SHA256.blockByteCount, function: .sequenceMAC, keyLength: 32)
    _ = SequenceHashSpec.outerHeader(
      blockSize: SHA256.blockByteCount, function: .sequenceMAC, customizationLength: 4,
      keyLength: 32)
    Issue.record("not implemented")
  }
}
