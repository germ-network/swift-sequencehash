import Crypto
import Testing

@testable import SequenceHashing

struct WorkedExampleTests {
  /// Every intermediate of the spec's SequenceHash worked example matches: K_I, K_O, S',
  /// HDR_I, HDR_O and the inner hash.
  @Test(.disabled("not implemented"))
  func workedExampleIntermediatesMatch() {
    var function = SequenceFunction<RecordingHash>(hashCustomization: [UInt8]())
    for item: [UInt8] in [[], [0x01], [0x02, 0x02], [0x03, 0x03, 0x03]] {
      function.append(item)
    }
    _ = (function.inner.absorbed, function.outer.absorbed, function.innerDigest())
    Issue.record("not implemented")
  }

  /// The spec's SequenceHash worked example digest is fe550c16...1144.
  @Test(.disabled("not implemented"))
  func workedExampleDigestMatches() {
    let items: [[UInt8]] = [[], [0x01], [0x02, 0x02], [0x03, 0x03, 0x03]]
    _ = SequenceHash<SHA256>.hash(items, customization: [UInt8]())
    Issue.record("not implemented")
  }

  /// Every intermediate of the spec's SequenceMAC worked example matches: K_I, K_O, S',
  /// HDR_I, HDR_O and the inner hash.
  @Test(.disabled("not implemented"))
  func macWorkedExampleIntermediatesMatch() {
    Issue.record("not implemented")
  }

  /// The spec's SequenceMAC worked example code is 484ad123...15c3.
  @Test(.disabled("not implemented"))
  func macWorkedExampleCodeMatches() {
    let key = SymmetricKey(data: [UInt8](repeating: 0x11, count: 32))
    _ = try? SequenceMAC<SHA256>.authenticationCode(
      for: [[UInt8]](), using: key, customization: [0x00, 0x00, 0x00, 0x00])
    Issue.record("not implemented")
  }
}
