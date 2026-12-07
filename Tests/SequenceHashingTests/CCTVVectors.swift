import Foundation

/// The C2SP CCTV SequenceHash vectors this suite runs.
///
/// CCTV carries no license, so the vectors are fetched, never vendored:
/// `Scripts/fetch-cctv.sh .build/cctv` downloads them at the pinned commit and verifies each
/// file's SHA-256. Tests read them from that directory and trust the script's verification.
enum CCTV {
  /// The directory `Scripts/fetch-cctv.sh` fills for `swift test`: `.build/cctv` in the
  /// package root.
  private static var directory: URL {
    URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent()
      .deletingLastPathComponent()
      .deletingLastPathComponent()
      .appendingPathComponent(".build")
      .appendingPathComponent("cctv")
  }

  /// The SHA-256 SequenceHash vector file, relative to CCTV's `sequencehash/` directory.
  static let sha256HashFile = "hash/vectors_sha256.json"

  /// The SHA-256 SequenceMAC vector file, relative to CCTV's `sequencehash/` directory.
  static let sha256MACFile = "mac/vectors_sha256.json"

  /// The other vector files under `sequencehash/` at the pinned commit, grouped by the
  /// reason this suite does not run them.
  static let excludedFiles: [(reason: String, paths: [String])] = [
    (
      "not in this package's supported hash set (SHA-256 only)",
      [
        "hash/vectors_sha1.json",
        "hash/vectors_sha512.json",
        "hash/vectors_sha3_256.json",
        "hash/vectors_sha3_512.json",
        "mac/vectors_sha512.json",
        "mac/vectors_sha3_256.json",
        "mac/vectors_sha3_512.json",
      ]
    ),
    (
      "BLAKE2 is not provided by swift-crypto",
      [
        "hash/vectors_blake2b.json",
        "hash/vectors_blake2s.json",
        "mac/vectors_blake2b.json",
        "mac/vectors_blake2s.json",
      ]
    ),
  ]

  /// Whether the vector tests run: always under `CI=true`, so absent files fail rather than
  /// skip; elsewhere once `directory` exists, so a partial fetch fails and names the file.
  static var shouldRun: Bool {
    ProcessInfo.processInfo.environment["CI"] == "true"
      || FileManager.default.fileExists(atPath: directory.path)
  }

  /// The vectors in the file at `path`, relative to `directory`.
  ///
  /// - Throws: if the file is absent, or is not CCTV's JSON with hex byte strings.
  static func vectors(in path: String) throws -> [CCTVVector] {
    let data = try Data(contentsOf: directory.appendingPathComponent(path))
    return try JSONDecoder().decode([CCTVVector].self, from: data)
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
    let container = try decoder.container(keyedBy: CodingKeys.self)

    func bytes(_ text: String, forKey key: CodingKeys) throws -> [UInt8] {
      guard let bytes = Self.hexBytes(text) else {
        throw DecodingError.dataCorruptedError(
          forKey: key, in: container, debugDescription: "not an even-length hex string")
      }
      return bytes
    }
    func bytes(_ key: CodingKeys) throws -> [UInt8] {
      try bytes(container.decode(String.self, forKey: key), forKey: key)
    }

    hashName = try container.decode(String.self, forKey: .hashName)
    functionID = try container.decode(UInt64.self, forKey: .functionID)
    key = try bytes(.key)
    customizer = try bytes(.customizer)
    inputs = try container.decode([String].self, forKey: .inputs).map {
      try bytes($0, forKey: .inputs)
    }
    mayFail = try container.decode(Bool.self, forKey: .mayFail)
    mayWarn = try container.decode(Bool.self, forKey: .mayWarn)
    mustFail = try container.decode(Bool.self, forKey: .mustFail)
    finalOutput = try bytes(.finalOutput)
    innerHash = try bytes(.innerHash)
    innerHeader = try bytes(.innerHeader)
    outerHeader = try bytes(.outerHeader)
  }

  /// The bytes `text` spells in hex, or nil if it has odd length or a non-hex character.
  private static func hexBytes(_ text: String) -> [UInt8]? {
    let digits = Array(text.utf8)
    guard digits.count.isMultiple(of: 2) else { return nil }
    func value(_ digit: UInt8) -> UInt8? {
      switch digit {
      case UInt8(ascii: "0")...UInt8(ascii: "9"): return digit - UInt8(ascii: "0")
      case UInt8(ascii: "a")...UInt8(ascii: "f"): return digit - UInt8(ascii: "a") + 10
      case UInt8(ascii: "A")...UInt8(ascii: "F"): return digit - UInt8(ascii: "A") + 10
      default: return nil
      }
    }
    var result: [UInt8] = []
    result.reserveCapacity(digits.count / 2)
    for index in stride(from: 0, to: digits.count, by: 2) {
      guard let high = value(digits[index]), let low = value(digits[index + 1]) else {
        return nil
      }
      result.append(high << 4 | low)
    }
    return result
  }
}
