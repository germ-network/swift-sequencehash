// swift-tools-version: 6.2

import PackageDescription

let package = Package(
  name: "swift-sequencehash",
  platforms: [
    .macOS(.v10_15),
    .iOS("13.2"),
    .watchOS("6.1"),
    .tvOS("13.2"),
    .macCatalyst("13.2"),
  ],
  products: [
    .library(name: "SequenceHashing", targets: ["SequenceHashing"])
  ],
  dependencies: [
    .package(url: "https://github.com/apple/swift-crypto.git", "5.0.0"..<"6.0.0")
  ],
  targets: [
    .target(
      name: "SequenceHashing",
      dependencies: [.product(name: "Crypto", package: "swift-crypto")],
      swiftSettings: [
        .strictMemorySafety(),
        .treatWarning("StrictMemorySafety", as: .error),
      ]
    ),
    .testTarget(
      name: "SequenceHashingTests",
      dependencies: ["SequenceHashing"],
      exclude: ["Fixtures"]
    ),
  ]
)
