#!/usr/bin/env python3
"""Tests for scripts/image-scan (SEC-12, #104): the owner's policy of 2026-12-15.
Run: python3 -I scripts/image-scan.test.py"""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))


def vuln(i, fixed):
    return {"id": i, "affected": [{"ranges": [{"events": [{"introduced": "0"}] + ([{"fixed": fixed}] if fixed else [])}]}]}


def scan(*pkgs):
    return {"results": [{"packages": [{"package": {"name": n, "version": v, "ecosystem": e}, "vulnerabilities": vs} for n, v, e, vs in pkgs]}]}


class ImageScan(unittest.TestCase):
    def run_on(self, data):
        d = tempfile.mkdtemp(prefix="image-scan-")
        try:
            src = os.path.join(d, "in.json")
            with open(src, "w") as f:
                json.dump(data, f)
            r = subprocess.run([sys.executable, "-I", os.path.join(HERE, "image-scan"), "--from-json", src, "--out", os.path.join(d, "out")], capture_output=True, text=True)
            with open(os.path.join(d, "out", "image-report.md")) as f:
                return r.returncode, f.read()
        finally:
            shutil.rmtree(d)

    def test_a_bookworm_fix_blocks(self):
        code, rep = self.run_on(scan(("glibc", "2.36-9+deb12u14", "Debian:12", [vuln("DLA-1", "2.36-9+deb12u15")])))
        self.assertEqual(code, 1)
        self.assertIn("| glibc | 2.36-9+deb12u14 | DLA-1 | 2.36-9+deb12u15 |", rep)

    def test_a_fix_only_in_a_later_debian_or_none_is_reported(self):
        code, rep = self.run_on(scan(("util-linux", "2.38.1-5+deb12u3", "Debian:12", [vuln("CVE-1", "2.41.3-1"), vuln("CVE-2", None)])))
        self.assertEqual(code, 0, rep)
        self.assertIn("0 blocking", rep)
        self.assertIn("| util-linux | 2 |", rep)

    def test_a_fixable_non_debian_package_blocks(self):
        code, _ = self.run_on(scan(("openssl-rs", "0.10.0", "crates.io", [vuln("RUSTSEC-1", "0.10.1")])))
        self.assertEqual(code, 1)


if __name__ == "__main__":
    unittest.main(verbosity=1)
