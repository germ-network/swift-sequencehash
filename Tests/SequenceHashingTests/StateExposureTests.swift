import Crypto
import SequenceHashing
import Testing

/// `SequenceHash` and `SequenceMAC` hold hasher state (key-equivalent for the MAC), so
/// they must not gain conformances that compare, hash, serialize or print it.
struct StateExposureTests {
  private static let stateTypes: [Any.Type] = [
    SequenceHash<SHA256>.self, SequenceMAC<SHA256>.self,
  ]

  @Test(arguments: stateTypes.indices)
  func stateTypesAreNotComparableSerializableOrPrintable(_ index: Int) {
    let type = Self.stateTypes[index]
    #expect(!(type is any Equatable.Type))
    #expect(!(type is any Hashable.Type))
    #expect(!(type is any Encodable.Type))
    #expect(!(type is any Decodable.Type))
    #expect(!(type is any CustomStringConvertible.Type))
    #expect(!(type is any CustomDebugStringConvertible.Type))
  }
}
