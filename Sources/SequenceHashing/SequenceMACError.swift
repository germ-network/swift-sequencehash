/// An error from creating a SequenceMAC.
public enum SequenceMACError: Error, Equatable, Sendable {
  /// The key is shorter than 32 bytes, which the spec requires SequenceMAC to reject.
  case keyTooShort
}
