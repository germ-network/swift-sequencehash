"""Checks the reference model against the spec text and the CCTV vectors.

Run:
  python3 -I -B Scripts/reference-model/test_model.py \
      --spec <sequencehash.md from fetch-pinned.sh spec> \
      --cctv <dir from fetch-cctv.sh> [-v]
Both inputs are required; a missing input fails, never skips.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import sys
import tempfile
import tokenize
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
        self.assertEqual(
            model.encode_msbf(0).hex(),
            "00000000000000000000000000000000",
        )
        self.assertEqual(
            model.encode_msbf(1).hex(),
            "00000000000000000000000000000001",
        )
        self.assertEqual(
            model.encode_msbf(170141183460469231731687303715884105728).hex(),
            "80000000000000000000000000000000",
        )
        self.assertEqual(
            model.encode_msbf(82056233853955569762636142348112307994).hex(),
            "3dbb74aeac45747d1c1a44915219271a",
        )

    def test_encode_msbf_rejects_negative_and_too_large(self):
        """EncodeMSBF rejects -1 and 2^128, as the spec's ERROR examples require."""
        with self.assertRaises(ValueError):
            model.encode_msbf(-1)
        with self.assertRaises(ValueError):
            model.encode_msbf(340282366920938463463374607431768211456)

    def test_encode_lsbf_examples(self):
        """EncodeLSBF matches each spec example, including values >= 2^64."""
        self.assertEqual(
            model.encode_lsbf(0).hex(),
            "00000000000000000000000000000000",
        )
        self.assertEqual(
            model.encode_lsbf(1).hex(),
            "01000000000000000000000000000000",
        )
        self.assertEqual(
            model.encode_lsbf(170141183460469231731687303715884105728).hex(),
            "00000000000000000000000000000080",
        )
        self.assertEqual(
            model.encode_lsbf(82056233853955569762636142348112307994).hex(),
            "1a27195291441a1c7d7445acae74bb3d",
        )

    def test_encode_lsbf_rejects_negative_and_too_large(self):
        """EncodeLSBF rejects -1 and 2^128, as the spec's ERROR examples require."""
        with self.assertRaises(ValueError):
            model.encode_lsbf(-1)
        with self.assertRaises(ValueError):
            model.encode_lsbf(340282366920938463463374607431768211456)

    def test_pad_examples(self):
        """Pad matches the spec for '', 'JJJ', 64 x 'W' and 65 x 'W' at b = 64."""
        self.assertEqual(
            model.pad(b"", 64).hex(),
            "00" * 64,
        )
        self.assertEqual(
            model.pad(b"JJJ", 64).hex(),
            "4a4a4a" + "00" * 61,
        )
        self.assertEqual(
            model.pad(b"W" * 64, 64).hex(),
            "57" * 64,
        )
        self.assertEqual(
            model.pad(b"W" * 65, 64).hex(),
            "57" * 65 + "00" * 63,
        )

    def test_encode_examples(self):
        """Encode matches the spec for '', 'AAA' and 'SEQUENCEHASH'."""
        self.assertEqual(
            model.encode(b"").hex(),
            "00000000000000000000000000000000",
        )
        self.assertEqual(
            model.encode(b"AAA").hex(),
            "41414103000000000000000000000000000000",
        )
        self.assertEqual(
            model.encode(b"SEQUENCEHASH").hex(),
            "53455155454e4345484153480c000000000000000000000000000000",
        )

    def test_derive_examples(self):
        """Derive matches all three spec examples, including hash-then-pad."""
        self.assertEqual(
            model.derive(b"", 0x00).hex(),
            "00" * 64,
        )
        self.assertEqual(
            model.derive(b"W" * 64, 0xFF).hex(),
            "a8" + "57" * 63,
        )
        self.assertEqual(
            model.derive(b"W" * 65, 0x5A).hex(),
            "f26baffba4cd6018bebed0b8ed10bbe3ea892a8dfb03b992d2e270b3eb9faa8a"
            + "00" * 32,
        )


class SpecWorkedExamples(unittest.TestCase):
    """The spec's two worked examples: every listed Encode, EncodeMSBF and intermediate."""

    def test_sequence_hash_worked_example(self):
        """Encode(I_j), EncodeMSBF lines, K_I, K_O, S', headers, inner hash and output match."""
        k = b""
        s = b""
        items = [b"", b"\x01", b"\x02\x02", b"\x03\x03\x03"]

        self.assertEqual(model.encode_msbf(len(k)).hex(), "00000000000000000000000000000000")
        self.assertEqual(model.encode_msbf(len(s)).hex(), "00000000000000000000000000000000")
        self.assertEqual(model.encode_msbf(model.F_SEQHSH).hex(), "00000000000000000000000000000002")
        self.assertEqual(model.encode_msbf(model.L).hex(), "00000000000000000000000000000020")
        self.assertEqual(model.encode_msbf(len(items)).hex(), "00000000000000000000000000000004")

        self.assertEqual(model.encode(items[0]).hex(), "00000000000000000000000000000000")
        self.assertEqual(model.encode(items[1]).hex(), "0101000000000000000000000000000000")
        self.assertEqual(model.encode(items[2]).hex(), "020202000000000000000000000000000000")
        self.assertEqual(model.encode(items[3]).hex(), "03030303000000000000000000000000000000")

        trace = model.sequence_function(k, s, model.F_SEQHSH, items)
        self.assertEqual(trace.k_i.hex(), "55" + "00" * 63)
        self.assertEqual(trace.k_o.hex(), "aa" + "00" * 63)
        self.assertEqual(trace.s_prime.hex(), "00" * 64)
        self.assertEqual(
            trace.inner_header.hex(),
            "5345514853485f4900000000000000000000000000000002"
            "00000000000000000000000000000000" + "00" * 24,
        )
        self.assertEqual(
            trace.outer_header.hex(),
            "5345514853485f4f00000000000000000000000000000002"
            "00000000000000000000000000000000"
            "00000000000000000000000000000000" + "00" * 8,
        )
        self.assertEqual(
            trace.inner_hash.hex(),
            "5af952c4c997d8339b92dd870ce384a75f07fdf3fa65af70f5755fab12b634c6",
        )
        self.assertEqual(
            trace.output.hex(),
            "fe550c163f7ce3e8f636ca8770333c4ce33a1d8424b4f383036d424929111144",
        )
        self.assertEqual(model.sequence_hash(s, items), trace.output)

    def test_sequence_mac_worked_example(self):
        """Encode(I_j), EncodeMSBF lines, K_I, K_O, S', headers, inner hash and output match."""
        k = bytes.fromhex(
            "27ece6764c77eb17e28a4031878198f37ce95207205fba8671390c8d7449dc91"
        )
        s = bytes.fromhex("00000000")
        items = [
            bytes.fromhex("74aee83f30db3fd88d6e31ad41710cb8d9a5dd01aad1d1"),
            bytes.fromhex(
                "f1ed6e58d442903e34571544a8af4f49e86790417916f538746911edbbd34fb9"
            ),
            bytes.fromhex("bd121635c5c732"),
        ]

        self.assertEqual(model.encode_msbf(len(k)).hex(), "00000000000000000000000000000020")
        self.assertEqual(model.encode_msbf(len(s)).hex(), "00000000000000000000000000000004")
        self.assertEqual(model.encode_msbf(model.F_SEQMAC).hex(), "00000000000000000000000000000001")
        self.assertEqual(model.encode_msbf(model.L).hex(), "00000000000000000000000000000020")
        self.assertEqual(model.encode_msbf(len(items)).hex(), "00000000000000000000000000000003")

        self.assertEqual(
            model.encode(items[0]).hex(),
            "74aee83f30db3fd88d6e31ad41710cb8d9a5dd01aad1d117000000000000000000000000000000",
        )
        self.assertEqual(
            model.encode(items[1]).hex(),
            "f1ed6e58d442903e34571544a8af4f49e86790417916f538746911edbbd34fb9"
            "20000000000000000000000000000000",
        )
        self.assertEqual(
            model.encode(items[2]).hex(),
            "bd121635c5c73207000000000000000000000000000000",
        )

        trace = model.sequence_function(k, s, model.F_SEQMAC, items)
        self.assertEqual(
            trace.k_i.hex(),
            "72ece6764c77eb17e28a4031878198f37ce95207205fba8671390c8d7449dc91" + "00" * 32,
        )
        self.assertEqual(
            trace.k_o.hex(),
            "8dece6764c77eb17e28a4031878198f37ce95207205fba8671390c8d7449dc91" + "00" * 32,
        )
        self.assertEqual(trace.s_prime.hex(), "00" * 64)
        self.assertEqual(
            trace.inner_header.hex(),
            "5345514853485f4900000000000000000000000000000001"
            "00000000000000000000000000000020" + "00" * 24,
        )
        self.assertEqual(
            trace.outer_header.hex(),
            "5345514853485f4f00000000000000000000000000000001"
            "00000000000000000000000000000004"
            "00000000000000000000000000000020" + "00" * 8,
        )
        self.assertEqual(
            trace.inner_hash.hex(),
            "f0ee9b4254b026b8200639073bd393aaf83c093f70fe2949aa0c05b33a9bf46d",
        )
        self.assertEqual(
            trace.output.hex(),
            "484ad123ab6f1fea03ac9ae765a38bd34128367f408eada7ff8c21b3cd8515c3",
        )
        self.assertEqual(model.sequence_mac(k, s, items), trace.output)

    def test_four_zero_byte_customizer_differs_from_empty_only_in_header(self):
        """S = 00000000 gives the same S' as S = '' and differs only through len(S) in HeaderO."""
        k = bytes.fromhex(
            "27ece6764c77eb17e28a4031878198f37ce95207205fba8671390c8d7449dc91"
        )
        items = [b"alpha", b"beta"]
        t_zero = model.sequence_function(k, b"\x00\x00\x00\x00", model.F_SEQMAC, items)
        t_empty = model.sequence_function(k, b"", model.F_SEQMAC, items)
        self.assertEqual(t_zero.s_prime, t_empty.s_prime)
        self.assertEqual(t_zero.k_i, t_empty.k_i)
        self.assertEqual(t_zero.k_o, t_empty.k_o)
        self.assertEqual(t_zero.inner_header, t_empty.inner_header)
        self.assertEqual(t_zero.inner_hash, t_empty.inner_hash)
        self.assertNotEqual(t_zero.outer_header, t_empty.outer_header)
        self.assertNotEqual(t_zero.output, t_empty.output)


class SequenceMACKeyLength(unittest.TestCase):
    def test_mac_rejects_keys_shorter_than_32_bytes(self):
        """sequence_mac raises KeyTooShortError for every key length 0 to 31 and accepts 32."""
        for key_len in range(32):
            with self.subTest(key_len=key_len):
                with self.assertRaises(model.KeyTooShortError):
                    model.sequence_mac(b"\x11" * key_len, b"", [b"item"])
        out = model.sequence_mac(b"\x11" * 32, b"", [b"item"])
        self.assertEqual(len(out), 32)


_SPEC_COMMENT_RE = re.compile(r"#\s*spec\b")


def _parse_spec_comments():
    comments = []
    with open(model.__file__, encoding="utf-8") as fh:
        for tok in tokenize.generate_tokens(fh.readline):
            if tok.type == tokenize.COMMENT:
                m = _SPEC_COMMENT_RE.search(tok.string)
                if m:
                    comments.append((tok.start[0], tok.string[m.start():]))
    return comments


def _parse_spec_sections(spec_path: str) -> dict[str, list[str]]:
    sections: dict[str, list[str]] = {}
    stack: list[tuple[int, str, list[str]]] = []
    in_fence = False
    with open(spec_path, encoding="utf-8") as fh:
        for raw_line in fh:
            line = raw_line.rstrip("\r\n")
            if line.lstrip().startswith("```"):
                in_fence = not in_fence
            elif not in_fence:
                m = re.match(r"^(#{1,6})\s+(.+?)\s*$", line)
                if m:
                    level = len(m.group(1))
                    heading = m.group(2).replace("`", "").strip()
                    while stack and stack[-1][0] >= level:
                        _, prev_heading, prev_lines = stack.pop()
                        sections.setdefault(prev_heading, []).append(
                            " ".join(" ".join(prev_lines).split())
                        )
                    stack.append((level, heading, []))
                    continue
            for _, _, body_lines in stack:
                body_lines.append(line)
    while stack:
        _, prev_heading, prev_lines = stack.pop()
        sections.setdefault(prev_heading, []).append(
            " ".join(" ".join(prev_lines).split())
        )
    return sections


class SpecQuotes(unittest.TestCase):
    _COMMENT_RE = re.compile(r'^# spec "([^"]+)": "(.*)"$')

    def test_spec_file_is_the_pinned_revision(self):
        """The --spec file's SHA-256 equals SPEC_SHA256 (sequencehash.md at the pinned commit)."""
        assert SPEC_PATH is not None
        with open(SPEC_PATH, "rb") as fh:
            digest = hashlib.sha256(fh.read()).hexdigest()
        self.assertEqual(digest, SPEC_SHA256)

    def test_every_spec_comment_parses(self):
        """Every spec comment (# spec, #spec, leading or trailing) has the form `# spec "<heading>": "<quote>"`."""
        with tempfile.NamedTemporaryFile("w", encoding="utf-8", suffix=".py") as fh:
            fh.write(
                '"""# spec "Doc": "ignored" """\n'
                'x = 1  # spec "Trailing": "quote"\n'
                '#spec "NoSpace": "quote"\n'
            )
            fh.flush()
            orig_file = model.__file__
            try:
                model.__file__ = fh.name
                synthetic = [text for _, text in _parse_spec_comments()]
            finally:
                model.__file__ = orig_file
        self.assertEqual(
            synthetic,
            ['# spec "Trailing": "quote"', '#spec "NoSpace": "quote"'],
        )

        comments = _parse_spec_comments()
        self.assertGreater(len(comments), 0)
        for lineno, text in comments:
            with self.subTest(line=lineno):
                m = self._COMMENT_RE.match(text)
                self.assertIsNotNone(m, f"malformed # spec comment at line {lineno}: {text!r}")
                assert m is not None
                self.assertTrue(m.group(2).strip(), f"empty quote at line {lineno}")

    def test_every_spec_quote_appears_in_its_section(self):
        """Each quote occurs, whitespace-collapsed, within a section carrying the named heading."""
        assert SPEC_PATH is not None
        sections = _parse_spec_sections(SPEC_PATH)
        for lineno, text in _parse_spec_comments():
            m = self._COMMENT_RE.match(text)
            self.assertIsNotNone(m, f"malformed # spec comment at line {lineno}")
            assert m is not None
            heading, quote = m.group(1), " ".join(m.group(2).split())
            with self.subTest(line=lineno, heading=heading):
                self.assertIn(heading, sections, f"unknown spec heading {heading!r}")
                self.assertTrue(
                    any(quote in body for body in sections[heading]),
                    f"quote at line {lineno} not found under {heading!r}: {quote!r}",
                )

    def test_every_normative_section_is_quoted(self):
        """EncodeMSBF, EncodeLSBF, Pad, Encode, Derive, Function indicators, Header blocks,
        SequenceFunction, SequenceMAC and SequenceHash each have at least one quote."""
        required = {
            "EncodeMSBF",
            "EncodeLSBF",
            "Pad",
            "Encode",
            "Derive",
            "Function indicators",
            "Header blocks",
            "SequenceFunction",
            "SequenceMAC",
            "SequenceHash",
        }
        quoted = set()
        for _, text in _parse_spec_comments():
            m = self._COMMENT_RE.match(text)
            if m:
                quoted.add(m.group(1))
        self.assertEqual(required - quoted, set())


def _load_cctv_vectors(subpath: str) -> list[dict]:
    assert CCTV_DIR is not None
    with open(os.path.join(CCTV_DIR, subpath), encoding="utf-8") as fh:
        return json.load(fh)


class CCTVVectors(unittest.TestCase):
    """CCTV sequencehash SHA-256 vectors at the pinned commit.

    final_output comes from sequence_hash / sequence_mac (the entry points the
    voter uses); inner_hash and both headers from sequence_function.
    """

    def _assert_cctv_match(self, vec: dict, expected_function_id: int) -> None:
        self.assertEqual(vec["hash_name"], "sha256")
        self.assertEqual(vec["function_id"], expected_function_id)
        self.assertFalse(vec["must_fail"])
        k = bytes.fromhex(vec["key"])
        s = bytes.fromhex(vec["customizer"])
        items = [bytes.fromhex(x) for x in vec["inputs"]]
        if expected_function_id == model.F_SEQHSH:
            self.assertEqual(k, b"")
            out = model.sequence_hash(s, items)
        else:
            out = model.sequence_mac(k, s, items)
        trace = model.sequence_function(k, s, expected_function_id, items)
        self.assertEqual(out.hex(), vec["final_output"])
        self.assertEqual(trace.inner_hash.hex(), vec["inner_hash"])
        self.assertEqual(trace.inner_header.hex(), vec["inner_header"])
        self.assertEqual(trace.outer_header.hex(), vec["outer_header"])

    def test_hash_vectors_match(self):
        """All 384 hash vectors: final output, inner hash and both headers."""
        vectors = _load_cctv_vectors(os.path.join("hash", "vectors_sha256.json"))
        self.assertEqual(len(vectors), 384)
        for idx, vec in enumerate(vectors):
            with self.subTest(index=idx):
                self._assert_cctv_match(vec, model.F_SEQHSH)

    def test_mac_vectors_match(self):
        """All 256 MAC vectors without must_fail: final output, inner hash and both headers."""
        all_vectors = _load_cctv_vectors(os.path.join("mac", "vectors_sha256.json"))
        passing = [v for v in all_vectors if not v["must_fail"]]
        self.assertEqual(len(passing), 256)
        for idx, vec in enumerate(passing):
            with self.subTest(index=idx):
                self._assert_cctv_match(vec, model.F_SEQMAC)

    def test_mac_must_fail_vectors_rejected(self):
        """All 128 must_fail MAC vectors raise KeyTooShortError."""
        all_vectors = _load_cctv_vectors(os.path.join("mac", "vectors_sha256.json"))
        failing = [v for v in all_vectors if v["must_fail"]]
        self.assertEqual(len(failing), 128)
        for idx, vec in enumerate(failing):
            with self.subTest(index=idx):
                self.assertEqual(vec["hash_name"], "sha256")
                self.assertEqual(vec["function_id"], model.F_SEQMAC)
                k = bytes.fromhex(vec["key"])
                s = bytes.fromhex(vec["customizer"])
                items = [bytes.fromhex(x) for x in vec["inputs"]]
                self.assertLess(len(k), 32)
                with self.assertRaises(model.KeyTooShortError):
                    model.sequence_mac(k, s, items)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(add_help=False)
    parser.add_argument("--spec", required=True)
    parser.add_argument("--cctv", required=True)
    args, rest = parser.parse_known_args()
    SPEC_PATH, CCTV_DIR = args.spec, args.cctv
    unittest.main(argv=[sys.argv[0], *rest])
