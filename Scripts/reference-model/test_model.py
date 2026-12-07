"""Checks the reference model against the spec text and the CCTV vectors.

Run:
  python3 -I -B Scripts/reference-model/test_model.py \
      --spec <sequencehash.md from fetch-pinned.sh spec> \
      --cctv <dir from fetch-cctv.sh> [-v]
Both inputs are required; a missing input fails, never skips.
"""

from __future__ import annotations

import argparse
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import sequencehash_model as model  # noqa: E402,F401

SPEC_SHA256 = "63a3db48455cf3643203ac8665720042ae1f62498e374351b0d228ec4157f101"
SPEC_PATH: str | None = None
CCTV_DIR: str | None = None


class SpecInlineExamples(unittest.TestCase):
    """Every inline example in the spec's support-function sections."""

    def test_encode_msbf_examples(self):
        """EncodeMSBF matches each spec example, including values >= 2^64."""
        self.fail("not implemented")

    def test_encode_msbf_rejects_negative_and_too_large(self):
        """EncodeMSBF rejects -1 and 2^128, as the spec's ERROR examples require."""
        self.fail("not implemented")

    def test_encode_lsbf_examples(self):
        """EncodeLSBF matches each spec example, including values >= 2^64."""
        self.fail("not implemented")

    def test_encode_lsbf_rejects_negative_and_too_large(self):
        """EncodeLSBF rejects -1 and 2^128, as the spec's ERROR examples require."""
        self.fail("not implemented")

    def test_pad_examples(self):
        """Pad matches the spec for '', 'JJJ', 64 x 'W' and 65 x 'W' at b = 64."""
        self.fail("not implemented")

    def test_encode_examples(self):
        """Encode matches the spec for '', 'AAA' and 'SEQUENCEHASH'."""
        self.fail("not implemented")

    def test_derive_examples(self):
        """Derive matches all three spec examples, including hash-then-pad."""
        self.fail("not implemented")


class SpecWorkedExamples(unittest.TestCase):
    """The spec's two worked examples: every listed Encode, EncodeMSBF and intermediate."""

    def test_sequence_hash_worked_example(self):
        """Encode(I_j), EncodeMSBF lines, K_I, K_O, S', headers, inner hash and output match."""
        self.fail("not implemented")

    def test_sequence_mac_worked_example(self):
        """Encode(I_j), EncodeMSBF lines, K_I, K_O, S', headers, inner hash and output match."""
        self.fail("not implemented")

    def test_four_zero_byte_customizer_differs_from_empty_only_in_header(self):
        """S = 00000000 gives the same S' as S = '' and differs only through len(S) in HeaderO."""
        self.fail("not implemented")


class SequenceMACKeyLength(unittest.TestCase):
    def test_mac_rejects_keys_shorter_than_32_bytes(self):
        """sequence_mac raises KeyTooShortError for every key length 0 to 31 and accepts 32."""
        self.fail("not implemented")


class SpecQuotes(unittest.TestCase):
    def test_spec_file_is_the_pinned_revision(self):
        """The --spec file's SHA-256 equals SPEC_SHA256 (sequencehash.md at the pinned commit)."""
        self.fail("not implemented")

    def test_every_spec_comment_parses(self):
        """Every model line whose stripped text starts `# spec` has the form `# spec "<heading>": "<quote>"`."""
        self.fail("not implemented")

    def test_every_spec_quote_appears_in_its_section(self):
        """Each quote occurs, whitespace-collapsed, within a section carrying the named heading."""
        self.fail("not implemented")

    def test_every_normative_section_is_quoted(self):
        """EncodeMSBF, EncodeLSBF, Pad, Encode, Derive, Function indicators, Header blocks,
        SequenceFunction, SequenceMAC and SequenceHash each have at least one quote."""
        self.fail("not implemented")


class CCTVVectors(unittest.TestCase):
    """CCTV sequencehash SHA-256 vectors at the pinned commit.

    final_output comes from sequence_hash / sequence_mac (the entry points the
    voter uses); inner_hash and both headers from sequence_function.
    """

    def test_hash_vectors_match(self):
        """All 384 hash vectors: final output, inner hash and both headers."""
        self.fail("not implemented")

    def test_mac_vectors_match(self):
        """All 256 MAC vectors without must_fail: final output, inner hash and both headers."""
        self.fail("not implemented")

    def test_mac_must_fail_vectors_rejected(self):
        """All 128 must_fail MAC vectors raise KeyTooShortError."""
        self.fail("not implemented")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(add_help=False)
    parser.add_argument("--spec", required=True)
    parser.add_argument("--cctv", required=True)
    args, rest = parser.parse_known_args()
    SPEC_PATH, CCTV_DIR = args.spec, args.cctv
    unittest.main(argv=[sys.argv[0], *rest])
