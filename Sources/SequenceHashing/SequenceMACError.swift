/// An error from creating a SequenceMAC.
public enum SequenceMACError: Error, Equatable, Sendable {
  /// The key is shorter than 32 bytes; spec "SequenceMAC":
  /// "Implementations MUST reject `K` if `len(K) < 32`; initialization of SequenceMAC MUST fail."
  case keyTooShort
}
