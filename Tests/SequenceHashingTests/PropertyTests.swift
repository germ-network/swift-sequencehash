import Crypto
import Testing

@testable import SequenceHashing

extension SeededGenerator {
  /// `bytes` split at random points into regions, empty regions included; every empty
  /// region is followed by a non-empty one until the bytes run out.
  fileprivate mutating func nextRegions(of bytes: [UInt8]) -> [[UInt8]] {
    var regions: [[UInt8]] = []
    var start = 0
    while start < bytes.count || regions.isEmpty {
      let lowest = regions.last?.isEmpty == true ? start + 1 : start
      let end = nextInt(in: lowest...bytes.count)
      regions.append(Array(bytes[start..<end]))
      start = end
    }
    return regions
  }
}

struct PropertyTests {
  /// Appending items one by one equals the one-shot form over the same items, for SequenceHash
  /// and SequenceMAC: finalizing twice gives the same digest, a copy and its original diverge
  /// independently, and appending after finalizing continues the sequence.
  @Test(arguments: SeededGenerator.seeds)
  func incrementalEqualsOneShot(seed: UInt64) throws {
    var generator = SeededGenerator(seed: seed)
    let shared = generator.nextItems()
    let originalItems = generator.nextItems()
    let copyItems = generator.nextItems()
    let extra = generator.nextBytes(lengthIn: 0...130)
    let customization = generator.nextBytes(lengthIn: 0...130)
    let key = SymmetricKey(data: generator.nextBytes(lengthIn: 32...100))

    func oneShotHash(_ items: [[UInt8]]) -> SHA256Digest {
      SequenceHash<SHA256>.hash(items, customization: customization)
    }
    func oneShotMAC(_ items: [[UInt8]]) throws -> SHA256Digest {
      try SequenceMAC<SHA256>.authenticationCode(
        for: items,
        using: key,
        customization: customization
      )
    }

    var hash = SequenceHash<SHA256>(customization: customization)
    var mac = try SequenceMAC<SHA256>(key: key, customization: customization)
    for item in shared {
      hash.appendItem(item)
      mac.appendItem(item)
    }
    var hashCopy = hash
    var macCopy = mac
    for item in originalItems {
      hash.appendItem(item)
      mac.appendItem(item)
    }
    for item in copyItems {
      hashCopy.appendItem(item)
      macCopy.appendItem(item)
    }

    let hashDigest = hash.finalize()
    let macCode = mac.finalize()
    #expect(hashDigest == oneShotHash(shared + originalItems))
    #expect(try macCode == oneShotMAC(shared + originalItems))
    #expect(hash.finalize() == hashDigest)
    #expect(mac.finalize() == macCode)
    #expect(hashCopy.finalize() == oneShotHash(shared + copyItems))
    #expect(try macCopy.finalize() == oneShotMAC(shared + copyItems))

    hash.appendItem(extra)
    mac.appendItem(extra)
    #expect(hash.finalize() == oneShotHash(shared + originalItems + [extra]))
    #expect(try mac.finalize() == oneShotMAC(shared + originalItems + [extra]))
  }

  /// How an item's or the customization's bytes are split into regions does not change the
  /// SequenceHash digest. SequenceMAC forwards items and customization to the same engine.
  @Test(arguments: SeededGenerator.seeds)
  func regionChunkingDoesNotChangeDigest(seed: UInt64) {
    var generator = SeededGenerator(seed: seed)
    let items = generator.nextItems()
    let customization = generator.nextBytes(lengthIn: 0...130)

    let splitItems = items.map {
      SplitRegionsData(elements: $0[...], regions: generator.nextRegions(of: $0))
    }
    let splitCustomization = SplitRegionsData(
      elements: customization[...],
      regions: generator.nextRegions(of: customization)
    )
    #expect(
      SequenceHash<SHA256>.hash(splitItems, customization: splitCustomization)
        == SequenceHash<SHA256>.hash(items, customization: customization)
    )
  }

  /// [], [''] and ['', ''] all hash differently.
  @Test
  func emptySequenceAndEmptyItemsDiffer() {
    let sequences: [[[UInt8]]] = [[], [[]], [[], []]]
    let digests = sequences.map {
      SequenceHash<SHA256>.hash($0, customization: [UInt8]())
    }
    #expect(Set(digests).count == sequences.count)
  }

  /// SequenceHash and SequenceMAC outputs depend on the customization. The zero
  /// customizations derive the same S' block as the empty one, so only len(S) in HeaderO
  /// tells them apart (spec "Worked Examples > SequenceMAC": "Note that `S` is NOT
  /// an empty customizer; it is a bytestring of length 4"); 01020304 has the length of
  /// 00000000, so its content alone must matter.
  @Test
  func outputsDependOnCustomization() throws {
    let customizations: [[UInt8]] = [
      [], [0x00], [0x00, 0x00, 0x00, 0x00], [0x01, 0x02, 0x03, 0x04],
    ]
    let items: [[UInt8]] = [[0x01, 0x02], [], [0x03]]
    let key = SymmetricKey(data: [UInt8](repeating: 0x42, count: 32))

    let hashDigests = customizations.map { customization in
      var hash = SequenceHash<SHA256>(customization: customization)
      for item in items {
        hash.appendItem(item)
      }
      return hash.finalize()
    }
    let macCodes = try customizations.map { customization in
      var mac = try SequenceMAC<SHA256>(key: key, customization: customization)
      for item in items {
        mac.appendItem(item)
      }
      return mac.finalize()
    }
    #expect(Set(hashDigests).count == customizations.count)
    #expect(Set(macCodes).count == customizations.count)
  }

  /// With the same key, customization and items, the SequenceHash and SequenceMAC function
  /// indicators give different outputs. Run at the engine, because the public types also
  /// differ in their keys.
  @Test
  func hashAndMACDiffer() {
    let key = [UInt8](repeating: 0x42, count: 32)
    let customization: [UInt8] = [0x01, 0x02, 0x03]
    let items: [[UInt8]] = [[0x01, 0x02], [], [0x03]]

    func finalized(_ function: FunctionIndicator) -> SHA256Digest {
      var engine = key.withUnsafeBytes {
        SequenceFunction<SHA256>(key: $0, customization: customization, function: function)
      }
      for item in items {
        engine.append(item)
      }
      return engine.finalize()
    }
    #expect(finalized(.sequenceHash) != finalized(.sequenceMAC))
  }
}
