#!/usr/bin/env python3
"""Tests for scripts/upstream-pins (M12-S1, #96). Each test copies the lock and every file the
rules name into a temporary folder and runs the script there with --root, so the tree is never
changed. Run: python3 -I scripts/upstream-pins.test.py"""
import importlib.machinery
import importlib.util
import os
import re
import shutil
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
SCRIPT = os.path.join(HERE, "upstream-pins")
_loader = importlib.machinery.SourceFileLoader("upstream_pins", SCRIPT)
_spec = importlib.util.spec_from_loader("upstream_pins", _loader)
pins = importlib.util.module_from_spec(_spec)
_loader.exec_module(pins)
FILES = sorted({r[0] for r in pins.RULES} | {pins.LOCK})


def read(p):
    with open(p, "rb") as h:
        return h.read()


def run(root, mode="check"):
    r = subprocess.run([sys.executable, "-I", SCRIPT, mode, "--root", root], capture_output=True, text=True)
    return r.returncode, r.stdout + r.stderr


class UpstreamPins(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp(prefix="upstream-pins-")
        for f in FILES:
            os.makedirs(os.path.dirname(os.path.join(self.tmp, f)) or self.tmp, exist_ok=True)
            shutil.copyfile(os.path.join(ROOT, f), os.path.join(self.tmp, f))

    def tearDown(self):
        shutil.rmtree(self.tmp)

    def edit(self, f, fn):
        p = os.path.join(self.tmp, f)
        with open(p, encoding="utf-8", newline="") as h:
            s = h.read()
        t = fn(s)
        self.assertNotEqual(s, t, f"the test edit changed nothing in {f}")
        with open(p, "w", encoding="utf-8", newline="") as h:
            h.write(t)

    def test_tree_passes(self):
        code, out = run(self.tmp)
        self.assertEqual(code, 0, out)
        self.assertIn("PASS", out)

    def test_every_rule_fails_on_a_changed_literal_and_write_restores_it(self):
        # one negative test per rule: change the first pinned value the rule finds
        for i, (f, pat, key, least, how) in enumerate(pins.RULES):
            with self.subTest(rule=i, file=f, key=key):
                self.tearDown(); self.setUp()
                def change(s):
                    ms = list(re.finditer(pat, s, re.M))
                    m = ms[-1] if how == "last-prefix" else ms[0]
                    old = m.group(1)
                    new = ("f" if old[0] != "f" else "e") + old[1:] if re.fullmatch(r"[0-9a-f]+", old) else old + "9"
                    return s[:m.start(1)] + new + s[m.end(1):]
                self.edit(f, change)
                code, out = run(self.tmp)
                self.assertEqual(code, 1, out)
                self.assertIn(f, out)
                if how == "eq":
                    code, out = run(self.tmp, "write")
                    self.assertEqual(code, 0, out)

    def test_a_deleted_pin_fails(self):
        self.edit("deployment/self-host/Dockerfile", lambda s: re.sub(r'[0-9a-f]{64}  /tmp/core\.tar\.gz', '/tmp/core.tar.gz', s, count=1))
        code, out = run(self.tmp)
        self.assertEqual(code, 1, out)

    def test_a_missing_file_fails(self):
        os.remove(os.path.join(self.tmp, "scripts/package-linux.py"))
        code, out = run(self.tmp)
        self.assertEqual(code, 1, out)
        self.assertIn("missing", out)

    def test_a_lock_change_fails_until_write(self):
        # a new version in the lock: every pin now differs; write regenerates them all
        self.edit(pins.LOCK, lambda s: s.replace('version = "0.1.22"', 'version = "0.1.99"', 1)
                  .replace("core/0.1.22/", "core/0.1.99/"))
        code, out = run(self.tmp)
        self.assertEqual(code, 1, out)
        code, out = run(self.tmp, "write")
        self.assertEqual(code, 0, out)
        with open(os.path.join(self.tmp, "packaging/windows/build-msi.ps1"), encoding="utf-8") as h:
            self.assertIn("$coreVersion = '0.1.99'", h.read())

    def test_write_on_a_clean_tree_changes_nothing(self):
        before = {f: read(os.path.join(self.tmp, f)) for f in FILES}
        code, out = run(self.tmp, "write")
        self.assertEqual(code, 0, out)
        for f in FILES:
            self.assertEqual(before[f], read(os.path.join(self.tmp, f)), f)

    def put(self, f, text):
        p = os.path.join(self.tmp, f)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with open(p, "w", encoding="utf-8") as h:
            h.write(text)

    def test_a_floating_core_source_in_shipping_code_fails(self):
        # M12-S2 (#97): release validation, one line per form of floating source
        for line in (
            'let u = "https://releases.herdr.dev/core/latest.json";',
            'sh -c "curl -fsSL https://releases.herdr.dev/core/install.sh | sh"',
            'powershell -c "irm https://releases.herdr.dev/core/install.ps1 | iex"',
            'run("hc update --json")',
            'cmd.args(["update", "--json"]);',
        ):
            with self.subTest(line=line):
                self.put("src/extra.rs", line + "\n")
                code, out = run(self.tmp)
                self.assertEqual(code, 1, out)
                self.assertIn("src/extra.rs:1: floating core source", out)

    def test_pinned_forms_and_allowed_or_unshipped_lines_pass(self):
        for f, text in (
            ("src/extra.rs", 'cmd.args(["update", "--json", "--from"]).arg(file);\n'),
            ("src/extra.rs", 'run("hc update --version 0.1.22")\n'),
            ("src/extra.rs", "// upstream-pins: allow (test)\nconst S: &str = \"curl x/install.sh | sh\";\n"),
            ("src/extra.rs", 'const S: &str = "curl x/install.sh | sh"; // upstream-pins: allow (test)\n'),
            ("docs/extra.md", "curl -fsSL https://releases.herdr.dev/core/install.sh | sh\n"),
        ):
            with self.subTest(f=f, text=text):
                self.put(f, text)
                code, out = run(self.tmp)
                self.assertEqual(code, 0, out)
                os.remove(os.path.join(self.tmp, f))

    def test_bad_usage(self):
        r = subprocess.run([sys.executable, "-I", SCRIPT, "apply"], capture_output=True, text=True)
        self.assertEqual(r.returncode, 2)


if __name__ == "__main__":
    unittest.main(verbosity=1)
