import Crypto
import Foundation
import Testing

@testable import SequenceHashing

struct CCTVConformanceTests {
  /// The two SHA-256 files load with CCTV's counts: 384 SequenceHash vectors with an empty key
  /// and no flags, and 384 SequenceMAC vectors in exactly three classes of 128: a 32-byte key
  /// with no flags; may_warn only with a longer key; must_fail, may_fail and may_warn with a
  /// 16-byte key.
  @Test(.enabled(if: CCTV.shouldRun, "fetch with Scripts/fetch-cctv.sh .build/cctv"))
  func sha256VectorFilesHaveExpectedCounts() throws {
    let hashVectors = try CCTV.vectors(in: CCTV.sha256HashFile)
    #expect(hashVectors.count == 384)
    #expect(
      hashVectors.allSatisfy {
        $0.hashName == "sha256" && $0.functionID == 2 && $0.key.isEmpty
          && !$0.mayFail && !$0.mayWarn && !$0.mustFail
      })

    let macVectors = try CCTV.vectors(in: CCTV.sha256MACFile)
    #expect(macVectors.count == 384)
    #expect(macVectors.allSatisfy { $0.hashName == "sha256" && $0.functionID == 1 })
    let valid = macVectors.filter {
      !$0.mayFail && !$0.mayWarn && !$0.mustFail && $0.key.count == 32
    }
    let warned = macVectors.filter {
      !$0.mayFail && $0.mayWarn && !$0.mustFail && $0.key.count > 32
    }
    let rejected = macVectors.filter {
      $0.mayFail && $0.mayWarn && $0.mustFail && $0.key.count == 16
    }
    #expect(valid.count == 128)
    #expect(warned.count == 128)
    #expect(rejected.count == 128)
  }

  /// A vector decodes CCTV's hex fields to the bytes they spell; odd-length or non-hex strings
  /// are rejected.
  @Test
  func vectorDecodesHexFields() throws {
    func json(key: String = "00ff", inputs: String = #"["", "a1B2"]"#) -> Data {
      Data(
        """
        {"hash_name": "sha256", "function_id": 1, "key": "\(key)", "customizer": "0a",
         "inputs": \(inputs), "may_fail": false, "may_warn": true, "must_fail": false,
         "final_output": "01", "inner_hash": "02", "inner_header": "", "outer_header": "03"}
        """.utf8)
    }
    let decoder = JSONDecoder()

    let vector = try decoder.decode(CCTVVector.self, from: json())
    #expect(vector.hashName == "sha256")
    #expect(vector.functionID == 1)
    #expect(vector.key == [0x00, 0xFF])
    #expect(vector.customizer == [0x0A])
    #expect(vector.inputs == [[], [0xA1, 0xB2]])
    #expect(!vector.mayFail)
    #expect(vector.mayWarn)
    #expect(!vector.mustFail)
    #expect(vector.finalOutput == [0x01])
    #expect(vector.innerHash == [0x02])
    #expect(vector.innerHeader == [])
    #expect(vector.outerHeader == [0x03])

    #expect(throws: DecodingError.self) {
      try decoder.decode(CCTVVector.self, from: json(key: "abc"))
    }
    for malformed in ["zz", ":0", "0:", "G0", "0g", "@0", "`0", "/0"] {
      #expect(throws: DecodingError.self) {
        try decoder.decode(CCTVVector.self, from: json(key: malformed))
      }
    }
    #expect(throws: DecodingError.self) {
      try decoder.decode(CCTVVector.self, from: json(inputs: #"["0g"]"#))
    }
  }

  /// Reports each vector file at the CCTV pin that this suite does not run, with the reason.
  @Test
  func excludedVectorFilesAreReportedWithReasons() {
    for (reason, paths) in CCTV.excludedFiles {
      for path in paths {
        print("CCTV \(path): not run — \(reason)")
      }
    }
  }

  /// All 384 CCTV SHA-256 SequenceHash vectors at the pinned commit match their digest and
  /// intermediates.
  @Test(
    .enabled(if: CCTV.shouldRun, "fetch with Scripts/fetch-cctv.sh .build/cctv"),
    .disabled("engine not implemented"))
  func sha256HashVectorsMatch() throws {
    var exercised = 0
    for (index, v) in try CCTV.vectors(in: CCTV.sha256HashFile).enumerated() {
      let id = "\(CCTV.sha256HashFile)[\(index)]"
      #expect(
        Array(SequenceHash<SHA256>.hash(v.inputs, customization: v.customizer)) == v.finalOutput,
        "\(id) final_output")

      var inner = SequenceFunction<SHA256>(hashCustomization: v.customizer)
      for input in v.inputs { inner.append(input) }
      #expect(Array(inner.innerDigest()) == v.innerHash, "\(id) inner_hash")
      #expect(
        SequenceHashSpec.innerHeader(
          blockSize: SHA256.blockByteCount, function: .sequenceHash, keyLength: 0)
          == v.innerHeader,
        "\(id) inner_header")
      #expect(
        SequenceHashSpec.outerHeader(
          blockSize: SHA256.blockByteCount, function: .sequenceHash,
          customizationLength: UInt64(v.customizer.count), keyLength: 0) == v.outerHeader,
        "\(id) outer_header")
      exercised += 1
    }
    #expect(exercised == 384)
  }

  /// All 256 CCTV SHA-256 SequenceMAC vectors without must_fail at the pinned commit match
  /// their code and intermediates. A may_warn flag asks for nothing: the spec only permits a
  /// warning, so these vectors are checked like any other.
  @Test(
    .enabled(if: CCTV.shouldRun, "fetch with Scripts/fetch-cctv.sh .build/cctv"),
    .disabled("engine not implemented"))
  func sha256MACVectorsMatch() throws {
    var exercised = 0
    for (index, v) in try CCTV.vectors(in: CCTV.sha256MACFile).enumerated() where !v.mustFail {
      let id = "\(CCTV.sha256MACFile)[\(index)]"
      let key = SymmetricKey(data: v.key)
      do {
        let code = try SequenceMAC<SHA256>.authenticationCode(
          for: v.inputs, using: key, customization: v.customizer)
        #expect(Array(code) == v.finalOutput, "\(id) final_output")
      } catch {
        Issue.record("\(id) authenticationCode threw \(error)")
      }

      var inner = key.withUnsafeBytes {
        SequenceFunction<SHA256>(key: $0, customization: v.customizer, function: .sequenceMAC)
      }
      for input in v.inputs { inner.append(input) }
      #expect(Array(inner.innerDigest()) == v.innerHash, "\(id) inner_hash")
      #expect(
        SequenceHashSpec.innerHeader(
          blockSize: SHA256.blockByteCount, function: .sequenceMAC,
          keyLength: UInt64(v.key.count)) == v.innerHeader,
        "\(id) inner_header")
      #expect(
        SequenceHashSpec.outerHeader(
          blockSize: SHA256.blockByteCount, function: .sequenceMAC,
          customizationLength: UInt64(v.customizer.count), keyLength: UInt64(v.key.count))
          == v.outerHeader,
        "\(id) outer_header")
      exercised += 1
    }
    #expect(exercised == 256)
  }

  /// All 128 CCTV SHA-256 SequenceMAC vectors flagged must_fail are rejected with keyTooShort.
  @Test(
    .enabled(if: CCTV.shouldRun, "fetch with Scripts/fetch-cctv.sh .build/cctv"),
    .disabled("engine not implemented"))
  func mustFailMACVectorsAreRejected() throws {
    var exercised = 0
    for (index, v) in try CCTV.vectors(in: CCTV.sha256MACFile).enumerated() where v.mustFail {
      let id = "\(CCTV.sha256MACFile)[\(index)]"
      let key = SymmetricKey(data: v.key)
      #expect(throws: SequenceMACError.keyTooShort, "\(id) init") {
        _ = try SequenceMAC<SHA256>(key: key, customization: v.customizer)
      }
      #expect(throws: SequenceMACError.keyTooShort, "\(id) authenticationCode") {
        _ = try SequenceMAC<SHA256>.authenticationCode(
          for: v.inputs, using: key, customization: v.customizer)
      }
      exercised += 1
    }
    #expect(exercised == 128)
  }
}
