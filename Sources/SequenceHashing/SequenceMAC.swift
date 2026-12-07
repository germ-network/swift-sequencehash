import Crypto

#if canImport(FoundationEssentials)
  import FoundationEssentials
#else
  import Foundation
#endif

/// C2SP SequenceMAC v1.0.0: a keyed, unambiguous authentication code over a sequence of byte
/// strings.
///
/// Item boundaries are part of the input, as with ``SequenceHash``. Keys must be at least
/// 32 bytes. Verify a received code with ``isValidAuthenticationCode(_:)`` rather than
/// comparing bytes yourself; it requires exactly the hash's output length and compares in
/// constant time.
///
/// Lengths and the item count are limited to 64 bits, which the spec permits ("EncodeMSBF"
/// and "EncodeLSBF": "Implementations MAY impose upper bounds smaller than (2^128) - 1").
/// Within those limits the output equals that of an implementation using the full 128-bit
/// range; see ``appendItem(_:)`` for the limits.
///
/// The value stores no key bytes, only hasher states derived from the key. Those states,
/// and copies of this value, are key-equivalent and are not zeroized.
///
/// The spec ("SequenceMAC") states: "Implementations SHOULD zeroize `K`, `K_I`, and `K_O`
/// when no longer needed for computations." `K` stays in the caller's `SymmetricKey`, and
/// `K_I` and `K_O` are fed to the hasher without being copied into a block. Deviations: the
/// first byte of `K_I` and of `K_O` passes through a local variable, which is not zeroized.
/// And for a key longer than the hash's block size (64 bytes for SHA-256), the spec
/// ("Derive") states "Inputs that are longer than the block size of the underlying hash are
/// hashed", and that digest, and the hasher that computes it, are held briefly and not
/// zeroized.
///
/// ```swift
/// import Crypto  // SHA256 and SymmetricKey come from swift-crypto (CryptoKit on Apple platforms)
/// import Foundation
/// import SequenceHashing
///
/// var mac = try SequenceMAC<SHA256>(key: key, customization: Data("com.example.receipt.v1".utf8))
/// mac.appendItem(header)
/// mac.appendItem(body)
/// let code = mac.finalize()
/// ```
public struct SequenceMAC<H: SequenceHashFunction>: Sendable {
  private var function: SequenceFunction<H>

  /// Creates an empty sequence MAC keyed by `key` and bound to `customization`.
  ///
  /// - Throws: ``SequenceMACError/keyTooShort`` if `key` is shorter than 32 bytes.
  public init(key: SymmetricKey, customization: some DataProtocol) throws(SequenceMACError) {
    // Evaluated so that a conformance faking its support token traps here.
    _ = H.sequenceHashSupport
    guard key.bitCount >= 256 else {
      throw .keyTooShort
    }
    function = unsafe key.withUnsafeBytes {
      unsafe SequenceFunction(key: $0, customization: customization, function: .sequenceMAC)
    }
  }

  /// Adds `item` as the next item in the sequence.
  ///
  /// One call is one item. Calls do not concatenate: `appendItem(a); appendItem(b)` is
  /// the sequence `[a, b]`, not `[a + b]`. An empty `item` is an item, not a no-op.
  ///
  /// An item can be at most `Int.max` bytes and a MAC at most `UInt64.max` items;
  /// exceeding either traps. SHA-256 also limits its input to 2^61 - 1 bytes (spec "Input
  /// lengths" table). The inner hash absorbs 128 bytes, plus each item and 16 bytes per
  /// item; this total is not checked. These limits are documented because the spec
  /// ("Encode") states: "Implementation documentation MUST document input length limits."
  public mutating func appendItem(_ item: some DataProtocol) {
    function.append(item)
  }

  /// Returns the authentication code of the items appended so far.
  ///
  /// Does not consume or reset the MAC: you can keep appending and finalize again.
  public func finalize() -> H.Digest {
    function.finalize()
  }

  /// Returns whether `code` is the authentication code of the items appended so far.
  ///
  /// Returns `false` unless `code` is exactly the hash's output length; compares in
  /// constant time.
  public func isValidAuthenticationCode(_ code: some ContiguousBytes) -> Bool {
    unsafe code.withUnsafeBytes { unsafe $0.count == H.Digest.byteCount && finalize() == $0 }
  }

  /// Returns the authentication code of `items`, each element one item, keyed by `key` and
  /// bound to `customization`.
  ///
  /// Order matters: pass an ordered sequence, not a `Set` or a dictionary view.
  ///
  /// - Throws: ``SequenceMACError/keyTooShort`` if `key` is shorter than 32 bytes.
  public static func authenticationCode(
    for items: some Sequence<some DataProtocol>,
    using key: SymmetricKey,
    customization: some DataProtocol
  ) throws(SequenceMACError) -> H.Digest {
    var mac = try SequenceMAC(key: key, customization: customization)
    for item in items {
      mac.appendItem(item)
    }
    return mac.finalize()
  }
}
