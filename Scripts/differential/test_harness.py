"""Checks the case generator, the comparator, and that the harness catches a
broken implementation.

Run: python3 -I -B Scripts/differential/test_harness.py [-v]
"""

from __future__ import annotations

import hashlib
import json
import os
import subprocess
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import compare  # noqa: E402,F401
import generate_cases  # noqa: E402,F401

# The smallest case count the plan relies on (acceptance smoke run and selftest).
SMOKE_COUNT = 2_000


def _serialize_cases(seed: int, count: int) -> bytes:
    lines = [
        json.dumps(case, separators=(",", ":"))
        for case in generate_cases.generate(seed, count)
    ]
    return ("\n".join(lines) + ("\n" if lines else "")).encode("utf-8")


class GeneratorDeterminismTests(unittest.TestCase):
    SEED1_FIRST_100_SHA256 = (
        "b579f27367c103f797ea7f5846a66246c77f2a98639f5d85efe7a589e8657d2f"
    )

    def test_same_seed_yields_identical_cases(self):
        """Two runs with one seed produce byte-identical JSON lines."""
        first = _serialize_cases(1, 50)
        second = _serialize_cases(1, 50)
        self.assertEqual(first, second)
        self.assertGreater(len(first), 0)
        self.assertEqual(len(list(generate_cases.generate(0, 1))), 1)
        self.assertEqual(len(list(generate_cases.generate((1 << 128) - 1, 1))), 1)
        for bad_seed in (-1, 1 << 128):
            with self.assertRaises(ValueError):
                generate_cases.generate(bad_seed, 1)

    def test_different_seeds_yield_different_cases(self):
        """Seeds 1 and 2 produce different case streams."""
        self.assertNotEqual(_serialize_cases(1, 50), _serialize_cases(2, 50))

    def test_known_seed_digest_is_stable(self):
        """SHA-256 of the first 100 cases for seed 1 equals a recorded value, so generator changes are visible."""
        script = os.path.join(os.path.dirname(os.path.abspath(__file__)), "generate_cases.py")
        proc = subprocess.run(
            [sys.executable, "-I", "-B", script, "--seed", "1", "--count", "100"],
            check=True,
            capture_output=True,
        )
        digest = hashlib.sha256(proc.stdout).hexdigest()
        self.assertEqual(digest, self.SEED1_FIRST_100_SHA256)


class GeneratorCoverageTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.cases = list(generate_cases.generate(1, SMOKE_COUNT))

    def test_every_boundary_value_appears_under_both_functions(self):
        """Within SMOKE_COUNT cases of seed 1, every ITEM_LENGTHS, ITEM_COUNTS and CUSTOMIZER_LENGTHS
        value occurs in both hash and MAC cases, and every KEY_LENGTHS value in MAC cases."""
        for fn in ("hash", "mac"):
            fn_cases = [c for c in self.cases if c["function"] == fn]
            item_lens = {len(item) // 2 for c in fn_cases for item in c["items"]}
            item_counts = {len(c["items"]) for c in fn_cases}
            cust_lens = {len(c["customizer"]) // 2 for c in fn_cases}
            self.assertTrue(set(generate_cases.ITEM_LENGTHS) <= item_lens, f"{fn} missing item lengths")
            self.assertTrue(set(generate_cases.ITEM_COUNTS) <= item_counts, f"{fn} missing item counts")
            self.assertTrue(set(generate_cases.CUSTOMIZER_LENGTHS) <= cust_lens, f"{fn} missing customizer lengths")
        mac_key_lens = {len(c["key"]) // 2 for c in self.cases if c["function"] == "mac"}
        self.assertTrue(set(generate_cases.KEY_LENGTHS) <= mac_key_lens)

    def test_large_lengths_appear(self):
        """Within SMOKE_COUNT cases of seed 1, each LARGE_LENGTHS value occurs as an item, customizer and MAC key length."""
        item_lens = {len(item) // 2 for c in self.cases for item in c["items"]}
        cust_lens = {len(c["customizer"]) // 2 for c in self.cases}
        mac_key_lens = {len(c["key"]) // 2 for c in self.cases if c["function"] == "mac"}
        large = set(generate_cases.LARGE_LENGTHS)
        self.assertTrue(large <= item_lens)
        self.assertTrue(large <= cust_lens)
        self.assertTrue(large <= mac_key_lens)

    def test_cross_products_appear(self):
        """Within SMOKE_COUNT cases of seed 1: n = 256 with every item empty (hash and MAC),
        and an empty customizer with a MAC key longer than 64 bytes."""
        for fn in ("hash", "mac"):
            self.assertTrue(
                any(
                    c["function"] == fn and len(c["items"]) == 256 and all(x == "" for x in c["items"])
                    for c in self.cases
                ),
                f"{fn} missing n=256 all-empty case",
            )
        self.assertTrue(
            any(
                c["function"] == "mac" and c["customizer"] == "" and len(c["key"]) // 2 > 64
                for c in self.cases
            )
        )

    def test_case_size_is_bounded(self):
        """No case's total item bytes exceed MAX_ITEM_BYTES, and at most one field per case is large."""
        max_large = max(generate_cases.LARGE_LENGTHS)
        self.assertEqual(
            generate_cases.MAX_ITEM_BYTES,
            max_large
            + (generate_cases.MAX_UNIFORM_COUNT - 1) * generate_cases.MAX_UNIFORM_LEN,
        )
        self.assertLessEqual(
            max(
                max(generate_cases.ITEM_LENGTHS),
                max(generate_cases.CUSTOMIZER_LENGTHS),
                max(generate_cases.KEY_LENGTHS),
            ),
            generate_cases.MAX_UNIFORM_LEN,
        )
        for count in generate_cases.ITEM_COUNTS:
            self.assertTrue(
                count <= generate_cases.MAX_UNIFORM_COUNT or count >= 255
            )
        self.assertLessEqual(
            max_large
            + (max(generate_cases.ITEM_COUNTS) - 1) * generate_cases.MAX_SHORT_ITEM_LEN,
            generate_cases.MAX_ITEM_BYTES,
        )
        for c in self.cases:
            item_byte_lens = [len(item) // 2 for item in c["items"]]
            self.assertLessEqual(sum(item_byte_lens), generate_cases.MAX_ITEM_BYTES)
            large_fields = (
                (1 if len(c["key"]) // 2 > generate_cases.MAX_UNIFORM_LEN else 0)
                + (1 if len(c["customizer"]) // 2 > generate_cases.MAX_UNIFORM_LEN else 0)
                + sum(1 for n in item_byte_lens if n > generate_cases.MAX_UNIFORM_LEN)
            )
            self.assertLessEqual(large_fields, 1)

    def test_hash_cases_have_empty_key(self):
        """Every hash case has an empty key."""
        hash_cases = [c for c in self.cases if c["function"] == "hash"]
        self.assertGreater(len(hash_cases), 0)
        for c in hash_cases:
            self.assertEqual(c["key"], "")


class CompareTests(unittest.TestCase):
    def test_agreement_has_no_divergences(self):
        """Identical outputs and identical rejections across voters yield no divergence."""
        self.fail("not implemented")

    def test_output_mismatch_is_a_divergence(self):
        """One voter with a different output yields a divergence naming that case."""
        self.fail("not implemented")

    def test_reject_versus_output_is_a_divergence(self):
        """One voter rejecting where another outputs yields a divergence."""
        self.fail("not implemented")

    def test_misaligned_results_are_an_error(self):
        """A missing, extra, duplicated or reordered result line raises ProtocolError."""
        self.fail("not implemented")

    def test_malformed_records_are_an_error(self):
        """A record that isn't exactly {id, output: 64 lowercase hex} or {id, reject: "key-too-short"} raises ProtocolError."""
        self.fail("not implemented")

    def test_vacuous_runs_are_an_error(self):
        """Zero cases, or fewer than two voters, raises ProtocolError."""
        self.fail("not implemented")


class SelftestTests(unittest.TestCase):
    """The harness catches a broken implementation. Each mutant is one exact
    substitution of code text in a copy of the model and must match exactly
    once. A kill means the mutant voter exits 0 and compare reports at least
    one divergence against the unmutated model over SMOKE_COUNT cases of seed 1."""

    def test_unmutated_model_agrees_with_itself(self):
        """Model versus an unmodified copy: no divergence."""
        self.fail("not implemented")

    def test_inner_tweak_mutant_is_killed(self):
        """Loud: Derive tweak 0x55 for K_I becomes 0x54."""
        self.fail("not implemented")

    def test_derive_boundary_mutant_is_killed(self):
        """Quiet: Derive's len(I) <= b becomes len(I) < b (visible only at length 64)."""
        self.fail("not implemented")

    def test_key_length_check_mutant_is_killed(self):
        """Quiet: the MAC key check < 32 becomes < 31 (reject versus output at key length 31)."""
        self.fail("not implemented")

    def test_item_length_wrap_mutant_is_killed(self):
        """Quiet: Encode's length suffix uses len(x) % 65536 (visible only for a 65,536-byte item)."""
        self.fail("not implemented")

    def test_item_count_wrap_mutant_is_killed(self):
        """Quiet: EncodeMSBF(n) uses n % 256 (visible only at n >= 256)."""
        self.fail("not implemented")


if __name__ == "__main__":
    unittest.main()
