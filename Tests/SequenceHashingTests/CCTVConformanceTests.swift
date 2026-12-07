import Crypto
import Foundation
import Testing

@testable import SequenceHashing

struct CCTVConformanceTests {
  /// The two SHA-256 files load with CCTV's counts: 384 SequenceHash vectors with an empty key
  /// and no flags, and 384 SequenceMAC vectors in exactly three classes of 128: a 32-byte key
  /// with no flags; may_warn only with a longer key; must_fail, may_fail and may_warn with a
  /// 16-byte key.
  @Test(.disabled("not implemented"))
  func sha256VectorFilesHaveExpectedCounts() throws {
    Issue.record("not implemented")
  }

  /// A vector decodes CCTV's hex fields to the bytes they spell; odd-length or non-hex strings
  /// are rejected.
  @Test(.disabled("not implemented"))
  func vectorDecodesHexFields() throws {
    Issue.record("not implemented")
  }

  /// Reports each vector file at the CCTV pin that this suite does not run, with the reason.
  @Test(.disabled("not implemented"))
  func excludedVectorFilesAreReportedWithReasons() {
    Issue.record("not implemented")
  }

  /// All 384 CCTV SHA-256 SequenceHash vectors at the pinned commit match their digest and
  /// intermediates.
  @Test(.disabled("not implemented"))
  func sha256HashVectorsMatch() throws {
    Issue.record("not implemented")
  }

  /// All 256 CCTV SHA-256 SequenceMAC vectors without must_fail at the pinned commit match
  /// their code and intermediates.
  @Test(.disabled("not implemented"))
  func sha256MACVectorsMatch() throws {
    Issue.record("not implemented")
  }

  /// All 128 CCTV SHA-256 SequenceMAC vectors flagged must_fail are rejected with keyTooShort.
  @Test(.disabled("not implemented"))
  func mustFailMACVectorsAreRejected() throws {
    Issue.record("not implemented")
  }
}
