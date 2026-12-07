"""SequenceHash and SequenceMAC, written from the C2SP spec text only.

Source: C2SP/C2SP sequencehash.md at 3bc97b2329fee167f7ff39efbbbc316c84876105.
Each `# spec "<heading>": "<quote>"` comment quotes the spec. The quote runs
to the last `"` on the line and must occur within a section with that heading
(backticks dropped from the heading), comparing with every whitespace run
collapsed to one space. test_model.py checks every such comment.

This is an oracle for tests, not an authority: the spec text decides.
SHA-256 only (b = 64, L = 32), the one hash this package supports.
Python 3.9+, standard library only.
"""

from __future__ import annotations

from typing import NamedTuple, Sequence

B = 64
L = 32
F_SEQMAC = 1
F_SEQHSH = 2


class KeyTooShortError(ValueError):
    """SequenceMAC was given a key shorter than 32 bytes."""


class Trace(NamedTuple):
    """The keyed and header blocks, inner hash and output of one evaluation."""

    k_i: bytes
    k_o: bytes
    s_prime: bytes
    inner_header: bytes
    outer_header: bytes
    inner_hash: bytes
    output: bytes


def encode_msbf(r: int) -> bytes:
    raise NotImplementedError


def encode_lsbf(r: int) -> bytes:
    raise NotImplementedError


def pad(s: bytes, b: int) -> bytes:
    raise NotImplementedError


def encode(x: bytes) -> bytes:
    raise NotImplementedError


def derive(i: bytes, t: int) -> bytes:
    raise NotImplementedError


def header_i(b: int, f: int, k: bytes) -> bytes:
    raise NotImplementedError


def header_o(b: int, f: int, s: bytes, k: bytes) -> bytes:
    raise NotImplementedError


def sequence_function(k: bytes, s: bytes, f: int, items: Sequence[bytes]) -> Trace:
    raise NotImplementedError


def sequence_mac(k: bytes, s: bytes, items: Sequence[bytes]) -> bytes:
    raise NotImplementedError


def sequence_hash(s: bytes, items: Sequence[bytes]) -> bytes:
    raise NotImplementedError
