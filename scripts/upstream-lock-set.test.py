#!/usr/bin/env python3
"""Tests for scripts/upstream-lock-set (M12-S3, #98) in a temporary copy of the pinned files.
Run: python3 -I scripts/upstream-lock-set.test.py"""
import importlib.machinery
import importlib.util
import os
import shutil
import subprocess
import sys
import tempfile
import tomllib
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
_loader = importlib.machinery.SourceFileLoader("upstream_pins", os.path.join(HERE, "upstream-pins"))
_spec = importlib.util.spec_from_loader("upstream_pins", _loader)
pins = importlib.util.module_from_spec(_spec)
_loader.exec_module(pins)
FILES = sorted({r[0] for r in pins.RULES} | {pins.LOCK})


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def lock(root):
    with open(os.path.join(root, pins.LOCK), "rb") as f:
        return tomllib.load(f)


class LockSet(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.mkdtemp(prefix="lock-set-")
        for f in FILES:
            os.makedirs(os.path.dirname(os.path.join(self.d, f)) or self.d, exist_ok=True)
            shutil.copyfile(os.path.join(ROOT, f), os.path.join(self.d, f))
        self.core = next(c for c in lock(self.d)["component"] if c["name"] == "herdr-core")

    def tearDown(self):
        shutil.rmtree(self.d)

    def set(self, version, commit, lin, linb, win, winb):
        return subprocess.run([sys.executable, "-I", os.path.join(HERE, "upstream-lock-set"), "--lock", os.path.join(self.d, pins.LOCK),
                               "--version", version, "--commit", commit, "--checked", "2026-12-14",
                               "--linux-sha256", lin, "--linux-binary-sha256", linb, "--windows-sha256", win,
                               "--windows-binary-sha256", winb], capture_output=True, text=True)

    def pins(self, mode):
        return subprocess.run([sys.executable, "-I", os.path.join(HERE, "upstream-pins"), mode, "--root", self.d], capture_output=True, text=True)

    def test_the_pinned_values_change_nothing_but_the_date(self):
        c, a = self.core, self.core["artifact"]
        before = read(os.path.join(self.d, pins.LOCK))
        r = self.set(c["version"], c["commit"], a["linux-x86_64"]["sha256"], a["linux-x86_64"]["binary_sha256"],
                     a["windows-x86_64"]["sha256"], a["windows-x86_64"]["binary_sha256"])
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(read(os.path.join(self.d, pins.LOCK)), before.replace(
            f"last_checked = {c['last_checked']}\nlast_integrated", f"last_checked = 2026-12-14\nlast_integrated", 1))

    def test_a_new_version_reaches_every_pin_after_write(self):
        r = self.set("9.8.7", "a" * 40, "1" * 64, "2" * 64, "3" * 64, "4" * 64)
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(self.pins("check").returncode, 1, "the shipping pins still name the old version")
        w = self.pins("write")
        self.assertEqual(w.returncode, 0, w.stdout)
        core = next(c for c in lock(self.d)["component"] if c["name"] == "herdr-core")
        self.assertEqual((core["version"], core["tag"], core["commit"]), ("9.8.7", "v9.8.7", "a" * 40))
        self.assertEqual(core["artifact"]["linux-x86_64"]["url"], "https://releases.herdr.dev/core/9.8.7/herdr-core-linux-x86_64.tar.gz")
        self.assertEqual(core["artifact"]["windows-x86_64"]["binary_sha256"], "4" * 64)
        cand = next(c for c in lock(self.d)["candidate"] if c["name"] == "herdr-core")
        self.assertNotEqual(cand["version"], "9.8.7", "candidates are left alone")
        pin = read(os.path.join(self.d, "src/core_pin.rs"))
        self.assertIn('pub const VERSION: &str = "9.8.7";', pin)
        self.assertIn('"' + "4" * 64 + '"', pin)

    def test_bad_input_is_refused(self):
        r = self.set("latest", "a" * 40, "1" * 64, "2" * 64, "3" * 64, "4" * 64)
        self.assertNotEqual(r.returncode, 0)
        r = self.set("1.2.3", "a" * 40, "XYZ", "2" * 64, "3" * 64, "4" * 64)
        self.assertNotEqual(r.returncode, 0)


if __name__ == "__main__":
    unittest.main(verbosity=1)
