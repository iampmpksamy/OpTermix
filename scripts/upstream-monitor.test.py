#!/usr/bin/env python3
"""Tests for scripts/upstream-monitor (M12-S3, #98), offline: every URL is a fixture file.
Run: python3 -I scripts/upstream-monitor.test.py"""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import tomllib
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPT = os.path.join(HERE, "upstream-monitor")
with open(os.path.join(os.path.dirname(HERE), "upstream", "upstream-lock.toml"), "rb") as f:
    LOCK = tomllib.load(f)
CORE = next(c for c in LOCK["component"] if c["name"] == "herdr-core")
REPOS = {"herdr-core": "herdrdev/herdr-core", "herdr-app": "herdrdev/herdr-app", "ghostty": None, "herdr": "herdrdev/herdr"}


class Monitor(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.mkdtemp(prefix="upstream-monitor-")
        self.fx = os.path.join(self.d, "fx")
        man = {"version": CORE["version"], "generation": CORE["api_generation"],
               "targets": {t: {"url": a["url"], "sha256": a["sha256"]} for t, a in CORE["artifact"].items()}}
        self.put(CORE["manifest"], man)
        self.put("https://releases.herdr.dev/core/latest.json", {"version": CORE["version"], "generation": CORE["api_generation"]})
        for repo, version in (("herdrdev/herdr-core", CORE["version"]), ("herdrdev/herdr-app", "0.1.20"), ("herdrdev/herdr", "0.9.5")):
            self.put(f"https://api.github.com/repos/{repo}/tags", [{"name": f"v{version}"}, {"name": "v0.0.1"}, {"name": "nightly"}])
            self.put(f"https://api.github.com/repos/{repo}/security-advisories", [])
        for b in LOCK.get("base_image", []):
            repo = b["name"] if "/" in b["name"] else f"library/{b['name']}"
            self.put(f"https://registry-1.docker.io/v2/{repo}/manifests/{b['tag']}.json", {"digest": b["digest"]})

    def tearDown(self):
        shutil.rmtree(self.d)

    def put(self, url, data):
        p = os.path.join(self.fx, url.split("://", 1)[1].split("?", 1)[0])
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with open(p, "w") as f:
            json.dump(data, f)

    def run_monitor(self):
        out = os.path.join(self.d, "out")
        r = subprocess.run([sys.executable, "-I", SCRIPT, "--fixtures", self.fx, "--out", out, "--fail-on", "alarm"],
                           capture_output=True, text=True)
        with open(os.path.join(out, "report.json")) as f:
            return r.returncode, json.load(f), r.stdout + r.stderr

    def test_nothing_new_when_upstream_matches_the_lock(self):
        code, rep, out = self.run_monitor()
        self.assertEqual(code, 0, out)
        self.assertEqual(rep, {"findings": [], "errors": []})

    def test_a_changed_pinned_archive_is_an_alarm(self):
        man = {"version": CORE["version"], "generation": 1,
               "targets": {t: {"url": a["url"], "sha256": "0" * 64} for t, a in CORE["artifact"].items()}}
        self.put(CORE["manifest"], man)
        code, rep, out = self.run_monitor()
        self.assertEqual(code, 2, out)
        self.assertTrue(any(f["level"] == "alarm" and "changed upstream" in f["what"] for f in rep["findings"]), rep)

    def test_a_new_generation_is_an_alarm_and_a_new_version_a_finding(self):
        self.put("https://releases.herdr.dev/core/latest.json", {"version": "9.0.0", "generation": 2})
        self.put("https://api.github.com/repos/herdrdev/herdr-app/tags", [{"name": "v9.0.0"}])
        code, rep, out = self.run_monitor()
        self.assertEqual(code, 2, out)
        what = [(f["level"], f["component"], f["what"]) for f in rep["findings"]]
        self.assertIn(("finding", "herdr-core", "new release 9.0.0 (pinned %s)" % CORE["version"]), what)
        self.assertTrue(any(l == "alarm" and "generation 2" in w for l, _, w in what), what)
        self.assertTrue(any(c == "herdr-app" and "v9.0.0" in w for _, c, w in what), what)

    def test_a_new_advisory_is_a_finding(self):
        self.put("https://api.github.com/repos/herdrdev/herdr-core/security-advisories",
                 [{"ghsa_id": "GHSA-test-0000-0000", "summary": "x", "published_at": "2099-01-01T00:00:00Z", "html_url": "https://example.invalid"}])
        code, rep, out = self.run_monitor()
        self.assertEqual(code, 0, out)
        self.assertTrue(any("GHSA-test-0000-0000" in f["what"] for f in rep["findings"]), rep)


class Images(Monitor):
    def test_a_new_base_image_digest_is_a_finding(self):
        b = LOCK["base_image"][0]
        repo = b["name"] if "/" in b["name"] else f"library/{b['name']}"
        self.put(f"https://registry-1.docker.io/v2/{repo}/manifests/{b['tag']}.json", {"digest": "sha256:" + "f" * 64})
        code, rep, out = self.run_monitor()
        self.assertEqual(code, 0, out)
        self.assertTrue(any(f["component"] == f"image {b['name']}:{b['tag']}" and "new digest" in f["what"] for f in rep["findings"]), rep)


if __name__ == "__main__":
    unittest.main(verbosity=1)
