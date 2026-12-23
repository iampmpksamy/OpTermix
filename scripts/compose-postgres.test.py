"""M13-S1 (#106): the PostgreSQL service of deployment/self-host/compose.yaml, read with
`docker compose config` on a copy in a temporary folder: nothing is started."""
import json, os, re, shutil, subprocess, tempfile, unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SELF_HOST = ROOT / "deployment/self-host"


def config(profiles):
    with tempfile.TemporaryDirectory() as d:
        for f in ("compose.yaml", "Caddyfile"):
            shutil.copy2(SELF_HOST / f, d)
        shutil.copytree(SELF_HOST / "postgres", Path(d) / "postgres")
        (Path(d) / ".env").write_text(f"OPTERMIX_PROJECT=pgtest\nCOMPOSE_PROFILES={profiles}\n")
        env = {k: v for k, v in os.environ.items() if k in ("PATH", "HOME") or k.startswith("DOCKER_")}
        out = subprocess.run(["docker", "compose", "-f", "compose.yaml", "config", "--format", "json"], cwd=d,
                             capture_output=True, text=True, env=env)
        if out.returncode != 0:
            raise AssertionError(f"docker compose config failed ({out.returncode}): {out.stderr.strip()}")
        return json.loads(out.stdout)


@unittest.skipUnless(shutil.which("docker"), "needs docker compose")
class ComposePostgres(unittest.TestCase):
    def test_off_by_default(self):
        d = config("")
        self.assertEqual(sorted(d["services"]), ["gateway"])
        self.assertEqual(sorted(d["services"]["gateway"]["networks"]), ["default"])

    def test_no_published_port_and_internal_network_only(self):
        d = config("postgres,https")
        pg = d["services"]["postgres"]
        self.assertNotIn("ports", pg)
        self.assertNotIn("expose", pg)
        self.assertNotIn("network_mode", pg)
        self.assertEqual(sorted(pg["networks"]), ["internal"])
        self.assertIs(d["networks"]["internal"]["internal"], True)

    def test_hardening_and_pin(self):
        pg = config("postgres")["services"]["postgres"]
        self.assertRegex(pg["image"], r"^optermix-postgres:[\w.-]+-uid10001$")
        self.assertEqual(pg["user"], "999:999")
        self.assertIs(pg["read_only"], True)
        self.assertEqual(pg["cap_drop"], ["ALL"])
        self.assertNotIn("cap_add", pg)
        self.assertEqual(pg["security_opt"], ["no-new-privileges:true"])
        for limit in ("pids_limit", "mem_limit", "cpus", "shm_size"):
            self.assertTrue(pg.get(limit), limit)
        self.assertFalse([v for v in pg["volumes"] if "docker.sock" in str(v.get("source"))])

    def test_backup_has_no_network_and_reads_the_hub_data_only(self):
        d = config("postgres,backup")
        b = d["services"]["backup"]
        self.assertEqual(b["network_mode"], "none")
        self.assertNotIn("ports", b)
        self.assertEqual(b["user"], "10001:10001")
        self.assertIs(b["read_only"], True)
        self.assertEqual(b["cap_drop"], ["ALL"])
        self.assertEqual({v["target"]: v.get("read_only", False) for v in b["volumes"]},
                         {"/var/run/postgresql": False, "/wal": False, "/backups": False, "/data": True})
        # the database reaches neither the backups nor the Hub's data, and nobody else has the socket
        self.assertFalse({"backups", "data"} & {v["source"] for v in d["services"]["postgres"]["volumes"]})
        self.assertFalse({"pgsocket", "wal", "backups"} & {v["source"] for v in d["services"]["gateway"]["volumes"]})
        self.assertEqual(d["volumes"]["pgdata"]["name"], "pgtest_pgdata")

    def test_no_password_in_the_settings(self):
        text = json.dumps(config("postgres")["services"]["postgres"]["environment"])
        self.assertIsNone(re.search(r"password|trust", text, re.I))

    def test_nobody_reaches_the_superuser_over_the_network(self):
        rules = [l.split() for l in (SELF_HOST / "postgres/pg_hba.conf").read_text().splitlines() if l.strip() and not l.startswith("#")]
        hosts = [r for r in rules if r[0].startswith("host")]
        self.assertEqual(hosts[0], ["host", "all", "postgres", "all", "reject"])
        self.assertEqual(hosts[1], ["host", "all", "optermix_backup", "all", "reject"])
        self.assertEqual(hosts[-1], ["host", "all", "all", "all", "reject"])
        self.assertFalse([r for r in rules if r[-1] in ("trust", "password", "md5")])


if __name__ == "__main__":
    unittest.main()
