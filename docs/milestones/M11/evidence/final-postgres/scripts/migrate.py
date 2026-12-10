#!/usr/bin/env python3
"""M11 final validation importer: SQLite schema 3 -> PostgreSQL, the REVISED schema (copy of the stage F importer,
evidence/stageF-postgres/scripts/migrate.py, with the F4 change: ids above 128 bits are kept, not refused).

Python standard library only. SQL goes to the throwaway container through `docker exec -i <c> psql`
(local socket, no network). Stages run here: 1 inventory, (2 = the generated fixture is the copy),
3 target check, 4 transformation in ONE transaction, 5 referential integrity, 6 row counts,
7 semantic comparison, section 4 identity checks. Stages 8 to 11 need the new Hub: not run.

usage: migrate.py --source fixture.db --db optermix_mig --sqldir sql --report out.json [--skip-prechecks]
Named errors: E_LIVE_PATH E_SCHEMA_VERSION E_UNKNOWN_TABLE E_INTEGRITY E_FOREIGN_KEY E_BAD_ID (E_ID_OVERFLOW removed: F4)
              E_DUP_DEVICE E_KEY_LENGTH E_BAD_JSON E_TARGET_NOT_EMPTY E_TRANSFORM_FAILED
"""
import argparse, csv, hashlib, io, ipaddress, json, os, random, sqlite3, subprocess, sys, time

CONTAINER = os.environ.get("NAME", "m11final-pg-1")
CROCKFORD = "0123456789abcdefghjkmnpqrstvwxyz"
TABLES = ["owner", "sessions", "audit", "hub", "devices", "pairing_windows", "pairing_requests", "machines", "machine_cores",
          "machine_sightings", "workspace_cache", "op_log", "prefs", "mobile_devices", "mobile_nonces"]
SEVEN = ("identity", "infrastructure", "synchronization", "activity", "orchestration", "knowledge", "platform")


class Named(Exception):
    pass


def psql(role, db, sql, extra=(), check=True):
    p = subprocess.run(["docker", "exec", "-i", CONTAINER, "psql", "-X", "-q", "-v", "ON_ERROR_STOP=1", "-U", role, "-d", db, *extra],
                       input=sql.encode(), capture_output=True)
    if check and p.returncode != 0:
        raise RuntimeError(p.stderr.decode()[-2000:])
    return p


def q(role, db, sql):
    return psql(role, db, sql, ("-tA", "-F", "\t")).stdout.decode().strip()


def copy_out(db, select):
    out = psql("optermix_migrator", db, "SET timezone = 'UTC';\nCOPY (%s) TO STDOUT WITH (FORMAT csv, HEADER, NULL '\\N', FORCE_QUOTE *)" % select).stdout.decode()
    rows = list(csv.DictReader(io.StringIO(out)))
    return [{k: (None if v == "\\N" else v) for k, v in r.items()} for r in rows]


def decode_id(s, prefix):
    if not isinstance(s, str) or not s.startswith(prefix) or len(s) != len(prefix) + 26 or any(c not in CROCKFORD for c in s[len(prefix):]):
        raise Named("E_BAD_ID: %r is not %s + 26 Crockford characters" % (s, prefix))
    n = 0
    for c in s[len(prefix):]:
        n = n * 32 + CROCKFORD.index(c)
    if n >> 128:
        return None                      # FINAL (F4): a legacy id above 128 bits; mapped to a UUID v8, kept in legacy_id
    return n.to_bytes(16, "big")


def legacy_uuid(wire):
    """Python twin of optermix.wire_to_uuid for ids above 128 bits (what the Rust access layer would do)."""
    d = bytearray(hashlib.sha256(("optermix-legacy-id-v1|" + wire).encode()).digest()[:16])
    d[6] = (d[6] & 0x0F) | 0x80; d[8] = (d[8] & 0x3F) | 0x80
    return bytes(d).hex()


def encode_id(prefix, raw):
    n = int.from_bytes(raw, "big"); body = []
    for _ in range(26):
        body.append(CROCKFORD[n & 31]); n >>= 5
    return prefix + "".join(reversed(body))


def fpr(k):
    d = hashlib.sha256(k).digest()[:8]
    return "-".join(d[i:i + 2].hex().upper() for i in range(0, 8, 2))


def sha256_file(p):
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""):
            h.update(b)
    return h.hexdigest()


def stage1_inventory(path, skip_pre):
    ap_ = os.path.abspath(path)              # string check first: a live path is never touched, not even by lstat
    if ap_.startswith("/DATA/AppData") or os.path.realpath(path).startswith("/DATA/AppData"):
        raise Named("E_LIVE_PATH: refusing a live data path %s" % ap_)
    inv = {"source": os.path.basename(path), "sha256_before": sha256_file(path), "size": os.path.getsize(path)}
    db = sqlite3.connect("file:%s?mode=ro" % path, uri=True)
    db.row_factory = sqlite3.Row
    inv["user_version"] = db.execute("PRAGMA user_version").fetchone()[0]
    if inv["user_version"] != 3:
        raise Named("E_SCHEMA_VERSION: user_version %d, only 3 is imported" % inv["user_version"])
    tables = sorted(r[0] for r in db.execute("SELECT name FROM sqlite_master WHERE type = 'table'"))
    if sorted(TABLES) != tables:
        raise Named("E_UNKNOWN_TABLE: %s" % sorted(set(tables) ^ set(TABLES)))
    inv["integrity_check"] = db.execute("PRAGMA integrity_check").fetchone()[0]
    if inv["integrity_check"] != "ok":
        raise Named("E_INTEGRITY: %s" % inv["integrity_check"])
    fk = db.execute("PRAGMA foreign_key_check").fetchall()
    if fk:
        raise Named("E_FOREIGN_KEY: %d rows" % len(fk))
    inv["counts"] = {t: db.execute("SELECT count(*) FROM %s" % t).fetchone()[0] for t in TABLES}
    mids = {r[0] for r in db.execute("SELECT id FROM machines")}
    inv["orphans"] = {
        "pairing_requests.machine_id": sum(1 for (m,) in db.execute("SELECT machine_id FROM pairing_requests WHERE machine_id IS NOT NULL") if m not in mids),
        "audit.machine_id": sum(1 for (m,) in db.execute("SELECT machine_id FROM audit WHERE machine_id IS NOT NULL") if m not in mids),
        "op_log.machine_id": sum(1 for (m,) in db.execute("SELECT machine_id FROM op_log WHERE machine_id IS NOT NULL") if m not in mids)}
    if not skip_pre:
        prechecks(db)
        inv["ids_above_128_bits"] = dict(OVERFLOW)
    db.close()
    return inv


OVERFLOW = {}


def prechecks(db):
    kinds = {"hub": [("hub_id", "hb_")], "devices": [("id", "dv_")], "mobile_devices": [("id", "dv_")], "pairing_windows": [("id", "pw_")],
             "pairing_requests": [("id", "pr_"), ("window_id", "pw_"), ("device_id", "dv_"), ("mobile_device_id", "dv_"), ("machine_id", "mc_")],
             "machines": [("id", "mc_"), ("owner_device", "dv_")], "machine_cores": [("machine_id", "mc_")],
             "machine_sightings": [("id", "sg_"), ("seen_by", "mc_"), ("linked_machine", "mc_")], "workspace_cache": [("machine_id", "mc_")],
             "mobile_nonces": [("device_id", "dv_")]}
    for t, cols in kinds.items():
        for c, p in cols:
            for (v,) in db.execute("SELECT %s FROM %s WHERE %s IS NOT NULL" % (c, t, c)):
                if decode_id(v, p) is None:
                    OVERFLOW[t + "." + c] = OVERFLOW.get(t + "." + c, 0) + 1
    for (v,) in db.execute("SELECT machine_id FROM audit WHERE machine_id IS NOT NULL UNION SELECT machine_id FROM op_log WHERE machine_id IS NOT NULL"):
        if decode_id(v, "mc_") is None:
            OVERFLOW["audit|op_log.machine_id"] = OVERFLOW.get("audit|op_log.machine_id", 0) + 1
    for (v,) in db.execute("SELECT DISTINCT substr(actor, 8) FROM audit WHERE actor LIKE 'device:%'"):
        if decode_id(v, "dv_") is None:
            OVERFLOW["audit.actor(device)"] = OVERFLOW.get("audit.actor(device)", 0) + 1
    both = db.execute("SELECT count(*) FROM devices d JOIN mobile_devices m ON m.id = d.id OR m.pubkey = d.pubkey").fetchone()[0]
    if both:
        raise Named("E_DUP_DEVICE: %d device(s) present in both devices and mobile_devices" % both)
    for t, n in (("devices", 32), ("mobile_devices", 65)):
        bad = db.execute("SELECT id, length(pubkey) FROM %s WHERE length(pubkey) <> %d OR (prev_pubkey IS NOT NULL AND length(prev_pubkey) <> %d)" % (t, n, n)
                         if t == "devices" else "SELECT id, length(pubkey) FROM %s WHERE length(pubkey) <> %d" % (t, n)).fetchall()
        if bad:
            raise Named("E_KEY_LENGTH: %s %s has a %d-byte key (needs %d)" % (t, bad[0][0], bad[0][1], n))
    for t, c in (("devices", "capabilities"), ("devices", "scopes"), ("mobile_devices", "scopes"), ("machines", "capabilities"), ("machines", "roots"),
                 ("workspace_cache", "value"), ("op_log", "result"), ("prefs", "value"), ("pairing_requests", "mobile")):
        for (k, v) in db.execute("SELECT rowid, %s FROM %s WHERE %s IS NOT NULL" % (c, t, c)):
            try:
                json.loads(v)
            except ValueError:
                raise Named("E_BAD_JSON: %s.%s rowid %d" % (t, c, k))


def target_rows(db):
    sql = ("SELECT coalesce(sum((xpath('/row/n/text()', query_to_xml(format('SELECT count(*) AS n FROM %%I.%%I', n.nspname, c.relname), false, true, '')))[1]::text::bigint), 0) "
           "FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE n.nspname IN %s AND c.relkind IN ('r','p') AND NOT c.relispartition" % (str(SEVEN),))
    return int(q("optermix_migrator", db, sql))


def csv_field(v):
    if v is None:
        return "\\N"
    if isinstance(v, bytes):
        v = v.hex()
    return '"' + str(v).replace('"', '""') + '"'


def stage4_transform(path, db, sqldir, now_ms, source_sha):
    src = sqlite3.connect("file:%s?mode=ro" % path, uri=True)
    lo = src.execute("SELECT min(ts) FROM audit").fetchone()[0]
    buf = io.StringIO(); w = buf.write
    w("SET timezone = 'UTC';\nBEGIN;\nCREATE SCHEMA import_stage;\n")
    w(open(os.path.join(sqldir, "13-import-functions.sql"), encoding="utf-8").read() + "\n")
    for t in TABLES:
        cols = [r[1] for r in src.execute("PRAGMA table_info(%s)" % t)]
        w("CREATE TABLE import_stage.%s (_rowid bigint, %s);\n" % (t, ", ".join('"%s" text' % c for c in cols)))
        w("COPY import_stage.%s FROM STDIN WITH (FORMAT csv, NULL '\\N');\n" % t)
        rowid = "rowid" if t != "mobile_nonces" else "0"           # WITHOUT ROWID table
        for row in src.execute("SELECT %s, %s FROM %s ORDER BY 1" % (rowid, ", ".join('"%s"' % c for c in cols), t)):
            w(",".join(csv_field(v) for v in row) + "\n")
        w("\\.\n")
    # partitions of the audit table for every month of the source history (as the owner: DDL on its table)
    w("SET ROLE optermix_owner;\n")
    w("DO $$ DECLARE m date; p text; BEGIN FOR m IN SELECT generate_series(date_trunc('month', to_timestamp(%d) AT TIME ZONE 'UTC')::date, "
      "(date_trunc('month', now() AT TIME ZONE 'UTC') + interval '1 month')::date, interval '1 month')::date LOOP "
      "p := 'security_audit_events_' || to_char(m, 'YYYYMM'); "
      "EXECUTE format('CREATE TABLE activity.%%I PARTITION OF activity.security_audit_events FOR VALUES FROM (%%L) TO (%%L)', p, m, (m + interval '1 month')::date); "
      "EXECUTE format('ALTER TABLE activity.%%I ENABLE ROW LEVEL SECURITY, FORCE ROW LEVEL SECURITY', p); END LOOP; END $$;\nRESET ROLE;\n" % (lo or int(time.time())))
    mapping = open(os.path.join(sqldir, "13-migrate-map.sql"), encoding="utf-8").read()
    # the partition DO block in the mapping file is for a superuser run; here partitions were made above
    a = mapping.index("DO $$ DECLARE m date; lo date; hi date;"); b = mapping.index("CREATE TABLE import_stage.audit_mapped")
    mapping = mapping[:a] + mapping[b:]
    w("\\set now_ms %d\n\\set source_sha256 '%s'\n\\set map_sha256 '%s'\n" % (now_ms, source_sha, hashlib.sha256(mapping.encode()).hexdigest()))
    w(mapping + "\nCOMMIT;\n")
    src.close()
    data = buf.getvalue()
    t0 = time.time()
    p = psql("optermix_migrator", db, data, check=False)
    return p.returncode, p.stderr.decode()[-1500:], round(time.time() - t0, 3), len(data)


# ---------- validation ----------
def ms_or_none(v):
    return None if v in (None, 0, "0") else int(v)


def norm_ip(v):
    if not v:
        return None
    try:
        return str(ipaddress.ip_address(v))
    except ValueError:
        return None


def cmp_table(name, src_rows, tgt_rows, key, spec, diffs):
    s = {str(r[key]): r for r in src_rows}; t = {str(r[key]): r for r in tgt_rows}
    if set(s) != set(t):
        diffs.append({"table": name, "missing_in_target": len(set(s) - set(t)), "extra_in_target": len(set(t) - set(s))})
    n = 0
    for k in set(s) & set(t):
        for col, kind in spec.items():
            a, b = s[k][col], t[k][col]
            if kind == "ms":
                ok = ms_or_none(a) == (None if b is None else int(b))
            elif kind == "int":
                ok = (None if a is None else int(a)) == (None if b is None else int(b))
            elif kind == "bool":
                ok = bool(int(a)) == (b == "t")
            elif kind == "json":
                ok = (None if a is None else json.loads(a)) == (None if b is None else json.loads(b))
            elif kind == "hex":
                ok = (None if a is None else bytes(a).hex()) == b
            elif kind == "ip":
                ok = norm_ip(a) == b
            else:
                ok = (None if a is None else str(a)) == b
            n += 1
            if not ok:
                diffs.append({"table": name, "key": k, "column": col, "source": repr(a)[:80], "target": repr(b)[:80]})
    return n


def validate(path, db, now_ms, inv):
    rep = {}
    src = sqlite3.connect("file:%s?mode=ro" % path, uri=True); src.row_factory = sqlite3.Row
    rows = lambda sql: [dict(r) for r in src.execute(sql)]
    psql("optermix_migrator", db, "CREATE FUNCTION import_stage.ms_of(t timestamptz) RETURNS bigint LANGUAGE sql IMMUTABLE AS $$ SELECT (extract(epoch FROM t) * 1000)::bigint $$;")
    O, ORG = q("optermix_migrator", db, "SELECT o, org FROM import_stage.consts").split("\t")
    # stage 5: referential integrity (FKs were enforced at insert; these are the extra checks of the plan)
    c5 = {
        "devices_not_owned_by_O": q("optermix_migrator", db, "SELECT count(*) FROM identity.devices WHERE user_id <> '%s'" % O),
        "machines_not_in_ORG": q("optermix_migrator", db, "SELECT count(*) FROM infrastructure.machines WHERE organization_id <> '%s'" % ORG),
        "grants_without_machine": q("optermix_migrator", db, "SELECT count(*) FROM infrastructure.machine_grants g LEFT JOIN infrastructure.machines m ON m.id = g.machine_id WHERE m.id IS NULL"),
        "grants_on_deleted_machines": q("optermix_migrator", db, "SELECT count(*) FROM infrastructure.machine_grants g JOIN infrastructure.machines m ON m.id = g.machine_id WHERE m.deleted_at IS NOT NULL"),
        "pairing_requests_machine_set_null": q("optermix_migrator", db, "SELECT count(*) FROM identity.pairing_requests r JOIN import_stage.pairing_requests s ON import_stage.id_uuid(s.id, 'pr_') = r.id WHERE s.machine_id IS NOT NULL AND r.machine_id IS NULL"),
        "audit_machine_ids_kept_without_machine": q("optermix_migrator", db, "SELECT count(*) FROM activity.security_audit_events a LEFT JOIN infrastructure.machines m ON m.id = a.machine_id WHERE a.machine_id IS NOT NULL AND m.id IS NULL"),
    }
    c5 = {k: int(v) for k, v in c5.items()}
    c5["orphans_in_source"] = inv["orphans"]
    c5["pass"] = (c5["devices_not_owned_by_O"] == 0 and c5["machines_not_in_ORG"] == 0 and c5["grants_without_machine"] == 0 and c5["grants_on_deleted_machines"] == 0
                  and c5["pairing_requests_machine_set_null"] == inv["orphans"]["pairing_requests.machine_id"]
                  and c5["audit_machine_ids_kept_without_machine"] == inv["orphans"]["audit.machine_id"])
    rep["stage5_referential"] = c5
    # stage 6: row counts = source - documented exclusions + documented additions
    S = lambda sql: src.execute(sql).fetchone()[0]
    T = lambda sql: int(q("optermix_migrator", db, sql))
    eq = []
    def e(name, expected, actual, why):
        eq.append({"table": name, "expected": expected, "actual": actual, "rule": why, "ok": expected == actual})
    e("identity.users", S("SELECT count(*) FROM owner"), T("SELECT count(*) FROM identity.users"), "owner")
    e("identity.devices", S("SELECT count(*) FROM devices") + S("SELECT count(*) FROM mobile_devices"), T("SELECT count(*) FROM identity.devices"), "devices + mobile_devices (revoked kept)")
    e("identity.authentication_sessions", S("SELECT count(*) FROM sessions WHERE revoked = 0 AND expires > %d" % (now_ms // 1000)), T("SELECT count(*) FROM identity.authentication_sessions"), "sessions - revoked - expired")
    e("identity.device_request_nonces", S("SELECT count(*) FROM mobile_nonces WHERE expires > %d" % now_ms), T("SELECT count(*) FROM identity.device_request_nonces"), "mobile_nonces - expired")
    e("identity.pairing_windows", S("SELECT count(*) FROM pairing_windows"), T("SELECT count(*) FROM identity.pairing_windows"), "all")
    e("identity.pairing_requests", S("SELECT count(*) FROM pairing_requests"), T("SELECT count(*) FROM identity.pairing_requests"), "all")
    e("infrastructure.machines", S("SELECT count(*) FROM machines"), T("SELECT count(*) FROM infrastructure.machines"), "all (deleted kept)")
    e("infrastructure.machine_cores", S("SELECT count(*) FROM machine_cores"), T("SELECT count(*) FROM infrastructure.machine_cores"), "all")
    e("infrastructure.machine_sightings", S("SELECT count(*) FROM machine_sightings"), T("SELECT count(*) FROM infrastructure.machine_sightings"), "all")
    e("infrastructure.space_layout_cache", S("SELECT count(*) FROM workspace_cache"), T("SELECT count(*) FROM infrastructure.space_layout_cache"), "all")
    e("synchronization.operation_receipts", S("SELECT count(*) FROM op_log WHERE created > %d" % (now_ms - 86400000)), T("SELECT count(*) FROM synchronization.operation_receipts"), "op_log younger than 24 h")
    e("identity.user_preferences", S("SELECT count(*) FROM prefs"), T("SELECT count(*) FROM identity.user_preferences"), "all")
    e("platform.hub_instance", S("SELECT count(*) FROM hub"), T("SELECT count(*) FROM platform.hub_instance"), "all")
    e("activity.security_audit_events", S("SELECT count(*) FROM audit") + 1, T("SELECT count(*) FROM activity.security_audit_events"), "audit + 1 import event")
    e("infrastructure.machine_grants", S("SELECT count(*) FROM machines WHERE deleted IS NULL"), T("SELECT count(*) FROM infrastructure.machine_grants"), "addition: one per live machine")
    e("infrastructure.machine_links", S("SELECT count(*) FROM machines WHERE route <> 'none'"), T("SELECT count(*) FROM infrastructure.machine_links"), "addition: one per machine with a route")
    e("infrastructure.ssh_connections", S("SELECT count(*) FROM machines WHERE route = 'hub-ssh'"), T("SELECT count(*) FROM infrastructure.ssh_connections"), "addition: one per hub-ssh machine")
    for t, n in (("identity.organizations", 1), ("identity.memberships", 1), ("infrastructure.workspaces", 1), ("platform.retention_policies", 9), ("platform.schema_migrations", 1)):
        e(t, n, T("SELECT count(*) FROM %s" % t), "addition")
    rep["stage6_counts"] = {"equations": eq, "pass": all(x["ok"] for x in eq)}
    # stage 7: semantic comparison, every target row converted back to the SQLite shape
    diffs = []; compared = 0
    U = "import_stage.uuid_id"; M = "import_stage.ms_of"
    compared += cmp_table("devices", rows("SELECT * FROM devices"), copy_out(db,
        f"SELECT {U}(id,'dv_') id, kind, name, os, arch, app_version, connector_version, encode(public_key,'hex') pubkey, public_key_fpr pubkey_fpr, "
        f"encode(prev_public_key,'hex') prev_pubkey, {M}(prev_valid_until) prev_valid_until, key_store, to_jsonb(scopes)::text scopes, capabilities::text capabilities, "
        f"{M}(created_at) created, {M}(approved_at) approved, approved_by_session_hash approved_by_session, {M}(key_rotated_at) key_rotated, {M}(expires_at) expires, "
        f"{M}(last_seen_at) last_seen, host(last_ip) last_ip, {M}(revoked_at) revoked, revoked_reason, rev FROM identity.devices WHERE kind <> 'mobile'"), "id",
        {"kind": "str", "name": "str", "os": "str", "arch": "str", "app_version": "str", "connector_version": "str", "pubkey": "hex", "pubkey_fpr": "str",
         "prev_pubkey": "hex", "prev_valid_until": "ms", "key_store": "str", "scopes": "json", "capabilities": "json", "created": "ms", "approved": "ms",
         "approved_by_session": "str", "key_rotated": "ms", "expires": "ms", "last_seen": "ms", "last_ip": "ip", "revoked": "ms", "revoked_reason": "str", "rev": "int"}, diffs)
    compared += cmp_table("mobile_devices", rows("SELECT * FROM mobile_devices"), copy_out(db,
        f"SELECT {U}(id,'dv_') id, form, name, os, os_version, model, app_version, key_alg, encode(public_key,'hex') pubkey, public_key_fpr pubkey_fpr, key_store, "
        f"to_jsonb(scopes)::text scopes, {M}(created_at) created, {M}(approved_at) approved, approved_by_session_hash approved_by_session, {M}(expires_at) expires, "
        f"{M}(last_seen_at) last_seen, host(last_ip) last_ip, {M}(reauth_until) reauth_until, {M}(revoked_at) revoked, revoked_reason, rev FROM identity.devices WHERE kind = 'mobile'"), "id",
        {"form": "str", "name": "str", "os": "str", "os_version": "str", "model": "str", "app_version": "str", "pubkey": "hex", "pubkey_fpr": "str", "key_store": "str",
         "scopes": "json", "created": "ms", "approved": "ms", "approved_by_session": "str", "expires": "ms", "last_seen": "ms", "last_ip": "ip", "reauth_until": "ms",
         "revoked": "ms", "revoked_reason": "str", "rev": "int"}, diffs)
    compared += cmp_table("owner", rows("SELECT * FROM owner"), copy_out(db,
        "SELECT '1' id, username, password_hash hash, (extract(epoch FROM created_at))::bigint created FROM identity.users"), "id",
        {"username": "str", "hash": "str", "created": "int"}, diffs)
    compared += cmp_table("sessions(live)", rows("SELECT * FROM sessions WHERE revoked = 0 AND expires > %d" % (now_ms // 1000)), copy_out(db,
        f"SELECT token_hash id, csrf, extract(epoch FROM created_at)::bigint created, extract(epoch FROM last_seen_at)::bigint last_seen, extract(epoch FROM expires_at)::bigint expires, "
        f"user_agent, host(address) address, {M}(reauth_until) reauth_until FROM identity.authentication_sessions"), "id",
        {"csrf": "str", "created": "int", "last_seen": "int", "expires": "int", "user_agent": "str", "address": "ip", "reauth_until": "ms"}, diffs)
    compared += cmp_table("hub", rows("SELECT * FROM hub"), copy_out(db,
        f"SELECT '1' id, {U}(hub_id,'hb_') hub_id, name, encode(public_key,'hex') pubkey, connectors_enabled, mobile_enabled, {M}(created_at) created, rev FROM platform.hub_instance"), "id",
        {"hub_id": "str", "name": "str", "pubkey": "hex", "connectors_enabled": "bool", "mobile_enabled": "bool", "created": "ms", "rev": "int"}, diffs)
    compared += cmp_table("pairing_windows", rows("SELECT * FROM pairing_windows"), copy_out(db,
        f"SELECT {U}(id,'pw_') id, code_hash, {M}(created_at) created, {M}(expires_at) expires, failures, {M}(closed_at) closed, opened_by_session_hash opened_by_session FROM identity.pairing_windows"), "id",
        {"code_hash": "str", "created": "ms", "expires": "ms", "failures": "int", "closed": "ms", "opened_by_session": "str"}, diffs)
    pr_src = rows("SELECT * FROM pairing_requests")
    live_m = {r["id"] for r in rows("SELECT id FROM machines")}
    for r in pr_src:
        r["dev"] = r["device_id"] or r["mobile_device_id"]
        r["machine_id"] = r["machine_id"] if r["machine_id"] in live_m else None      # documented: gone machine -> NULL
    compared += cmp_table("pairing_requests", pr_src, copy_out(db,
        f"SELECT {U}(id,'pr_') id, {U}(window_id,'pw_') window_id, encode(public_key,'hex') pubkey, public_key_fpr pubkey_fpr, nonce, name, kind, os, arch, app_version, "
        f"connector_version, key_store, core_id, core_name, core_version, host(source_ip) source_ip, {M}(created_at) created, {M}(expires_at) expires, state, deny_reason, "
        f"{U}(device_id,'dv_') dev, {U}(machine_id,'mc_') machine_id, mobile::text mobile FROM identity.pairing_requests"), "id",
        {"window_id": "str", "pubkey": "hex", "pubkey_fpr": "str", "nonce": "str", "name": "str", "kind": "str", "os": "str", "arch": "str", "app_version": "str",
         "connector_version": "str", "key_store": "str", "core_id": "str", "core_name": "str", "core_version": "str", "source_ip": "ip", "created": "ms",
         "expires": "ms", "state": "str", "deny_reason": "str", "dev": "str", "machine_id": "str", "mobile": "json"}, diffs)
    compared += cmp_table("machines", rows("SELECT * FROM machines"), copy_out(db,
        f"SELECT {U}(m.id,'mc_') id, display_name, role, route, {U}(owner_device_id,'dv_') owner_device, s.hub_alias, s.host_key_fpr, core_id, core_name, core_version, os, arch, "
        f"hostname, app_version, capabilities::text capabilities, roots::text roots, state, {M}(state_since) state_since, why, identity_note, reviewed, {M}(created_at) created, "
        f"{M}(last_seen_at) last_seen, m.rev, {M}(deleted_at) deleted FROM infrastructure.machines m LEFT JOIN infrastructure.ssh_connections s ON s.machine_id = m.id"), "id",
        {"display_name": "str", "role": "str", "route": "str", "owner_device": "str", "hub_alias": "str", "host_key_fpr": "str", "core_id": "str", "core_name": "str",
         "core_version": "str", "os": "str", "arch": "str", "hostname": "str", "app_version": "str", "capabilities": "json", "roots": "json", "state": "str",
         "state_since": "ms", "why": "str", "identity_note": "str", "reviewed": "bool", "created": "ms", "last_seen": "ms", "rev": "int", "deleted": "ms"}, diffs)
    compared += cmp_table("machine_cores", rows("SELECT * FROM machine_cores"), copy_out(db,
        f"SELECT core_id, {U}(machine_id,'mc_') machine_id, {M}(first_seen_at) first_seen, {M}(last_seen_at) last_seen, {M}(retired_at) retired FROM infrastructure.machine_cores"), "core_id",
        {"machine_id": "str", "first_seen": "ms", "last_seen": "ms", "retired": "ms"}, diffs)
    compared += cmp_table("machine_sightings", rows("SELECT * FROM machine_sightings"), copy_out(db,
        f"SELECT {U}(id,'sg_') id, {U}(seen_by,'mc_') seen_by, alias, core_id, host, target, version, state, {M}(last_seen_at) last_seen, status, {U}(linked_machine_id,'mc_') linked_machine FROM infrastructure.machine_sightings"), "id",
        {"seen_by": "str", "alias": "str", "core_id": "str", "host": "str", "target": "str", "version": "str", "state": "str", "last_seen": "ms", "status": "str", "linked_machine": "str"}, diffs)
    compared += cmp_table("workspace_cache", rows("SELECT * FROM workspace_cache"), copy_out(db,
        f"SELECT {U}(machine_id,'mc_') machine_id, core_id, version, value::text value, sha256, {M}(fetched_at) fetched FROM infrastructure.space_layout_cache"), "machine_id",
        {"core_id": "str", "version": "int", "value": "json", "sha256": "str", "fetched": "ms"}, diffs)
    compared += cmp_table("op_log(24h)", rows("SELECT * FROM op_log WHERE created > %d" % (now_ms - 86400000)), copy_out(db,
        f"SELECT op_id, actor, {U}(machine_id,'mc_') machine_id, kind, {M}(created_at) created, status, result::text result, payload_sha256 FROM synchronization.operation_receipts"), "op_id",
        {"actor": "str", "machine_id": "str", "kind": "str", "created": "ms", "status": "str", "result": "json", "payload_sha256": "str"}, diffs)
    compared += cmp_table("prefs", rows("SELECT * FROM prefs"), copy_out(db,
        f"SELECT key, value::text value, rev, {M}(updated_at) updated, updated_by FROM identity.user_preferences"), "key",
        {"value": "json", "rev": "int", "updated": "ms", "updated_by": "str"}, diffs)
    # audit: order kept (chain_seq follows rowid within each chain); text opaque; actor and time preserved
    au_src = rows("SELECT rowid AS k, ts, event, detail, actor, machine_id, ip FROM audit ORDER BY rowid")
    au_tgt = copy_out(db, f"SELECT extract(epoch FROM occurred_at)::bigint ts, detail->>'legacy_event' event, legacy_detail detail, detail->>'legacy_actor' actor, "
                          f"coalesce(detail->>'legacy_machine_id', {U}(machine_id,'mc_')) machine_id, host(source_ip) ip, coalesce(organization_id::text,'instance') chain, chain_seq FROM activity.security_audit_events "
                          f"WHERE event_type = 'legacy.audit' ORDER BY id")   # id = UUID v7 from the event time
    au_tgt.sort(key=lambda r: (int(r["ts"]), r["chain"], int(r["chain_seq"])))
    # restore source order: sort target by (ts, per-chain seq) and source by (ts, rowid); both are time-ordered
    src_sorted = sorted(au_src, key=lambda r: (r["ts"], r["k"]))
    for i, (a_, b_) in enumerate(zip(src_sorted, au_tgt)):
        a_["k"] = i; b_["k"] = i
    compared += cmp_table("audit", [{**r, "k": str(r["k"])} for r in src_sorted], [{**r, "k": str(r["k"])} for r in au_tgt], "k",
                          {"ts": "int", "event": "str", "detail": "str", "actor": "str", "machine_id": "str", "ip": "ip"}, diffs)
    rep["stage7_semantic"] = {"fields_compared": compared, "differences": len(diffs), "first_differences": diffs[:20], "pass": not diffs}
    # section 4: identities preserved and verified
    s4 = {}
    s4["password_hash_byte_identical"] = q("optermix_migrator", db, "SELECT password_hash FROM identity.users") == src.execute("SELECT hash FROM owner").fetchone()[0]
    hub_src = src.execute("SELECT hub_id, pubkey FROM hub").fetchone()
    s4["hub_id_round_trip"] = q("optermix_migrator", db, "SELECT import_stage.uuid_id(hub_id,'hb_') FROM platform.hub_instance") == hub_src[0]
    s4["hub_key_identical"] = q("optermix_migrator", db, "SELECT encode(public_key,'hex') FROM platform.hub_instance") == bytes(hub_src[1]).hex()
    s4["device_fingerprint_recomputed_mismatches"] = int(q("optermix_migrator", db, "SELECT count(*) FROM identity.devices WHERE import_stage.fpr(public_key) <> public_key_fpr"))
    py_fpr_bad = sum(1 for (k, f) in src.execute("SELECT pubkey, pubkey_fpr FROM devices UNION ALL SELECT pubkey, pubkey_fpr FROM mobile_devices") if fpr(k) != f)
    s4["python_fingerprint_vs_source_mismatches"] = py_fpr_bad
    s4["id_or_key_in_both_device_tables"] = int(q("optermix_migrator", db, "SELECT count(*) - count(DISTINCT id) FROM identity.devices"))
    s4["session_token_hashes_equal"] = sorted(q("optermix_migrator", db, "SELECT token_hash FROM identity.authentication_sessions").split()) == sorted(
        r[0] for r in src.execute("SELECT id FROM sessions WHERE revoked = 0 AND expires > %d" % (now_ms // 1000)))
    # 10,000 random wire ids: Python encode_id -> SQL id_uuid -> SQL uuid_id must give the same string, and the uuid must equal the raw bytes
    rnd = random.Random(7); sample = []
    for i in range(10_000):
        raw = bytes(rnd.getrandbits(8) for _ in range(16)); p = ["hb_", "dv_", "mc_", "pw_", "pr_", "sg_", "cs_", "cl_", "op_"][i % 9]
        sample.append((encode_id(p, raw), p, raw.hex()))
    body = "CREATE TEMP TABLE w (id text, p text, h text);\nCOPY w FROM STDIN WITH (FORMAT csv);\n" + "\n".join("%s,%s,%s" % s for s in sample) + "\n\\.\n" \
           "SELECT count(*) FILTER (WHERE import_stage.uuid_id(import_stage.id_uuid(id, p), p) = id AND replace(import_stage.id_uuid(id, p)::text,'-','') = h) || '/' || count(*) FROM w;"
    s4["wire_id_round_trip_10000"] = psql("optermix_migrator", db, body, ("-tA",)).stdout.decode().strip()
    # F4: legacy ids above 128 bits
    f4 = {}
    f4["legacy_id_rows"] = dict(x.split("\t") for x in q("optermix_migrator", db, """
      SELECT t, count(*) || ' rows, ' || count(*) FILTER (WHERE legacy_id IS NOT NULL) || ' with legacy_id, ' || count(*) FILTER (WHERE optermix.is_legacy_overflow(legacy_id)) || ' above 128 bits'
        FROM (SELECT 'devices' t, legacy_id FROM identity.devices UNION ALL SELECT 'machines', legacy_id FROM infrastructure.machines
              UNION ALL SELECT 'pairing_windows', legacy_id FROM identity.pairing_windows UNION ALL SELECT 'pairing_requests', legacy_id FROM identity.pairing_requests
              UNION ALL SELECT 'machine_sightings', legacy_id FROM infrastructure.machine_sightings) s GROUP BY t ORDER BY t""").splitlines())
    f4["overflow_rows_are_uuid_v8"] = q("optermix_migrator", db, """
      SELECT count(*) FILTER (WHERE uuid_extract_version(id) = 8) || '/' || count(*) FROM (
        SELECT id, legacy_id FROM identity.devices UNION ALL SELECT id, legacy_id FROM infrastructure.machines UNION ALL SELECT id, legacy_id FROM identity.pairing_windows
        UNION ALL SELECT id, legacy_id FROM identity.pairing_requests UNION ALL SELECT id, legacy_id FROM infrastructure.machine_sightings) s WHERE optermix.is_legacy_overflow(legacy_id)""")
    py_uuid = []
    for (wire, p) in src.execute("SELECT id, 'dv_' FROM devices UNION ALL SELECT id, 'dv_' FROM mobile_devices UNION ALL SELECT id, 'mc_' FROM machines "
                                 "UNION ALL SELECT id, 'pw_' FROM pairing_windows UNION ALL SELECT id, 'pr_' FROM pairing_requests UNION ALL SELECT id, 'sg_' FROM machine_sightings"):
        if decode_id(wire, p) is None:
            py_uuid.append((wire, p, legacy_uuid(wire)))
    body = "CREATE TEMP TABLE lw (wire text, p text, h text);\nCOPY lw FROM STDIN WITH (FORMAT csv);\n" + "\n".join("%s,%s,%s" % x for x in py_uuid) + "\n\\.\n" \
           "SELECT count(*) || ' ids; python==sql uuid: ' || count(*) FILTER (WHERE replace(optermix.wire_to_uuid(wire, p)::text, '-', '') = h) " \
           "|| '; resolved by wire id (uuid + legacy_id): ' || count(*) FILTER (WHERE EXISTS (SELECT 1 FROM identity.devices d WHERE d.id = optermix.wire_to_uuid(lw.wire, lw.p) AND d.legacy_id = lw.wire " \
           "UNION ALL SELECT 1 FROM infrastructure.machines m WHERE m.id = optermix.wire_to_uuid(lw.wire, lw.p) AND m.legacy_id = lw.wire " \
           "UNION ALL SELECT 1 FROM identity.pairing_windows w WHERE w.id = optermix.wire_to_uuid(lw.wire, lw.p) AND w.legacy_id = lw.wire " \
           "UNION ALL SELECT 1 FROM identity.pairing_requests r WHERE r.id = optermix.wire_to_uuid(lw.wire, lw.p) AND r.legacy_id = lw.wire " \
           "UNION ALL SELECT 1 FROM infrastructure.machine_sightings g WHERE g.id = optermix.wire_to_uuid(lw.wire, lw.p) AND g.legacy_id = lw.wire)) " \
           "|| '; round trip uuid -> wire: ' || count(*) FILTER (WHERE import_stage.uuid_id(optermix.wire_to_uuid(wire, p), p) = wire) FROM lw;"
    f4["source_overflow_ids_checked"] = psql("optermix_migrator", db, body, ("-tA",)).stdout.decode().strip() if py_uuid else "0 ids"
    # 10,000 random ids above 128 bits: distinct, all v8, never equal to a direct mapping, round trip through legacy_id
    rnd2 = random.Random(8); smp = []
    for i in range(10_000):
        p = ["hb_", "dv_", "mc_", "pw_", "pr_", "sg_", "cs_", "cl_", "op_"][i % 9]
        smp.append((p + CROCKFORD[8 + rnd2.randrange(24)] + "".join(CROCKFORD[rnd2.randrange(32)] for _ in range(25)), p))
    body = "CREATE TEMP TABLE lr (wire text, p text);\nCOPY lr FROM STDIN WITH (FORMAT csv);\n" + "\n".join("%s,%s" % x for x in smp) + "\n\\.\n" \
           "SELECT count(*) || ' random; distinct uuids ' || count(DISTINCT optermix.wire_to_uuid(wire, p)) || '; v8 ' || count(*) FILTER (WHERE uuid_extract_version(optermix.wire_to_uuid(wire, p)) = 8) " \
           "|| '; round trip ' || count(*) FILTER (WHERE optermix.uuid_to_wire(optermix.wire_to_uuid(wire, p), p, wire) = wire) " \
           "|| '; equal to a migrated direct id ' || count(*) FILTER (WHERE EXISTS (SELECT 1 FROM identity.devices d WHERE d.id = optermix.wire_to_uuid(lr.wire, lr.p) AND d.legacy_id IS DISTINCT FROM lr.wire)) FROM lr;"
    f4["random_overflow_ids_10000"] = psql("optermix_migrator", db, body, ("-tA",)).stdout.decode().strip()
    # a legacy id paired with the wrong uuid is refused by the CHECK, a duplicate legacy id by the unique index
    f4["check_refuses_mismatch"] = psql("optermix_migrator", db, "BEGIN; UPDATE identity.devices SET legacy_id = (SELECT legacy_id FROM identity.devices WHERE optermix.is_legacy_overflow(legacy_id) LIMIT 1) "
                                         "WHERE id = (SELECT id FROM identity.devices WHERE NOT optermix.is_legacy_overflow(legacy_id) LIMIT 1); ROLLBACK;", check=False).stderr.decode().strip()[:160]
    f4["pass"] = (bool(py_uuid) and f4["overflow_rows_are_uuid_v8"].split("/")[0] == f4["overflow_rows_are_uuid_v8"].split("/")[1]
                  and f4["source_overflow_ids_checked"] == "%d ids; python==sql uuid: %d; resolved by wire id (uuid + legacy_id): %d; round trip uuid -> wire: %d" % ((len(py_uuid),) * 4)
                  and f4["random_overflow_ids_10000"] == "10000 random; distinct uuids 10000; v8 10000; round trip 10000; equal to a migrated direct id 0"
                  and "violates check constraint" in f4["check_refuses_mismatch"])
    rep["f4_legacy_ids"] = f4
    s4["pass"] = (s4["password_hash_byte_identical"] and s4["hub_id_round_trip"] and s4["hub_key_identical"] and s4["device_fingerprint_recomputed_mismatches"] == 0
                  and py_fpr_bad == 0 and s4["id_or_key_in_both_device_tables"] == 0 and s4["session_token_hashes_equal"] and s4["wire_id_round_trip_10000"] == "10000/10000")
    rep["section4_identities"] = s4
    # audit chain verifies (recomputed from the stored rows, per chain)
    chk = q("optermix_migrator", db, """
      WITH r AS (SELECT *, lag(row_hash) OVER (PARTITION BY organization_id ORDER BY chain_seq) AS lag_hash FROM activity.security_audit_events)
      SELECT count(*) || '/' || count(*) FILTER (WHERE row_hash = sha256(coalesce(prev_hash, ''::bytea) || convert_to(jsonb_build_object(
          'id', id, 'occurred_at_ms', (extract(epoch FROM occurred_at) * 1000)::bigint, 'organization_id', organization_id, 'event_type', event_type, 'outcome', outcome,
          'actor_kind', actor_kind, 'actor_user_id', actor_user_id, 'actor_device_id', actor_device_id, 'machine_id', machine_id, 'detail', detail,
          'legacy_detail', legacy_detail, 'chain_seq', chain_seq)::text, 'UTF8'))
          AND prev_hash IS NOT DISTINCT FROM lag_hash) || ' chains=' || count(DISTINCT coalesce(organization_id::text, 'instance')) FROM r""")
    tot, rest = chk.split("/"); okn = rest.split()[0]
    rep["audit_chain"] = {"rows_verified": chk, "pass": tot == okn}
    # tamper test on a copy of one row inside a rolled-back transaction: the chain must break
    t = q("optermix_migrator", db, """BEGIN;
      UPDATE activity.security_audit_events SET legacy_detail = 'tampered' WHERE (organization_id, chain_seq) = (SELECT organization_id, 500 FROM activity.security_audit_events WHERE organization_id IS NOT NULL LIMIT 1);
      SELECT count(*) FROM activity.security_audit_events WHERE organization_id IS NOT NULL AND row_hash <> sha256(coalesce(prev_hash, ''::bytea) || convert_to(jsonb_build_object(
          'id', id, 'occurred_at_ms', (extract(epoch FROM occurred_at) * 1000)::bigint, 'organization_id', organization_id, 'event_type', event_type, 'outcome', outcome,
          'actor_kind', actor_kind, 'actor_user_id', actor_user_id, 'actor_device_id', actor_device_id, 'machine_id', machine_id, 'detail', detail,
          'legacy_detail', legacy_detail, 'chain_seq', chain_seq)::text, 'UTF8'));
      ROLLBACK;""")
    rep["audit_chain"]["tampered_rows_detected"] = int(t.split()[-1])
    rep["attribution"] = dict(x.split("\t") for x in q("optermix_migrator", db,
        "SELECT actor_kind || '/' || outcome, count(*) FROM activity.security_audit_events GROUP BY 1 ORDER BY 1").splitlines())
    rep["unparseable_ips_to_null"] = {
        "devices.last_ip": sum(1 for (v,) in src.execute("SELECT last_ip FROM devices UNION ALL SELECT last_ip FROM mobile_devices") if v and norm_ip(v) is None),
        "audit.ip": sum(1 for (v,) in src.execute("SELECT ip FROM audit") if v and norm_ip(v) is None)}
    src.close()
    return rep


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--source", required=True); ap.add_argument("--db", required=True); ap.add_argument("--sqldir", required=True)
    ap.add_argument("--report", required=True); ap.add_argument("--skip-prechecks", action="store_true")
    a = ap.parse_args()
    rep = {"label": "newly executed", "started_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()), "source": os.path.basename(a.source), "db": a.db}
    t0 = time.time(); now_ms = int(t0 * 1000)
    try:
        inv = stage1_inventory(a.source, a.skip_prechecks); rep["stage1_inventory"] = inv; rep["t_stage1_s"] = round(time.time() - t0, 3)
        n = target_rows(a.db)
        if n:
            raise Named("E_TARGET_NOT_EMPTY: target holds %d rows" % n)
        rc, err, secs, size = stage4_transform(a.source, a.db, a.sqldir, now_ms, inv["sha256_before"])
        rep["stage4"] = {"seconds": secs, "sql_stream_bytes": size, "rc": rc}
        if rc != 0:
            rep["target_rows_after_failure"] = target_rows(a.db)
            raise Named("E_TRANSFORM_FAILED: " + " ".join(l for l in err.splitlines() if "ERROR" in l)[:300])
        t1 = time.time()
        rep.update(validate(a.source, a.db, now_ms, inv)); rep["t_validate_s"] = round(time.time() - t1, 3)
        psql("optermix_migrator", a.db, "DROP SCHEMA import_stage CASCADE;")
        rep["result"] = "PASS" if all(rep[k]["pass"] for k in ("stage5_referential", "stage6_counts", "stage7_semantic", "section4_identities", "audit_chain", "f4_legacy_ids")) else "FAIL"
    except Named as ex:
        rep["result"] = "STOPPED"; rep["error"] = str(ex)
    if "stage1_inventory" in rep:            # never hash (open) a source that stage 1 refused, e.g. a live path
        rep["sha256_after"] = sha256_file(a.source)
        rep["source_unchanged"] = rep["sha256_after"] == rep["stage1_inventory"]["sha256_before"]
    else:
        rep["source_unchanged"] = "not opened" 
    rep["ended_utc"] = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()); rep["total_s"] = round(time.time() - t0, 3)
    json.dump(rep, open(a.report, "w"), indent=1, ensure_ascii=False)
    print(json.dumps({k: rep.get(k) for k in ("source", "result", "error", "total_s", "source_unchanged")}, ensure_ascii=False))


if __name__ == "__main__":
    main()
