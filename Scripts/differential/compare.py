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

import argparse
import contextlib
import json
import re
import sys
from typing import Iterable, Iterator, Mapping, NamedTuple, Sequence

_HEX_RE = re.compile(r"^[0-9a-f]{64}\Z")
_SENTINEL = object()


class Divergence(NamedTuple):
    case_id: int
    outcomes: Mapping[str, dict]  # voter name -> its result record


class ProtocolError(Exception):
    """Results that don't line up with the cases: wrong count, wrong id, bad record."""


def _validate_record(rec: object, expected_id: int, voter: str) -> tuple[str, str]:
    if not isinstance(rec, dict):
        raise ProtocolError(f"{voter}: record for case {expected_id} is not an object")
    rec_id = rec.get("id")
    if isinstance(rec_id, bool) or not isinstance(rec_id, int) or rec_id != expected_id:
        raise ProtocolError(f"{voter}: expected id {expected_id}, got {rec_id!r}")
    keys = set(rec.keys())
    if keys == {"id", "output"} and isinstance(rec["output"], str) and _HEX_RE.match(rec["output"]):
        return ("output", rec["output"])
    if keys == {"id", "reject"} and rec["reject"] == "key-too-short":
        return ("reject", "key-too-short")
    raise ProtocolError(f"{voter}: malformed record on case {expected_id}")


def _compare_streams(
    case_ids: Iterable[int],
    voter_streams: Mapping[str, Iterator[object]],
) -> tuple[int, int, int, list[Divergence]]:
    voters = list(voter_streams)
    if len(voters) < 2:
        raise ProtocolError("fewer than two voters")
    counts = {"output": 0, "reject": 0}
    total = 0
    divergences: list[Divergence] = []
    for case_id in case_ids:
        total += 1
        row: dict[str, dict] = {}
        seen: set[tuple[str, str]] = set()
        for voter in voters:
            rec = next(voter_streams[voter], _SENTINEL)
            if rec is _SENTINEL:
                raise ProtocolError(f"{voter}: missing result for case {case_id}")
            seen.add(_validate_record(rec, case_id, voter))
            row[voter] = rec  # type: ignore[assignment]
        if len(seen) > 1:
            divergences.append(Divergence(case_id=case_id, outcomes=row))
        else:
            counts[next(iter(seen))[0]] += 1
    if total == 0:
        raise ProtocolError("zero cases")
    for voter in voters:
        if next(voter_streams[voter], _SENTINEL) is not _SENTINEL:
            raise ProtocolError(f"{voter}: extra result after last case")
    return total, counts["output"], counts["reject"], divergences


def compare(case_ids: Sequence[int], results: Mapping[str, Sequence[dict]]) -> list[Divergence]:
    _, _, _, divergences = _compare_streams(case_ids, {k: iter(v) for k, v in results.items()})
    return divergences


def _iter_jsonl(fh: Iterable[str], label: str) -> Iterator[object]:
    for lineno, line in enumerate(fh, 1):
        try:
            yield json.loads(line)
        except json.JSONDecodeError as exc:
            raise ProtocolError(f"{label}:{lineno}: invalid JSON: {exc}") from exc


def _iter_case_ids(fh: Iterable[str]) -> Iterator[int]:
    for obj in _iter_jsonl(fh, "cases"):
        if not isinstance(obj, dict) or isinstance(obj.get("id"), bool) or not isinstance(obj.get("id"), int):
            raise ProtocolError("case missing integer id")
        yield obj["id"]


def main() -> None:
    parser = argparse.ArgumentParser(description="Compare differential voter JSONL results.")
    parser.add_argument("--cases", required=True)
    parser.add_argument("--detail", action="store_true")
    parser.add_argument("voters", nargs="*", help="NAME=results.jsonl")
    args = parser.parse_args()
    try:
        paths: dict[str, str] = {}
        for spec in args.voters:
            if "=" not in spec:
                raise ProtocolError(f"expected NAME=path, got {spec!r}")
            name, path = spec.split("=", 1)
            if not name or name in paths:
                raise ProtocolError(f"invalid or duplicate voter name: {name!r}")
            paths[name] = path
        with contextlib.ExitStack() as stack:
            streams = {n: _iter_jsonl(stack.enter_context(open(p, encoding="utf-8")), n) for n, p in paths.items()}
            case_ids = _iter_case_ids(stack.enter_context(open(args.cases, encoding="utf-8")))
            total, agreed_out, agreed_rej, divergences = _compare_streams(case_ids, streams)
    except (ProtocolError, OSError) as exc:
        msg = str(exc) if args.detail else "protocol error (rerun with --detail)"
        print(f"compare.py: {msg}", file=sys.stderr)
        sys.exit(1)

    print(f"cases={total} agreed_output={agreed_out} agreed_reject={agreed_rej} divergent={len(divergences)}")
    if divergences:
        print("divergent_ids=" + ",".join(str(d.case_id) for d in divergences))
        if args.detail:
            for d in divergences:
                print(f"case {d.case_id}:")
                for voter, rec in d.outcomes.items():
                    val = f"output={rec['output']}" if "output" in rec else f"reject={rec['reject']}"
                    print(f"  {voter}: {val}")
        sys.exit(1)


if __name__ == "__main__":
    main()
