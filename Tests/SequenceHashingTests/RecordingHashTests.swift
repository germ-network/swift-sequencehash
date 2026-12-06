import Crypto
import Testing

struct RecordingHashTests {
  /// The recording hasher is plain SHA-256 that also keeps every absorbed byte, so tests
  /// built on it observe the real hash.
  @Test func recordsAbsorbedBytesAndMatchesSHA256() {
    var hash = RecordingHash()
    hash.update(data: [0x01, 0x02])
    hash.update(data: [0x03])
    #expect(hash.absorbed == [0x01, 0x02, 0x03])
    #expect(hash.finalize() == SHA256.hash(data: [0x01, 0x02, 0x03]))
  }
}
