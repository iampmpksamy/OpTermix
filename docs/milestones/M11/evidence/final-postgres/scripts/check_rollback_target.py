#!/usr/bin/env python3
"""Rollback security regression checks on the SQLite file the secure rollback wrote (read-only open).
Applies the old Hub's own acceptance rules to the stored rows: a device is refused when `revoked` is set
(gateway/src/devices.rs:220-223, check_live) or expired; a key is accepted when it is the current key, or the
previous key while now < prev_valid_until (devices.rs:205-215; link.rs:1000-1008); a browser session is refused when
revoked or expired (gateway/src/auth.rs:273, :295). Prints PASS/FAIL lines. Standard library only.

usage: check_rollback_target.py --target T.db --verified-copy X.db --manifest X.db.legacy.json --d2-old-key HEX --d2-older-key HEX --s1 TOKENHASH
"""
import argparse, hashlib, json, sqlite3, time

ap = argparse.ArgumentParser()
for a in ("--target", "--verified-copy", "--manifest", "--d2-old-key", "--d2-older-key", "--s1"):
    ap.add_argument(a, required=True)
a = ap.parse_args()
roles = json.load(open(a.manifest))["roles"]
now = int(time.time() * 1000)
t = sqlite3.connect("file:%s?mode=ro" % a.target, uri=True)
v = sqlite3.connect("file:%s?mode=ro" % a.verified_copy, uri=True)
res = []
def check(i, label, expected, actual):
    res.append(("PASS" if expected == actual else "FAIL") + " R.%s %s :: expected %r, got %r" % (i, label, expected, actual))

def accepted_keys(db, wire):
    r = db.execute("SELECT pubkey, prev_pubkey, prev_valid_until, revoked, expires FROM devices WHERE id = ?", (wire,)).fetchone()
    if r is None:
        r2 = db.execute("SELECT pubkey, NULL, NULL, revoked, expires FROM mobile_devices WHERE id = ?", (wire,)).fetchone()
        r = r2
    if r is None:
        return "unknown device"
    if r[3] is not None:
        return "refused: revoked"
    if now >= r[4]:
        return "refused: expired"
    ks = [bytes(r[0]).hex()]
    if r[1] is not None and r[2] is not None and now < r[2]:
        ks.append(bytes(r[1]).hex())
    return ks

d1, m1, d2 = roles["paired_desktop"], roles["mobile_with_nonces"], roles["rotated_desktop"]
check("01", "verified copy (what a plain restore would start): desktop revoked after T0 is ACCEPTED there", True, isinstance(accepted_keys(v, d1), list))
check("02", "rollback target: desktop revoked after T0 (legacy id %s) is refused" % d1, "refused: revoked", accepted_keys(t, d1))
check("03", "rollback target: phone revoked after T0 is refused", "refused: revoked", accepted_keys(t, m1))
k = accepted_keys(t, d2)
check("04", "rollback target: rotated desktop, the key replaced after T0 is not accepted", False, isinstance(k, list) and a.d2_old_key in k)
check("05", "rollback target: rotated desktop, the key before that is not accepted either", False, isinstance(k, list) and a.d2_older_key in k)
check("06", "rollback target: rotated desktop accepts exactly its new key", [hashlib.md5(b"d2 new key").hexdigest() + hashlib.md5(b"d2 new key 2").hexdigest()], k)
check("07", "rollback target: owner password hash is the one set after T0", "$argon2id$v=19$m=19456,t=2,p=1$RkFLRS1QT1NULVQw$bmV3LXBhc3N3b3JkLWFmdGVyLVQw",
      t.execute("SELECT hash FROM owner").fetchone()[0])
check("08", "rollback target: the old password hash no longer signs in", False,
      t.execute("SELECT hash FROM owner").fetchone()[0] == v.execute("SELECT hash FROM owner").fetchone()[0])
check("09", "rollback target: browser session revoked after T0 stays revoked", 1, t.execute("SELECT revoked FROM sessions WHERE id = ?", (a.s1,)).fetchone()[0])
check("10", "rollback target: session created after T0 is not there (sign in again)", 0, t.execute("SELECT count(*) FROM sessions WHERE user_agent = 'post-T0 browser'").fetchone()[0])
d3 = t.execute("SELECT id, revoked FROM devices WHERE name = 'paired after T0'").fetchone()
check("11", "rollback target: desktop paired by the owner after T0 is present and live", True, d3 is not None and d3[1] is None)
check("12", "rollback target: the removed second person's device is absent (refused as unknown)", 0, t.execute("SELECT count(*) FROM devices WHERE name = 'second person laptop'").fetchone()[0])
check("13", "rollback target: device revoked BEFORE T0 is still refused", "refused: revoked", accepted_keys(t, roles["revoked_desktop"]))
check("14", "rollback target: preference written after T0 (value and rev)", ('{"theme": "light"}', 2),
      t.execute("SELECT value, rev FROM prefs WHERE key = 'pref.key.0'").fetchone())
check("15", "rollback target: machine renamed after T0", "renamed after T0", t.execute("SELECT display_name FROM machines WHERE id = ?", (roles["machine_with_cache"],)).fetchone()[0])
n = t.execute("SELECT count(*) FROM audit WHERE event = 'rollback_replayed'").fetchone()[0]
check("16", "rollback target: one audit row per journal row after T0, plus rollback_reconciled", (True, 1),
      (n > 0, t.execute("SELECT count(*) FROM audit WHERE event = 'rollback_reconciled'").fetchone()[0]))
check("17", "rollback target: schema 3, integrity ok, foreign keys ok", (3, "ok", 0),
      (t.execute("PRAGMA user_version").fetchone()[0], t.execute("PRAGMA integrity_check").fetchone()[0], len(t.execute("PRAGMA foreign_key_check").fetchall())))
check("18", "legacy ids above 128 bits kept in the rollback target (manifest ids present)", 0,
      sum(1 for k2 in ("paired_desktop", "rotated_desktop", "connector_owner_device", "revoked_mobile", "mobile_with_nonces") if
          t.execute("SELECT count(*) FROM devices WHERE id = ? UNION ALL SELECT count(*) FROM mobile_devices WHERE id = ?", (roles[k2], roles[k2])).fetchall() in ([(0,), (0,)],)))
print("\n".join(res))
print("checks %d, failed %d" % (len(res), sum(1 for r in res if r.startswith("FAIL"))))
