import Crypto
import Foundation
import Testing

@testable import SequenceHashing

struct BoundaryKATTests {
  /// Hash and MAC outputs at item lengths 0, 255, 256, 257, 65535 and 65536 match the fixtures on which three independent implementations agree.
  @Test
  func itemLengthBoundariesMatch() throws {
    try verifyGroup(.itemLength, count: 12)
  }

  /// Hash and MAC outputs at item counts 0, 255, 256 and 257 match the fixtures on which three independent implementations agree.
  @Test
  func itemCountBoundariesMatch() throws {
    try verifyGroup(.itemCount, count: 8)
  }

  /// Hash and MAC outputs at customization lengths 0, 63, 64, 65, 129 and 300 match the fixtures on which three independent implementations agree.
  @Test
  func customizationLengthBoundariesMatch() throws {
    try verifyGroup(.customizationLength, count: 12)
  }

  /// Outputs for the boundary cross products, such as 256 empty items or an empty customization with a 300-byte key, match fixtures on which three independent implementations agree.
  @Test
  func boundaryCrossProductsMatch() throws {
    try verifyGroup(.crossProduct, count: 6)
  }

  /// MAC codes at key lengths 32, 63, 64, 65, 129 and 300 match fixtures on which three
  /// independent implementations agree, and keys of 0, 1 and 31 bytes are refused, as all
  /// three refuse them.
  @Test
  func keyLengthBoundariesMatch() throws {
    let kats = try verifyGroup(.keyLength, count: 9)
    let refused = kats.compactMap { kat -> Int? in
      guard case .macRejects(let key) = kat.expectation else { return nil }
      return key.count
    }
    #expect(refused == [0, 1, 31])
    let accepted = kats.filter {
      if case .mac = $0.expectation { return true }
      return false
    }
    #expect(accepted.count == 6)
  }

  @discardableResult
  private func verifyGroup(
    _ group: BoundaryKAT.Group, count: Int
  ) throws -> [BoundaryKAT] {
    let kats = try BoundaryKATs.load().filter { $0.group == group }
    #expect(!kats.isEmpty, "\(group) has no cases")
    #expect(kats.count == count, "\(group) case count")
    for kat in kats {
      verify(kat)
    }
    return kats
  }

  private func verify(_ kat: BoundaryKAT) {
    let comment = Comment(rawValue: "case \(kat.id)")
    switch kat.expectation {
    case .hash(let output):
      let digest = SequenceHash<SHA256>.hash(kat.items, customization: kat.customization)
      #expect(hex(digest) == output, comment)
    case .mac(let key, let output):
      do {
        let code = try SequenceMAC<SHA256>.authenticationCode(
          for: kat.items, using: SymmetricKey(data: key), customization: kat.customization)
        #expect(hex(code) == output, comment)
      } catch {
        Issue.record("case \(kat.id) threw \(error)")
      }
    case .macRejects(let key):
      #expect(throws: SequenceMACError.keyTooShort, comment) {
        try SequenceMAC<SHA256>.authenticationCode(
          for: kat.items, using: SymmetricKey(data: key), customization: kat.customization)
      }
    }
  }

  private func hex(_ digest: SHA256.Digest) -> String {
    digest.map { String(format: "%02x", $0) }.joined()
  }
}
