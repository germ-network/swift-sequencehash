import Crypto

/// A hash function this package supports for SequenceHash and SequenceMAC.
///
/// The set is closed: a conformance needs a ``SequenceHashSupport`` value, which only this
/// package can create, so other modules cannot conform without unsafe code or a `@testable`
/// import of a debug build. The only supported hash function is SHA-256.
/// Every other hash function is excluded, including any with output shorter than 32 bytes.
public protocol SequenceHashFunction: HashFunction {
  /// This package's proof that it supports `Self`.
  static var sequenceHashSupport: SequenceHashSupport<Self> { get }
}

/// Proof that this package supports `H` for SequenceHash and SequenceMAC.
///
/// Its initializer is internal, so other modules cannot create one without unsafe code or a
/// `@testable` import of a debug build.
public struct SequenceHashSupport<H: SequenceHashFunction>: Sendable {}

extension SHA256: SequenceHashFunction {
  public static var sequenceHashSupport: SequenceHashSupport<SHA256> { SequenceHashSupport() }
}
