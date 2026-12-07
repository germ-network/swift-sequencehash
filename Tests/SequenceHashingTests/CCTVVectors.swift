import Foundation

/// The C2SP CCTV SequenceHash vectors this suite runs.
///
/// CCTV carries no license, so the vectors are fetched, never vendored:
/// `Scripts/fetch-cctv.sh .build/cctv` downloads them at the pinned commit and verifies each
/// file's SHA-256. Tests read them from that directory and trust the script's verification.
enum CCTV {
  /// The directory `Scripts/fetch-cctv.sh` fills for `swift test`: `.build/cctv` in the
  /// package root.
  private static var directory: URL { fatalError("not implemented") }

  /// The SHA-256 SequenceHash vector file, relative to CCTV's `sequencehash/` directory.
  static let sha256HashFile = "hash/vectors_sha256.json"

  /// The SHA-256 SequenceMAC vector file, relative to CCTV's `sequencehash/` directory.
  static let sha256MACFile = "mac/vectors_sha256.json"

  /// The other vector files under `sequencehash/` at the pinned commit, grouped by the
  /// reason this suite does not run them.
  static let excludedFiles: [(reason: String, paths: [String])] = []

  /// Whether the vector tests run: always under `CI=true`, so absent files fail rather than
  /// skip; elsewhere once `directory` exists, so a partial fetch fails and names the file.
  static var shouldRun: Bool { fatalError("not implemented") }

  /// The vectors in the file at `path`, relative to `directory`.
  ///
  /// - Throws: if the file is absent, or is not CCTV's JSON with hex byte strings.
  static func vectors(in path: String) throws -> [CCTVVector] {
    fatalError("not implemented")
  }
}

/// One CCTV vector; every byte string is decoded from CCTV's hex.
struct CCTVVector: Decodable {
  let hashName: String
  let functionID: UInt64
  let key: [UInt8]
  let customizer: [UInt8]
  let inputs: [[UInt8]]
  let mayFail: Bool
  let mayWarn: Bool
  let mustFail: Bool
  let finalOutput: [UInt8]
  let innerHash: [UInt8]
  let innerHeader: [UInt8]
  let outerHeader: [UInt8]

  /// CCTV's field names, from its `sequencehash/README.md`.
  private enum CodingKeys: String, CodingKey {
    case hashName = "hash_name"
    case functionID = "function_id"
    case key
    case customizer
    case inputs
    case mayFail = "may_fail"
    case mayWarn = "may_warn"
    case mustFail = "must_fail"
    case finalOutput = "final_output"
    case innerHash = "inner_hash"
    case innerHeader = "inner_header"
    case outerHeader = "outer_header"
  }

  /// Creates a vector, decoding every byte-string field from hex; odd-length or non-hex
  /// strings throw `DecodingError.dataCorrupted`.
  init(from decoder: any Decoder) throws {
    fatalError("not implemented")
  }
}
