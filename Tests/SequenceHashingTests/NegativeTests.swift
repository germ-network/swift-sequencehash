import Crypto
import Testing

@testable import SequenceHashing

struct NegativeTests {

  /// Every key length from 0 to 31 bytes throws keyTooShort, from init and the one-shot
  /// authenticationCode form.
  @Test
  func keysShorterThan32BytesAreRejected() {
    for count in 0..<32 {
      let key = SymmetricKey(data: [UInt8](repeating: 0x11, count: count))
      #expect(throws: SequenceMACError.keyTooShort) {
        try SequenceMAC<SHA256>(key: key, customization: [UInt8]())
      }
      #expect(throws: SequenceMACError.keyTooShort) {
        try SequenceMAC<SHA256>.authenticationCode(
          for: [[UInt8]](), using: key, customization: [UInt8]())
      }
    }
  }

  /// Codes of 0, 1, 31, 33 and 64 bytes are rejected, by the running MAC.
  @Test(.disabled("not implemented"))
  func codesOfWrongLengthAreRejected() {
    let key = SymmetricKey(data: [UInt8](repeating: 0x11, count: 32))
    let mac = try? SequenceMAC<SHA256>(key: key, customization: [UInt8]())
    _ = mac?.isValidAuthenticationCode([UInt8](repeating: 0, count: 31))
    Issue.record("not implemented")
  }

  /// Flipping any single bit of a valid code makes it invalid.
  @Test(.disabled("not implemented"))
  func codesWithAnyFlippedBitAreRejected() {
    Issue.record("not implemented")
  }

  /// The code from finalize() verifies, by the running MAC.
  @Test(.disabled("not implemented"))
  func correctCodeIsAccepted() {
    let key = SymmetricKey(data: [UInt8](repeating: 0x11, count: 32))
    let mac = try? SequenceMAC<SHA256>(key: key, customization: [UInt8]())
    _ = mac.map { $0.isValidAuthenticationCode($0.finalize()) }
    Issue.record("not implemented")
  }
}
