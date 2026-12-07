import Crypto
import Foundation
import SequenceHashing

/// Any input must run every check to completion; a failed check or a trap is a finding.
@_cdecl("LLVMFuzzerTestOneInput")
func fuzzOneInput(_ start: UnsafeRawPointer, _ count: Int) -> CInt {
  let input = FuzzInput(decoding: UnsafeRawBufferPointer(start: start, count: count))
  checkHashStreamingMatchesOneShot(input)
  checkSplitRegionsMatchContiguous(input)
  checkMAC(input)
  return 0
}

/// A key, a customization and items decoded from fuzz bytes. Every byte string decodes.
///
/// Layout: byte 0 gives the key length (modulo 98) and byte 1 the customization length
/// (modulo 131), so the 32-byte key floor and the 64/65-byte block boundary are cheap to
/// reach; byte 2 gives the tag bit to flip and byte 3 the customization split. Then the
/// key and customization bytes, then for each item a length byte, a split byte and the
/// item bytes. A length is cut short where the input ends.
struct FuzzInput {
  struct Item {
    let bytes: [UInt8]
    /// Where `bytes` is cut into two regions, in `0...bytes.count`.
    let splitOffset: Int
  }

  let key: [UInt8]
  let customization: [UInt8]
  /// Where `customization` is cut into two regions, in `0...customization.count`.
  let customizationSplitOffset: Int
  let items: [Item]
  /// The bit of a 32-byte tag to flip, in `0..<256`.
  let tagBitIndex: Int

  init(decoding bytes: UnsafeRawBufferPointer) {
    fatalError("pending")
  }
}

/// Bytes presented to the package as two regions cut at `splitOffset`.
struct TwoRegionBytes: DataProtocol {
  let regions: [ArraySlice<UInt8>]
  private let elements: ArraySlice<UInt8>

  init(_ bytes: [UInt8], splitOffset: Int) {
    fatalError("pending")
  }

  var startIndex: Int { elements.startIndex }
  var endIndex: Int { elements.endIndex }
  subscript(position: Int) -> UInt8 { elements[position] }
  subscript(bounds: Range<Int>) -> ArraySlice<UInt8> { elements[bounds] }
}

/// Appending items one at a time gives the same digest as the one-shot `hash`.
func checkHashStreamingMatchesOneShot(_ input: FuzzInput) {
  fatalError("pending")
}

/// Items and a customization supplied as two regions each hash the same as when
/// supplied contiguously, so every length comes from the bytes absorbed.
func checkSplitRegionsMatchContiguous(_ input: FuzzInput) {
  fatalError("pending")
}

/// A key is rejected exactly when it is shorter than 32 bytes. For an accepted key the
/// streaming and one-shot tags agree, the tag verifies, and the tag with bit
/// `tagBitIndex` flipped does not.
func checkMAC(_ input: FuzzInput) {
  fatalError("pending")
}
