// swift-tools-version: 6.2

import PackageDescription

// Swift 6.2 and 6.4 disagree on which standard-library calls need an `unsafe` marker,
// so only 6.4 and later check them; earlier compilers build the same marked source.
#if compiler(>=6.4)
  let memorySafetySettings: [SwiftSetting] = [
    .strictMemorySafety(),
    .treatWarning("StrictMemorySafety", as: .error),
  ]
#else
  let memorySafetySettings: [SwiftSetting] = []
#endif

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
    .package(url: "https://github.com/apple/swift-crypto.git", "5.1.0"..<"6.0.0")
  ],
  targets: [
    .target(
      name: "SequenceHashing",
      dependencies: [.product(name: "Crypto", package: "swift-crypto")],
      swiftSettings: memorySafetySettings
    ),
    .testTarget(
      name: "SequenceHashingTests",
      dependencies: ["SequenceHashing"],
      exclude: ["Fixtures"]
    ),
  ]
)
