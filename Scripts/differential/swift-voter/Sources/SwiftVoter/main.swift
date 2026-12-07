// Reads cases on stdin and writes results on stdout, through the public
// one-shot APIs: SequenceHash<SHA256>.hash and SequenceMAC<SHA256>.authenticationCode.
// Every case is parsed and validated before the library is called, so a
// protocol error is reported as such rather than as a library failure.
import Crypto
import Foundation
import SequenceHashing

#if canImport(Darwin)
  import Darwin
#elseif canImport(Glibc)
  import Glibc
#endif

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
  case UInt8(ascii: "0")...UInt8(ascii: "9"):
    return byte - UInt8(ascii: "0")
  case UInt8(ascii: "a")...UInt8(ascii: "f"):
    return byte - UInt8(ascii: "a") + 10
  default:
    return nil
  }
}

private func decodeHex(_ hex: String) throws -> Data {
  let utf8 = Array(hex.utf8)
  guard utf8.count % 2 == 0 else {
    throw VoterError.invalidInput("odd hex length")
  }
  var bytes = [UInt8]()
  bytes.reserveCapacity(utf8.count / 2)
  var index = 0
  while index < utf8.count {
    guard let hi = hexNibble(utf8[index]), let lo = hexNibble(utf8[index + 1]) else {
      throw VoterError.invalidInput("invalid hex character")
    }
    bytes.append((hi << 4) | lo)
    index += 2
  }
  return Data(bytes)
}

private let hexAlphabet = Array("0123456789abcdef".utf8)

private func hexDigest(_ digest: SHA256.Digest) -> String {
  var out = [UInt8]()
  out.reserveCapacity(64)
  for byte in digest {
    out.append(hexAlphabet[Int(byte >> 4)])
    out.append(hexAlphabet[Int(byte & 0x0F)])
  }
  return String(decoding: out, as: UTF8.self)
}

private func writeStderr(_ message: String) {
  FileHandle.standardError.write(Data((message + "\n").utf8))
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
      guard key.isEmpty else {
        throw VoterError.invalidInput("case \(input.id): hash case has non-empty key")
      }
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

do {
  try run()
} catch {
  writeStderr("swift-voter: \(error)")
  exit(1)
}
