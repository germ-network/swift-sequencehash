import Crypto
import Testing

@testable import SequenceHashing

struct PreimageTests {
  /// The inner hasher absorbs exactly K_I || HeaderI || Encode(M_1) || ... || Encode(M_n),
  /// with the key block once.
  @Test(.disabled("not implemented"))
  func innerStreamMatchesSpecFormula() {
    var function = SequenceFunction<RecordingHash>(hashCustomization: [UInt8]())
    function.append([UInt8]())
    function.append([0x01])
    _ = function.inner.absorbed
    Issue.record("not implemented")
  }

  /// The outer hasher absorbs exactly K_O || HeaderO || S' before any item, and the digest
  /// is SHA-256 of that prefix || EncodeMSBF(n) || EncodeMSBF(L) || inner digest.
  @Test(.disabled("not implemented"))
  func outerStreamMatchesSpecFormula() {
    var function = SequenceFunction<RecordingHash>(hashCustomization: [0x00])
    function.append([0x01])
    let prefix = function.outer.absorbed
    let tail =
      SequenceHashSpec.encodeMSBF(function.count) + SequenceHashSpec.encodeMSBF(32)
      + Array(function.innerDigest())
    _ = (function.finalize(), SHA256.hash(data: prefix + tail))
    Issue.record("not implemented")
  }

  /// Decoding the inner stream right to left by its length suffixes recovers the
  /// original items.
  @Test(.disabled("not implemented"))
  func innerStreamDecodesToOriginalItems() {
    var function = SequenceFunction<RecordingHash>(hashCustomization: [UInt8]())
    function.append([0x01, 0x02])
    _ = function.inner.absorbed
    Issue.record("not implemented")
  }

  /// An item's encoded length is the number of bytes actually absorbed from its regions,
  /// even for a DataProtocol value whose count disagrees with its regions.
  @Test(.disabled("not implemented"))
  func itemLengthComesFromAbsorbedBytes() {
    Issue.record("not implemented")
  }

  /// For SequenceMAC, the inner and outer hashers absorb exactly the spec formula with
  /// K_I = Derive(K, H, 0x55) and K_O = Derive(K, H, 0xaa), each key block once, for
  /// 32-, 64- and 65-byte keys.
  @Test(.disabled("not implemented"))
  func macStreamsMatchSpecFormula() {
    let key = [UInt8](repeating: 0x11, count: 32)
    let function = key.withUnsafeBytes {
      SequenceFunction<RecordingHash>(key: $0, customization: [UInt8](), function: .sequenceMAC)
    }
    _ = (function.inner.absorbed, function.outer.absorbed)
    Issue.record("not implemented")
  }

  /// The customization is read once: len(S) in HeaderO and the S' block come from the same
  /// bytes, even for a DataProtocol value whose count disagrees with its regions.
  @Test(.disabled("not implemented"))
  func customizationLengthAndBlockComeFromSameBytes() {
    Issue.record("not implemented")
  }
}
