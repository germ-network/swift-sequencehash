// swift-tools-version: 6.2
// libFuzzer target for this package. Separate from the root manifest so the library
// keeps swift-crypto as its only dependency. Linux, or a swift.org toolchain on macOS:
//   swift build -c release --sanitize=fuzzer --sanitize=address
import PackageDescription

let package = Package(
  name: "sequencehash-fuzz",
  platforms: [.macOS(.v10_15)],
  dependencies: [
    .package(name: "swift-sequencehash", path: "../.."),
    .package(url: "https://github.com/apple/swift-crypto.git", "5.1.0"..<"6.0.0"),
  ],
  targets: [
    .executableTarget(
      name: "SequenceHashFuzz",
      dependencies: [
        .product(name: "SequenceHashing", package: "swift-sequencehash"),
        .product(name: "Crypto", package: "swift-crypto"),
      ]
    )
  ]
)
