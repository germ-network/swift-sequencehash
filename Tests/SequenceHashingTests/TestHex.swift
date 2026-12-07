enum TestHex {
  static func bytes(_ hex: String) -> [UInt8] {
    precondition(hex.count.isMultiple(of: 2), "Hex string must have even length")
    var result: [UInt8] = []
    result.reserveCapacity(hex.count / 2)
    var index = hex.startIndex
    while index < hex.endIndex {
      let next = hex.index(index, offsetBy: 2)
      guard let byte = UInt8(hex[index..<next], radix: 16) else {
        preconditionFailure("Invalid hex byte: \(hex[index..<next])")
      }
      result.append(byte)
      index = next
    }
    return result
  }
}
