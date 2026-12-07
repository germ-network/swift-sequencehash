import Crypto
import Testing

@testable import SequenceHashing

struct EncodingTests {
  /// EncodeMSBF(0) and EncodeMSBF(1) equal the spec's examples.
  @Test
  func encodeMSBFMatchesSpecExamples() {
    #expect(
      SequenceHashSpec.encodeMSBF(0) == TestHex.bytes("00000000000000000000000000000000"))
    #expect(
      SequenceHashSpec.encodeMSBF(1) == TestHex.bytes("00000000000000000000000000000001"))
  }

  /// EncodeLSBF(0) and EncodeLSBF(1) equal the spec's examples.
  @Test
  func encodeLSBFMatchesSpecExamples() {
    #expect(
      SequenceHashSpec.encodeLSBF(0) == TestHex.bytes("00000000000000000000000000000000"))
    #expect(
      SequenceHashSpec.encodeLSBF(1) == TestHex.bytes("01000000000000000000000000000000"))
  }

  /// Both encoders match independently computed values at 255, 256, 2^32 and UInt64.max.
  @Test
  func encodersMatchReferenceAtWidthBoundaries() {
    let cases: [(value: UInt64, msbf: String, lsbf: String)] = [
      (255, "000000000000000000000000000000ff", "ff000000000000000000000000000000"),
      (256, "00000000000000000000000000000100", "00010000000000000000000000000000"),
      (1 << 32, "00000000000000000000000100000000", "00000000010000000000000000000000"),
      (.max, "0000000000000000ffffffffffffffff", "ffffffffffffffff0000000000000000"),
    ]
    for (value, msbf, lsbf) in cases {
      #expect(SequenceHashSpec.encodeMSBF(value) == TestHex.bytes(msbf), "MSBF \(value)")
      #expect(SequenceHashSpec.encodeLSBF(value) == TestHex.bytes(lsbf), "LSBF \(value)")
    }
  }

  /// For the spec's two examples at or above 2^64, the encoders match the example's low
  /// 8 bytes (derived from the spec examples, not a spec example itself).
  ///
  /// Inexpressible with `UInt64`: `170141183460469231731687303715884105728` (2^127),
  /// `82056233853955569762636142348112307994`, `-1`, and
  /// `340282366920938463463374607431768211456` (2^128).
  @Test
  func encodersMatchLowBytesOfWideSpecExamples() {
    // Low 8 bytes of 2^127 are 0.
    #expect(
      SequenceHashSpec.encodeMSBF(0) == TestHex.bytes("00000000000000000000000000000000"))
    #expect(
      SequenceHashSpec.encodeLSBF(0) == TestHex.bytes("00000000000000000000000000000000"))
    #expect(
      SequenceHashSpec.encodeMSBF(0x1c1a_4491_5219_271a)
        == TestHex.bytes("00000000000000001c1a44915219271a"))
    #expect(
      SequenceHashSpec.encodeLSBF(0x1c1a_4491_5219_271a)
        == TestHex.bytes("1a27195291441a1c0000000000000000"))
  }

  /// Pad matches the spec's examples for '', 'JJJ', 64 x 'W' and 65 x 'W'; the empty string
  /// pads to one full zero block.
  @Test
  func padMatchesSpecExamples() {
    #expect(
      SequenceHashSpec.pad([], toMultipleOf: SHA256.blockByteCount)
        == TestHex.bytes(
          "0000000000000000000000000000000000000000000000000000000000000000"
            + "0000000000000000000000000000000000000000000000000000000000000000"))
    #expect(
      SequenceHashSpec.pad(Array("JJJ".utf8), toMultipleOf: SHA256.blockByteCount)
        == TestHex.bytes(
          "4a4a4a0000000000000000000000000000000000000000000000000000000000"
            + "0000000000000000000000000000000000000000000000000000000000000000"))
    #expect(
      SequenceHashSpec.pad(
        [UInt8](repeating: 0x57, count: 64), toMultipleOf: SHA256.blockByteCount)
        == TestHex.bytes(
          "5757575757575757575757575757575757575757575757575757575757575757"
            + "5757575757575757575757575757575757575757575757575757575757575757"))
    #expect(
      SequenceHashSpec.pad(
        [UInt8](repeating: 0x57, count: 65), toMultipleOf: SHA256.blockByteCount)
        == TestHex.bytes(
          "5757575757575757575757575757575757575757575757575757575757575757"
            + "5757575757575757575757575757575757575757575757575757575757575757"
            + "5700000000000000000000000000000000000000000000000000000000000000"
            + "0000000000000000000000000000000000000000000000000000000000000000"))
  }

  /// An appended item is absorbed as Encode(item): the spec's examples for '', 'AAA' and
  /// 'SEQUENCEHASH'.
  @Test
  func encodeMatchesSpecExamples() {
    func encoded(_ item: [UInt8]) -> [UInt8] {
      var function = SequenceFunction<RecordingHash>(hashCustomization: [UInt8]())
      let prefixCount = function.inner.absorbed.count
      function.append(item)
      return Array(function.inner.absorbed.dropFirst(prefixCount))
    }

    #expect(encoded([]) == TestHex.bytes("00000000000000000000000000000000"))
    #expect(
      encoded(Array("AAA".utf8)) == TestHex.bytes("41414103000000000000000000000000000000"))
    #expect(
      encoded(Array("SEQUENCEHASH".utf8))
        == TestHex.bytes("53455155454e4345484153480c000000000000000000000000000000"))
  }

  /// The bytes absorbed for Derive match the spec's three SHA-256 examples (empty, 64-byte
  /// with no padding, 65-byte hashed then padded) and the SequenceHash worked example's
  /// `K_I = 55 || 00×63` and `K_O = aa || 00×63` for the empty key; each absorbs exactly
  /// one block.
  @Test
  func deriveMatchesSpecExamples() {
    func derive(_ input: [UInt8], tweak: UInt8) -> [UInt8] {
      var hasher = RecordingHash()
      input.withUnsafeBytes {
        SequenceHashSpec.absorbDerivedBlock(from: $0, tweak: tweak, into: &hasher)
      }
      #expect(hasher.absorbed.count == SHA256.blockByteCount)
      return hasher.absorbed
    }

    #expect(
      derive([], tweak: 0x00)
        == TestHex.bytes(
          "0000000000000000000000000000000000000000000000000000000000000000"
            + "0000000000000000000000000000000000000000000000000000000000000000"))
    #expect(
      derive([UInt8](repeating: 0x57, count: 64), tweak: 0xff)
        == TestHex.bytes(
          "a857575757575757575757575757575757575757575757575757575757575757"
            + "5757575757575757575757575757575757575757575757575757575757575757"))
    #expect(
      derive([UInt8](repeating: 0x57, count: 65), tweak: 0x5a)
        == TestHex.bytes(
          "f26baffba4cd6018bebed0b8ed10bbe3ea892a8dfb03b992d2e270b3eb9faa8a"
            + "0000000000000000000000000000000000000000000000000000000000000000"))
    #expect(
      derive([], tweak: 0x55)
        == TestHex.bytes(
          "5500000000000000000000000000000000000000000000000000000000000000"
            + "0000000000000000000000000000000000000000000000000000000000000000"))
    #expect(
      derive([], tweak: 0xaa)
        == TestHex.bytes(
          "aa00000000000000000000000000000000000000000000000000000000000000"
            + "0000000000000000000000000000000000000000000000000000000000000000"))
  }

  /// HeaderI and HeaderO match both spec worked examples, which between them set the
  /// function indicator, len(S) and len(K) to distinct values.
  @Test
  func headersMatchSpecExamples() {
    #expect(
      SequenceHashSpec.innerHeader(
        blockSize: SHA256.blockByteCount, function: .sequenceHash, keyLength: 0)
        == TestHex.bytes(
          "5345514853485f49000000000000000000000000000000020000000000000000"
            + "0000000000000000000000000000000000000000000000000000000000000000"))
    #expect(
      SequenceHashSpec.outerHeader(
        blockSize: SHA256.blockByteCount, function: .sequenceHash, customizationLength: 0,
        keyLength: 0)
        == TestHex.bytes(
          "5345514853485f4f000000000000000000000000000000020000000000000000"
            + "0000000000000000000000000000000000000000000000000000000000000000"))
    #expect(
      SequenceHashSpec.innerHeader(
        blockSize: SHA256.blockByteCount, function: .sequenceMAC, keyLength: 32)
        == TestHex.bytes(
          "5345514853485f49000000000000000000000000000000010000000000000000"
            + "0000000000000020000000000000000000000000000000000000000000000000"))
    #expect(
      SequenceHashSpec.outerHeader(
        blockSize: SHA256.blockByteCount, function: .sequenceMAC, customizationLength: 4,
        keyLength: 32)
        == TestHex.bytes(
          "5345514853485f4f000000000000000000000000000000010000000000000000"
            + "0000000000000004000000000000000000000000000000200000000000000000"))
  }
}
