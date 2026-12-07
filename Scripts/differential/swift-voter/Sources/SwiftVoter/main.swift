// Reads cases on stdin and writes results on stdout, through the public
// one-shot APIs: SequenceHash<SHA256>.hash and SequenceMAC<SHA256>.authenticationCode.
// Every case is parsed and validated before the library is called, so a
// protocol error is reported as such rather than as a library failure.
import Crypto
import Foundation
import SequenceHashing

private struct CaseInput: Decodable {
  let id: Int
  let function: String
  let key: String
  let customizer: String
  let items: [String]
}

private enum VoterError: Error {
  case invalidInput(String)
}

private func hexNibble(_ byte: UInt8) -> UInt8? {
  switch byte {
  case UInt8(ascii: "0")...UInt8(ascii: "9"): byte - UInt8(ascii: "0")
  case UInt8(ascii: "a")...UInt8(ascii: "f"): byte - UInt8(ascii: "a") + 10
  default: nil
  }
}

private func decodeHex(_ hex: String) throws -> Data {
  let utf8 = Array(hex.utf8)
  guard utf8.count.isMultiple(of: 2) else {
    throw VoterError.invalidInput("odd hex length")
  }
  var bytes = [UInt8]()
  for i in stride(from: 0, to: utf8.count, by: 2) {
    guard let hi = hexNibble(utf8[i]), let lo = hexNibble(utf8[i + 1]) else {
      throw VoterError.invalidInput("invalid hex character")
    }
    bytes.append((hi << 4) | lo)
  }
  return Data(bytes)
}

private func hexDigest(_ digest: SHA256.Digest) -> String {
  digest.map { ($0 < 16 ? "0" : "") + String($0, radix: 16) }.joined()
}

private func run() throws {
  let decoder = JSONDecoder()
  while let line = readLine(strippingNewline: true) {
    let input = try decoder.decode(CaseInput.self, from: Data(line.utf8))
    let key = try decodeHex(input.key)
    let customizer = try decodeHex(input.customizer)
    let items = try input.items.map(decodeHex)

    switch input.function {
    case "hash":
      let digest = SequenceHash<SHA256>.hash(items, customization: customizer)
      print("{\"id\":\(input.id),\"output\":\"\(hexDigest(digest))\"}")
    case "mac":
      do {
        let digest = try SequenceMAC<SHA256>.authenticationCode(
          for: items,
          using: SymmetricKey(data: key),
          customization: customizer
        )
        print("{\"id\":\(input.id),\"output\":\"\(hexDigest(digest))\"}")
      } catch SequenceMACError.keyTooShort {
        print("{\"id\":\(input.id),\"reject\":\"key-too-short\"}")
      }
    default:
      throw VoterError.invalidInput("case \(input.id): unknown function '\(input.function)'")
    }
  }
}

try run()
