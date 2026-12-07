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
  @Test
  func codesOfWrongLengthAreRejected() throws {
    let key = SymmetricKey(data: [UInt8](repeating: 0x11, count: 32))
    var mac = try SequenceMAC<SHA256>(key: key, customization: [UInt8]())
    mac.appendItem([0x01, 0x02])
    let valid = Array(mac.finalize())

    for length in [0, 1, 31] {
      #expect(!mac.isValidAuthenticationCode(Array(valid.prefix(length))))
    }
    #expect(!mac.isValidAuthenticationCode(valid + [0x00]))
    #expect(!mac.isValidAuthenticationCode(valid + valid))
    for length in [0, 1, 31, 33, 64] {
      #expect(!mac.isValidAuthenticationCode([UInt8](repeating: 0, count: length)))
    }
  }

  /// Flipping any single bit of a valid code makes it invalid.
  @Test
  func codesWithAnyFlippedBitAreRejected() throws {
    let key = SymmetricKey(data: [UInt8](repeating: 0x11, count: 32))
    var mac = try SequenceMAC<SHA256>(key: key, customization: [UInt8]())
    mac.appendItem([0x01, 0x02])
    let valid = Array(mac.finalize())

    for byteIndex in valid.indices {
      for bit in 0..<8 {
        var flipped = valid
        flipped[byteIndex] ^= UInt8(1 << bit)
        #expect(!mac.isValidAuthenticationCode(flipped))
      }
    }
  }

  /// The code from finalize() verifies, by the running MAC.
  @Test
  func correctCodeIsAccepted() throws {
    let key = SymmetricKey(data: [UInt8](repeating: 0x11, count: 32))
    var mac = try SequenceMAC<SHA256>(key: key, customization: [UInt8]())
    let emptyCode = mac.finalize()
    #expect(mac.isValidAuthenticationCode(emptyCode))
    mac.appendItem([0x01, 0x02])
    let code = mac.finalize()
    #expect(mac.isValidAuthenticationCode(code))
    #expect(mac.isValidAuthenticationCode(Array(code)))
    #expect(!mac.isValidAuthenticationCode(emptyCode))
  }
}
