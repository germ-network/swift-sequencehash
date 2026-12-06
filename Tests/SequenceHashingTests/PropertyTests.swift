import Testing

@testable import SequenceHashing

struct PropertyTests {
  /// The one-shot hash equals appending the same items one by one.
  @Test(.disabled("not implemented"))
  func oneShotEqualsIncremental() {
    Issue.record("not implemented")
  }

  /// How an item's bytes are split into regions does not change the digest.
  @Test(.disabled("not implemented"))
  func regionChunkingDoesNotChangeDigest() {
    Issue.record("not implemented")
  }

  /// Finalizing twice gives the same digest, and appending after finalizing continues the sequence.
  @Test(.disabled("not implemented"))
  func finalizeIsRepeatable() {
    Issue.record("not implemented")
  }

  /// Appending to a copy does not change the original.
  @Test(.disabled("not implemented"))
  func copiesDivergeIndependently() {
    Issue.record("not implemented")
  }

  /// [a || b] and [a, b] hash differently.
  @Test(.disabled("not implemented"))
  func itemBoundariesAreBound() {
    Issue.record("not implemented")
  }

  /// [], [''] and ['', ''] all hash differently.
  @Test(.disabled("not implemented"))
  func emptySequenceAndEmptyItemsDiffer() {
    Issue.record("not implemented")
  }

  /// Customization '' and 00 hash differently, though both derive the same S' block.
  @Test(.disabled("not implemented"))
  func emptyCustomizationDiffersFromZeroBytes() {
    Issue.record("not implemented")
  }

  /// SequenceHash and SequenceMAC give different outputs for the same items and
  /// customization.
  @Test(.disabled("not implemented"))
  func hashAndMACDiffer() {
    Issue.record("not implemented")
  }
}
