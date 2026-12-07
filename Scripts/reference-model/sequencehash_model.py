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

import hashlib
from typing import Literal, NamedTuple, Sequence

B = 64
L = 32
# spec "Function indicators": "Currently, the only defined function indicators are `F_SEQHSH = 2` (for SequenceHash) and `F_SEQMAC = 1` (for SequenceMAC). Function indicators other than `F_SEQHSH` and `F_SEQMAC` MUST NOT be used."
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


def _encode_uint128(r: int, byteorder: Literal["big", "little"]) -> bytes:
    if isinstance(r, bool) or not isinstance(r, int) or r < 0 or r >= (1 << 128):
        raise ValueError(f"integer out of uint128 range: {r!r}")
    return r.to_bytes(16, byteorder)


def encode_msbf(r: int) -> bytes:
    # spec "EncodeMSBF": "converts a 128-bit unsigned integer `R` into a 16-byte representation `r = [r_0, r_1, ..., r_15]` such that `sum([r[15 - i] * 2 ^ (8 * i) for i in 0 ... 15]) == R`"
    # spec "EncodeMSBF": "Negative values or values too large to be represented as an unsigned 128-bit integer MUST be rejected."
    return _encode_uint128(r, "big")


def encode_lsbf(r: int) -> bytes:
    # spec "EncodeLSBF": "converts a 128-bit unsigned integer `R` into a 16-byte representation `r = [r_0, r_1, ..., r_15]` such that `sum([r[i] * 2 ^ (8 * i) for i in 0 ... 15]) == R`"
    # spec "EncodeLSBF": "Negative values or values too large to be represented as an unsigned 128-bit integer MUST be rejected."
    return _encode_uint128(r, "little")


def pad(s: bytes, b: int) -> bytes:
    # spec "Pad": "`Pad(S, b) = S` if `len(S) % b == 0` and `len(S) > 0`; otherwise, `Pad(S, b) = S || 00 || ... || 00`, where the number of zero bytes is equal to `b - (len(S) % b)`. Note that the empty string is padded to a full block of zeroes: `Pad('', b) = 00 * b`."
    if b <= 0:
        raise ValueError(f"block size must be positive: {b!r}")
    if len(s) == 0:
        return b"\x00" * b
    rem = len(s) % b
    return bytes(s) if rem == 0 else bytes(s) + b"\x00" * (b - rem)


def encode(x: bytes) -> bytes:
    # spec "Encode": "That is, `Encode(x) = x || EncodeLSBF(len(x))`."
    # spec "Encode": "Note that empty bytestrings are NOT ignored. They are encoded as having length zero."
    return bytes(x) + encode_lsbf(len(x))


def derive(i: bytes, t: int) -> bytes:
    # spec "Derive": "if len(I) <= b: I' = Pad(I, b) else: I' = Pad(H(I), b) I'[0] = I'[0] ⊕ t return I'"
    if isinstance(t, bool) or not isinstance(t, int) or not (0 <= t <= 0xFF):
        raise ValueError(f"tweak must be a byte: {t!r}")
    block = bytearray(pad(i, B) if len(i) <= B else pad(hashlib.sha256(i).digest(), B))
    block[0] ^= t
    return bytes(block)


def header_i(b: int, f: int, k: bytes) -> bytes:
    # spec "Header blocks": "HeaderI(b, F, K): return Pad( 'SEQHSH_I' || EncodeMSBF(F) || EncodeMSBF(len(K)), b)"
    return pad(b"SEQHSH_I" + encode_msbf(f) + encode_msbf(len(k)), b)


def header_o(b: int, f: int, s: bytes, k: bytes) -> bytes:
    # spec "Header blocks": "HeaderO(b, F, S, K): return Pad( 'SEQHSH_O' || EncodeMSBF(F) || EncodeMSBF(len(S)) || EncodeMSBF(len(K)), b)"
    return pad(b"SEQHSH_O" + encode_msbf(f) + encode_msbf(len(s)) + encode_msbf(len(k)), b)


def sequence_function(k: bytes, s: bytes, f: int, items: Sequence[bytes]) -> Trace:
    # spec "SequenceFunction": "`K_I = Derive(K, H, 0x55)` and `K_O = Derive(K, H, 0xaa)`, and `S' = Derive(S, H, 0x00)`"
    # spec "SequenceFunction": "SequenceFunction(H, K, S, F; M_1, M_2, ..., M_n) = H( K_O || HeaderO(b, F, S, K) || S' || EncodeMSBF(n) || EncodeMSBF(L) || H( K_I || HeaderI(b, F, K) || Encode(M_1) || ... || Encode(M_n) ) )"
    if f not in (F_SEQMAC, F_SEQHSH):
        raise ValueError(f"unsupported function indicator: {f!r}")
    k_i = derive(k, 0x55)
    k_o = derive(k, 0xAA)
    s_prime = derive(s, 0x00)
    inner_hdr = header_i(B, f, k)
    outer_hdr = header_o(B, f, s, k)
    inner = hashlib.sha256()
    inner.update(k_i)
    inner.update(inner_hdr)
    for item in items:
        inner.update(encode(item))
    inner_hash = inner.digest()
    outer = hashlib.sha256()
    outer.update(k_o)
    outer.update(outer_hdr)
    outer.update(s_prime)
    outer.update(encode_msbf(len(items)))
    outer.update(encode_msbf(L))
    outer.update(inner_hash)
    return Trace(k_i, k_o, s_prime, inner_hdr, outer_hdr, inner_hash, outer.digest())


def sequence_mac(k: bytes, s: bytes, items: Sequence[bytes]) -> bytes:
    # spec "SequenceMAC": "SequenceMAC(H, K, S; M_1, ..., M_n) = SequenceFunction(H, K, S, F_SEQMAC; M_1, ..., M_n) IFF len(K) >= 32"
    # spec "SequenceMAC": "Implementations MUST reject `K` if `len(K) < 32`; initialization of SequenceMAC MUST fail."
    if len(k) < 32:
        raise KeyTooShortError("SequenceMAC key must be at least 32 bytes")
    return sequence_function(k, s, F_SEQMAC, items).output


def sequence_hash(s: bytes, items: Sequence[bytes]) -> bytes:
    # spec "SequenceHash": "SequenceHash(H, S; M_1, ..., M_n) = SequenceFunction(H, '', S, F_SEQHSH; M_1, ..., M_n)"
    return sequence_function(b"", s, F_SEQHSH, items).output
