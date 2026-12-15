"""M12-S5 R2 (#100, G4 step 3; owner decision Q4): deployment/self-host/env-rename.sh rewrites an
.env from REA_* to OPTERMIX_* names, keeps every value and every other line, keeps a 0600 backup,
and refuses a file that already mixes both names or whose backup exists."""
import os, stat, subprocess, tempfile, unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parent.parent / "deployment/self-host/env-rename.sh"

OLD = """# Compose project name
REA_PROJECT=myhub
REA_PORT=8787
#REA_GW_ORIGINS=
REA_GW_ORIGINS="https://hub.example.lan,http://127.0.0.1:8787"
export REA_HUB_NAME='Home Hub = main'
REA_HUB_CONNECTORS=1
COMPOSE_PROFILES=https
   REA_UID=1000
# a note that mentions REA_PORT=1 in passing stays
"""
NEW = """# Compose project name
OPTERMIX_PROJECT=myhub
OPTERMIX_PORT=8787
#OPTERMIX_HUB_ORIGINS=
OPTERMIX_HUB_ORIGINS="https://hub.example.lan,http://127.0.0.1:8787"
export OPTERMIX_HUB_NAME='Home Hub = main'
OPTERMIX_HUB_CONNECTORS=1
COMPOSE_PROFILES=https
   OPTERMIX_UID=1000
# a note that mentions REA_PORT=1 in passing stays
"""


def run(path):
    return subprocess.run(["bash", str(SCRIPT), str(path)], capture_output=True, text=True)


class EnvRename(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        self.env = Path(self.dir.name) / ".env"

    def tearDown(self):
        self.dir.cleanup()

    def test_rewrites_names_only_and_keeps_a_private_backup(self):
        self.env.write_text(OLD)
        self.env.chmod(0o640)
        r = run(self.env)
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(self.env.read_text(), NEW)
        backup = Path(str(self.env) + ".rea-backup")
        self.assertEqual(backup.read_text(), OLD)
        self.assertEqual(stat.S_IMODE(backup.stat().st_mode), 0o600)
        self.assertEqual(stat.S_IMODE(self.env.stat().st_mode), 0o640)

    def test_a_file_without_old_names_is_left_alone(self):
        self.env.write_text("OPTERMIX_PROJECT=x\n")
        r = run(self.env)
        self.assertEqual(r.returncode, 0)
        self.assertEqual(self.env.read_text(), "OPTERMIX_PROJECT=x\n")
        self.assertFalse(Path(str(self.env) + ".rea-backup").exists())

    def test_a_mix_of_both_names_is_refused_and_nothing_changes(self):
        self.env.write_text("REA_PORT=1\nOPTERMIX_HUB_NAME=x\n")
        r = run(self.env)
        self.assertEqual(r.returncode, 3)
        self.assertEqual(self.env.read_text(), "REA_PORT=1\nOPTERMIX_HUB_NAME=x\n")
        self.assertFalse(Path(str(self.env) + ".rea-backup").exists())

    def test_an_existing_backup_is_never_overwritten(self):
        self.env.write_text("REA_PORT=1\n")
        backup = Path(str(self.env) + ".rea-backup")
        backup.write_text("older\n")
        r = run(self.env)
        self.assertEqual(r.returncode, 3)
        self.assertEqual((self.env.read_text(), backup.read_text()), ("REA_PORT=1\n", "older\n"))

    def test_install_asks_and_never_rewrites_on_a_rollback_or_without_a_terminal(self):
        install = (SCRIPT.parent / "install.sh").read_text()
        block = install[install.index("owner decision Q4"):install.index("(.env left as it is)")]
        self.assertIn("if (( build ))", block)          # never with --no-build (a rollback)
        self.assertIn("[[ -t 0 ]]", block)              # no terminal: no question, no rewrite
        self.assertIn("answer=n", block)                # the default is no
        self.assertIn("[y/N]", block)


if __name__ == "__main__":
    unittest.main()
