import Crypto
import Testing

@testable import SequenceHashing

struct WorkedExampleTests {
  /// Every intermediate of the spec's SequenceHash worked example matches: K_I, K_O, S',
  /// HDR_I, HDR_O and the inner hash.
  @Test
  func workedExampleIntermediatesMatch() {
    var function = SequenceFunction<RecordingHash>(hashCustomization: [UInt8]())
    for item: [UInt8] in [[], [0x01], [0x02, 0x02], [0x03, 0x03, 0x03]] {
      function.append(item)
    }

    let expectedKI = TestHex.bytes(
      "5500000000000000000000000000000000000000000000000000000000000000"
        + "0000000000000000000000000000000000000000000000000000000000000000")
    let expectedHDRI = TestHex.bytes(
      "5345514853485f49000000000000000000000000000000020000000000000000"
        + "0000000000000000000000000000000000000000000000000000000000000000")
    let expectedEncodedItems =
      TestHex.bytes("00000000000000000000000000000000")
      + TestHex.bytes("0101000000000000000000000000000000")
      + TestHex.bytes("020202000000000000000000000000000000")
      + TestHex.bytes("03030303000000000000000000000000000000")
    #expect(function.inner.absorbed == expectedKI + expectedHDRI + expectedEncodedItems)

    let expectedKO = TestHex.bytes(
      "aa00000000000000000000000000000000000000000000000000000000000000"
        + "0000000000000000000000000000000000000000000000000000000000000000")
    let expectedHDRO = TestHex.bytes(
      "5345514853485f4f000000000000000000000000000000020000000000000000"
        + "0000000000000000000000000000000000000000000000000000000000000000")
    let expectedSPrime = [UInt8](repeating: 0, count: 64)
    #expect(function.outer.absorbed == expectedKO + expectedHDRO + expectedSPrime)

    #expect(
      function.innerDigest()
        == TestHex.bytes("5af952c4c997d8339b92dd870ce384a75f07fdf3fa65af70f5755fab12b634c6"))
  }

  /// The spec's SequenceHash worked example digest is fe550c16...1144.
  @Test
  func workedExampleDigestMatches() {
    let items: [[UInt8]] = [[], [0x01], [0x02, 0x02], [0x03, 0x03, 0x03]]
    let digest = SequenceHash<SHA256>.hash(items, customization: [UInt8]())
    #expect(
      digest == TestHex.bytes("fe550c163f7ce3e8f636ca8770333c4ce33a1d8424b4f383036d424929111144"))
  }

  /// Every intermediate of the spec's SequenceMAC worked example matches: K_I, K_O, S',
  /// HDR_I, HDR_O and the inner hash.
  @Test
  func macWorkedExampleIntermediatesMatch() {
    let key = TestHex.bytes("27ece6764c77eb17e28a4031878198f37ce95207205fba8671390c8d7449dc91")
    let customization = TestHex.bytes("00000000")
    let items = [
      TestHex.bytes("74aee83f30db3fd88d6e31ad41710cb8d9a5dd01aad1d1"),
      TestHex.bytes("f1ed6e58d442903e34571544a8af4f49e86790417916f538746911edbbd34fb9"),
      TestHex.bytes("bd121635c5c732"),
    ]
    var function = key.withUnsafeBytes {
      SequenceFunction<RecordingHash>(key: $0, customization: customization, function: .sequenceMAC)
    }
    for item in items {
      function.append(item)
    }

    let expectedKI = TestHex.bytes(
      "72ece6764c77eb17e28a4031878198f37ce95207205fba8671390c8d7449dc91"
        + "0000000000000000000000000000000000000000000000000000000000000000")
    let expectedHDRI = TestHex.bytes(
      "5345514853485f49000000000000000000000000000000010000000000000000"
        + "0000000000000020000000000000000000000000000000000000000000000000")
    let expectedEncodedItems =
      TestHex.bytes(
        "74aee83f30db3fd88d6e31ad41710cb8d9a5dd01aad1d117000000000000000000000000000000")
      + TestHex.bytes(
        "f1ed6e58d442903e34571544a8af4f49e86790417916f538746911edbbd34fb920000000000000000000000000000000"
      )
      + TestHex.bytes("bd121635c5c73207000000000000000000000000000000")
    #expect(function.inner.absorbed == expectedKI + expectedHDRI + expectedEncodedItems)

    let expectedKO = TestHex.bytes(
      "8dece6764c77eb17e28a4031878198f37ce95207205fba8671390c8d7449dc91"
        + "0000000000000000000000000000000000000000000000000000000000000000")
    let expectedHDRO = TestHex.bytes(
      "5345514853485f4f000000000000000000000000000000010000000000000000"
        + "0000000000000004000000000000000000000000000000200000000000000000")
    let expectedSPrime = [UInt8](repeating: 0, count: 64)
    #expect(function.outer.absorbed == expectedKO + expectedHDRO + expectedSPrime)

    #expect(
      function.innerDigest()
        == TestHex.bytes("f0ee9b4254b026b8200639073bd393aaf83c093f70fe2949aa0c05b33a9bf46d"))
    #expect(
      function.finalize()
        == TestHex.bytes("484ad123ab6f1fea03ac9ae765a38bd34128367f408eada7ff8c21b3cd8515c3"))
  }

  /// The spec's SequenceMAC worked example code is 484ad123...15c3.
  @Test
  func macWorkedExampleCodeMatches() throws {
    let key = SymmetricKey(
      data: TestHex.bytes("27ece6764c77eb17e28a4031878198f37ce95207205fba8671390c8d7449dc91"))
    let customization = TestHex.bytes("00000000")
    let items = [
      TestHex.bytes("74aee83f30db3fd88d6e31ad41710cb8d9a5dd01aad1d1"),
      TestHex.bytes("f1ed6e58d442903e34571544a8af4f49e86790417916f538746911edbbd34fb9"),
      TestHex.bytes("bd121635c5c732"),
    ]
    let code = try SequenceMAC<SHA256>.authenticationCode(
      for: items, using: key, customization: customization)
    #expect(
      code == TestHex.bytes("484ad123ab6f1fea03ac9ae765a38bd34128367f408eada7ff8c21b3cd8515c3"))
  }
}
