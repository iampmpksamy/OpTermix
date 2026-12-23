#!/usr/bin/env python3
"""M13-S4 (#109), from the M11 stage F generator: make a SYNTHETIC schema-3 gateway.db (Python standard library only).

The schema is not retyped: the V1, V2 and V3 statements are read from gateway/src/db.rs and executed.
Every value is random or made up. No real database is read. The password hash is an
Argon2id-SHAPED string whose salt spells FAKE-FIXTURE-SLT; it verifies no password.

usage: gen_sqlite.py --dbrs gateway/src/db.rs --out fixture.db [--variant good|<negative>] [--seed N]
The Hub key is the public test key of RFC 8032 section 7.1, written as <out>.hub.key.
negative variants: dup-device, key31, bad-id, bad-json, bad-fingerprint, old-audit, schema2; legacy ids: legacy_ids.py
"""
import argparse, base64, hashlib, json, os, random, re, sqlite3, sys, time, uuid

CROCKFORD = "0123456789abcdefghjkmnpqrstvwxyz"
AUDIT_EVENTS = ["setup", "login", "login_failed", "reauth", "reauth_failed", "password_changed", "password_change_failed",
                "revoke", "prefs_changed", "db_migrated", "hub_renamed", "connectors_enabled", "mobile_enabled",
                "pairing_window_opened", "pairing_window_closed", "pairing_requested", "pairing_approved", "pairing_denied",
                "pairing_bad_code", "pairing_replay", "device_connected", "device_renamed", "device_revoked", "device_rotated",
                "machine_added", "machine_updated", "machine_forgotten", "machine_merged", "machine_rebound", "machine_reviewed",
                "machine_imported", "machine_identity_conflict", "host_key_trusted", "host_key_untrusted", "lease_taken",
                "lease_released", "lease_expired", "terminal_start_refused", "input_refused", "mobile_bad_signature",
                "mobile_unknown_device", "file_changed", "git_changed"]
UNICODE_NAMES = ["Büro-PC", "நாஸ் சர்வர்", "サーバー", "laptop ☃", "Ωmega box", "plain-name", "naïve café", "Δ-node"]


def encode_id(prefix: str, raw: bytes) -> str:
    n = int.from_bytes(raw, "big")
    body = []
    for _ in range(26):
        body.append(CROCKFORD[n & 31]); n >>= 5
    return prefix + "".join(reversed(body))


def fingerprint(key: bytes) -> str:
    d = hashlib.sha256(key).digest()[:8]
    return "-".join(d[i:i + 2].hex().upper() for i in range(0, 8, 2))


def read_schema(dbrs: str) -> dict:
    src = open(dbrs, encoding="utf-8").read()
    out = {}
    for name in ("V1", "V2", "V3"):
        m = re.search(r'const %s: &str = "(.*?)";\n' % name, src, re.S)
        if not m:
            sys.exit("schema constant %s not found in %s" % (name, dbrs))
        out[name] = m.group(1).replace('\\"', '"')
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dbrs", required=True); ap.add_argument("--out", required=True)
    ap.add_argument("--variant", default="good"); ap.add_argument("--seed", type=int, default=11)
    ap.add_argument("--audit", type=int, default=100_000)
    a = ap.parse_args()
    rnd = random.Random(a.seed)
    rb = lambda n: bytes(rnd.getrandbits(8) for _ in range(n))
    hexs = lambda n: rb(n).hex()
    newid = lambda p: encode_id(p, rb(16))
    now_ms = int(time.time() * 1000); now_s = now_ms // 1000
    day = 86_400_000
    if os.path.exists(a.out):
        sys.exit("refusing to overwrite " + a.out)
    sch = read_schema(a.dbrs)
    db = sqlite3.connect(a.out)
    db.executescript(sch["V1"]); db.executescript(sch["V2"])
    if a.variant != "schema2":
        db.executescript(sch["V3"])
    db.execute("PRAGMA user_version = %d" % (2 if a.variant == "schema2" else 3))
    db.execute("PRAGMA foreign_keys = ON")
    ip_pool = ["192.0.2.10", "198.51.100.7", "2001:db8::1", "2001:DB8:0:0:0:0:0:2", "", "", "not-an-ip", "999.1.1.1", "203.0.113.200"]
    ex = db.execute
    # owner and hub
    fake_hash = "$argon2id$v=19$m=19456,t=2,p=1$" + base64.b64encode(b"FAKE-FIXTURE-SLT").decode().rstrip("=") + "$" + base64.b64encode(rb(32)).decode().rstrip("=")
    ex("INSERT INTO owner VALUES (1, 'owner', ?, ?)", (fake_hash, now_s - 400 * 86400))
    hub_cols = "(id, hub_id, name, pubkey, connectors_enabled, created, rev" + (", mobile_enabled)" if a.variant != "schema2" else ")")
    hub_vals = [1, newid("hb_"), "Fixture Hub ☃", bytes.fromhex("d75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a"), 1, now_ms - 300 * day, 3] + ([1] if a.variant != "schema2" else [])
    ex("INSERT INTO hub %s VALUES (%s)" % (hub_cols, ",".join("?" * len(hub_vals))), hub_vals)
    # sessions: 8 live, 6 revoked, 6 expired
    for i in range(20):
        live, revoked = i < 8, 8 <= i < 14
        exp = now_s + 3600 if (live or revoked) else now_s - 3600
        ex("INSERT INTO sessions (id, csrf, created, last_seen, expires, user_agent, address, revoked, reauth_until) VALUES (?,?,?,?,?,?,?,?,?)",
           (hashlib.sha256(rb(32)).hexdigest(), hexs(16), now_s - 7200, now_s - 60, exp, "Mozilla/5.0 fixture ✓ %d" % i,
            ip_pool[i % len(ip_pool)], 1 if revoked else 0, (now_ms + 600_000) if i % 3 == 0 else 0))
    # desktop devices: 50 (10 revoked, 10 rotated)
    devices = []
    for i in range(50):
        did, key = newid("dv_"), rb(32)
        if a.variant == "key31" and i == 7:
            key = rb(31)
        rotated = 10 <= i < 20
        caps = json.dumps({"files": i % 2 == 0, "git": True, "max_terminals": i})
        if a.variant == "bad-json" and i == 3:
            caps = '{"files": true,'          # invalid JSON
        ex("""INSERT INTO devices (id, kind, name, os, arch, app_version, connector_version, pubkey, pubkey_fpr, prev_pubkey, prev_valid_until,
              key_store, scopes, capabilities, created, approved, approved_by_session, key_rotated, expires, last_seen, last_ip, revoked, revoked_reason, rev)
              VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)""",
           (did, "desktop" if i % 5 else "server", UNICODE_NAMES[i % len(UNICODE_NAMES)] + " %d" % i, "linux" if i % 3 else "windows",
            "x86_64", "0.12.0", "0.12.0", key, fingerprint(key), rb(32) if rotated else None, (now_ms + day) if rotated else None,
            ["credman", "secret-service", "file"][i % 3], json.dumps(["connector"]), caps, now_ms - 90 * day, now_ms - 90 * day,
            hashlib.sha256(rb(8)).hexdigest(), (now_ms - day) if rotated else None, now_ms + 365 * day,
            (now_ms - i * 60_000) if i % 4 else None, ip_pool[i % len(ip_pool)], (now_ms - 5 * day) if i < 10 else None,
            "lost laptop" if i < 10 else None, 1 + i % 4))
        devices.append(did)
    if a.variant == "bad-id":
        ex("UPDATE devices SET id = 'dv_ILLEGAL-NOT-CROCKFORD-ID!' WHERE id = ?", (devices[5],)); devices[5] = "dv_ILLEGAL-NOT-CROCKFORD-ID!"
    if a.variant == "bad-fingerprint":
        ex("UPDATE devices SET pubkey_fpr = '0000-0000-0000-0000' WHERE id = ?", (devices[5],))
    # mobile devices: 30, 65-byte keys starting 0x04
    mobiles = []
    if a.variant != "schema2":
        for i in range(30):
            mid = newid("dv_")
            if a.variant == "dup-device" and i == 0:
                mid = devices[0]                   # the same device id in both tables
            key = b"\x04" + rb(64)
            ex("""INSERT INTO mobile_devices (id, form, name, os, os_version, model, app_version, alg, pubkey, pubkey_fpr, key_store, scopes,
                  created, approved, approved_by_session, expires, last_seen, last_ip, reauth_until, revoked, revoked_reason, rev)
                  VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)""",
               (mid, ["phone", "tablet", "watch"][i % 3], "Phone ✆ %d" % i, "android", "14", "SM-X%03d" % i, "0.12.0", "p256", key,
                fingerprint(key), "android-tee", json.dumps(["mobile"]), now_ms - 30 * day, now_ms - 30 * day, hashlib.sha256(rb(8)).hexdigest(),
                now_ms + 180 * day, now_ms - i * 1000, ip_pool[i % len(ip_pool)], (now_ms + 300_000) if i % 2 else 0,
                (now_ms - day) if i < 4 else None, "stolen" if i < 4 else None, 1))
            mobiles.append(mid)
        for i in range(15):
            for j in range(2):
                ex("INSERT INTO mobile_nonces VALUES (?,?,?)", (mobiles[i + 5], hexs(16), now_ms + 3_600_000 if j == 0 else now_ms - 60_000))
    # pairing windows: 300
    windows = []
    for i in range(300):
        wid = newid("pw_")
        ex("INSERT INTO pairing_windows VALUES (?,?,?,?,?,?,?)",
           (wid, hashlib.sha256(rb(10)).hexdigest(), now_ms - (i + 1) * 3_600_000, now_ms - (i + 1) * 3_600_000 + 600_000, i % 4,
            (now_ms - i * 3_600_000) if i % 3 else None, hashlib.sha256(rb(8)).hexdigest()))
        windows.append(wid)
    # machines: 200 of every role and route, 20 deleted
    roles = ["hub-container", "desktop", "server", "nas-host", "ssh-server"]
    routes = ["hub-core", "hub-ssh", "connector", "none"]
    machines, live_machines = [], []
    for i in range(200):
        mid = newid("mc_")
        route = routes[i % 4]
        deleted = (now_ms - 2 * day) if i >= 180 else None
        ex("""INSERT INTO machines (id, display_name, role, route, owner_device, hub_alias, host_key_fpr, core_id, core_name, core_version, os, arch,
              hostname, app_version, capabilities, roots, state, state_since, why, identity_note, reviewed, created, last_seen, rev, deleted)
              VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)""",
           (mid, UNICODE_NAMES[i % len(UNICODE_NAMES)] + " m%d" % i, roles[i % 5], route,
            devices[20 + i % 30] if route == "connector" else None, ("alias-%d" % i) if route == "hub-ssh" else None,
            ("SHA256:" + base64.b64encode(rb(32)).decode().rstrip("=")) if route == "hub-ssh" else None,
            hexs(16) if route != "none" else None, "core-%d" % i, "0.1.23", "linux", "x86_64", "host-%d.example.test" % i, "0.12.0",
            json.dumps({"terminals": True, "files": i % 2 == 0}), json.dumps(["/home/u%d" % i, "/srv"]), ["online", "offline", "unreachable"][i % 3],
            now_ms - i * 1000, None if i % 3 else "fixture reason", None, i % 2, now_ms - 100 * day, now_ms - i * 10_000 if i % 5 else None, 1 + i % 7, deleted))
        machines.append(mid)
        if deleted is None:
            live_machines.append(mid)
    for i, mid in enumerate(machines[:150]):
        core = db.execute("SELECT core_id FROM machines WHERE id = ?", (mid,)).fetchone()[0]
        if core:
            ex("INSERT INTO machine_cores VALUES (?,?,?,?,?)", (core, mid, now_ms - 50 * day, now_ms - day, None))
        if i % 10 == 0:
            ex("INSERT INTO machine_cores VALUES (?,?,?,?,?)", (hexs(16), mid, now_ms - 200 * day, now_ms - 60 * day, now_ms - 55 * day))
    for i in range(500):
        ex("INSERT INTO machine_sightings VALUES (?,?,?,?,?,?,?,?,?,?,?)",
           (newid("sg_"), machines[i % 200], "alias-%d" % i, hexs(16) if i % 2 else None, "10.0.%d.%d" % (i // 250, i % 250), "user@host-%d" % i,
            "0.1.%d" % (i % 30), "seen", now_ms - i * 1000, ["new", "linked", "ignored", "imported"][i % 4], machines[(i * 7) % 200] if i % 4 == 1 else None))
    for i in range(50):
        value = json.dumps({"spaces": [{"name": "space ✦ %d" % i, "tabs": [{"title": "t%d" % j} for j in range(i % 4)]}], "version": i}, indent=1 if i % 2 else None)
        core = db.execute("SELECT core_id FROM machines WHERE id = ?", (machines[i],)).fetchone()[0] or hexs(16)
        ex("INSERT INTO workspace_cache VALUES (?,?,?,?,?,?)", (machines[i], core, i + 1, value, hashlib.sha256(value.encode()).hexdigest(), now_ms - i * 1000))
    # pairing requests: 300 (desktop and mobile, every state, some orphan machine_id)
    states = ["pending", "approved", "denied", "expired", "claimed"]
    nonce_seen = set()
    for i in range(300):
        mobile = (a.variant != "schema2") and i % 5 == 0
        st = states[i % 5]
        key = (b"\x04" + rb(64)) if mobile else rb(32)
        dev = devices[i % 50] if (not mobile and st in ("approved", "claimed")) else None
        mach = None
        if not mobile and st in ("approved", "claimed"):
            mach = machines[i % 200] if i % 3 else newid("mc_")   # every third: a machine that does not exist
        n = hexs(16); nonce_seen.add(n)
        cols = ["id", "window_id", "pubkey", "pubkey_fpr", "nonce", "name", "kind", "os", "arch", "app_version", "connector_version", "key_store",
                "core_id", "core_name", "core_version", "source_ip", "created", "expires", "state", "deny_reason", "device_id", "machine_id"]
        vals = [newid("pr_"), windows[i % 300], key, fingerprint(key), n, "req ✎ %d" % i, "mobile" if mobile else "desktop", "linux", "x86_64",
                "0.12.0", "0.12.0", "file", hexs(16), "core-r%d" % i, "0.1.23", ip_pool[i % len(ip_pool)], now_ms - i * 60_000,
                now_ms - i * 60_000 + 300_000, st, "denied by owner" if st == "denied" else None, dev, mach]
        if a.variant != "schema2":
            cols += ["mobile", "mobile_device_id"]
            vals += [json.dumps({"form": "phone", "os_version": "14", "model": "SM-X%d" % i}) if mobile else None,
                     mobiles[i % 30] if (mobile and st in ("approved", "claimed")) else None]
        ex("INSERT INTO pairing_requests (%s) VALUES (%s)" % (",".join(cols), ",".join("?" * len(vals))), vals)
    # op_log: 1,000 (half older than 24 h; some running; op ids in both spellings; some orphan machine ids)
    for i in range(1000):
        opid = newid("op_") if i % 2 else str(uuid.UUID(bytes=rb(16), version=4))
        created = now_ms - (i % 2) * 2 * day - i * 1000
        ex("INSERT INTO op_log VALUES (?,?,?,?,?,?,?,?)",
           (opid, "owner" if i % 3 else "device:" + devices[i % 50], ["", hexs(16)][i // 5 % 2] if i % 5 == 0 else machines[i % 200] if i % 7 else (newid("mc_") if i % 2 else None),
            ["terminal.start", "space.arrange", "file.write"][i % 3], created, ["ok", "error", "running"][i % 3] if i % 50 else "running",
            json.dumps({"ok": True, "path": "dir/file%d.txt" % i}) if i % 4 else None, hashlib.sha256(rb(8)).hexdigest()))
    for i in range(10):
        ex("INSERT INTO prefs VALUES (?,?,?,?,?)", ("pref.key.%d" % i, json.dumps({"theme": "dark", "n": i, "label": "ünï %d" % i}), 1 + i, now_ms - i * 1000,
                                                    "owner" if i % 2 else "device:" + devices[i]))
    # audit: N rows in time order over the last 400 days, every known event name and actor form
    t0 = now_s - 400 * 86400
    rows = []
    for i in range(a.audit):
        ts = t0 + (i * 400 * 86400) // a.audit
        ev = AUDIT_EVENTS[i % len(AUDIT_EVENTS)]
        actor = ["owner", "owner", "system", "device:" + devices[i % 50]][i % 4]
        mid = machines[i % 200] if i % 3 == 0 else (newid("mc_") if i % 97 == 0 else None)
        rows.append((ts, ev, "detail ✓ %d %s" % (i, "ünï" if i % 11 == 0 else ""), actor, mid, ip_pool[i % len(ip_pool)]))
    db.executemany("INSERT INTO audit (ts, event, detail, actor, machine_id, ip) VALUES (?,?,?,?,?,?)", rows)
    if a.variant == "old-audit":
        ex("UPDATE audit SET ts = 86400 WHERE rowid = 1")
    db.commit()
    with open(a.out + ".hub.key", "wb") as f:
        f.write(bytes.fromhex("9d61b19deffd5a60ba844af492ec2cc44449c5697b326919703bac031cae7f60"))
    fk = db.execute("PRAGMA foreign_key_check").fetchall()
    db.close()
    print(json.dumps({"out": a.out, "variant": a.variant, "now_ms": now_ms, "foreign_key_check_rows": len(fk)}))


if __name__ == "__main__":
    main()
