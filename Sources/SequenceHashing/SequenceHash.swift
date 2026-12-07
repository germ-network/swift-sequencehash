import Crypto

#if canImport(FoundationEssentials)
  import FoundationEssentials
#else
  import Foundation
#endif

/// C2SP SequenceHash v1.0.0: an unambiguous hash of a sequence of byte strings.
///
/// Unlike a plain hash, item boundaries are part of the input: `["ab"]`, `["a", "b"]`,
/// `[]` and `[""]` all hash differently.
///
/// Give every distinct use its own customization string. The spec ("Customization
/// strings") states: "if not specified by a user, the empty string is used." This API has
/// no default, so pass an empty one explicitly if that is what you mean.
///
/// ```swift
/// import Crypto  // SHA256 comes from swift-crypto (CryptoKit on Apple platforms)
/// import Foundation
/// import SequenceHashing
///
/// var hash = SequenceHash<SHA256>(customization: Data("com.example.receipt.v1".utf8))
/// hash.appendItem(header)
/// hash.appendItem(body)
/// let digest = hash.finalize()
/// ```
public struct SequenceHash<H: SequenceHashFunction>: Sendable {
  private var function: SequenceFunction<H>

  /// Creates an empty sequence hash bound to `customization`.
  ///
  /// Pass an empty customization only if this use needs no domain separation; the spec
  /// ("Customization strings") states: "if not specified by a user, the empty string is used."
  public init(customization: some DataProtocol) {
    // Evaluated so that a conformance faking its support token traps here.
    _ = H.sequenceHashSupport
    function = SequenceFunction(
      key: UnsafeRawBufferPointer(start: nil, count: 0),
      customization: customization,
      function: .sequenceHash
    )
  }

  /// Adds `item` as the next item in the sequence.
  ///
  /// One call is one item. Calls do not concatenate: `appendItem(a); appendItem(b)` is
  /// the sequence `[a, b]`, not `[a + b]`. An empty `item` is an item, not a no-op. An item
  /// can be at most `Int.max` bytes, and a hash at most `UInt64.max` items; total input is
  /// also bounded by SHA-256's maximum of 2^61 - 1 bytes (spec "Input lengths" table,
  /// SHA-256 row) and is not checked, and exceeding the item or count bound traps (spec
  /// "Encode": "Implementation documentation MUST document input length limits.").
  public mutating func appendItem(_ item: some DataProtocol) {
    function.append(item)
  }

  /// Returns the digest of the items appended so far.
  ///
  /// Does not consume or reset the hash: you can keep appending and finalize again.
  public func finalize() -> H.Digest {
    function.finalize()
  }

  /// Returns the digest of `items`, each element one item, bound to `customization`.
  ///
  /// Order matters: pass an ordered sequence, not a `Set` or a dictionary view.
  public static func hash(
    _ items: some Sequence<some DataProtocol>,
    customization: some DataProtocol
  ) -> H.Digest {
    var hash = SequenceHash(customization: customization)
    for item in items {
      hash.appendItem(item)
    }
    return hash.finalize()
  }
}
