"""Seeded, boundary-weighted SequenceHash/SequenceMAC cases as JSON lines.

Each line: {"id": int, "function": "hash" | "mac", "key": hex, "customizer": hex,
"items": [hex, ...]}. The same seed always yields the same bytes, on any
Python 3.9+, because randomness comes from a SHA-256 counter stream rather
than the `random` module.

Usage: python3 -I generate_cases.py --seed N --count M > cases.jsonl
"""

from __future__ import annotations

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
        raise NotImplementedError

    def read(self, n: int) -> bytes:
        raise NotImplementedError

    def below(self, bound: int) -> int:
        """A uniform integer in [0, bound)."""
        raise NotImplementedError


def generate(seed: int, count: int) -> Iterator[dict]:
    """Raises ValueError unless 0 <= seed < 2**128."""
    raise NotImplementedError


def main() -> None:
    raise NotImplementedError


if __name__ == "__main__":
    main()
