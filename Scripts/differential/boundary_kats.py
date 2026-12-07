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

import datetime
import json
import os
import shutil
import subprocess
import sys
import tempfile
from typing import Iterator, NamedTuple

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import generate_cases  # noqa: E402

SEED = 20261207
GENERATION_VOTERS = ("model", "py", "go")
RUN_SH = os.path.join(HERE, "run.sh")
FETCH_PINNED = os.path.join(os.path.dirname(HERE), "fetch-pinned.sh")
MODEL = os.path.join(os.path.dirname(HERE), "reference-model", "sequencehash_model.py")
BYTE_STREAM_RULE = (
    "SHA-256(seed as 16 bytes big-endian || counter as 8 bytes big-endian), "
    "counter from 0; read in case order: key, customizer, items"
)

BASE_KEY = 32
BASE_CUSTOMIZER = 16
BASE_ITEM = 3


class MatrixRow(NamedTuple):
    group: str  # "item-length" | "item-count" | "customizer-length" | "key-length" | "cross-product"
    function: str  # "hash" | "mac"
    key_length: int
    customizer_length: int
    item_lengths: tuple[int, ...]


def _row(
    group: str,
    function: str,
    *,
    key: int | None = None,
    customizer: int = BASE_CUSTOMIZER,
    items: tuple[int, ...] = (BASE_ITEM,),
) -> MatrixRow:
    if function == "hash":
        key = 0
    elif key is None:
        key = BASE_KEY
    return MatrixRow(group, function, key, customizer, items)


def matrix() -> list[MatrixRow]:
    """The boundary matrix for SHA-256 (b = 64), in fixture case order."""
    rows: list[MatrixRow] = []

    def both(group: str, **kwargs) -> None:
        rows.extend(_row(group, fn, **kwargs) for fn in ("hash", "mac"))

    for length in (0, 255, 256, 257, 65535, 65536):
        both("item-length", items=(length,))
    for count in (0, 255, 256, 257):
        both("item-count", items=(1,) * count)
    for length in (0, 63, 64, 65, 129, 300):
        both("customizer-length", customizer=length)
    for length in (0, 1, 31, 32, 63, 64, 65, 129, 300):
        rows.append(_row("key-length", "mac", key=length))
    rows.append(_row("cross-product", "mac", key=300, customizer=0))
    both("cross-product", items=(0,) * 256)
    rows.append(_row("cross-product", "mac", key=300, customizer=300))
    both("cross-product", customizer=0, items=())
    return rows


def cases(seed: int, rows: list[MatrixRow]) -> Iterator[dict]:
    """Harness cases (generate_cases.py format) for `rows`, with bytes from one ByteStream(seed)."""
    stream = generate_cases.ByteStream(seed)
    for case_id, row in enumerate(rows):
        yield {
            "id": case_id,
            "function": row.function,
            "key": stream.read(row.key_length).hex(),
            "customizer": stream.read(row.customizer_length).hex(),
            "items": [stream.read(n).hex() for n in row.item_lengths],
        }


def model_outcomes(cases_path: str) -> list[dict]:
    """The model voter's results over `cases_path`: the same py_voter.py model command run.sh runs.

    Raises CalledProcessError if the voter fails."""
    with open(cases_path, "rb") as cases_file:
        done = subprocess.run(
            [sys.executable, "-I", "-B", os.path.join(HERE, "py_voter.py"), "model", MODEL],
            stdin=cases_file,
            capture_output=True,
            check=True,
        )
    return [json.loads(line) for line in done.stdout.decode("utf-8").splitlines()]


def fixture(seed: int, rows: list[MatrixRow], results: list[dict], pins: dict, date: str) -> dict:
    """The fixture document: provenance (generator, seed, byte_stream, spec, peers, generated)
    plus one entry per row with its outcome."""
    if [r["id"] for r in results] != list(range(len(rows))):
        raise ValueError("results do not answer the rows one for one, in order")
    entries = []
    for case_id, (row, result) in enumerate(zip(rows, results)):
        entry = {
            "id": case_id,
            "group": row.group,
            "function": row.function,
            "key_length": row.key_length,
            "customizer_length": row.customizer_length,
            "item_lengths": list(row.item_lengths),
        }
        entry.update({k: v for k, v in result.items() if k != "id"})
        entries.append(entry)
    return {
        "provenance": {
            "generator": "Scripts/differential/boundary_kats.py",
            "seed": seed,
            "byte_stream": BYTE_STREAM_RULE,
            "spec": f"C2SP/C2SP@{pins['spec']}",
            "peers": {"sequencehash-py": pins["py"], "sequencehash-go": pins["go"]},
            "generated": date,
        },
        "cases": entries,
    }


def differences(expected: dict, actual: dict) -> list[str]:
    """What differs between two fixtures, ignoring the generation date: "provenance" (any
    provenance field but `generated`, or the case count) and the ids of differing cases.
    Never outputs."""

    def stable(doc: dict) -> dict:
        return {k: v for k, v in doc["provenance"].items() if k != "generated"}

    found = []
    if stable(expected) != stable(actual) or len(expected["cases"]) != len(actual["cases"]):
        found.append("provenance")
    for want, got in zip(expected["cases"], actual["cases"]):
        if want != got:
            found.append(f"case {want['id']}")
    return found


def _render(doc: dict) -> str:
    provenance = json.dumps(doc["provenance"], indent=2).replace("\n", "\n  ")
    lines = ",\n".join("    " + json.dumps(case) for case in doc["cases"])
    return f'{{\n  "provenance": {provenance},\n  "cases": [\n{lines}\n  ]\n}}\n'


def _pins() -> dict:
    return {
        kind: subprocess.run(
            [FETCH_PINNED, "--sha", kind], capture_output=True, text=True, check=True
        ).stdout.strip()
        for kind in ("spec", "py", "go")
    }


def _regenerate() -> dict | None:
    """The fixture the matrix yields now, or None if the three sources did not all agree."""
    rows = matrix()
    work = tempfile.mkdtemp(prefix="boundary-kats-")
    path = os.path.join(work, "cases.jsonl")
    with open(path, "w", encoding="utf-8") as cases_file:
        for case in cases(SEED, rows):
            cases_file.write(json.dumps(case, separators=(",", ":")) + "\n")
    voters = ",".join(GENERATION_VOTERS)
    if subprocess.run([RUN_SH, "--cases", path, "--voters", voters]).returncode != 0:
        print(
            "the voters did not all agree; rerun locally for details (do not publish them):\n"
            f"  {RUN_SH} --cases {path} --voters {voters} --detail",
            file=sys.stderr,
        )
        return None
    try:
        results = model_outcomes(path)
    finally:
        shutil.rmtree(work)
    today = datetime.date.today().isoformat()
    return fixture(SEED, rows, results, _pins(), today)


def main(argv: list[str]) -> int:
    """write or check. The cases file is written to a private temporary directory and closed,
    then `run.sh --cases <path> --voters model,py,go` (never --detail) runs via subprocess.run.
    A non-zero exit status means the sources did not all agree: nothing is written or passed,
    the directory is kept, and the local rerun command with --detail is printed to stderr.
    check always re-votes."""
    if len(argv) != 2 or argv[0] not in ("write", "check"):
        print(__doc__, file=sys.stderr)
        return 2
    mode, path = argv
    existing = None
    if mode == "check":
        with open(path, encoding="utf-8") as existing_file:
            existing = json.load(existing_file)
    regenerated = _regenerate()
    if regenerated is None:
        return 1
    if existing is None:
        with open(path, "w", encoding="utf-8") as out:
            out.write(_render(regenerated))
        return 0
    found = differences(existing, regenerated)
    if found:
        print("fixture differs: " + ", ".join(found), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
