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

    def test_a_listed_bookworm_fix_older_than_the_installed_version_does_not_block(self):
        # zlib CVE-2023-45853 as OSV lists it: "1.1-8+deb12u1" is older than the installed 1:1.2.13...
        code, rep = self.run_on(scan(("zlib", "1:1.2.13.dfsg-1+deb12u1", "Debian:12", [vuln("DEBIAN-CVE-2023-45853", "1.1-8+deb12u1")])))
        self.assertEqual(code, 0, rep)

    def test_dpkg_version_order(self):
        import importlib.machinery, importlib.util
        loader = importlib.machinery.SourceFileLoader("image_scan", os.path.join(HERE, "image-scan"))
        spec = importlib.util.spec_from_loader("image_scan", loader)
        m = importlib.util.module_from_spec(spec)
        loader.exec_module(m)
        for older, newer in [("2.36-9+deb12u14", "2.36-9+deb12u15"), ("1.1-8+deb12u1", "1:1.2.13.dfsg-1+deb12u1"),
                             ("1.0~rc1-1", "1.0-1"), ("2.38.1-5+deb12u3", "2.38.1-5+deb12u4"), ("9.1-1", "9.10-1")]:
            self.assertLess(m.dpkg_cmp(older, newer), 0, (older, newer))
            self.assertGreater(m.dpkg_cmp(newer, older), 0, (newer, older))
        self.assertEqual(m.dpkg_cmp("1:2.0-1", "1:2.0-1"), 0)

    def test_a_fixable_non_debian_package_blocks(self):
        code, _ = self.run_on(scan(("openssl-rs", "0.10.0", "crates.io", [vuln("RUSTSEC-1", "0.10.1")])))
        self.assertEqual(code, 1)


if __name__ == "__main__":
    unittest.main(verbosity=1)
