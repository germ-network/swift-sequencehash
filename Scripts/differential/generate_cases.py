"""Seeded, boundary-weighted SequenceHash/SequenceMAC cases as JSON lines.

Each line: {"id": int, "function": "hash" | "mac", "key": hex, "customizer": hex,
"items": [hex, ...]}. The same seed always yields the same bytes, on any
Python 3.9+, because randomness comes from a SHA-256 counter stream rather
than the `random` module.

Usage: python3 -I generate_cases.py --seed N --count M > cases.jsonl
"""

from __future__ import annotations

import argparse
import hashlib
import json
import sys
from typing import Iterator

# SHA-256 (b = 64). Every length field crosses 255/256/257; customizers and
# keys cross the block size; must-fail keys are 0..31. LARGE_LENGTHS cross
# 2^16 and are drawn rarely: at most one large field per case.
ITEM_LENGTHS = (0, 1, 15, 16, 17, 55, 56, 63, 64, 65, 127, 128, 129, 255, 256, 257)
ITEM_COUNTS = (0, 1, 2, 3, 255, 256, 257)
CUSTOMIZER_LENGTHS = (0, 1, 31, 32, 63, 64, 65, 128, 129, 255, 256, 257, 300)
KEY_LENGTHS = (0, 1, 16, 31, 32, 33, 63, 64, 65, 128, 129, 255, 256, 257, 300)
LARGE_LENGTHS = (65_535, 65_536)

# Upper bound on a case's total item bytes: one large item plus 23 items of at
# most 300 bytes (n >= 255 cases use items of at most 4 bytes).
MAX_ITEM_BYTES = 65_536 + 23 * 300


class ByteStream:
    """Deterministic bytes: SHA-256(seed as 16 bytes big-endian || counter as 8 bytes big-endian)."""

    def __init__(self, seed: int) -> None:
        if isinstance(seed, bool) or not isinstance(seed, int) or not (0 <= seed < (1 << 128)):
            raise ValueError(f"seed must be an integer in [0, 2^128): {seed!r}")
        self._seed = seed.to_bytes(16, "big")
        self._ctr = 0
        self._buf = bytearray()

    def read(self, n: int) -> bytes:
        if n < 0:
            raise ValueError(f"read length must be non-negative: {n!r}")
        while len(self._buf) < n:
            block = hashlib.sha256(self._seed + self._ctr.to_bytes(8, "big")).digest()
            self._buf.extend(block)
            self._ctr += 1
        out = bytes(self._buf[:n])
        del self._buf[:n]
        return out

    def below(self, bound: int) -> int:
        """A uniform integer in [0, bound)."""
        if isinstance(bound, bool) or not isinstance(bound, int) or bound <= 0:
            raise ValueError(f"bound must be a positive integer: {bound!r}")
        if bound == 1:
            return 0
        bits = (bound - 1).bit_length()
        nbytes = (bits + 7) // 8
        mask = (1 << bits) - 1
        while True:
            val = int.from_bytes(self.read(nbytes), "big") & mask
            if val < bound:
                return val


def generate(seed: int, count: int) -> Iterator[dict]:
    """Raises ValueError unless 0 <= seed < 2**128."""
    stream = ByteStream(seed)
    if isinstance(count, bool) or not isinstance(count, int) or count < 0:
        raise ValueError(f"count must be a non-negative integer: {count!r}")

    def _iter() -> Iterator[dict]:
        for case_id in range(count):
            fn = "hash" if stream.below(2) == 0 else "mac"
            key = stream.read(stream.below(65)) if fn == "mac" else b""
            customizer = stream.read(stream.below(65))
            items = [stream.read(stream.below(65)) for _ in range(stream.below(6))]
            yield {
                "id": case_id,
                "function": fn,
                "key": key.hex(),
                "customizer": customizer.hex(),
                "items": [item.hex() for item in items],
            }

    return _iter()


def main() -> None:
    parser = argparse.ArgumentParser(description="Generate deterministic SequenceHash/SequenceMAC test cases.")
    parser.add_argument("--seed", type=int, required=True)
    parser.add_argument("--count", type=int, required=True)
    args = parser.parse_args()
    try:
        for case in generate(args.seed, args.count):
            sys.stdout.write(json.dumps(case, separators=(",", ":")) + "\n")
    except ValueError as exc:
        print(f"generate_cases.py: {exc}", file=sys.stderr)
        sys.exit(2)


if __name__ == "__main__":
    main()
