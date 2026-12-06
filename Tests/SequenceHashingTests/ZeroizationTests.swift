import Testing

@testable import SequenceHashing

struct ZeroizationTests {
  /// secureZero clears every byte of a buffer, including one that held key material.
  @Test(.disabled("not implemented"))
  func secureZeroClearsBuffer() {
    var bytes = [UInt8](repeating: 0xa5, count: 64)
    bytes.withUnsafeMutableBytes { secureZero($0) }
    Issue.record("not implemented")
  }
}
