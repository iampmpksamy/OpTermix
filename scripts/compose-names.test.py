"""M12-S5 R2 (#100, G4 step 3): deployment/self-host/compose.yaml takes every setting under the
new OPTERMIX_* name or the REA_* name of 0.12.x and older (the new one wins), and gives the Hub
both container names with one value (a rollback to a 0.12.x image keeps its settings).
Runs `docker compose config` on a copy in a temporary folder: nothing is started."""
import json, os, shutil, subprocess, tempfile, unittest
from pathlib import Path

# Made after 0.12.x: no older Hub knows them, so they have only the new name.
NEW_ONLY = {"OPTERMIX_HUB_PROXY_SOCKET", "OPTERMIX_HUB_PROXY_UID"}
SELF_HOST = Path(__file__).resolve().parent.parent / "deployment/self-host"


def config(env_text):
    with tempfile.TemporaryDirectory() as d:
        for f in ("compose.yaml", "Caddyfile"):
            shutil.copy2(SELF_HOST / f, d)
        (Path(d) / ".env").write_text(env_text)
        # No REA_* or OPTERMIX_* from the caller's shell: only PATH, HOME and Docker's own settings.
        env = {k: v for k, v in os.environ.items() if k in ("PATH", "HOME") or k.startswith("DOCKER_")}
        out = subprocess.run(["docker", "compose", "-f", "compose.yaml", "config", "--format", "json"], cwd=d,
                             capture_output=True, text=True, env=env)
        if out.returncode != 0:
            raise AssertionError(f"docker compose config failed ({out.returncode}): {out.stderr.strip()}")
        return json.loads(out.stdout)


@unittest.skipUnless(shutil.which("docker"), "needs docker compose")
class ComposeNames(unittest.TestCase):
    def check(self, env_text, name, port, hub_name, connectors, uid):
        d = config(env_text)
        g = d["services"]["gateway"]
        e = g["environment"]
        self.assertEqual(d["name"], name)
        self.assertEqual(g["image"], f"optermix-hub:{g['image'].split(':')[1].split('-uid')[0]}-uid{uid}")
        self.assertEqual(g["ports"][0]["published"], str(port))
        self.assertEqual((e["OPTERMIX_HUB_NAME"], e["OPTERMIX_HUB_CONNECTORS"]), (hub_name, connectors))
        self.assertEqual(e["OPTERMIX_HUB_ORIGINS"], f"http://127.0.0.1:{port},http://localhost:{port}")
        new = [k for k in e if k.startswith("OPTERMIX_HUB_")]
        self.assertGreaterEqual(len(new), 12)
        self.assertEqual(NEW_ONLY - set(new), set())
        for k in set(new) - NEW_ONLY:
            x = k[len("OPTERMIX_HUB_"):]
            old = f"REA_GW_{x}" if f"REA_GW_{x}" in e else f"REA_HUB_{x}"
            self.assertEqual(e[old], e[k], f"{old} and {k} carry one value")

    def test_old_names_only(self):
        self.check("REA_PROJECT=p1\nREA_PORT=9001\nREA_HUB_NAME=Old\nREA_HUB_CONNECTORS=1\nREA_UID=1000\n", "p1", 9001, "Old", "1", 1000)

    def test_new_names_only(self):
        self.check("OPTERMIX_PROJECT=p2\nOPTERMIX_PORT=9002\nOPTERMIX_HUB_NAME=New\nOPTERMIX_HUB_CONNECTORS=1\nOPTERMIX_UID=1000\n", "p2", 9002, "New", "1", 1000)

    def test_no_project_name_is_refused(self):
        with self.assertRaises(AssertionError):
            config("OPTERMIX_PORT=9005\n")

    def test_new_name_wins_and_defaults_apply(self):
        self.check("OPTERMIX_PROJECT=p3\nREA_PORT=9003\nOPTERMIX_PORT=9004\n", "p3", 9004, "", "0", 10001)


if __name__ == "__main__":
    unittest.main()
