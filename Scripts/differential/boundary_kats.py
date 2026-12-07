"""Boundary known-answer fixture: a fixed SHA-256 matrix of the length boundaries
CCTV leaves untested, with outputs on which the from-spec model and both pinned
peers agree. Outcomes are the model voter's results (py_voter.py model, as run.sh
runs it) over a case file, written only after run.sh --cases exits 0 over that same
file with voters model, py and go, i.e. all three agree. Swift never votes, so no fixture value comes only from this package.

Fixture case bytes are not stored: every case's key, customizer and items are
read, in case order and in that field order, from one ByteStream (generate_cases.py)
seeded with the fixture's seed.

Usage:
  python3 -I -B boundary_kats.py write <fixture.json>   regenerate the fixture (today's date)
  python3 -I -B boundary_kats.py check <fixture.json>   regenerate and require equality, except the date
"""

from __future__ import annotations

import sys
from typing import Iterator, NamedTuple

SEED = 20261207
GENERATION_VOTERS = ("model", "py", "go")


class MatrixRow(NamedTuple):
    group: str  # "item-length" | "item-count" | "customizer-length" | "key-length" | "cross-product"
    function: str  # "hash" | "mac"
    key_length: int
    customizer_length: int
    item_lengths: tuple[int, ...]


def matrix() -> list[MatrixRow]:
    """The boundary matrix for SHA-256 (b = 64), in fixture case order."""
    raise NotImplementedError


def cases(seed: int, rows: list[MatrixRow]) -> Iterator[dict]:
    """Harness cases (generate_cases.py format) for `rows`, with bytes from one ByteStream(seed)."""
    raise NotImplementedError


def model_outcomes(cases_path: str) -> list[dict]:
    """The model voter's results over `cases_path`: the same py_voter.py model command run.sh runs.

    Raises CalledProcessError if the voter fails."""
    raise NotImplementedError


def fixture(seed: int, rows: list[MatrixRow], results: list[dict], pins: dict, date: str) -> dict:
    """The fixture document: provenance (generator, seed, byte_stream, spec, peers, generated)
    plus one entry per row with its outcome."""
    raise NotImplementedError


def differences(expected: dict, actual: dict) -> list[str]:
    """What differs between two fixtures, ignoring the generation date: "provenance" (any
    provenance field but `generated`, or the case count) and the ids of differing cases.
    Never outputs."""
    raise NotImplementedError


def main(argv: list[str]) -> int:
    """write or check. The cases file is written to a private temporary directory and closed,
    then `run.sh --cases <path> --voters model,py,go` (never --detail) runs via subprocess.run.
    A non-zero exit status means the sources did not all agree: nothing is written or passed,
    the directory is kept, and the local rerun command with --detail is printed to stderr.
    check always re-votes."""
    raise NotImplementedError


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
