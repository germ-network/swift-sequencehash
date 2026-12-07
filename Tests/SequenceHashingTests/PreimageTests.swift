import Crypto
import Foundation
import Testing

@testable import SequenceHashing

struct PreimageTests {
  /// The inner hasher absorbs exactly K_I || HeaderI || Encode(M_1) || ... || Encode(M_n)
  /// and the outer hasher K_O || HeaderO || S', each key block once, and the output is
  /// H(outer stream || EncodeMSBF(n) || EncodeMSBF(L) || H(inner stream)), for SequenceHash
  /// (empty key) and SequenceMAC keys of 32, 64 and 65 bytes, including a key and
  /// customization both longer than a block.
  @Test(arguments: [(0, 0), (0, 3), (32, 2), (64, 2), (65, 2), (65, 65)])
  func streamsMatchSpecFormula(keyLength: Int, customizationLength: Int) {
    let key = (0..<keyLength).map { UInt8(truncatingIfNeeded: $0 + 1) }
    let customization = (0..<customizationLength).map { UInt8(truncatingIfNeeded: $0 + 0x80) }
    let items: [[UInt8]] = [[], [0x01], [UInt8](repeating: 0x5a, count: 130)]
    let indicator: FunctionIndicator = keyLength == 0 ? .sequenceHash : .sequenceMAC
    let function: SequenceFunction<RecordingHash> = {
      var function = key.withUnsafeBytes {
        SequenceFunction<RecordingHash>(
          key: $0,
          customization: customization,
          function: indicator
        )
      }
      for item in items {
        function.append(item)
      }
      return function
    }()
    let blockSize = SHA256.blockByteCount

    let expectedInner =
      deriveBlock(key, tweak: 0x55)
      + SequenceHashSpec.innerHeader(
        blockSize: blockSize,
        function: indicator,
        keyLength: UInt64(keyLength)
      )
      + items.flatMap { $0 + SequenceHashSpec.encodeLSBF(UInt64($0.count)) }
    let expectedOuter =
      deriveBlock(key, tweak: 0xaa)
      + SequenceHashSpec.outerHeader(
        blockSize: blockSize,
        function: indicator,
        customizationLength: UInt64(customizationLength),
        keyLength: UInt64(keyLength)
      )
      + deriveBlock(customization, tweak: 0x00)
    #expect(function.inner.absorbed == expectedInner)
    #expect(function.outer.absorbed == expectedOuter)

    let expectedTail =
      SequenceHashSpec.encodeMSBF(UInt64(items.count))
      + SequenceHashSpec.encodeMSBF(UInt64(SHA256.byteCount))
      + Array(SHA256.hash(data: expectedInner))
    #expect(function.finalize() == SHA256.hash(data: expectedOuter + expectedTail))
  }

  /// Decoding the inner stream right to left by its length suffixes recovers the
  /// original items, for SequenceHash and a 32-byte SequenceMAC key. The prefix
  /// K_I || HeaderI is two blocks for every key length.
  @Test(arguments: [0, 32])
  func innerStreamDecodesToOriginalItems(keyLength: Int) throws {
    let items: [[UInt8]] = [
      [], [0x01, 0x02], [0xaa, 0xbb, 0xcc], [UInt8](repeating: 0x5a, count: 130),
    ]
    let key = (0..<keyLength).map { UInt8(truncatingIfNeeded: $0 + 1) }
    var function = key.withUnsafeBytes {
      SequenceFunction<RecordingHash>(
        key: $0,
        customization: [UInt8](),
        function: keyLength == 0 ? .sequenceHash : .sequenceMAC
      )
    }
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
