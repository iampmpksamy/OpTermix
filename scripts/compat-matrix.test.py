#!/usr/bin/env python3
"""Offline tests of scripts/compat-matrix (M12-S3 #98; E2E-24 #233 drill input)."""
import json
import os
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
TOOL = os.path.join(HERE, "compat-matrix")


def cell(name, **kw):
    c = {"cell": name, "version": "0.1.23", "archive": "PASS", "binary_sha256": "ab" * 32}
    if name.startswith("windows"):
        c.update(signature="PASS", signature_detail="Valid")
    c.update(kw)
    return c


class CompatMatrix(unittest.TestCase):
    def run_matrix(self, cells, *extra):
        d = tempfile.mkdtemp()
        os.makedirs(f"{d}/cells")
        for c in cells:
            with open(f"{d}/cells/{c['cell']}.json", "w") as f:
                json.dump(c, f)
        r = subprocess.run([sys.executable, "-I", TOOL, "--cells", f"{d}/cells", "--component", "herdr-core",
                            "--version", "0.1.23", "--pinned", "false", "--run-url", "https://example.invalid/run/1",
                            "--out-json", f"{d}/m.json", "--out-md", f"{d}/m.md", *extra], capture_output=True, text=True)
        with open(f"{d}/m.json") as f:
            m = json.load(f)
        with open(f"{d}/m.md") as f:
            md = f.read()
        return r.returncode, m, md

    def test_both_cells_pass(self):
        rc, m, md = self.run_matrix([cell("linux-x86_64"), cell("windows-x86_64")])
        self.assertEqual(rc, 0)
        self.assertEqual(m["verification"], {"linux-x86_64": "PASS", "windows-x86_64": "PASS"})
        self.assertEqual(m["drill"], "none")
        self.assertNotIn("DRILL", md)

    def test_a_failed_signature_fails(self):
        rc, m, _ = self.run_matrix([cell("linux-x86_64"), cell("windows-x86_64", signature="FAIL")])
        self.assertEqual(rc, 1)
        self.assertEqual(m["verification"]["windows-x86_64"], "FAIL")

    def test_a_missing_cell_fails(self):
        rc, m, _ = self.run_matrix([cell("linux-x86_64")])
        self.assertEqual(rc, 1)
        self.assertEqual(m["verification"]["windows-x86_64"], "FAIL")

    def test_the_drill_fails_only_the_windows_cell_and_says_so(self):
        cells = [cell("linux-x86_64"), cell("windows-x86_64")]
        rc, m, md = self.run_matrix(cells, "--drill", "fail-windows-signature")
        self.assertEqual(rc, 1)
        self.assertEqual(m["verification"], {"linux-x86_64": "PASS", "windows-x86_64": "FAIL"})
        self.assertEqual(m["drill"], "fail-windows-signature")
        self.assertEqual(m["cells"][1]["signature"], "PASS")  # the cell file is kept as recorded
        self.assertIn("**DRILL (fail-windows-signature):**", md)
        self.assertIn("never merge it", md)

    def test_an_unknown_drill_is_refused(self):
        with tempfile.TemporaryDirectory() as d:
            r = subprocess.run([sys.executable, "-I", TOOL, "--cells", d, "--component", "c", "--version", "1.0.0",
                                "--pinned", "false", "--run-url", "u", "--out-json", f"{d}/j", "--out-md", f"{d}/m",
                                "--drill", "pass-everything"], capture_output=True, text=True)
            self.assertEqual(r.returncode, 2)
            self.assertFalse(os.path.exists(f"{d}/j"))


if __name__ == "__main__":
    unittest.main()
