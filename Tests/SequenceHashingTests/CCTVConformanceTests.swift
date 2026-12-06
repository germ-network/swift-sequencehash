import Testing

@testable import SequenceHashing

struct CCTVConformanceTests {
  /// Every CCTV SHA-256 SequenceHash vector at the pinned commit matches its digest and intermediates.
  @Test(.disabled("not implemented"))
  func sha256HashVectorsMatch() {
    Issue.record("not implemented")
  }

  /// Every file at the CCTV pin is either run or excluded by name with a reason; an unknown
  /// file fails.
  @Test(.disabled("not implemented"))
  func excludedVectorFilesAreReportedWithReasons() {
    Issue.record("not implemented")
  }

  /// With CI set, missing vector files or a checksum mismatch fail rather than skip.
  @Test(.disabled("not implemented"))
  func missingOrTamperedVectorsFailInCI() {
    Issue.record("not implemented")
  }

  /// Every CCTV SHA-256 SequenceMAC vector without must_fail at the pinned commit matches its
  /// code and intermediates.
  @Test(.disabled("not implemented"))
  func sha256MACVectorsMatch() {
    Issue.record("not implemented")
  }

  /// Every CCTV SHA-256 SequenceMAC vector flagged must_fail is rejected with keyTooShort.
  @Test(.disabled("not implemented"))
  func mustFailMACVectorsAreRejected() {
    Issue.record("not implemented")
  }
}
