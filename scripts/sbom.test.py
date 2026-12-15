#!/usr/bin/env python3
"""Tests for scripts/sbom (SEC-12, #104). Run: python3 -I scripts/sbom.test.py"""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
SBOM = os.path.join(HERE, "sbom")
CORE_BIN_LINUX = None
with open(os.path.join(os.path.dirname(HERE), "upstream", "upstream-lock.toml"), "rb") as f:
    import tomllib
    _core = next(c for c in tomllib.load(f)["component"] if c["name"] == "herdr-core")
    CORE_VERSION = _core["version"]
    CORE_BIN_LINUX = _core["artifact"]["linux-x86_64"]["binary_sha256"]

CARGO = '''version = 3

[[package]]
name = "serde"
version = "1.0.200"
source = "registry+https://github.com/rust-lang/crates.io-index"

[[package]]
name = "optermix-app"
version = "0.12.0"
'''
NPM = {"name": "w", "lockfileVersion": 3, "packages": {
    "": {"name": "w", "version": "1.0.0"},
    "node_modules/@angular/core": {"version": "22.3.0"},
    "node_modules/rxjs": {"version": "7.8.2"},
    "node_modules/typescript": {"version": "5.9.0", "dev": True},
}}


def run(*args):
    r = subprocess.run([sys.executable, "-I", SBOM, *args], capture_output=True, text=True)
    return r.returncode, r.stdout + r.stderr


class Sbom(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.mkdtemp(prefix="sbom-test-")
        self.p = lambda n: os.path.join(self.d, n)
        with open(self.p("Cargo.lock"), "w") as f:
            f.write(CARGO)
        with open(self.p("package-lock.json"), "w") as f:
            json.dump(NPM, f)
        with open(self.p("app.deb"), "wb") as f:
            f.write(b"artifact bytes")
        self.inputs = ["--cargo", self.p("Cargo.lock"), "--npm", self.p("package-lock.json"), "--core", "linux-x86_64"]

    def tearDown(self):
        shutil.rmtree(self.d)

    def make(self, *extra):
        code, out = run("make", "--name", "optermix-deb", "--version", "0.12.0", "--artifact", self.p("app.deb"),
                        *extra, "-o", self.p("app.cdx.json"))
        self.assertEqual(code, 0, out)
        with open(self.p("app.cdx.json")) as f:
            return json.load(f)

    def check(self):
        return run("check", self.p("app.cdx.json"), "--artifact", self.p("app.deb"), *self.inputs)

    def test_lists_the_artifact_the_lockfile_packages_and_the_core_and_checks_them(self):
        bom = self.make(*self.inputs)
        self.assertEqual((bom["bomFormat"], bom["specVersion"]), ("CycloneDX", "1.5"))
        purls = {c["purl"] for c in bom["components"]}
        self.assertTrue({"pkg:cargo/serde@1.0.200", "pkg:cargo/optermix-app@0.12.0",
                         "pkg:npm/%40angular/core@22.3.0", "pkg:npm/rxjs@7.8.2"} <= purls, purls)
        self.assertNotIn("pkg:npm/typescript@5.9.0", purls, "dev-only packages are not shipped")
        core = [c for c in bom["components"] if c["name"] == "herdr-core"]
        self.assertEqual(core[0]["version"], CORE_VERSION)
        self.assertIn({"alg": "SHA-256", "content": CORE_BIN_LINUX}, core[0]["hashes"])
        code, out = self.check()
        self.assertEqual(code, 0, out)

    def test_a_missing_package_a_missing_core_or_another_artifact_fails(self):
        bom = self.make(*self.inputs)
        bom["components"] = [c for c in bom["components"] if c["name"] != "serde"]
        with open(self.p("app.cdx.json"), "w") as f:
            json.dump(bom, f)
        code, out = self.check()
        self.assertEqual(code, 1, out)
        self.assertIn("pkg:cargo/serde@1.0.200", out)

        self.make("--cargo", self.p("Cargo.lock"), "--npm", self.p("package-lock.json"))
        code, out = self.check()
        self.assertEqual(code, 1, out)
        self.assertIn("herdr-core", out)

        self.make(*self.inputs)
        with open(self.p("app.deb"), "ab") as f:
            f.write(b"changed")
        code, out = self.check()
        self.assertEqual(code, 1, out)
        self.assertIn("the BOM describes", out)


class Gradle(unittest.TestCase):
    def test_an_apk_sbom_lists_only_what_the_release_runtime_resolves(self):
        d = tempfile.mkdtemp(prefix="sbom-gradle-")
        try:
            lock = os.path.join(d, "gradle.lockfile")
            with open(lock, "w") as f:
                f.write("# Gradle lockfile\n"
                        "androidx.core:core-ktx:1.16.0=debugRuntimeClasspath,releaseRuntimeClasspath\n"
                        "junit:junit:4.13.2=debugUnitTestRuntimeClasspath\n"
                        "empty=annotationProcessor\n")
            apk = os.path.join(d, "app.apk")
            with open(apk, "wb") as f:
                f.write(b"apk")
            out = os.path.join(d, "app.cdx.json")
            code, msg = run("make", "--name", "optermix.apk", "--version", "1.0.0", "--artifact", apk, "--gradle", lock, "-o", out)
            self.assertEqual(code, 0, msg)
            with open(out) as f:
                purls = {c["purl"] for c in json.load(f)["components"]}
            self.assertEqual(purls, {"pkg:maven/androidx.core/core-ktx@1.16.0"}, "test-only libraries are not in the APK")
            code, msg = run("check", out, "--artifact", apk, "--gradle", lock)
            self.assertEqual(code, 0, msg)
        finally:
            shutil.rmtree(d)


if __name__ == "__main__":
    unittest.main(verbosity=1)
