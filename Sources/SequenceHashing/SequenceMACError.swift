/// An error from creating a SequenceMAC.
public enum SequenceMACError: Error, Equatable, Sendable {
  /// A key shorter than 32 bytes.
  ///
  /// The spec ("SequenceMAC") states: "Implementations MUST reject `K` if `len(K) < 32`;
  /// initialization of SequenceMAC MUST fail."
  case keyTooShort
}
