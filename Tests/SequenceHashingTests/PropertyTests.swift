import Crypto
import Testing

@testable import SequenceHashing

/// `bytes` split at random points into regions, empty regions included; every empty region
/// is followed by a non-empty one until the bytes run out.
private func nextRegions(of bytes: [UInt8], using generator: inout SeededGenerator) -> [[UInt8]] {
  var regions: [[UInt8]] = []
  var start = 0
  while start < bytes.count || regions.isEmpty {
    let lowest = regions.last?.isEmpty == true ? start + 1 : start
    let end = generator.nextInt(in: lowest...bytes.count)
    regions.append(Array(bytes[start..<end]))
    start = end
  }
  return regions
}

struct PropertyTests {
  /// The one-shot SequenceHash and SequenceMAC forms equal appending the same items one by
  /// one.
  @Test(.disabled("not implemented"), arguments: SeededGenerator.seeds)
  func oneShotEqualsIncremental(seed: UInt64) throws {
    Issue.record("not implemented")
  }

  /// How an item's or the customization's bytes are split into regions does not change the
  /// SequenceHash digest. SequenceMAC forwards items and customization to the same engine.
  @Test(.disabled("not implemented"), arguments: SeededGenerator.seeds)
  func regionChunkingDoesNotChangeDigest(seed: UInt64) {
    Issue.record("not implemented")
  }

  /// Finalizing twice gives the same digest, and appending after finalizing continues the
  /// sequence, for SequenceHash and SequenceMAC.
  @Test(.disabled("not implemented"), arguments: SeededGenerator.seeds)
  func finalizeIsRepeatable(seed: UInt64) throws {
    Issue.record("not implemented")
  }

  /// A copy and its original, each appended different items, each equal the one-shot over
  /// their own items, for SequenceHash and SequenceMAC.
  @Test(.disabled("not implemented"), arguments: SeededGenerator.seeds)
  func copiesDivergeIndependently(seed: UInt64) throws {
    Issue.record("not implemented")
  }

  /// [a || b] and [a, b] hash differently, and so do [a || b, c] and [a, b || c] for a
  /// non-empty b, where the item count is the same.
  @Test(.disabled("not implemented"), arguments: SeededGenerator.seeds)
  func itemBoundariesAreBound(seed: UInt64) {
    Issue.record("not implemented")
  }

  /// [], [''] and ['', ''] all hash differently.
  @Test(.disabled("not implemented"))
  func emptySequenceAndEmptyItemsDiffer() {
    Issue.record("not implemented")
  }

  /// SequenceHash and SequenceMAC outputs depend on the customization: an empty one, 00,
  /// 00000000 and 01020304 give pairwise different outputs for the same
  /// items (and key). The zero customizations derive the same S' block as the empty one, so
  /// only len(S) in HeaderO tells them apart (spec "Worked Examples > SequenceMAC": "Note
  /// that `S` is NOT an empty customizer; it is a bytestring of length 4").
  @Test(.disabled("not implemented"))
  func outputsDependOnCustomization() throws {
    Issue.record("not implemented")
  }

  /// With the same key, customization and items, the SequenceHash and SequenceMAC function
  /// indicators give different outputs.
  @Test(.disabled("not implemented"))
  func hashAndMACDiffer() {
    Issue.record("not implemented")
  }
}
