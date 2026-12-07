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


def main() -> None:
    raise NotImplementedError


if __name__ == "__main__":
    main()
