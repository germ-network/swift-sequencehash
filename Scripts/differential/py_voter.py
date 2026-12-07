"""Voter for the Python implementations: the reference model or the Python peer.

Reads cases (generate_cases.py format) on stdin and writes results
(compare.py format) on stdout. A too-short MAC key maps to "reject": the
model's KeyTooShortError, or the peer's ValueError with exactly the message
"Key length too short" (the peer raises ValueError elsewhere too). The peer's
key-length warning is a peer choice and is silenced. Any other exception ends
the process with a non-zero status.

Usage:
  python3 -I -B py_voter.py model <path to sequencehash_model.py>
  python3 -I -B py_voter.py peer  <path to the peer's sequencehash.py>
"""

from __future__ import annotations

import argparse
import importlib.util
import json
import sys
from types import ModuleType
import warnings


def _load_module(name: str, path: str) -> ModuleType:
    spec = importlib.util.spec_from_file_location(name, path)
    if spec is None or spec.loader is None:
        raise ImportError(f"cannot load module from {path}")
    mod = importlib.util.module_from_spec(spec)
    sys.modules[name] = mod
    spec.loader.exec_module(mod)
    return mod


def _eval_model(mod: ModuleType, case: dict) -> dict:
    case_id = case["id"]
    fn = case["function"]
    key = bytes.fromhex(case["key"])
    customizer = bytes.fromhex(case["customizer"])
    items = [bytes.fromhex(x) for x in case["items"]]
    if fn == "hash":
        if key:
            raise ValueError(f"hash case {case_id} has non-empty key")
        return {"id": case_id, "output": mod.sequence_hash(customizer, items).hex()}
    if fn == "mac":
        try:
            out = mod.sequence_mac(key, customizer, items)
        except mod.KeyTooShortError:
            return {"id": case_id, "reject": "key-too-short"}
        return {"id": case_id, "output": out.hex()}
    raise ValueError(f"unknown function: {fn!r}")


def _eval_peer(mod: ModuleType, case: dict) -> dict:
    case_id = case["id"]
    fn = case["function"]
    key = bytes.fromhex(case["key"])
    customizer = bytes.fromhex(case["customizer"])
    items = [bytes.fromhex(x) for x in case["items"]]
    if fn == "hash":
        if key:
            raise ValueError(f"hash case {case_id} has non-empty key")
        inst = mod.SequenceHash.new("sha256")
    elif fn == "mac":
        try:
            inst = mod.SequenceMAC.new(key, "sha256")
        except ValueError as exc:
            if str(exc) == "Key length too short":
                return {"id": case_id, "reject": "key-too-short"}
            raise
    else:
        raise ValueError(f"unknown function: {fn!r}")
    for item in items:
        inst.add(item)
    return {"id": case_id, "output": inst.result_with_customizer(customizer).hex()}


def main() -> None:
    parser = argparse.ArgumentParser(description="Run Python SequenceHash/SequenceMAC voter.")
    parser.add_argument("mode", choices=("model", "peer"))
    parser.add_argument("path")
    args = parser.parse_args()
    mod = _load_module("sequencehash_voter_target", args.path)
    if args.mode == "peer":
        warnings.filterwarnings("ignore", category=UserWarning)
        evaluator = _eval_peer
    else:
        evaluator = _eval_model
    for line in sys.stdin:
        case = json.loads(line)
        rec = evaluator(mod, case)
        sys.stdout.write(json.dumps(rec, separators=(",", ":")) + "\n")


if __name__ == "__main__":
    main()
