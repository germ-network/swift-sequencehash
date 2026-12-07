"""Checks the case generator, the comparator, and that the harness catches a
broken implementation.

Run: python3 -I -B Scripts/differential/test_harness.py [-v]
"""

from __future__ import annotations

import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import compare  # noqa: E402,F401
import generate_cases  # noqa: E402,F401

# The smallest case count the plan relies on (acceptance smoke run and selftest).
SMOKE_COUNT = 2_000


class GeneratorDeterminismTests(unittest.TestCase):
    def test_same_seed_yields_identical_cases(self):
        """Two runs with one seed produce byte-identical JSON lines."""
        self.fail("not implemented")

    def test_different_seeds_yield_different_cases(self):
        """Seeds 1 and 2 produce different case streams."""
        self.fail("not implemented")

    def test_known_seed_digest_is_stable(self):
        """SHA-256 of the first 100 cases for seed 1 equals a recorded value, so generator changes are visible."""
        self.fail("not implemented")


class GeneratorCoverageTests(unittest.TestCase):
    def test_every_boundary_value_appears_under_both_functions(self):
        """Within SMOKE_COUNT cases of seed 1, every ITEM_LENGTHS, ITEM_COUNTS and CUSTOMIZER_LENGTHS
        value occurs in both hash and MAC cases, and every KEY_LENGTHS value in MAC cases."""
        self.fail("not implemented")

    def test_large_lengths_appear(self):
        """Within SMOKE_COUNT cases of seed 1, each LARGE_LENGTHS value occurs as an item, customizer and MAC key length."""
        self.fail("not implemented")

    def test_cross_products_appear(self):
        """Within SMOKE_COUNT cases of seed 1: n = 256 with every item empty (hash and MAC),
        and an empty customizer with a MAC key longer than 64 bytes."""
        self.fail("not implemented")

    def test_case_size_is_bounded(self):
        """No case's total item bytes exceed MAX_ITEM_BYTES, and at most one field per case is large."""
        self.fail("not implemented")

    def test_hash_cases_have_empty_key(self):
        """Every hash case has an empty key."""
        self.fail("not implemented")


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
