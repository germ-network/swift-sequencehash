"""Checks the case generator, the comparator, and that the harness catches a
broken implementation.

Run: python3 -I -B Scripts/differential/test_harness.py [-v]
"""

from __future__ import annotations

import contextlib
import hashlib
import io
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import boundary_kats  # noqa: E402,F401
import compare  # noqa: E402,F401
import generate_cases  # noqa: E402,F401

# Case count of the smoke run; coverage and the selftests must hold at this size.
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
    HEX_A = "a" * 64
    HEX_B = "b" * 64

    def test_agreement_has_no_divergences(self):
        """Identical outputs and identical rejections across voters yield no divergence."""
        case_ids = [0, 1, 2]
        recs = [
            {"id": 0, "output": self.HEX_A},
            {"id": 1, "reject": "key-too-short"},
            {"id": 2, "output": self.HEX_B},
        ]
        results = {"model": recs, "py": [dict(r) for r in recs], "go": [dict(r) for r in recs]}
        self.assertEqual(compare.compare(case_ids, results), [])

    def test_output_mismatch_is_a_divergence(self):
        """One voter with a different output yields a divergence naming that case."""
        case_ids = [10, 11, 12]
        results = {
            "alpha_voter": [
                {"id": 10, "output": self.HEX_A},
                {"id": 11, "output": self.HEX_A},
                {"id": 12, "reject": "key-too-short"},
            ],
            "beta_voter": [
                {"id": 10, "output": self.HEX_A},
                {"id": 11, "output": self.HEX_B},
                {"id": 12, "reject": "key-too-short"},
            ],
        }
        divs = compare.compare(case_ids, results)
        self.assertEqual(len(divs), 1)
        self.assertEqual(divs[0].case_id, 11)
        self.assertEqual(divs[0].outcomes["alpha_voter"]["output"], self.HEX_A)
        self.assertEqual(divs[0].outcomes["beta_voter"]["output"], self.HEX_B)

        # Also check CLI summary-only vs --detail output.
        with tempfile.TemporaryDirectory() as tmp:
            cases_path = os.path.join(tmp, "cases.jsonl")
            a_path = os.path.join(tmp, "a.jsonl")
            b_path = os.path.join(tmp, "b.jsonl")
            with open(cases_path, "w", encoding="utf-8") as fh:
                for cid in case_ids:
                    fh.write(json.dumps({"id": cid}) + "\n")
            with open(a_path, "w", encoding="utf-8") as fh:
                for rec in results["alpha_voter"]:
                    fh.write(json.dumps(rec) + "\n")
            with open(b_path, "w", encoding="utf-8") as fh:
                for rec in results["beta_voter"]:
                    fh.write(json.dumps(rec) + "\n")
            script = os.path.join(os.path.dirname(os.path.abspath(__file__)), "compare.py")
            summary = subprocess.run(
                [sys.executable, "-I", "-B", script, "--cases", cases_path, f"alpha_voter={a_path}", f"beta_voter={b_path}"],
                capture_output=True,
                text=True,
                check=False,
            )
            self.assertEqual(summary.returncode, 1)
            self.assertEqual(
                summary.stdout.splitlines(),
                [
                    "cases=3 agreed_output=1 agreed_reject=1 divergent=1",
                    "divergent_ids=11",
                ],
            )
            self.assertNotIn("alpha_voter", summary.stdout)
            self.assertNotIn("beta_voter", summary.stdout)
            self.assertNotIn(self.HEX_A, summary.stdout)
            self.assertNotIn(self.HEX_B, summary.stdout)
            detail = subprocess.run(
                [sys.executable, "-I", "-B", script, "--cases", cases_path, "--detail", f"alpha_voter={a_path}", f"beta_voter={b_path}"],
                capture_output=True,
                text=True,
                check=False,
            )
            self.assertEqual(detail.returncode, 1)
            self.assertIn("alpha_voter", detail.stdout)
            self.assertIn(self.HEX_B, detail.stdout)

    def test_reject_versus_output_is_a_divergence(self):
        """One voter rejecting where another outputs yields a divergence."""
        divs = compare.compare(
            [0],
            {
                "a": [{"id": 0, "reject": "key-too-short"}],
                "b": [{"id": 0, "output": self.HEX_A}],
            },
        )
        self.assertEqual(len(divs), 1)
        self.assertEqual(divs[0].case_id, 0)

    def test_misaligned_results_are_an_error(self):
        """A missing, extra, duplicated or reordered result line raises ProtocolError."""
        base = [{"id": 0, "output": self.HEX_A}, {"id": 1, "output": self.HEX_A}]
        bad_sets = [
            [{"id": 0, "output": self.HEX_A}],  # missing
            base + [{"id": 2, "output": self.HEX_A}],  # extra
            [{"id": 0, "output": self.HEX_A}, {"id": 0, "output": self.HEX_A}],  # duplicated id
            [{"id": 1, "output": self.HEX_A}, {"id": 0, "output": self.HEX_A}],  # reordered
        ]
        for bad in bad_sets:
            with self.subTest(bad=bad):
                with self.assertRaises(compare.ProtocolError):
                    compare.compare([0, 1], {"a": base, "b": bad})
        with tempfile.TemporaryDirectory() as tmp:
            cases_path = os.path.join(tmp, "cases.jsonl")
            a_path = os.path.join(tmp, "a.jsonl")
            b_path = os.path.join(tmp, "b.jsonl")
            with open(cases_path, "w", encoding="utf-8") as fh:
                fh.write('{"id":0}\n{"id":1}\n')
            with open(a_path, "w", encoding="utf-8") as fh:
                for rec in base:
                    fh.write(json.dumps(rec) + "\n")
            with open(b_path, "w", encoding="utf-8") as fh:
                fh.write(json.dumps(base[0]) + "\n")
            script = os.path.join(os.path.dirname(os.path.abspath(__file__)), "compare.py")
            proc = subprocess.run(
                [sys.executable, "-I", "-B", script, "--cases", cases_path, f"alpha_voter={a_path}", f"beta_voter={b_path}"],
                capture_output=True,
                text=True,
                check=False,
            )
            self.assertEqual(proc.returncode, 1)
            self.assertNotIn("alpha_voter", proc.stdout + proc.stderr)
            self.assertNotIn("beta_voter", proc.stdout + proc.stderr)

    def test_malformed_records_are_an_error(self):
        """A record that isn't exactly {id, output: 64 lowercase hex} or {id, reject: "key-too-short"} raises ProtocolError."""
        good = [{"id": 0, "output": self.HEX_A}]
        with self.assertRaises(compare.ProtocolError):
            compare.compare([1], {"a": [{"id": 1, "output": self.HEX_A}], "b": [{"id": True, "output": self.HEX_A}]})
        bad_records = [
            {"output": self.HEX_A},
            {"id": "0", "output": self.HEX_A},
            {"id": 0},
            {"id": 0, "output": self.HEX_A, "extra": 1},
            {"id": 0, "output": self.HEX_A, "reject": "key-too-short"},
            {"id": 0, "output": "A" * 64},
            {"id": 0, "output": "a" * 63},
            {"id": 0, "output": "a" * 65},
            {"id": 0, "output": "g" * 64},
            {"id": 0, "output": 123},
            {"id": 0, "reject": "other-reason"},
            {"id": 0, "reject": "key-too-short", "extra": 1},
            "not-a-dict",
        ]
        for bad in bad_records:
            with self.subTest(bad=bad):
                with self.assertRaises(compare.ProtocolError):
                    compare.compare([0], {"a": good, "b": [bad]})

    def test_vacuous_runs_are_an_error(self):
        """Zero cases, or fewer than two voters, raises ProtocolError."""
        with self.assertRaises(compare.ProtocolError):
            compare.compare([], {"a": [], "b": []})
        with self.assertRaises(compare.ProtocolError):
            compare.compare([0], {"a": [{"id": 0, "output": self.HEX_A}]})
        with self.assertRaises(compare.ProtocolError):
            compare.compare([0], {})


class SelftestTests(unittest.TestCase):
    """The harness catches a broken implementation. Each mutant is one exact
    substitution of code text in a copy of the model and must match exactly
    once. A kill means the mutant voter exits 0 and compare reports at least
    one divergence against the unmutated model over SMOKE_COUNT cases of seed 1."""

    @classmethod
    def setUpClass(cls):
        diff_dir = os.path.dirname(os.path.abspath(__file__))
        cls.model_path = os.path.normpath(
            os.path.join(diff_dir, "..", "reference-model", "sequencehash_model.py")
        )
        cls.py_voter_path = os.path.join(diff_dir, "py_voter.py")
        with open(cls.model_path, encoding="utf-8") as fh:
            cls.model_source = fh.read()
        cls.tmp_dir = tempfile.TemporaryDirectory()
        cls.cases_path = os.path.join(cls.tmp_dir.name, "cases.jsonl")
        cls.case_ids = []
        with open(cls.cases_path, "w", encoding="utf-8") as fh:
            for case in generate_cases.generate(1, SMOKE_COUNT):
                cls.case_ids.append(case["id"])
                fh.write(json.dumps(case, separators=(",", ":")) + "\n")
        cls.baseline_recs = cls._run_model_voter(cls.model_path)

    @classmethod
    def tearDownClass(cls):
        cls.tmp_dir.cleanup()

    @classmethod
    def _run_model_voter(cls, module_path: str) -> list[dict]:
        with open(cls.cases_path, encoding="utf-8") as stdin_fh:
            proc = subprocess.run(
                [sys.executable, "-I", "-B", cls.py_voter_path, "model", module_path],
                stdin=stdin_fh,
                capture_output=True,
                text=True,
                check=False,
            )
        if proc.returncode != 0:
            raise AssertionError(f"py_voter exited {proc.returncode}: {proc.stderr}")
        return [json.loads(line) for line in proc.stdout.splitlines()]

    def _run_mutant(self, old: str, new: str) -> list[compare.Divergence]:
        self.assertEqual(self.model_source.count(old), 1, f"expected 1 match for {old!r}")
        mutant_path = os.path.join(self.tmp_dir.name, "mutant_model.py")
        with open(mutant_path, "w", encoding="utf-8") as fh:
            fh.write(self.model_source.replace(old, new, 1))
        mutant_recs = self._run_model_voter(mutant_path)
        return compare.compare(self.case_ids, {"ref": self.baseline_recs, "mutant": mutant_recs})

    def test_unmutated_model_agrees_with_itself(self):
        """Model versus an unmodified copy: no divergence."""
        copy_path = os.path.join(self.tmp_dir.name, "copy_model.py")
        with open(copy_path, "w", encoding="utf-8") as fh:
            fh.write(self.model_source)
        copy_recs = self._run_model_voter(copy_path)
        self.assertEqual(
            compare.compare(self.case_ids, {"ref": self.baseline_recs, "copy": copy_recs}),
            [],
        )

    def test_inner_tweak_mutant_is_killed(self):
        """Loud: Derive tweak 0x55 for K_I becomes 0x54."""
        divs = self._run_mutant("k_i = derive(k, 0x55)", "k_i = derive(k, 0x54)")
        self.assertGreater(len(divs), 0)

    def test_derive_boundary_mutant_is_killed(self):
        """Quiet: Derive's len(I) <= b becomes len(I) < b (visible only at length 64)."""
        divs = self._run_mutant("pad(i, B) if len(i) <= B", "pad(i, B) if len(i) < B")
        self.assertGreater(len(divs), 0)

    def test_key_length_check_mutant_is_killed(self):
        """Quiet: the MAC key check < 32 becomes < 31 (reject versus output at key length 31)."""
        divs = self._run_mutant("if len(k) < 32:", "if len(k) < 31:")
        self.assertGreater(len(divs), 0)

    def test_item_length_wrap_mutant_is_killed(self):
        """Quiet: Encode's length suffix uses len(x) % 65536 (visible only for a 65,536-byte item)."""
        divs = self._run_mutant(
            "return bytes(x) + encode_lsbf(len(x))",
            "return bytes(x) + encode_lsbf(len(x) % 65536)",
        )
        self.assertGreater(len(divs), 0)

    def test_item_count_wrap_mutant_is_killed(self):
        """Quiet: EncodeMSBF(n) uses n % 256 (visible only at n >= 256)."""
        divs = self._run_mutant(
            "outer.update(encode_msbf(len(items)))",
            "outer.update(encode_msbf(len(items) % 256))",
        )
        self.assertGreater(len(divs), 0)


class BoundaryKATTests(unittest.TestCase):
    """The boundary fixture's matrix, byte derivation, provenance and check."""

    HERE = os.path.dirname(os.path.abspath(__file__))
    PINNED = os.path.join(os.path.dirname(HERE), "fetch-pinned.sh")
    MODEL = os.path.join(os.path.dirname(HERE), "reference-model", "sequencehash_model.py")
    REAL_RUN = staticmethod(subprocess.run)

    def _pin(self, kind: str) -> str:
        return self.REAL_RUN(
            [self.PINNED, "--sha", kind], capture_output=True, text=True, check=True
        ).stdout.strip()

    def _fake_run_sh(self, returncodes=(0,)):
        """Patch subprocess.run for the run.sh call only; record its argv and the case file's
        content at call time. Other subprocess calls run for real."""
        calls: list[dict] = []
        codes = list(returncodes)

        def fake(argv, *args, **kwargs):
            if os.path.basename(argv[0]) != "run.sh":
                return self.REAL_RUN(argv, *args, **kwargs)
            path = argv[argv.index("--cases") + 1]
            with open(path, "rb") as f:
                content = f.read()
            calls.append({"argv": list(argv), "path": path, "content": content})
            code = codes.pop(0) if len(codes) > 1 else codes[0]
            return subprocess.CompletedProcess(argv, code)

        patcher = mock.patch.object(boundary_kats.subprocess, "run", side_effect=fake)
        patcher.start()
        self.addCleanup(patcher.stop)
        return calls

    def _main(self, *argv: str) -> tuple[int, str]:
        out = io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(out):
            code = boundary_kats.main(list(argv))
        return code, out.getvalue()

    def _fixture_path(self) -> str:
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        return os.path.join(tmp.name, "boundary-kats.json")

    def _load(self, path: str) -> dict:
        with open(path, encoding="utf-8") as f:
            return json.load(f)

    def test_matrix_covers_every_boundary_value(self):
        """Every item length, item count, customizer length and key length from the boundary table has a row in its group: hash and MAC for items and customizers, MAC for keys (0, 1 and 31 must fail), plus the named cross products."""
        rows = boundary_kats.matrix()
        self.assertEqual(len(rows), 47)
        expected: list[tuple] = []
        for n in (0, 255, 256, 257, 65535, 65536):
            expected += [("item-length", "hash", 0, 16, (n,)), ("item-length", "mac", 32, 16, (n,))]
        for n in (0, 255, 256, 257):
            expected += [("item-count", "hash", 0, 16, (1,) * n), ("item-count", "mac", 32, 16, (1,) * n)]
        for n in (0, 63, 64, 65, 129, 300):
            expected += [("customizer-length", "hash", 0, n, (3,)), ("customizer-length", "mac", 32, n, (3,))]
        expected += [("key-length", "mac", n, 16, (3,)) for n in (0, 1, 31, 32, 63, 64, 65, 129, 300)]
        expected += [
            ("cross-product", "mac", 300, 0, (3,)),
            ("cross-product", "hash", 0, 16, (0,) * 256),
            ("cross-product", "mac", 32, 16, (0,) * 256),
            ("cross-product", "mac", 300, 300, (3,)),
            ("cross-product", "hash", 0, 0, ()),
            ("cross-product", "mac", 32, 0, ()),
        ]
        self.assertEqual(
            [(r.group, r.function, r.key_length, r.customizer_length, r.item_lengths) for r in rows],
            expected,
        )

        def group(name: str) -> list:
            return [r for r in rows if r.group == name]

        self.assertEqual(
            {r.group for r in rows},
            {"item-length", "item-count", "customizer-length", "key-length", "cross-product"},
        )
        for fn, key_len in (("hash", 0), ("mac", 32)):

            def of_fn(name: str, fn: str = fn) -> list:
                return [r for r in group(name) if r.function == fn]

            self.assertEqual(
                sorted(r.item_lengths for r in of_fn("item-length")),
                sorted((n,) for n in (0, 255, 256, 257, 65535, 65536)),
            )
            self.assertEqual(
                sorted(len(r.item_lengths) for r in of_fn("item-count")), [0, 255, 256, 257]
            )
            self.assertTrue(all(set(r.item_lengths) <= {1} for r in of_fn("item-count")))
            self.assertEqual(
                sorted(r.customizer_length for r in of_fn("customizer-length")),
                [0, 63, 64, 65, 129, 300],
            )
            for name in ("item-length", "item-count", "customizer-length"):
                for r in of_fn(name):
                    self.assertEqual(r.key_length, key_len, r)
        for r in group("item-length") + group("item-count"):
            self.assertEqual(r.customizer_length, 16, r)
        for r in group("customizer-length"):
            self.assertEqual(r.item_lengths, (3,), r)
        keys = group("key-length")
        self.assertEqual({r.function for r in keys}, {"mac"})
        self.assertEqual(
            [r.key_length for r in keys], [0, 1, 31, 32, 63, 64, 65, 129, 300]
        )
        for r in keys:
            self.assertEqual((r.customizer_length, r.item_lengths), (16, (3,)), r)
        cross = {
            (r.function, r.key_length, r.customizer_length, r.item_lengths)
            for r in group("cross-product")
        }
        self.assertEqual(
            cross,
            {
                ("mac", 300, 0, (3,)),
                ("hash", 0, 16, (0,) * 256),
                ("mac", 32, 16, (0,) * 256),
                ("mac", 300, 300, (3,)),
                ("hash", 0, 0, ()),
                ("mac", 32, 0, ()),
            },
        )
        self.assertEqual(len(group("cross-product")), 6)

    def test_case_bytes_come_from_one_seeded_stream(self):
        """Case bytes are read from one ByteStream(seed) in case order, key then customizer then items, across reads of mixed sizes, so the same seed always yields the same cases."""
        rows = boundary_kats.matrix()
        got = list(boundary_kats.cases(boundary_kats.SEED, rows))
        self.assertEqual([c["id"] for c in got], list(range(len(rows))))
        self.assertEqual(got, list(boundary_kats.cases(boundary_kats.SEED, rows)))
        self.assertNotEqual(got, list(boundary_kats.cases(boundary_kats.SEED + 1, rows)))

        total = sum(r.key_length + r.customizer_length + sum(r.item_lengths) for r in rows)
        seed = boundary_kats.SEED.to_bytes(16, "big")
        stream = b"".join(
            hashlib.sha256(seed + ctr.to_bytes(8, "big")).digest()
            for ctr in range(total // 32 + 1)
        )
        pos = 0

        def take(n: int) -> str:
            nonlocal pos
            chunk = stream[pos : pos + n]
            pos += n
            return chunk.hex()

        for row, case in zip(rows, got):
            self.assertEqual(case["function"], row.function)
            self.assertEqual(case["key"], take(row.key_length), case["id"])
            self.assertEqual(case["customizer"], take(row.customizer_length), case["id"])
            self.assertEqual(case["items"], [take(n) for n in row.item_lengths], case["id"])
        self.assertEqual(pos, total)

    def test_fixture_records_provenance(self):
        """The fixture records the generator, the seed, the byte-stream rule, the spec and peer SHAs that fetch-pinned.sh pins, and the date."""
        self._fake_run_sh()
        path = self._fixture_path()
        code, _ = self._main("write", path)
        self.assertEqual(code, 0)
        doc = self._load(path)
        self.assertEqual(list(doc), ["provenance", "cases"])
        prov = doc["provenance"]
        self.assertEqual(
            list(prov), ["generator", "seed", "byte_stream", "spec", "peers", "generated"]
        )
        self.assertEqual(prov["generator"], "Scripts/differential/boundary_kats.py")
        self.assertEqual(prov["seed"], 20261207)
        self.assertEqual(
            prov["byte_stream"],
            "SHA-256(seed as 16 bytes big-endian || counter as 8 bytes big-endian), "
            "counter from 0; read in case order: key, customizer, items",
        )
        self.assertEqual(prov["spec"], f"C2SP/C2SP@{self._pin('spec')}")
        self.assertEqual(
            prov["peers"],
            {"sequencehash-py": self._pin("py"), "sequencehash-go": self._pin("go")},
        )
        self.assertRegex(prov["generated"], r"^\d{4}-\d{2}-\d{2}$")
        self.assertEqual(len(doc["cases"]), 47)

    def test_differences_report_provenance_and_ignore_the_date(self):
        """A changed seed, pin or case count is reported as provenance; a changed date alone is no difference."""
        pins = {"spec": "a" * 40, "py": "b" * 40, "go": "c" * 40}
        rows = boundary_kats.matrix()
        results = [{"id": i, "output": "0" * 64} for i in range(len(rows))]
        base = boundary_kats.fixture(boundary_kats.SEED, rows, results, pins, "2026-12-07")
        with self.assertRaises(ValueError):
            boundary_kats.fixture(boundary_kats.SEED, rows, results[:-1], pins, "2026-12-07")

        def changed(**kwargs) -> dict:
            doc = json.loads(json.dumps(base))
            for key, value in kwargs.items():
                doc["provenance"][key] = value
            return doc

        self.assertEqual(boundary_kats.differences(base, changed(generated="2030-01-01")), [])
        self.assertEqual(boundary_kats.differences(base, changed(seed=1)), ["provenance"])
        self.assertEqual(
            boundary_kats.differences(base, changed(spec="C2SP/C2SP@" + "d" * 40)),
            ["provenance"],
        )
        peers = dict(base["provenance"]["peers"], **{"sequencehash-go": "e" * 40})
        self.assertEqual(boundary_kats.differences(base, changed(peers=peers)), ["provenance"])
        shorter = json.loads(json.dumps(base))
        shorter["cases"].pop()
        self.assertEqual(boundary_kats.differences(base, shorter), ["provenance"])
        tampered = json.loads(json.dumps(base))
        tampered["cases"][5]["output"] = "1" * 64
        tampered["cases"][9]["output"] = "1" * 64
        self.assertEqual(boundary_kats.differences(base, tampered), ["case 5", "case 9"])

    def test_voters_are_model_py_and_go_on_the_recorded_cases(self):
        """main write, with subprocess.run patched to intercept only the run.sh call: that argv is run.sh --cases <path> --voters model,py,go without --detail, and the file at <path> holds exactly the fixture's cases at call time."""
        calls = self._fake_run_sh()
        code, _ = self._main("write", self._fixture_path())
        self.assertEqual(code, 0)
        self.assertEqual(len(calls), 1)
        argv = calls[0]["argv"]
        self.assertEqual(os.path.dirname(argv[0]), self.HERE)
        self.assertEqual(
            argv[1:], ["--cases", calls[0]["path"], "--voters", "model,py,go"]
        )
        voted = [json.loads(line) for line in calls[0]["content"].decode().splitlines()]
        self.assertEqual(
            voted, list(boundary_kats.cases(boundary_kats.SEED, boundary_kats.matrix()))
        )

    def test_recorded_outcomes_are_the_model_voters_results(self):
        """Fixture outcomes equal the model voter's results over the voted case file as captured at call time, for the full matrix."""
        calls = self._fake_run_sh()
        path = self._fixture_path()
        self.assertEqual(self._main("write", path)[0], 0)
        voter = self.REAL_RUN(
            [sys.executable, "-I", "-B", os.path.join(self.HERE, "py_voter.py"), "model", self.MODEL],
            input=calls[0]["content"],
            capture_output=True,
            check=True,
        )
        expected = [json.loads(line) for line in voter.stdout.decode().splitlines()]
        doc = self._load(path)
        self.assertEqual(len(expected), 47)
        recorded = [
            {"id": c["id"], **{k: c[k] for k in ("output", "reject") if k in c}}
            for c in doc["cases"]
        ]
        self.assertEqual(recorded, expected)
        rejected = [c for c in doc["cases"] if "reject" in c]
        self.assertEqual([c["key_length"] for c in rejected], [0, 1, 31])
        self.assertEqual({c["reject"] for c in rejected}, {"key-too-short"})
        self.assertEqual(sum("output" in c for c in doc["cases"]), 44)
        self.assertTrue(all(c["function"] == "mac" for c in rejected))

    def test_disagreement_writes_and_passes_nothing(self):
        """With the run.sh call failing, write leaves no fixture and prints the --detail rerun command with a case file that still exists; check on a fixture just written with an agreeing run.sh fails once run.sh fails, having voted on that fixture's cases."""
        calls = self._fake_run_sh(returncodes=(1,))
        path = self._fixture_path()
        code, output = self._main("write", path)
        self.assertNotEqual(code, 0)
        self.assertFalse(os.path.exists(path))
        kept = calls[0]["path"]
        self.addCleanup(shutil.rmtree, os.path.dirname(kept), True)
        self.assertTrue(os.path.exists(kept))
        self.assertIn(f"--cases {kept} --voters model,py,go --detail", output)

        self._fake_run_sh()
        self.assertEqual(self._main("write", path)[0], 0)
        written = self._load(path)
        failing = self._fake_run_sh(returncodes=(1,))
        code, _ = self._main("check", path)
        self.assertNotEqual(code, 0)
        self.assertEqual(len(failing), 1)
        self.addCleanup(shutil.rmtree, os.path.dirname(failing[0]["path"]), True)
        voted = [json.loads(line) for line in failing[0]["content"].decode().splitlines()]
        self.assertEqual(
            [(c["id"], c["function"], len(c["key"]) // 2, len(c["customizer"]) // 2,
              [len(i) // 2 for i in c["items"]]) for c in voted],
            [(c["id"], c["function"], c["key_length"], c["customizer_length"], c["item_lengths"])
             for c in written["cases"]],
        )

    def test_check_passes_unchanged_and_fails_tampered(self):
        """With agreeing voters, check passes on a freshly written fixture and fails on a tampered output, printing case ids and never an output."""
        self._fake_run_sh()
        path = self._fixture_path()
        self.assertEqual(self._main("write", path)[0], 0)
        code, _ = self._main("check", path)
        self.assertEqual(code, 0)

        doc = self._load(path)
        original = doc["cases"][5]["output"]
        tampered = ("1" if original[0] != "1" else "2") + original[1:]
        doc["cases"][5]["output"] = tampered
        with open(path, "w", encoding="utf-8") as f:
            json.dump(doc, f)
        code, output = self._main("check", path)
        self.assertNotEqual(code, 0)
        self.assertIn("case 5", output)
        self.assertNotIn(original, output)
        self.assertNotIn(tampered, output)


class RunScriptTests(unittest.TestCase):
    """run.sh and fetch-pinned.sh options the boundary fixture relies on."""

    SCRIPTS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    ROOT = os.path.dirname(SCRIPTS)

    def _run(self, *argv: str) -> subprocess.CompletedProcess:
        return subprocess.run(
            list(argv), capture_output=True, text=True, check=False, cwd=self.ROOT
        )

    def test_fetch_pinned_prints_pinned_sha(self):
        """fetch-pinned.sh --sha <spec|py|go> prints that target's 40-hex pinned commit (spec equal to the README's pin) and fetches nothing."""
        script = os.path.join(self.SCRIPTS, "fetch-pinned.sh")
        shas = {}
        for kind in ("spec", "py", "go"):
            result = self._run(script, "--sha", kind)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertRegex(result.stdout, r"^[0-9a-f]{40}\n\Z")
            shas[kind] = result.stdout.strip()
        self.assertEqual(len(set(shas.values())), 3)
        with open(os.path.join(self.ROOT, "README.md"), encoding="utf-8") as readme:
            self.assertIn(f"@ `{shas['spec']}`", readme.read())
        self.assertNotEqual(self._run(script, "--sha", "cctv").returncode, 0)
        for dirpath, _, names in os.walk(self.SCRIPTS):
            for name in names:
                path = os.path.join(dirpath, name)
                if name == "fetch-pinned.sh" or not name.endswith((".py", ".sh", ".go")):
                    continue
                with open(path, encoding="utf-8") as src:
                    text = src.read()
                for kind in ("py", "go"):
                    self.assertNotIn(shas[kind], text, path)

    def test_run_sh_takes_a_case_file_or_a_seed(self):
        """run.sh requires exactly one of --cases or --seed with --count, and runs the voters over the whole case file: valid cases complete; a multi-case file whose last case is malformed fails the voter."""
        run_sh = os.path.join(self.SCRIPTS, "differential", "run.sh")
        existing = os.path.join(self.ROOT, "README.md")
        for argv in (
            (),
            ("--voters", "model"),
            ("--seed", "1", "--voters", "model"),
            ("--count", "1", "--voters", "model"),
            ("--cases", existing, "--seed", "1", "--count", "1"),
            ("--cases", existing, "--seed", "1"),
            ("--cases", existing, "--count", "1"),
            ("--cases", os.path.join(self.ROOT, "no-such-file.jsonl")),
        ):
            with self.subTest(argv=argv):
                self.assertEqual(self._run(run_sh, *argv).returncode, 2)

        valid = {"id": 0, "function": "hash", "key": "", "customizer": "00", "items": ["01"]}
        broken = {"id": 1, "function": "nope", "key": "", "customizer": "", "items": []}
        with tempfile.TemporaryDirectory() as tmp:
            good_path = os.path.join(tmp, "good.jsonl")
            bad_path = os.path.join(tmp, "bad.jsonl")
            with open(good_path, "w", encoding="utf-8") as f:
                f.write(json.dumps(valid) + "\n")
            with open(bad_path, "w", encoding="utf-8") as f:
                f.write(json.dumps(valid) + "\n" + json.dumps(broken) + "\n")
            good = self._run(run_sh, "--cases", good_path, "--voters", "model")
            self.assertIn("case_file=good.jsonl completed=1 failed=0", good.stdout)
            bad = self._run(run_sh, "--cases", bad_path, "--voters", "model")
            self.assertIn("case_file=bad.jsonl completed=0 failed=1", bad.stdout)
            self.assertNotEqual(bad.returncode, 0)


if __name__ == "__main__":
    unittest.main()
