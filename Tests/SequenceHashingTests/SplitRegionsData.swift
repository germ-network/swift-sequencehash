import Foundation

/// A Collection whose `regions` are given separately from its elements. With regions that
/// concatenate to the elements it is an honest multi-region value; with regions that hold
/// different bytes (and a different count) it lets tests verify which view the engine reads.
struct SplitRegionsData: DataProtocol {
  private let elements: ArraySlice<UInt8>
  let regions: [[UInt8]]

  init(elements: ArraySlice<UInt8>, regions: [[UInt8]]) {
    self.elements = elements
    self.regions = regions
  }

  var startIndex: Int { elements.startIndex }
  var endIndex: Int { elements.endIndex }

  subscript(position: Int) -> UInt8 { elements[position] }

  subscript(bounds: Range<Int>) -> SplitRegionsData {
    SplitRegionsData(elements: elements[bounds], regions: regions)
  }
}
