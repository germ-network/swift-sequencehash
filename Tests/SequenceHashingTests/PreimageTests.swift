import Crypto
import Foundation
import Testing

@testable import SequenceHashing

/// An honest Collection whose `regions` hold different bytes (and a different count), so
/// tests can verify which view the engine reads.
private struct SplitRegionsData: DataProtocol {
  private let elements: ArraySlice<UInt8>
  let regions: [[UInt8]]

  init(elements: ArraySlice<UInt8>, regions: [[UInt8]]) {
    self.elements = elements
    self.regions = regions
  }

  var startIndex: Int { elements.startIndex }
  var endIndex: Int { elements.endIndex }

  subscript(position: Int) -> UInt8 { elements[position] }

  subscript(bounds: Range<Int>) -> SplitRegionsData {
    SplitRegionsData(elements: elements[bounds], regions: regions)
  }
}

private func deriveBlock(_ input: [UInt8], tweak: UInt8) -> [UInt8] {
  var hasher = RecordingHash()
  input.withUnsafeBytes {
    SequenceHashSpec.absorbDerivedBlock(from: $0, tweak: tweak, into: &hasher)
  }
  return hasher.absorbed
}

struct PreimageTests {
  /// The inner hasher absorbs exactly K_I || HeaderI || Encode(M_1) || ... || Encode(M_n),
  /// with the key block once.
  @Test
  func innerStreamMatchesSpecFormula() {
    var function = SequenceFunction<RecordingHash>(hashCustomization: [UInt8]())
    let items: [[UInt8]] = [[], [0x01], [0x02, 0x03]]
    for item in items {
      function.append(item)
    }

    var expected = deriveBlock([], tweak: 0x55)
    expected += SequenceHashSpec.innerHeader(
      blockSize: SHA256.blockByteCount, function: .sequenceHash, keyLength: 0)
    for item in items {
      expected += item + SequenceHashSpec.encodeLSBF(UInt64(item.count))
    }
    #expect(function.inner.absorbed == expected)
  }

  /// The outer hasher absorbs exactly K_O || HeaderO || S' before any item, and the digest
  /// is SHA-256 of that prefix || EncodeMSBF(n) || EncodeMSBF(L) || inner digest.
  @Test
  func outerStreamMatchesSpecFormula() {
    let customization: [UInt8] = [0x00, 0x01, 0x02]
    var function = SequenceFunction<RecordingHash>(hashCustomization: customization)
    function.append([0x01])

    let expectedPrefix =
      deriveBlock([], tweak: 0xaa)
      + SequenceHashSpec.outerHeader(
        blockSize: SHA256.blockByteCount,
        function: .sequenceHash,
        customizationLength: UInt64(customization.count),
        keyLength: 0
      )
      + deriveBlock(customization, tweak: 0x00)
    #expect(function.outer.absorbed == expectedPrefix)

    let tail =
      SequenceHashSpec.encodeMSBF(1)
      + SequenceHashSpec.encodeMSBF(UInt64(SHA256.Digest.byteCount))
      + Array(function.innerDigest())
    #expect(function.finalize() == SHA256.hash(data: expectedPrefix + tail))
  }

  /// Decoding the inner stream right to left by its length suffixes recovers the
  /// original items.
  @Test
  func innerStreamDecodesToOriginalItems() throws {
    let items: [[UInt8]] = [[], [0x01, 0x02], [0xaa, 0xbb, 0xcc]]
    var function = SequenceFunction<RecordingHash>(hashCustomization: [UInt8]())
    for item in items {
      function.append(item)
    }

    let prefixLength = 2 * SHA256.blockByteCount
    let encodedBody = Array(function.inner.absorbed.dropFirst(prefixLength))
    var cursor = encodedBody.count
    var decoded: [[UInt8]] = []
    while cursor > 0 {
      try #require(cursor >= 16)
      let suffixStart = cursor - 16
      let upperBytes = encodedBody[(suffixStart + 8)..<cursor]
      #expect(upperBytes.allSatisfy { $0 == 0 })
      let length = encodedBody[suffixStart..<(suffixStart + 8)].reversed().reduce(0) {
        ($0 << 8) | UInt64($1)
      }
      let itemLength = try #require(Int(exactly: length))
      try #require(suffixStart >= itemLength)
      let itemStart = suffixStart - itemLength
      decoded.append(Array(encodedBody[itemStart..<suffixStart]))
      cursor = itemStart
    }
    decoded.reverse()
    #expect(decoded == items)
  }

  /// An item's encoded length is the number of bytes actually absorbed from its regions,
  /// even for a DataProtocol value whose count disagrees with its regions.
  @Test
  func itemLengthComesFromAbsorbedBytes() {
    let mismatched = SplitRegionsData(
      elements: [0x11, 0x22, 0x33],
      regions: [[0xaa, 0xbb], [0xcc, 0xdd, 0xee]]
    )
    var function = SequenceFunction<RecordingHash>(hashCustomization: [UInt8]())
    let prefixLength = function.inner.absorbed.count
    function.append(mismatched)

    let encodedItem = Array(function.inner.absorbed.dropFirst(prefixLength))
    #expect(encodedItem == [0xaa, 0xbb, 0xcc, 0xdd, 0xee] + SequenceHashSpec.encodeLSBF(5))
  }

  /// For SequenceMAC, the inner and outer hashers absorb exactly the spec formula with
  /// K_I = Derive(K, H, 0x55) and K_O = Derive(K, H, 0xaa), each key block once, for
  /// 32-, 64- and 65-byte keys, including a key and customization both longer than a block.
  @Test
  func macStreamsMatchSpecFormula() {
    for (keyLength, customizationLength) in [(32, 2), (64, 2), (65, 2), (65, 65)] {
      let key = (0..<keyLength).map { UInt8(truncatingIfNeeded: $0 + 1) }
      let customization = (0..<customizationLength).map { UInt8(truncatingIfNeeded: $0 + 0x80) }
      let function = key.withUnsafeBytes {
        SequenceFunction<RecordingHash>(
          key: $0, customization: customization, function: .sequenceMAC)
      }
      let expectedInner =
        deriveBlock(key, tweak: 0x55)
        + SequenceHashSpec.innerHeader(
          blockSize: SHA256.blockByteCount,
          function: .sequenceMAC,
          keyLength: UInt64(key.count)
        )
      let expectedOuter =
        deriveBlock(key, tweak: 0xaa)
        + SequenceHashSpec.outerHeader(
          blockSize: SHA256.blockByteCount,
          function: .sequenceMAC,
          customizationLength: UInt64(customization.count),
          keyLength: UInt64(key.count)
        )
        + deriveBlock(customization, tweak: 0x00)
      #expect(function.inner.absorbed == expectedInner)
      #expect(function.outer.absorbed == expectedOuter)
    }
  }

  /// The customization is read once: len(S) in HeaderO and the S' block come from the same
  /// bytes, even for a DataProtocol value whose count disagrees with its regions.
  @Test
  func customizationLengthAndBlockComeFromSameBytes() {
    let mismatched = SplitRegionsData(
      elements: [0x11, 0x22, 0x33],
      regions: [[0xaa, 0xbb], [0xcc, 0xdd, 0xee]]
    )
    let function = SequenceFunction<RecordingHash>(hashCustomization: mismatched)
    let expectedOuter =
      deriveBlock([], tweak: 0xaa)
      + SequenceHashSpec.outerHeader(
        blockSize: SHA256.blockByteCount,
        function: .sequenceHash,
        customizationLength: 5,
        keyLength: 0
      )
      + deriveBlock([0xaa, 0xbb, 0xcc, 0xdd, 0xee], tweak: 0x00)
    #expect(function.outer.absorbed == expectedOuter)
  }
}
