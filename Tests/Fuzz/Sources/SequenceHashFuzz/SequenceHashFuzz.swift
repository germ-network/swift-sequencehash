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
    let data = Array(bytes)
    var offset = 0

    func next() -> Int {
      guard offset < data.count else { return 0 }
      defer { offset += 1 }
      return Int(data[offset])
    }
    func take(_ count: Int) -> [UInt8] {
      let end = min(offset + count, data.count)
      defer { offset = end }
      return Array(data[offset..<end])
    }

    let keyLength = next() % 98
    let customizationLength = next() % 131
    tagBitIndex = next()
    let customizationSplit = next()
    key = take(keyLength)
    customization = take(customizationLength)
    customizationSplitOffset = customizationSplit % (customization.count + 1)

    var items: [Item] = []
    while offset < data.count {
      let length = next()
      let split = next()
      let itemBytes = take(length)
      items.append(Item(bytes: itemBytes, splitOffset: split % (itemBytes.count + 1)))
    }
    self.items = items
  }
}

/// Bytes presented to the package as two regions cut at `splitOffset`.
struct TwoRegionBytes: DataProtocol {
  let regions: [ArraySlice<UInt8>]
  private let elements: ArraySlice<UInt8>

  init(_ bytes: [UInt8], splitOffset: Int) {
    elements = bytes[...]
    regions = [bytes[..<splitOffset], bytes[splitOffset...]]
  }

  var startIndex: Int { elements.startIndex }
  var endIndex: Int { elements.endIndex }
  subscript(position: Int) -> UInt8 { elements[position] }
  subscript(bounds: Range<Int>) -> ArraySlice<UInt8> { elements[bounds] }
}

/// Appending items one at a time gives the same digest as the one-shot `hash`.
func checkHashStreamingMatchesOneShot(_ input: FuzzInput) {
  var hash = SequenceHash<SHA256>(customization: input.customization)
  for item in input.items {
    hash.appendItem(item.bytes)
  }
  let oneShot = SequenceHash<SHA256>.hash(
    input.items.map(\.bytes),
    customization: input.customization
  )
  precondition(hash.finalize() == oneShot, "streaming hash differs from one-shot hash")
}

/// Items and a customization supplied as two regions each hash the same as when
/// supplied contiguously, so every length comes from the bytes absorbed.
func checkSplitRegionsMatchContiguous(_ input: FuzzInput) {
  let contiguous = SequenceHash<SHA256>.hash(
    input.items.map(\.bytes),
    customization: input.customization
  )
  let split = SequenceHash<SHA256>.hash(
    input.items.map { TwoRegionBytes($0.bytes, splitOffset: $0.splitOffset) },
    customization: TwoRegionBytes(
      input.customization,
      splitOffset: input.customizationSplitOffset
    )
  )
  precondition(split == contiguous, "split-region hash differs from contiguous hash")
}

/// A key is rejected exactly when it is shorter than 32 bytes. For an accepted key the
/// streaming and one-shot tags agree, the tag verifies, and the tag with bit
/// `tagBitIndex` flipped does not.
func checkMAC(_ input: FuzzInput) {
  let key = SymmetricKey(data: input.key)
  let keyIsTooShort = input.key.count < 32
  let itemBytes = input.items.map(\.bytes)

  let streaming = try? SequenceMAC<SHA256>(key: key, customization: input.customization)
  let oneShotCode = try? SequenceMAC<SHA256>.authenticationCode(
    for: itemBytes,
    using: key,
    customization: input.customization
  )
  precondition((streaming == nil) == keyIsTooShort, "the streaming MAC mishandled a key length")
  precondition((oneShotCode == nil) == keyIsTooShort, "the one-shot code mishandled a key length")
  guard var mac = streaming, let oneShot = oneShotCode else { return }

  for item in itemBytes {
    mac.appendItem(item)
  }
  let tag = Array(mac.finalize())
  precondition(Array(oneShot) == tag, "streaming code differs from one-shot code")
  precondition(mac.isValidAuthenticationCode(tag), "a correct code did not verify")

  var flipped = tag
  flipped[input.tagBitIndex / 8] ^= 1 << UInt8(input.tagBitIndex % 8)
  precondition(!mac.isValidAuthenticationCode(flipped), "a flipped code verified")
}
