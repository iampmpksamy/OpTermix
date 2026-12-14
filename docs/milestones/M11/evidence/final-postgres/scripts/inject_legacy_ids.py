#!/usr/bin/env python3
"""F4 fixture: copy a generated schema-3 gateway.db (stage F gen_sqlite.py) and give some rows LEGACY ids whose
first body character is 8-z (accepted by is_id(), protocol/rea-protocol/src/ids.rs:70, but above 128 bits).
Every reference to a changed id is changed with it, so the file stays consistent (foreign_key_check empty).
Python standard library only. Writes a manifest (old id -> legacy id, kind, what refers to it) next to the output.

usage: inject_legacy_ids.py --src fixture-good.db --out fixture-legacy.db
"""
import argparse, json, os, shutil, sqlite3, sys

CROCK = "0123456789abcdefghjkmnpqrstvwxyz"


def legacy(wire: str) -> str:
    p, body = wire[:3], wire[3:]
    assert body[0] in "01234567", wire
    return p + CROCK[8 + (CROCK.index(body[0]) * 3 + 5) % 24] + body[1:]     # a first character in 8..z


def main():
    ap = argparse.ArgumentParser(); ap.add_argument("--src", required=True); ap.add_argument("--out", required=True)
    a = ap.parse_args()
    if os.path.exists(a.out):
        sys.exit("refusing to overwrite " + a.out)
    shutil.copyfile(a.src, a.out); os.chmod(a.out, 0o644)
    db = sqlite3.connect(a.out); db.execute("PRAGMA foreign_keys = OFF")
    q = lambda sql, *p: db.execute(sql, p).fetchall()
    changes = []

    def rename(kind, old, refs):
        new = legacy(old)
        for table, col in refs:
            db.execute("UPDATE %s SET %s = ? WHERE %s = ?" % (table, col, col), (new, old))
        changes.append({"kind": kind, "old": old, "legacy": new})
        return new

    dv_refs = [("devices", "id"), ("mobile_devices", "id"), ("pairing_requests", "device_id"), ("pairing_requests", "mobile_device_id"),
               ("machines", "owner_device"), ("mobile_nonces", "device_id")]
    # desktop devices: one revoked, one rotated, one that owns connector machines; mobile: one revoked, one with live nonces
    revoked = q("SELECT id FROM devices WHERE revoked IS NOT NULL ORDER BY id LIMIT 1")[0][0]
    rotated = q("SELECT id FROM devices WHERE prev_pubkey IS NOT NULL AND revoked IS NULL ORDER BY id LIMIT 1")[0][0]
    owner = q("SELECT owner_device FROM machines WHERE owner_device IS NOT NULL AND deleted IS NULL ORDER BY id LIMIT 1")[0][0]
    paired = q("SELECT device_id FROM pairing_requests WHERE device_id IS NOT NULL AND device_id NOT IN (?, ?, ?) ORDER BY id LIMIT 1", revoked, rotated, owner)[0][0]
    m_rev = q("SELECT id FROM mobile_devices WHERE revoked IS NOT NULL ORDER BY id LIMIT 1")[0][0]
    m_nonce = q("SELECT device_id FROM mobile_nonces ORDER BY device_id LIMIT 1")[0][0]
    for d in dict.fromkeys([revoked, rotated, owner, paired, m_rev, m_nonce]):
        new = rename("dv_", d, dv_refs)
        for table, col in (("audit", "actor"), ("op_log", "actor"), ("prefs", "updated_by")):
            db.execute("UPDATE %s SET %s = ? WHERE %s = ?" % (table, col, col), ("device:" + new, "device:" + d))
    mc_refs = [("machines", "id"), ("machine_cores", "machine_id"), ("machine_sightings", "seen_by"), ("machine_sightings", "linked_machine"),
               ("workspace_cache", "machine_id"), ("pairing_requests", "machine_id"), ("audit", "machine_id"), ("op_log", "machine_id")]
    # machines: one with cores + layout cache + sightings, one Hub-SSH, one owned by the renamed owner device, one deleted
    m_cache = q("SELECT w.machine_id FROM workspace_cache w JOIN machine_cores c ON c.machine_id = w.machine_id JOIN machine_sightings s ON s.seen_by = w.machine_id ORDER BY 1 LIMIT 1")[0][0]
    m_ssh = q("SELECT id FROM machines WHERE route = 'hub-ssh' AND deleted IS NULL ORDER BY id LIMIT 1")[0][0]
    m_own = q("SELECT id FROM machines WHERE owner_device = ? ORDER BY id LIMIT 1", legacy(owner))[0][0]
    m_del = q("SELECT id FROM machines WHERE deleted IS NOT NULL ORDER BY id LIMIT 1")[0][0]
    m_pr = q("SELECT r.machine_id FROM pairing_requests r JOIN machines m ON m.id = r.machine_id ORDER BY r.id LIMIT 1")[0][0]
    for m in dict.fromkeys([m_cache, m_ssh, m_own, m_del, m_pr]):
        rename("mc_", m, mc_refs)
    # an audit row that names a machine which does not exist, with a legacy id (orphan reference)
    orphan_row = q("SELECT rowid, machine_id FROM audit WHERE machine_id IS NOT NULL AND machine_id NOT IN (SELECT id FROM machines) ORDER BY rowid LIMIT 1")[0]
    db.execute("UPDATE audit SET machine_id = ? WHERE rowid = ?", (legacy(orphan_row[1]), orphan_row[0]))
    changes.append({"kind": "mc_ (orphan, audit only)", "old": orphan_row[1], "legacy": legacy(orphan_row[1])})
    for w in [r[0] for r in q("SELECT window_id FROM pairing_requests WHERE device_id IS NOT NULL ORDER BY id LIMIT 2")]:
        rename("pw_", w, [("pairing_windows", "id"), ("pairing_requests", "window_id")])
    for r in [r[0] for r in q("SELECT id FROM pairing_requests WHERE device_id = ? OR machine_id IS NOT NULL ORDER BY (device_id = ?) DESC, id LIMIT 2", legacy(paired), legacy(paired))]:
        rename("pr_", r, [("pairing_requests", "id")])
    for s in [r[0] for r in q("SELECT id FROM machine_sightings ORDER BY id LIMIT 2")]:
        rename("sg_", s, [("machine_sightings", "id")])
    db.commit()
    fk = q("PRAGMA foreign_key_check"); ic = q("PRAGMA integrity_check")[0][0]
    db.close()
    man = {"src": os.path.basename(a.src), "out": os.path.basename(a.out), "changed": changes, "foreign_key_check_rows": len(fk), "integrity_check": ic,
           "roles": {"revoked_desktop": legacy(revoked), "rotated_desktop": legacy(rotated), "connector_owner_device": legacy(owner),
                     "paired_desktop": legacy(paired), "revoked_mobile": legacy(m_rev), "mobile_with_nonces": legacy(m_nonce),
                     "machine_with_cache": legacy(m_cache), "hub_ssh_machine": legacy(m_ssh), "machine_of_owner_device": legacy(m_own),
                     "deleted_machine": legacy(m_del), "machine_of_pairing_request": legacy(m_pr), "orphan_audit_machine": legacy(orphan_row[1])}}
    json.dump(man, open(a.out + ".legacy.json", "w"), indent=1)
    print(json.dumps({"changed_ids": len(changes), "foreign_key_check_rows": len(fk), "integrity_check": ic}))


if __name__ == "__main__":
    main()
