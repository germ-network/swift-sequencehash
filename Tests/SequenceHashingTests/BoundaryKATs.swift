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
    fatalError("not implemented")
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
  init(seed: UInt64) {
    fatalError("not implemented")
  }

  /// The next `count` bytes of the stream.
  mutating func read(_ count: Int) -> [UInt8] {
    fatalError("not implemented")
  }
}
