#!/usr/bin/env python3
"""Tests for scripts/release-validate (M12-S3, #98): synthetic tar.gz, ZIP and deb artifacts with a
fake core whose hash a test lock pins, in a temporary copy of the files the checks read.
Run: python3 -I scripts/release-validate.test.py"""
import hashlib
import importlib.machinery
import importlib.util
import io
import os
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
import unittest
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
SCRIPT = os.path.join(HERE, "release-validate")
_loader = importlib.machinery.SourceFileLoader("upstream_pins", os.path.join(HERE, "upstream-pins"))
_spec = importlib.util.spec_from_loader("upstream_pins", _loader)
pins = importlib.util.module_from_spec(_spec)
_loader.exec_module(pins)
FILES = sorted({r[0] for r in pins.RULES} | {pins.LOCK, "Cargo.lock", "connector/Cargo.lock"})
CORE = b"fake herdr-core"


def tgz(members):
    buf = io.BytesIO()
    with tarfile.open(fileobj=buf, mode="w:gz") as tf:
        for name, data in members.items():
            info = tarfile.TarInfo(name)
            info.size = len(data)
            tf.addfile(info, io.BytesIO(data))
    return buf.getvalue()


def ar(members):
    out = b"!<arch>\n"
    for name, data in members.items():
        out += f"{name + '/':<16}{0:<12}{0:<6}{0:<6}{100644:<8}{len(data):<10}`\n".encode() + data + (b"\n" if len(data) % 2 else b"")
    return out


class ReleaseValidate(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.mkdtemp(prefix="release-validate-")
        self.root = os.path.join(self.d, "root")
        for f in FILES:
            os.makedirs(os.path.dirname(os.path.join(self.root, f)), exist_ok=True)
            shutil.copyfile(os.path.join(ROOT, f), os.path.join(self.root, f))
        h = hashlib.sha256(CORE).hexdigest()
        with open(os.path.join(ROOT, pins.LOCK)) as f:
            lock = re.sub(r'(binary_sha256 = ")[0-9a-f]{64}(")', lambda m: m.group(1) + h + m.group(2), f.read())
        self.lock = os.path.join(self.d, "lock.toml")
        with open(self.lock, "w") as f:
            f.write(lock)
        self.rel = os.path.join(self.d, "release")
        os.makedirs(self.rel)
        self.write("OpTermix-1.0.0-linux-x86_64.tar.gz", tgz({"OpTermix-1.0.0/core/herdr-core": CORE, "OpTermix-1.0.0/core/hc": CORE}))
        z = io.BytesIO()
        with zipfile.ZipFile(z, "w") as zf:
            zf.writestr("core\\herdr-core.exe", CORE)
            zf.writestr("optermix.exe", b"app")
        self.write("OpTermix-1.0.0-x64.zip", z.getvalue())
        self.write("optermix_1.0.0_amd64.deb", ar({"debian-binary": b"2.0\n", "control.tar.gz": tgz({}),
                                                   "data.tar.gz": tgz({"./opt/optermix/core/herdr-core": CORE})}))
        for name in ("OpTermix-1.0.0-linux-x86_64.tar.gz", "optermix_1.0.0_amd64.deb", "OpTermix-1.0.0-x64.zip"):
            self.sbom(name, "windows-x86_64" if name.endswith(".zip") else "linux-x86_64")

    def tearDown(self):
        shutil.rmtree(self.d)

    def write(self, name, data):
        with open(os.path.join(self.rel, name), "wb") as f:
            f.write(data)

    def sbom(self, name, target):
        f = os.path.join(self.rel, name)
        r = subprocess.run([sys.executable, "-I", os.path.join(HERE, "sbom"), "make", "--name", name, "--version", "1.0.0",
                            "--artifact", f, "--cargo", os.path.join(self.root, "Cargo.lock"),
                            "--cargo", os.path.join(self.root, "connector/Cargo.lock"), "--core", target, "--lock", self.lock,
                            "-o", f + ".cdx.json"], capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)

    def validate(self):
        r = subprocess.run([sys.executable, "-I", SCRIPT, "--dir", self.rel, "--no-attestation", "--lock", self.lock, "--root", self.root],
                           capture_output=True, text=True)
        return r.returncode, r.stdout + r.stderr

    def test_a_release_with_pinned_cores_and_sboms_passes(self):
        code, out = self.validate()
        self.assertEqual(code, 0, out)
        self.assertIn("3 artifact(s), PASS", out)

    def test_a_missing_sbom_fails(self):
        os.remove(os.path.join(self.rel, "OpTermix-1.0.0-x64.zip.cdx.json"))
        code, out = self.validate()
        self.assertEqual(code, 1, out)
        self.assertIn("OpTermix-1.0.0-x64.zip: no SBOM", out)

    def test_another_core_in_an_artifact_fails(self):
        self.write("OpTermix-1.0.0-linux-x86_64.tar.gz", tgz({"OpTermix-1.0.0/core/herdr-core": b"another core"}))
        self.sbom("OpTermix-1.0.0-linux-x86_64.tar.gz", "linux-x86_64")
        code, out = self.validate()
        self.assertEqual(code, 1, out)
        self.assertIn("core/herdr-core is", out)

    def test_a_planted_floating_source_fails(self):
        os.makedirs(os.path.join(self.root, "src"), exist_ok=True)
        with open(os.path.join(self.root, "src", "planted.rs"), "w") as f:
            f.write('const U: &str = "https://releases.herdr.dev/core/latest.json";\n')
        code, out = self.validate()
        self.assertEqual(code, 1, out)
        self.assertIn("floating core source", out)

    def test_an_empty_release_fails(self):
        for f in os.listdir(self.rel):
            os.remove(os.path.join(self.rel, f))
        code, out = self.validate()
        self.assertEqual(code, 1, out)


if __name__ == "__main__":
    unittest.main(verbosity=1)
