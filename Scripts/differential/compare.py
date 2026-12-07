"""Requires every voter to agree on every case.

Each voter writes one JSON line per case, in case order, with exactly the
keys {"id": int, "output": 64 lowercase hex} or {"id": int, "reject":
"key-too-short"}. Line i must answer case i. An invalid record, a count or id
mismatch, zero cases or fewer than two voters is a ProtocolError.

Without --detail, prints only aggregates over cases: the case count, agreed
cases by outcome kind, and the ids of divergent cases (what public CI logs
show), never anything per voter. With --detail, also prints each
voter's outcome for every divergent case. Exit status 1 on any divergence or
error.

Usage: python3 -I -B compare.py --cases cases.jsonl [--detail] NAME=results.jsonl ...
"""

from __future__ import annotations

from typing import Mapping, NamedTuple, Sequence


class Divergence(NamedTuple):
    case_id: int
    outcomes: Mapping[str, dict]  # voter name -> its result record


class ProtocolError(Exception):
    """Results that don't line up with the cases: wrong count, wrong id, bad record."""


def compare(case_ids: Sequence[int], results: Mapping[str, Sequence[dict]]) -> list[Divergence]:
    raise NotImplementedError


def main() -> None:
    raise NotImplementedError


if __name__ == "__main__":
    main()
