#!/usr/bin/env python3
"""Security-preserving rollback prototype (design/database/ROLLBACK-SECURITY.md). Standard library only.

Builds a schema-3 SQLite file for the previous Hub from
  (1) the VERIFIED pre-migration copy (never modified: it is copied first), and
  (2) the security journal of PostgreSQL after T0 (platform.security_journal, written by triggers in the same
      transaction as each security change), plus a state comparison for ordinary post-T0 writes (preferences,
      machine names) by rev,
then runs an independent verification ORACLE that compares every credential in PostgreSQL with the SQLite
result. The result is written only if nothing is blocked and the oracle finds zero credentials that are
invalid in PostgreSQL but valid in SQLite ("resurrected"). Never writes PostgreSQL; reads as optermix_migrator.

usage:
  rollback_secure.py --verified-copy X.db --db optermix_mig --out target.db [--since-seq N] [--report r.json]
                     [--naive] [--skip-seq N ...] [--now-ms MS]
  --naive      restore the verified copy only (what stage F check 15 showed): the oracle must refuse it
  --skip-seq   pretend the replay of these journal rows failed (negative test): the oracle must refuse it
exit codes: 0 written; 3 E_ROLLBACK_BLOCKED (a post-T0 restriction has no schema-3 form); 4 E_ROLLBACK_UNSAFE (oracle)
"""
import argparse, datetime as dt, hashlib, json, os, shutil, sqlite3, subprocess, sys, time

CONTAINER = os.environ.get("NAME", "m11final-pg-1")
CROCK = "0123456789abcdefghjkmnpqrstvwxyz"


def q(db, sql):
    p = subprocess.run(["docker", "exec", "-i", CONTAINER, "psql", "-X", "-q", "-tA", "-v", "ON_ERROR_STOP=1", "-U", "optermix_migrator", "-d", db],
                       input=("SET timezone = 'UTC';\n" + sql).encode(), capture_output=True)
    if p.returncode:
        sys.exit("psql: " + p.stderr.decode()[-800:])
    return p.stdout.decode()


def qjson(db, sql):
    out = q(db, "SELECT coalesce(json_agg(t), '[]') FROM (%s) t" % sql).strip()
    return json.loads(out)


def ms(ts):
    """timestamptz JSON text -> Unix ms (None stays None)."""
    if ts is None:
        return None
    return int(dt.datetime.fromisoformat(ts).timestamp() * 1000)


def sha(p):
    return hashlib.sha256(open(p, "rb").read()).hexdigest()


def encode_id(prefix, u):
    n = int(u.replace("-", ""), 16); body = []
    for _ in range(26):
        body.append(CROCK[n & 31]); n >>= 5
    return prefix + "".join(reversed(body))


def wire_of(dev):
    return dev.get("legacy_id") or encode_id("dv_", dev["id"])


class Blocked(Exception):
    pass


def replay(con, journal, owner_uuid, skip, notes):
    """Apply the journal to the SQLite copy. Returns counts per kind: replayed / not replayed (with reason)."""
    counts = {}
    def note(kind, what):
        counts.setdefault(kind, {}).setdefault(what, 0); counts[kind][what] += 1
    for j in journal:
        k, d = j["kind"], j["detail"]; new, old = d.get("new") or {}, d.get("old") or {}
        if j["seq"] in skip:
            note(k, "SKIPPED (negative test)"); continue
        own = j.get("user_id") == owner_uuid
        if k in ("device_revoked", "device_deleted", "device_key_rotated", "device_credential_changed", "device_changed", "device_added", "device_unrevoked"):
            row = new or old; wire = j["subject_wire_id"] or wire_of(row); mobile = row.get("kind") == "mobile"
            tbl = "mobile_devices" if mobile else "devices"
            exists = con.execute("SELECT 1 FROM %s WHERE id = ?" % tbl, (wire,)).fetchone() is not None
            if k == "device_added":
                if not own:
                    note(k, "not replayed: device of a user who has no schema-3 form (stays unknown = refused)"); continue
                if exists:
                    note(k, "already present"); continue
                key = bytes.fromhex(row["public_key"][2:])
                if mobile:
                    con.execute("""INSERT INTO mobile_devices (id, form, name, os, os_version, model, app_version, alg, pubkey, pubkey_fpr, key_store, scopes,
                                   created, approved, approved_by_session, expires, last_seen, last_ip, reauth_until, revoked, revoked_reason, rev)
                                   VALUES (?,?,?,?,?,?,?,'p256',?,?,?,?,?,?,?,?,?,'',0,?,?,?)""",
                                (wire, row["form"], row["name"], row["os"], row.get("os_version") or "", row.get("model") or "", row["app_version"], key,
                                 row["public_key_fpr"], row["key_store"], json.dumps(row["scopes"]), ms(row["created_at"]), ms(row["approved_at"]),
                                 row.get("approved_by_session_hash") or "", ms(row["expires_at"]), ms(row.get("last_seen_at")), ms(row.get("revoked_at")),
                                 row.get("revoked_reason"), row["rev"]))
                else:
                    con.execute("""INSERT INTO devices (id, kind, name, os, arch, app_version, connector_version, pubkey, pubkey_fpr, prev_pubkey, prev_valid_until,
                                   key_store, scopes, capabilities, created, approved, approved_by_session, key_rotated, expires, last_seen, last_ip, revoked, revoked_reason, rev)
                                   VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,'',?,?,?)""",
                                (wire, row["kind"], row["name"], row["os"], row.get("arch") or "", row["app_version"], row.get("connector_version") or "", key,
                                 row["public_key_fpr"], bytes.fromhex(row["prev_public_key"][2:]) if row.get("prev_public_key") else None, ms(row.get("prev_valid_until")),
                                 row["key_store"], json.dumps(row["scopes"]), json.dumps(row.get("capabilities") or {}), ms(row["created_at"]), ms(row["approved_at"]),
                                 row.get("approved_by_session_hash") or "", ms(row.get("key_rotated_at")), ms(row["expires_at"]), ms(row.get("last_seen_at")),
                                 ms(row.get("revoked_at")), row.get("revoked_reason"), row["rev"]))
                note(k, "replayed"); continue
            if not exists:
                note(k, "nothing to do: device not in the schema-3 copy (stays unknown = refused)"); continue
            if k == "device_revoked" or k == "device_deleted":
                con.execute("UPDATE %s SET revoked = ?, revoked_reason = ?, rev = max(rev, ?) WHERE id = ?" % tbl,
                            (ms(new.get("revoked_at")) or int(time.time() * 1000), (new.get("revoked_reason") or "deleted after T0") + " (rollback replay)", new.get("rev") or 0, wire))
                note(k, "replayed")
            elif k == "device_key_rotated":
                key = bytes.fromhex(new["public_key"][2:])
                if mobile:
                    con.execute("UPDATE mobile_devices SET pubkey = ?, pubkey_fpr = ?, rev = max(rev, ?) WHERE id = ?", (key, new["public_key_fpr"], new["rev"], wire))
                else:
                    con.execute("UPDATE devices SET pubkey = ?, pubkey_fpr = ?, prev_pubkey = ?, prev_valid_until = ?, key_rotated = ?, expires = ?, rev = max(rev, ?) WHERE id = ?",
                                (key, new["public_key_fpr"], bytes.fromhex(new["prev_public_key"][2:]) if new.get("prev_public_key") else None,
                                 ms(new.get("prev_valid_until")), ms(new.get("key_rotated_at")), ms(new["expires_at"]), new["rev"], wire))
                note(k, "replayed")
            elif k == "device_credential_changed":     # expiry or scopes: only the more restrictive expiry is applied
                con.execute("UPDATE %s SET expires = min(expires, ?) WHERE id = ?" % tbl, (ms(new["expires_at"]), wire))
                note(k, "replayed (earlier expiry only)")
            elif k == "device_changed":
                con.execute("UPDATE %s SET name = ? WHERE id = ?" % tbl, (new["name"], wire)); note(k, "replayed (name)")
            elif k == "device_unrevoked":
                note(k, "NOT replayed: a relaxation is never replayed automatically (listed for the owner)")
        elif k in ("session_revoked", "session_deleted"):
            n = con.execute("UPDATE sessions SET revoked = 1 WHERE id = ? AND revoked = 0", (j["subject_id"],)).rowcount
            note(k, "replayed" if n else "nothing to do: session not in the copy")
        elif k in ("session_added", "session_changed"):
            note(k, "not replayed: sessions made after T0 sign in again")
        elif k == "password_changed":
            if not own:
                note(k, "nothing to do: user has no schema-3 form"); continue
            con.execute("UPDATE owner SET hash = ? WHERE id = 1", (new["password_hash"],)); note(k, "replayed")
        elif k in ("user_status_changed", "instance_admin_changed", "user_deleted"):
            if own and (new.get("status") != "active" or new.get("is_instance_admin") is False or k == "user_deleted"):
                raise Blocked("E_ROLLBACK_BLOCKED: the migrated owner was %s after T0 (journal seq %d); schema 3 has no disabled owner"
                              % ({"user_status_changed": "set to " + str(new.get("status")), "instance_admin_changed": "removed as Instance Administrator"}.get(k, "deleted"), j["seq"]))
            note(k, "nothing to do: user has no schema-3 form" if not own else "relaxation or no-op for the owner")
        elif k in ("membership_removed", "membership_role_changed", "grant_revoked", "grant_changed", "grant_deleted"):
            if own:
                raise Blocked("E_ROLLBACK_BLOCKED: a restriction of the migrated owner (%s, journal seq %d) cannot be expressed in schema 3, where the owner can do everything" % (k, j["seq"]))
            note(k, "nothing to do: the person has no schema-3 form, so no access on rollback (safe direction)")
        elif k in ("membership_added", "membership_changed", "grant_issued", "user_added", "user_changed"):
            note(k, "not replayed: no schema-3 form; grants nothing on rollback")
        elif k.startswith("service_identity_") or k.startswith("credential_") or k.startswith("emergency_access_"):
            note(k, "not replayed: no schema-3 form (service identities, vault, emergency access do not exist there)")
        else:
            raise Blocked("E_ROLLBACK_BLOCKED: unknown journal kind %s (seq %d): fail closed" % (k, j["seq"]))
    return counts


def oracle(con, db, owner_uuid, now_ms):
    """Independent of the journal: every credential the old Hub would accept must be accepted by PostgreSQL too.
    Rules of the old Hub: devices.rs:205-225 (current key, previous key until prev_valid_until; revoked; expiry),
    auth.rs:273,295 (session revoked, expiry)."""
    bad = []
    pg_dev = {wire_of(d): d for d in qjson(db, "SELECT d.*, u.status AS user_status, (d.user_id = '%s') AS is_owner FROM identity.devices d JOIN identity.users u ON u.id = d.user_id" % owner_uuid)}
    def pg_keys(d):
        if d["revoked_at"] is not None or ms(d["expires_at"]) <= now_ms or d["user_status"] != "active" or not d["is_owner"]:
            return set()                                    # a non-owner device has no access path in schema 3: must be refused there
        ks = {d["public_key"][2:]}
        if d.get("prev_public_key") and d.get("prev_valid_until") and now_ms < ms(d["prev_valid_until"]):
            ks.add(d["prev_public_key"][2:])
        return ks
    for tbl, rotating in (("devices", True), ("mobile_devices", False)):
        cols = "id, pubkey, revoked, expires" + (", prev_pubkey, prev_valid_until" if rotating else "")
        for r in con.execute("SELECT %s FROM %s" % (cols, tbl)):
            if r[2] is not None or now_ms >= r[3]:
                continue                                    # refused by the old Hub
            sq_keys = {bytes(r[1]).hex()}
            if rotating and r[4] is not None and r[5] is not None and now_ms < r[5]:
                sq_keys.add(bytes(r[4]).hex())
            d = pg_dev.get(r[0])
            allowed = pg_keys(d) if d else set()
            extra = sq_keys - allowed
            if extra:
                bad.append({"credential": "device", "id": r[0], "keys_valid_only_in_sqlite": len(extra),
                            "postgres": "missing" if not d else ("revoked" if d["revoked_at"] else "expired/rotated/other user")})
    pg_sess = {s["token_hash"]: s for s in qjson(db, "SELECT token_hash, revoked_at, expires_at, user_id FROM identity.authentication_sessions")}
    for (sid, revoked, expires) in con.execute("SELECT id, revoked, expires FROM sessions"):
        if revoked or expires * 1000 <= now_ms:
            continue
        s = pg_sess.get(sid)
        if not s or s["revoked_at"] is not None or ms(s["expires_at"]) <= now_ms or s["user_id"] != owner_uuid:
            bad.append({"credential": "session", "id": sid[:12] + "...", "postgres": "missing" if not s else "revoked/expired"})
    pw = q(db, "SELECT password_hash FROM identity.users WHERE id = '%s'" % owner_uuid).strip()
    if con.execute("SELECT hash FROM owner WHERE id = 1").fetchone()[0] != pw:
        bad.append({"credential": "owner password", "postgres": "changed after T0; the old hash would still sign in"})
    st = q(db, "SELECT status FROM identity.users WHERE id = '%s'" % owner_uuid).strip()
    if st != "active":
        bad.append({"credential": "owner account", "postgres": st})
    return bad


def post_t0_writes(con, db, owner_uuid):
    """Ordinary writes after T0, by rev: preferences and machine names (state comparison; sync_events in M13)."""
    n = {"prefs": 0, "machine_names": 0}
    for p in qjson(db, "SELECT key, value::text AS value, rev, updated_at, updated_by FROM identity.user_preferences WHERE user_id = '%s'" % owner_uuid):
        r = con.execute("SELECT rev FROM prefs WHERE key = ?", (p["key"],)).fetchone()
        if r is None or r[0] < p["rev"]:
            con.execute("INSERT INTO prefs (key, value, rev, updated, updated_by) VALUES (?,?,?,?,?) ON CONFLICT(key) DO UPDATE SET value = excluded.value, rev = excluded.rev, updated = excluded.updated, updated_by = excluded.updated_by",
                        (p["key"], p["value"], p["rev"], ms(p["updated_at"]), p["updated_by"])); n["prefs"] += 1
    for m in qjson(db, "SELECT optermix.uuid_to_wire(id, 'mc_', legacy_id) AS wire, display_name, rev FROM infrastructure.machines"):
        r = con.execute("SELECT rev FROM machines WHERE id = ?", (m["wire"],)).fetchone()
        if r is not None and r[0] < m["rev"]:
            con.execute("UPDATE machines SET display_name = ?, rev = ? WHERE id = ?", (m["display_name"], m["rev"], m["wire"])); n["machine_names"] += 1
    return n


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--verified-copy", required=True); ap.add_argument("--db", required=True); ap.add_argument("--out", required=True)
    ap.add_argument("--since-seq", type=int); ap.add_argument("--report"); ap.add_argument("--naive", action="store_true")
    ap.add_argument("--skip-seq", type=int, nargs="*", default=[]); ap.add_argument("--now-ms", type=int)
    a = ap.parse_args()
    t0 = time.time(); now_ms = a.now_ms or int(t0 * 1000)
    rep = {"label": "newly executed", "started_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()), "mode": "naive" if a.naive else "secure"}
    if os.path.exists(a.out):
        sys.exit("refusing to overwrite " + a.out)
    if os.path.realpath(a.out).startswith("/DATA/AppData") or os.path.realpath(a.verified_copy).startswith("/DATA/AppData"):
        sys.exit("E_LIVE_PATH")
    rep["verified_copy_sha256_before"] = sha(a.verified_copy)
    owner_uuid = q(a.db, "SELECT o.user_id FROM identity.memberships o ORDER BY o.created_at LIMIT 1").strip()
    since = a.since_seq if a.since_seq is not None else int(q(a.db, "SELECT (row_counts->>'journal_seq')::bigint FROM platform.schema_migrations WHERE version = 'cutover-T0'").strip())
    rep["since_journal_seq"] = since
    work = a.out + ".work"
    shutil.copyfile(a.verified_copy, work); os.chmod(work, 0o600)
    con = sqlite3.connect(work); con.execute("PRAGMA foreign_keys = ON")
    rc = 0
    try:
        con.execute("BEGIN")
        if not a.naive:
            journal = qjson(a.db, "SELECT seq, kind, subject_table, subject_id, subject_wire_id, user_id, organization_id, detail FROM platform.security_journal WHERE seq > %d ORDER BY seq" % since)
            rep["journal_rows"] = len(journal)
            rep["replay"] = replay(con, journal, owner_uuid, set(a.skip_seq), [])
            rep["post_t0_writes"] = post_t0_writes(con, a.db, owner_uuid)
            for j in journal:                                   # a lossy audit copy; PostgreSQL keeps the authoritative rows
                con.execute("INSERT INTO audit (ts, event, detail, actor, machine_id, ip) VALUES (?,?,?,?,NULL,'')",
                            (now_ms // 1000, "rollback_replayed", "%s seq %d %s" % (j["kind"], j["seq"], j["subject_wire_id"] or ""), "system"))
            con.execute("INSERT INTO audit (ts, event, detail, actor, machine_id, ip) VALUES (?,?,?,?,NULL,'')",
                        (now_ms // 1000, "rollback_reconciled", json.dumps({"journal_rows": len(journal), "since_seq": since}), "system"))
        bad = oracle(con, a.db, owner_uuid, now_ms)
        rep["oracle_resurrected_credentials"] = bad
        if bad:
            raise RuntimeError("E_ROLLBACK_UNSAFE: %d credential(s) invalid in PostgreSQL would be valid in the SQLite target" % len(bad))
        con.execute("COMMIT")
        rep["integrity_check"] = con.execute("PRAGMA integrity_check").fetchone()[0]
        rep["foreign_key_check_rows"] = len(con.execute("PRAGMA foreign_key_check").fetchall())
        rep["user_version"] = con.execute("PRAGMA user_version").fetchone()[0]
        con.close()
        if rep["integrity_check"] != "ok" or rep["foreign_key_check_rows"] or rep["user_version"] != 3:
            raise RuntimeError("E_ROLLBACK_UNSAFE: target file checks failed")
        os.rename(work, a.out); os.chmod(a.out, 0o600)
        rep["result"] = "WRITTEN"
    except Blocked as ex:
        rep["result"] = "BLOCKED"; rep["error"] = str(ex); rc = 3
    except RuntimeError as ex:
        rep["result"] = "REFUSED"; rep["error"] = str(ex); rc = 4
    finally:
        try:
            con.close()
        except Exception:
            pass
        if os.path.exists(work):
            os.remove(work)                                     # nothing half-made is left for restore.sh to pick up
    rep["verified_copy_sha256_after"] = sha(a.verified_copy)
    rep["verified_copy_unchanged"] = rep["verified_copy_sha256_after"] == rep["verified_copy_sha256_before"]
    rep["seconds"] = round(time.time() - t0, 3)
    if a.report:
        json.dump(rep, open(a.report, "w"), indent=1, ensure_ascii=False)
    print(json.dumps({k: rep.get(k) for k in ("mode", "result", "error", "journal_rows", "seconds", "verified_copy_unchanged")}, ensure_ascii=False))
    print(json.dumps({"oracle_resurrected_credentials": rep.get("oracle_resurrected_credentials")}, ensure_ascii=False)[:1500])
    sys.exit(rc)


if __name__ == "__main__":
    main()
