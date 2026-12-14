#!/usr/bin/env python3
"""Check 15: migration rollback on fixtures (ROLLBACK-PLAN.md sections 3 and 4). Standard library only.
1. The source (verified copy) is byte-identical after the import (SHA-256 before/after) and still opens as schema 3.
2. Rollback BEFORE T0: a simulated live file is fenced (user_version 1000, MIGRATION-PLAN.md section 7 step 4),
   then the verified copy is put back (the fenced file is kept as .replaced-<UTC>, as restore.sh does).
3. Rollback AFTER T0: writes made on PostgreSQL after T0 are not in the SQLite file; restoring it alone
   loses them, and a device revoked after T0 would be valid again (R2, R3).
"""
import hashlib, json, os, shutil, sqlite3, subprocess, sys, time
SP = os.path.dirname(os.path.abspath(__file__)) + "/.."
SRC = SP + "/data/fixture-good.db"
def sha(p): return hashlib.sha256(open(p, "rb").read()).hexdigest()
def psql(role, db, sql):
    p = subprocess.run(["docker", "exec", "-i", "m11-pgproto", "psql", "-X", "-q", "-tA", "-v", "ON_ERROR_STOP=1", "-U", role, "-d", db], input=sql.encode(), capture_output=True)
    if p.returncode: sys.exit(p.stderr.decode())
    return p.stdout.decode().strip()
out = {"label": "newly executed", "at_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())}
before = open(SP + "/out/c13-source-sha-before.txt").read().split()[0]
out["1_source_sha256_before_import"] = before
out["1_source_sha256_now"] = sha(SRC)
out["1_source_unchanged"] = before == out["1_source_sha256_now"]
db = sqlite3.connect("file:%s?mode=ro" % SRC, uri=True)
out["1_source_user_version"] = db.execute("PRAGMA user_version").fetchone()[0]
out["1_source_integrity"] = db.execute("PRAGMA integrity_check").fetchone()[0]
inv = json.load(open(SP + "/out/c13-migrate-good.json"))["stage1_inventory"]["counts"]
out["1_source_counts_equal_inventory"] = all(db.execute("SELECT count(*) FROM %s" % t).fetchone()[0] == n for t, n in inv.items())
# 2. before T0: fence a simulated live file, then roll back to the verified copy
live = SP + "/data/live-sim.db"
shutil.copyfile(SRC, live); os.chmod(live, 0o600)
lv = sqlite3.connect(live); lv.execute("PRAGMA user_version = 1000"); lv.commit(); lv.close()
out["2_fenced_user_version"] = sqlite3.connect("file:%s?mode=ro" % live, uri=True).execute("PRAGMA user_version").fetchone()[0]
out["2_fenced_sha_differs_from_copy"] = sha(live) != before
stamp = time.strftime("%Y%m%dT%H%M%SZ", time.gmtime())
os.rename(live, live + ".replaced-" + stamp)
shutil.copyfile(SRC, live)
out["2_after_rollback_sha_equals_verified_copy"] = sha(live) == before
out["2_after_rollback_user_version"] = sqlite3.connect("file:%s?mode=ro" % live, uri=True).execute("PRAGMA user_version").fetchone()[0]
out["2_replaced_file_kept"] = os.path.exists(live + ".replaced-" + stamp)
# 3. after T0: writes on PostgreSQL that the SQLite file does not have
org, o = psql("optermix_migrator", "optermix_mig", "SELECT organization_id, user_id FROM identity.memberships").split("|")
pref_key, pref_rev = db.execute("SELECT key, rev FROM prefs ORDER BY key LIMIT 1").fetchone()
t0 = psql("optermix_app", "optermix_mig", "SELECT now()")
res = psql("optermix_app", "optermix_mig", f"""
BEGIN;
SELECT set_config('optermix.org_id', '{org}', true), set_config('optermix.user_id', '{o}', true), set_config('optermix.client_ids', '*', true) \\g /dev/null
UPDATE identity.devices SET revoked_at = now(), revoked_reason = 'revoked after T0', rev = rev + 1
 WHERE id = (SELECT id FROM identity.devices WHERE revoked_at IS NULL ORDER BY id LIMIT 1) RETURNING 'revoked ' || id;
UPDATE identity.user_preferences SET value = '{{"theme":"light"}}', rev = rev + 1, updated_at = now() WHERE key = '{pref_key}' RETURNING 'pref ' || key || ' rev ' || rev;
INSERT INTO identity.authentication_sessions (token_hash, user_id, csrf, created_at, last_seen_at, expires_at, user_agent)
VALUES (encode(sha256('post-t0'::bytea), 'hex'), '{o}', 'c', now(), now(), now() + interval '1 hour', 'post-T0 browser') RETURNING 'session added';
COMMIT;""")
out["3_T0_utc"] = t0
out["3_writes_after_T0_on_postgres"] = res.splitlines()
# what the rollback target says about the same objects
rev_dev = psql("optermix_migrator", "optermix_mig", "SELECT id FROM identity.devices WHERE revoked_reason = 'revoked after T0'")
# map back to the wire id through the same 128-bit mapping (Python, no import_stage left)
CROCK = "0123456789abcdefghjkmnpqrstvwxyz"
n = int(rev_dev.replace("-", ""), 16); body = []
for _ in range(26): body.append(CROCK[n & 31]); n >>= 5
wire = "dv_" + "".join(reversed(body))
row = db.execute("SELECT revoked FROM devices WHERE id = ? UNION ALL SELECT revoked FROM mobile_devices WHERE id = ?", (wire, wire)).fetchone()
out["3_revoked_device_wire_id"] = wire
out["3_in_sqlite_that_device_revoked"] = row[0] if row else "not found"
out["3_in_sqlite_pref_rev"] = db.execute("SELECT rev FROM prefs WHERE key = ?", (pref_key,)).fetchone()[0]
out["3_in_postgres_pref_rev"] = int(psql("optermix_migrator", "optermix_mig", f"SELECT rev FROM identity.user_preferences WHERE key = '{pref_key}'"))
out["3_in_sqlite_post_T0_session"] = db.execute("SELECT count(*) FROM sessions WHERE user_agent = 'post-T0 browser'").fetchone()[0]
out["3_conclusion"] = ("Restoring the SQLite file alone after T0 loses these writes: the device revoked after T0 is NOT revoked in the file "
                       "(it would be valid again: blocking rule R3), the preference falls back to the older rev, the post-T0 session is gone. "
                       "ROLLBACK-PLAN.md section 4 (export since T0, replay R3 items, reconcile) is required; it is design only and was not run.")
out["4_source_still_unchanged_at_end"] = sha(SRC) == before
print(json.dumps(out, indent=1, ensure_ascii=False))
json.dump(out, open(SP + "/out/c15-rollback.json", "w"), indent=1, ensure_ascii=False)
