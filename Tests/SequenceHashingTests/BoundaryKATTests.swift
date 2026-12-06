import Testing

@testable import SequenceHashing

struct BoundaryKATTests {
  /// Digests at item lengths 0, 255, 256, 257, 65535 and 65536 match the fixtures on which three independent implementations agree.
  @Test(.disabled("not implemented"))
  func itemLengthBoundariesMatch() {
    Issue.record("not implemented")
  }

  /// Digests at item counts 0, 255, 256 and 257 match the fixtures on which three independent implementations agree.
  @Test(.disabled("not implemented"))
  func itemCountBoundariesMatch() {
    Issue.record("not implemented")
  }

  /// Digests at customization lengths 0, 63, 64, 65, 129 and 300 match the fixtures on which three independent implementations agree.
  @Test(.disabled("not implemented"))
  func customizationLengthBoundariesMatch() {
    Issue.record("not implemented")
  }

  /// Digests for the boundary cross products, such as an empty customization with 256 empty items, match fixtures on which three independent implementations agree.
  @Test(.disabled("not implemented"))
  func boundaryCrossProductsMatch() {
    Issue.record("not implemented")
  }

  /// MAC codes at key lengths 32, 63, 64, 65, 129 and 300 match fixtures on which three
  /// independent implementations agree.
  @Test(.disabled("not implemented"))
  func keyLengthBoundariesMatch() {
    Issue.record("not implemented")
  }
}
