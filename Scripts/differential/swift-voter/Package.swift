// swift-tools-version: 6.2
// Voter for this package. Separate from the root manifest so the library keeps
// swift-crypto as its only dependency.
import PackageDescription

let package = Package(
  name: "swift-voter",
  platforms: [.macOS(.v10_15)],
  dependencies: [
    .package(name: "swift-sequencehash", path: "../../.."),
    .package(url: "https://github.com/apple/swift-crypto.git", "5.1.0"..<"6.0.0"),
  ],
  targets: [
    .executableTarget(
      name: "SwiftVoter",
      dependencies: [
        .product(name: "SequenceHashing", package: "swift-sequencehash"),
        .product(name: "Crypto", package: "swift-crypto"),
      ]
    )
  ]
)
