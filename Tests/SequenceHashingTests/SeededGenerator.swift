/// SplitMix64 with draws taken straight from its output, so property tests run a fixed seed
/// set without a dependency and a seed gives the same cases on every toolchain.
struct SeededGenerator {
  private var state: UInt64

  init(seed: UInt64) {
    state = seed
  }

  /// The fixed seeds every seeded property test runs.
  static let seeds: [UInt64] = Array(0..<24)

  /// Lengths at and around SHA-256 block multiples, where padding and Derive change shape.
  private static let boundaryLengths = [0, 1, 63, 64, 65, 127, 128, 129]

  mutating func next() -> UInt64 {
    state &+= 0x9e37_79b9_7f4a_7c15
    var mixed = state
    mixed = (mixed ^ (mixed >> 30)) &* 0xbf58_476d_1ce4_e5b9
    mixed = (mixed ^ (mixed >> 27)) &* 0x94d0_49bb_1331_11eb
    return mixed ^ (mixed >> 31)
  }

  /// A value in `range`, uniform up to a negligible modulo bias.
  mutating func nextInt(in range: ClosedRange<Int>) -> Int {
    range.lowerBound + Int(next() % UInt64(range.count))
  }

  /// Random bytes whose length is in `lengths`: half the time a block-boundary length in
  /// that range, otherwise uniform.
  mutating func nextBytes(lengthIn lengths: ClosedRange<Int>) -> [UInt8] {
    let boundaries = Self.boundaryLengths.filter(lengths.contains)
    let length =
      !boundaries.isEmpty && next() % 2 == 0
      ? boundaries[nextInt(in: 0...(boundaries.count - 1))]
      : nextInt(in: lengths)
    return (0..<length).map { _ in UInt8(truncatingIfNeeded: next()) }
  }

  /// Zero to six items of 0 to 130 bytes.
  mutating func nextItems() -> [[UInt8]] {
    (0..<nextInt(in: 0...6)).map { _ in nextBytes(lengthIn: 0...130) }
  }
}
