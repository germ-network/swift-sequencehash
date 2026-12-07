import Crypto
import Foundation

/// Boundary known answers beyond CCTV, from `Fixtures/boundary-kats.json`.
///
/// Every outcome is one on which the from-spec reference model and both pinned peer
/// implementations agree; `Scripts/differential/boundary_kats.py` writes the file and CI
/// re-checks it. Case bytes are not stored: they are read from one `BoundaryKATByteStream`
/// seeded with the fixture's seed, in case order, key then customization then items.
enum BoundaryKATs {
  /// The checked-in cases in fixture order, each with its bytes.
  ///
  /// - Throws: if the file is absent or malformed.
  static func load() throws -> [BoundaryKAT] {
    let file = try JSONDecoder().decode(
      FixtureFile.self, from: Data(contentsOf: fixtureURL))
    var stream = BoundaryKATByteStream(seed: file.provenance.seed)
    return try file.cases.enumerated().map { index, row in
      guard row.id == index else { throw FixtureError.malformed("case \(row.id) at \(index)") }
      guard let group = BoundaryKAT.Group(rawValue: row.group) else {
        throw FixtureError.malformed("case \(row.id) group \(row.group)")
      }
      let key = stream.read(row.keyLength)
      let customization = stream.read(row.customizerLength)
      let items = row.itemLengths.map { stream.read($0) }
      let expectation: BoundaryKAT.Expectation
      switch (row.function, row.output, row.reject) {
      case ("hash", let output?, nil):
        expectation = .hash(output: output)
      case ("mac", let output?, nil):
        expectation = .mac(key: key, output: output)
      case ("mac", nil, "key-too-short"):
        expectation = .macRejects(key: key)
      default:
        throw FixtureError.malformed("case \(row.id) outcome")
      }
      return BoundaryKAT(
        id: row.id, group: group, customization: customization, items: items,
        expectation: expectation)
    }
  }

  private static var fixtureURL: URL {
    URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent()
      .appendingPathComponent("Fixtures")
      .appendingPathComponent("boundary-kats.json")
  }

  private enum FixtureError: Error {
    case malformed(String)
  }

  private struct FixtureFile: Decodable {
    struct Provenance: Decodable {
      let seed: UInt64
    }

    struct Row: Decodable {
      let id: Int
      let group: String
      let function: String
      let keyLength: Int
      let customizerLength: Int
      let itemLengths: [Int]
      let output: String?
      let reject: String?

      enum CodingKeys: String, CodingKey {
        case id, group, function, output, reject
        case keyLength = "key_length"
        case customizerLength = "customizer_length"
        case itemLengths = "item_lengths"
      }
    }

    let provenance: Provenance
    let cases: [Row]
  }
}

/// One fixture case: its inputs and the outcome all three sources agree on.
struct BoundaryKAT {
  enum Group: String {
    case itemLength = "item-length"
    case itemCount = "item-count"
    case customizationLength = "customizer-length"
    case keyLength = "key-length"
    case crossProduct = "cross-product"
  }

  /// What the case computes and the agreed outcome; outputs are lowercase hex.
  enum Expectation: Equatable {
    case hash(output: String)
    case mac(key: [UInt8], output: String)
    /// SequenceMAC must refuse `key`.
    case macRejects(key: [UInt8])
  }

  let id: Int
  let group: Group
  let customization: [UInt8]
  let items: [[UInt8]]
  let expectation: Expectation
}

/// The differential harness's deterministic byte source: SHA-256 of the seed as 16 bytes
/// big-endian followed by a counter as 8 bytes big-endian, concatenated over counter 0, 1, ….
/// Bytes not consumed by one read are returned by the next. Seeds are limited to `UInt64`;
/// the harness accepts seeds up to 2^128.
struct BoundaryKATByteStream {
  private let seedBytes: [UInt8]
  private var counter: UInt64 = 0
  private var buffer: [UInt8] = []
  private var consumed = 0

  init(seed: UInt64) {
    seedBytes = [UInt8](repeating: 0, count: 8) + bigEndianBytes(seed)
  }

  /// The next `count` bytes of the stream.
  mutating func read(_ count: Int) -> [UInt8] {
    while buffer.count - consumed < count {
      buffer.append(contentsOf: SHA256.hash(data: seedBytes + bigEndianBytes(counter)))
      counter += 1
    }
    let bytes = Array(buffer[consumed..<consumed + count])
    consumed += count
    return bytes
  }
}

private func bigEndianBytes(_ value: UInt64) -> [UInt8] {
  (0..<8).reversed().map { UInt8(truncatingIfNeeded: value >> (8 * $0)) }
}
