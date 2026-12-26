//! OpTermix M13-S5 (#110): the way back. `optermix-hub to-sqlite` writes a gateway.db for the previous, SQLite Hub out of the copy
//! that was imported and of everything that changed on PostgreSQL since the cutover (`T0`). Design: ROLLBACK-SECURITY.md.
//!
//! **Fail closed (RS1).** The file is written only when no credential that PostgreSQL refuses would be accepted by the previous Hub:
//! 1. [`blocked`]: a restriction of the owner that SQLite cannot express stops everything (RS6);
//! 2. [`replay`]: the security journal, which triggers wrote in the same transaction as each change, is applied to a new file;
//! 3. [`ordinary`]: machines, preferences, settings and receipts follow the present state of PostgreSQL;
//! 4. [`oracle`]: independent of the journal and of step 2, it asks both databases which credentials they accept.
//!
//! The copy and PostgreSQL are never changed. Loosened rules are listed for the owner, never applied (RS5).

use crate::to_postgres::{Options, select, source_content};
use anyhow::{Context, Result, bail};
use optermix_protocol::ids;
use rusqlite::Connection;
use rusqlite::types::Value as Sql;
use serde_json::{Value, json};
use sqlx::postgres::{PgConnectOptions, PgConnection, PgRow};
use sqlx::{AssertSqlSafe, Column as _, Connection as _, Row as _};
use std::collections::{BTreeMap, BTreeSet, HashMap};
use std::path::{Path, PathBuf};
use std::str::FromStr;

type Pairs = &'static [(&'static str, &'static str)];

// A device as SQLite has it (column, expression of `select`); `d` is a row of identity.devices, today's or the journal's.
const DESKTOP: Pairs = &[
    ("id", "optermix.uuid_to_wire(d.id, 'dv_', d.legacy_id)"), ("kind", "d.kind"), ("name", "d.name"), ("os", "d.os"), ("arch", "coalesce(d.arch, '')"), ("app_version", "d.app_version"),
    ("connector_version", "coalesce(d.connector_version, '')"), ("pubkey", "hex:d.public_key"), ("pubkey_fpr", "d.public_key_fpr"), ("prev_pubkey", "hex:d.prev_public_key"), ("prev_valid_until", "ms:d.prev_valid_until"),
    ("key_store", "d.key_store"), ("scopes", "to_jsonb(d.scopes)"), ("capabilities", "coalesce(d.capabilities, '{}')"), ("created", "ms:d.created_at"), ("approved", "ms:d.approved_at"),
    ("approved_by_session", "coalesce(d.approved_by_session_hash, '')"), ("key_rotated", "ms:d.key_rotated_at"), ("expires", "ms:d.expires_at"), ("last_seen", "ms:d.last_seen_at"),
    ("last_ip", "coalesce(host(d.last_ip), '')"), ("revoked", "ms:d.revoked_at"), ("revoked_reason", "d.revoked_reason"), ("rev", "d.rev"),
];
const MOBILE: Pairs = &[
    ("id", "optermix.uuid_to_wire(d.id, 'dv_', d.legacy_id)"), ("form", "d.form"), ("name", "d.name"), ("os", "d.os"), ("os_version", "coalesce(d.os_version, '')"), ("model", "coalesce(d.model, '')"),
    ("app_version", "d.app_version"), ("alg", "d.key_alg"), ("pubkey", "hex:d.public_key"), ("pubkey_fpr", "d.public_key_fpr"), ("key_store", "d.key_store"), ("scopes", "to_jsonb(d.scopes)"),
    ("created", "ms:d.created_at"), ("approved", "ms:d.approved_at"), ("approved_by_session", "coalesce(d.approved_by_session_hash, '')"), ("expires", "ms:d.expires_at"), ("last_seen", "ms:d.last_seen_at"),
    ("last_ip", "coalesce(host(d.last_ip), '')"), ("revoked", "ms:d.revoked_at"), ("revoked_reason", "d.revoked_reason"), ("rev", "d.rev"),
];
const MACHINE: Pairs = &[
    ("id", "optermix.uuid_to_wire(m.id, 'mc_', m.legacy_id)"), ("display_name", "m.display_name"), ("role", "m.role"), ("route", "m.route"),
    ("owner_device", "(SELECT optermix.uuid_to_wire(d.id, 'dv_', d.legacy_id) FROM identity.devices d WHERE d.id = m.owner_device_id)"), ("hub_alias", "c.hub_alias"), ("host_key_fpr", "c.host_key_fpr"), ("core_id", "m.core_id"),
    ("core_name", "m.core_name"), ("core_version", "m.core_version"), ("os", "m.os"), ("arch", "m.arch"), ("hostname", "m.hostname"), ("app_version", "m.app_version"), ("capabilities", "m.capabilities"), ("roots", "m.roots"),
    ("state", "m.state"), ("state_since", "ms:m.state_since"), ("why", "m.why"), ("identity_note", "m.identity_note"), ("reviewed", "bool:m.reviewed"), ("created", "ms:m.created_at"), ("last_seen", "ms:m.last_seen_at"),
    ("rev", "m.rev"), ("deleted", "ms:m.deleted_at"),
];
const OF_MACHINE: &str = "(SELECT optermix.uuid_to_wire(m.id, 'mc_', m.legacy_id) FROM infrastructure.machines m WHERE m.id = ";

type Row = Vec<(String, Option<String>)>;

fn row(r: &PgRow) -> Result<Row> {
    r.columns().iter().enumerate().map(|(i, c)| Ok((c.name().to_owned(), r.try_get(i)?))).collect()
}

fn of<'a>(r: &'a Row, col: &str) -> Option<&'a str> {
    r.iter().find(|(c, _)| c == col).and_then(|(_, v)| v.as_deref())
}

async fn rows(c: &mut PgConnection, sql: String) -> Result<Vec<Row>> {
    sqlx::query(AssertSqlSafe(sql)).fetch_all(c).await?.iter().map(row).collect()
}

/// Every column is text here: SQLite turns it into a number where the column is one, keys become bytes.
fn put(db: &Connection, table: &str, r: &Row) -> Result<()> {
    let marks = (1..=r.len()).map(|i| format!("?{i}")).collect::<Vec<_>>().join(", ");
    let cols = r.iter().map(|(c, _)| c.as_str()).collect::<Vec<_>>().join(", ");
    let values = r.iter().map(|(c, v)| match v {
        None => Ok(Sql::Null),
        Some(v) if c.ends_with("pubkey") => ids::hex_decode(v).map(Sql::Blob).context("a key that is not hex"),
        Some(v) => Ok(Sql::Text(v.clone())),
    });
    db.execute(&format!("INSERT INTO {table} ({cols}) VALUES ({marks})"), rusqlite::params_from_iter(values.collect::<Result<Vec<_>>>()?)).with_context(|| format!("write {table}"))?;
    Ok(())
}

/// RS6: what the owner may no longer do on PostgreSQL, and could do again on SQLite, where the owner can do everything.
async fn blocked(c: &mut PgConnection, owner: &str, since: i64) -> Result<()> {
    let ok: bool = sqlx::query(
        "SELECT EXISTS (SELECT 1 FROM identity.users u JOIN identity.memberships m ON m.user_id = u.id JOIN identity.organizations o ON o.id = m.organization_id
           WHERE u.id = $1::uuid AND u.status = 'active' AND u.is_instance_admin AND m.role_code = 'owner' AND m.status = 'active' AND m.revoked_at IS NULL AND o.deleted_at IS NULL)",
    ).bind(owner).fetch_one(&mut *c).await?.try_get(0)?;
    if !ok {
        bail!("E_ROLLBACK_BLOCKED: the owner was suspended, or is no longer owner or Instance Administrator; SQLite has no such owner");
    }
    if sqlx::query("SELECT EXISTS (SELECT 1 FROM identity.second_factors WHERE user_id = $1::uuid AND confirmed_at IS NOT NULL)").bind(owner).fetch_one(&mut *c).await?.try_get(0)? {
        bail!("E_ROLLBACK_BLOCKED: a second factor is on, and SQLite would let the password alone in again; the owner removes it first (Settings)");
    }
    // Forgetting a machine ends its grant and is no restriction; a grant that was given again does not count either, nor does `nas_admin`,
    // which opens nothing on a Hub of SQLite's time.
    let lost = sqlx::query(
        "SELECT j.seq FROM platform.security_journal j CROSS JOIN LATERAL (SELECT (j.detail->'old'->>'machine_id')::uuid AS machine, ARRAY(SELECT x FROM jsonb_array_elements_text(j.detail->'old'->'capabilities') x WHERE x <> 'nas_admin') AS caps) o
          WHERE j.seq > $1 AND j.user_id = $2::uuid AND j.kind IN ('grant_revoked', 'grant_changed', 'grant_deleted') AND cardinality(o.caps) > 0
            AND (o.machine IS NULL OR EXISTS (SELECT 1 FROM infrastructure.machines m WHERE m.id = o.machine AND m.deleted_at IS NULL))
            AND NOT EXISTS (SELECT 1 FROM infrastructure.machine_grants g WHERE g.machine_id = o.machine AND g.grantee_user_id = j.user_id AND g.revoked_at IS NULL AND g.expires_at IS NULL AND g.capabilities @> o.caps)
          ORDER BY j.seq LIMIT 1",
    ).bind(since).bind(owner).fetch_optional(&mut *c).await?;
    if let Some(r) = lost {
        bail!("E_ROLLBACK_BLOCKED: the owner's right to a machine was narrowed (security journal {}); SQLite gives the owner every right", r.try_get::<i64, _>(0)?);
    }
    Ok(())
}

/// What was done with each kind of journal row.
type Counts = BTreeMap<String, BTreeMap<&'static str, u64>>;

async fn replay(c: &mut PgConnection, db: &Connection, owner: &str, since: i64, now: i64) -> Result<Counts> {
    let journal = sqlx::query("SELECT seq, kind, subject_id, subject_wire_id, user_id IS NOT DISTINCT FROM $2::uuid, coalesce(detail->'new'->>'kind', detail->'old'->>'kind') FROM platform.security_journal WHERE seq > $1 ORDER BY seq")
        .bind(since).bind(owner).fetch_all(&mut *c).await?;
    let mut counts = Counts::new();
    for j in &journal {
        let (seq, kind, subject): (i64, String, String) = (j.try_get(0)?, j.try_get(1)?, j.try_get(2)?);
        let (wire, own): (Option<String>, bool) = (j.try_get(3)?, j.try_get(4)?);
        let done = match kind.as_str() {
            k if k.starts_with("device_") => {
                let mobile = j.try_get::<Option<String>, _>(5)?.as_deref() == Some("mobile");
                let wire = wire.clone().context("a device without an id in the journal")?;
                device(c, db, k, seq, &wire, own, mobile, now).await?
            }
            "session_revoked" | "session_deleted" => {
                if db.execute("UPDATE sessions SET revoked = 1 WHERE id = ?1", [&subject])? > 0 { "replayed" } else { "nothing to do: not in the copy" }
            }
            "session_added" | "session_changed" => "not replayed: sessions made since then sign in again",
            "password_changed" if own => {
                let hash: Option<String> = sqlx::query("SELECT detail->'new'->>'password_hash' FROM platform.security_journal WHERE seq = $1").bind(seq).fetch_one(&mut *c).await?.try_get(0)?;
                db.execute("UPDATE owner SET hash = ?1", [hash.context("E_ROLLBACK_BLOCKED: the owner has no password")?])?;
                "replayed"
            }
            // Checked by `blocked`, against what holds now.
            "user_status_changed" | "instance_admin_changed" | "membership_removed" | "membership_role_changed" | "membership_changed" | "grant_revoked" | "grant_changed" | "grant_deleted" if own => "no restriction of the owner is left",
            "password_changed" | "user_status_changed" | "instance_admin_changed" | "membership_removed" | "membership_role_changed" | "membership_changed" | "grant_revoked" | "grant_changed" | "grant_deleted" => "nothing to do: that person has no access on SQLite",
            // One that is on stopped this in `blocked`.
            "second_factor_added" | "second_factor_removed" => "no second factor is on now",
            "user_added" | "user_changed" | "user_deleted" | "membership_added" | "grant_issued" => "not replayed: gives nothing on SQLite",
            k if ["service_identity_", "credential_", "emergency_access_"].iter().any(|p| k.starts_with(p)) => "not replayed: does not exist on SQLite",
            k => bail!("E_ROLLBACK_BLOCKED: unknown entry {k} in the security journal ({seq})"),
        };
        *counts.entry(kind.clone()).or_default().entry(done).or_default() += 1;
        audit(db, now, "rollback_replayed", &format!("{kind} {seq} {}", wire.unwrap_or_default()))?;
    }
    Ok(counts)
}

fn audit(db: &Connection, now: i64, event: &str, detail: &str) -> Result<()> {
    db.execute("INSERT INTO audit (ts, event, detail, actor, ip) VALUES (?1, ?2, ?3, 'system', '')", rusqlite::params![now / 1000, event, detail.trim_end()])?;
    Ok(())
}

#[allow(clippy::too_many_arguments)]
async fn device(c: &mut PgConnection, db: &Connection, kind: &str, seq: i64, wire: &str, own: bool, mobile: bool, now: i64) -> Result<&'static str> {
    let (table, spec) = if mobile { ("mobile_devices", MOBILE) } else { ("devices", DESKTOP) };
    let there: bool = db.query_row(&format!("SELECT EXISTS (SELECT 1 FROM {table} WHERE id = ?1)"), [wire], |r| r.get(0))?;
    if kind == "device_deleted" {
        let n = db.execute(&format!("UPDATE {table} SET revoked = coalesce(revoked, ?2), revoked_reason = coalesce(revoked_reason, 'deleted'), rev = rev + 1 WHERE id = ?1"), rusqlite::params![wire, now])?;
        return Ok(if n > 0 { "replayed" } else { "nothing to do: not in the copy" });
    }
    let as_new = select(spec, &format!("(SELECT (jsonb_populate_record(NULL::identity.devices, detail->'new')).* FROM platform.security_journal WHERE seq = {seq}) d"));
    let new = rows(c, as_new).await?.pop().context("a journal row went missing")?;
    if kind == "device_added" {
        return Ok(match (own, there) {
            // RS7: SQLite gives every device the owner's rights.
            (false, _) => "not replayed: another person's device stays unknown, so refused",
            (true, true) => "already there",
            (true, false) => {
                put(db, table, &new)?;
                "replayed"
            }
        });
    }
    if !there {
        return Ok("nothing to do: not in the copy, so refused");
    }
    let set = |cols: &[&str]| -> Result<()> {
        let list = cols.iter().enumerate().map(|(i, c)| format!("{c} = ?{}", i + 2)).collect::<Vec<_>>().join(", ");
        let mut v = vec![Sql::Text(wire.to_owned())];
        for col in cols {
            v.push(match of(&new, col) {
                None => Sql::Null,
                Some(x) if col.ends_with("pubkey") => Sql::Blob(ids::hex_decode(x).context("a key that is not hex")?),
                Some(x) => Sql::Text(x.to_owned()),
            });
        }
        db.execute(&format!("UPDATE {table} SET {list} WHERE id = ?1"), rusqlite::params_from_iter(v))?;
        Ok(())
    };
    Ok(match kind {
        "device_revoked" => {
            set(&["revoked", "revoked_reason", "rev"])?;
            "replayed"
        }
        "device_key_rotated" if mobile => {
            set(&["pubkey", "pubkey_fpr", "expires", "rev"])?;
            "replayed"
        }
        "device_key_rotated" => {
            set(&["pubkey", "pubkey_fpr", "prev_pubkey", "prev_valid_until", "key_rotated", "expires", "rev"])?;
            "replayed"
        }
        "device_credential_changed" => {
            // Only what is narrower: the earlier end and the scopes that both have.
            let (expires, scopes): (i64, String) = db.query_row(&format!("SELECT expires, scopes FROM {table} WHERE id = ?1"), [wire], |r| Ok((r.get(0)?, r.get(1)?)))?;
            let end: i64 = of(&new, "expires").and_then(|v| v.parse().ok()).context("a device without an end")?;
            let have: Vec<String> = serde_json::from_str(&scopes)?;
            let want: Vec<String> = serde_json::from_str(of(&new, "scopes").unwrap_or("[]"))?;
            let both: Vec<&String> = have.iter().filter(|s| want.contains(s)).collect();
            db.execute(&format!("UPDATE {table} SET expires = min(expires, ?2), scopes = ?3 WHERE id = ?1"), rusqlite::params![wire, end, json!(both).to_string()])?;
            if end > expires || want.iter().any(|s| !have.contains(s)) { "LISTED: a longer life or more rights are not applied" } else { "replayed" }
        }
        "device_changed" => {
            set(if mobile { &["name", "os", "os_version", "model", "app_version", "rev"] } else { &["name", "os", "arch", "app_version", "connector_version", "capabilities", "rev"] })?;
            "replayed"
        }
        "device_unrevoked" => "LISTED: a device that is allowed again stays revoked",
        k => bail!("E_ROLLBACK_BLOCKED: unknown entry {k} in the security journal ({seq})"),
    })
}

/// Everything that is no credential follows PostgreSQL as it is now. Returns what has no place on SQLite.
async fn ordinary(c: &mut PgConnection, db: &Connection, owner: &str, t0: &str, now: i64) -> Result<BTreeMap<&'static str, i64>> {
    let mut left: BTreeMap<&'static str, i64> = BTreeMap::new();
    db.execute_batch("DELETE FROM workspace_cache; DELETE FROM machine_sightings; DELETE FROM machine_cores; DELETE FROM machines; DELETE FROM prefs; DELETE FROM op_log; DELETE FROM mobile_nonces;
        UPDATE sessions SET reauth_until = 0; UPDATE mobile_devices SET reauth_until = 0")?;
    // No code or request from before may be used now.
    db.execute("UPDATE pairing_windows SET closed = ?1 WHERE closed IS NULL", [now])?;
    db.execute("UPDATE pairing_requests SET state = 'expired' WHERE state = 'pending'", [])?;
    let known: BTreeSet<String> = db.prepare("SELECT id FROM devices UNION SELECT id FROM mobile_devices")?.query_map([], |r| r.get(0))?.collect::<rusqlite::Result<_>>()?;
    let mut machines = BTreeSet::new();
    let org = format!("(SELECT organization_id FROM identity.memberships WHERE user_id = '{owner}' AND role_code = 'owner' ORDER BY created_at, id LIMIT 1)");
    for m in rows(c, select(MACHINE, &format!("infrastructure.machines m LEFT JOIN infrastructure.ssh_connections c ON c.machine_id = m.id WHERE m.organization_id = {org} ORDER BY m.created_at, m.id"))).await? {
        let fits = matches!(of(&m, "role"), Some("hub-container" | "desktop" | "server" | "nas-host" | "ssh-server")) && matches!(of(&m, "route"), Some("hub-core" | "hub-ssh" | "connector" | "none")) && of(&m, "owner_device").is_none_or(|d| known.contains(d));
        if fits {
            put(db, "machines", &m)?;
            machines.insert(of(&m, "id").unwrap_or_default().to_owned());
        } else {
            *left.entry("machines").or_default() += 1;
        }
    }
    let has = |r: &Row, col: &str| of(r, col).is_some_and(|m| machines.contains(m));
    for r in rows(c, format!("SELECT core_id, {OF_MACHINE} k.machine_id) AS machine_id, (extract(epoch FROM first_seen_at) * 1000)::bigint::text AS first_seen, (extract(epoch FROM last_seen_at) * 1000)::bigint::text AS last_seen,
        (extract(epoch FROM retired_at) * 1000)::bigint::text AS retired FROM infrastructure.machine_cores k")).await? {
        if has(&r, "machine_id") {
            put(db, "machine_cores", &r)?;
        }
    }
    for mut r in rows(c, format!("SELECT optermix.uuid_to_wire(g.id, 'sg_', g.legacy_id) AS id, {OF_MACHINE} g.seen_by) AS seen_by, alias, core_id, host, target, version, state,
        (extract(epoch FROM last_seen_at) * 1000)::bigint::text AS last_seen, status, {OF_MACHINE} g.linked_machine_id) AS linked_machine FROM infrastructure.machine_sightings g")).await? {
        if has(&r, "seen_by") {
            if !has(&r, "linked_machine") {
                r.retain(|(c, _)| c != "linked_machine");
            }
            put(db, "machine_sightings", &r)?;
        }
    }
    for r in rows(c, format!("SELECT {OF_MACHINE} l.machine_id) AS machine_id, core_id, version::text, value::text, sha256, (extract(epoch FROM fetched_at) * 1000)::bigint::text AS fetched FROM infrastructure.space_layout_cache l")).await? {
        if has(&r, "machine_id") {
            put(db, "workspace_cache", &r)?;
        }
    }
    for r in rows(c, format!("SELECT key, value::text, rev::text, (extract(epoch FROM updated_at) * 1000)::bigint::text AS updated, updated_by FROM identity.user_preferences WHERE user_id = '{owner}'")).await? {
        put(db, "prefs", &r)?;
    }
    // An operation sent again after the way back must not run twice.
    for r in rows(c, format!("SELECT op_id, actor, coalesce({OF_MACHINE} o.machine_id), '') AS machine_id, kind, (extract(epoch FROM created_at) * 1000)::bigint::text AS created, status, result::text, payload_sha256
        FROM synchronization.operation_receipts o WHERE created_at > now() - interval '24 hours'")).await? {
        put(db, "op_log", &r)?;
    }
    for r in rows(c, "SELECT (SELECT optermix.uuid_to_wire(d.id, 'dv_', d.legacy_id) FROM identity.devices d WHERE d.id = n.device_id) AS device_id, nonce, (extract(epoch FROM expires_at) * 1000)::bigint::text AS expires FROM identity.device_request_nonces n".into()).await? {
        if of(&r, "device_id").is_some_and(|d| known.contains(d)) {
            put(db, "mobile_nonces", &r)?;
        }
    }
    let h = rows(c, "SELECT name, connectors_enabled::int::text AS a, mobile_enabled::int::text AS b, rev::text FROM platform.hub_instance".into()).await?.pop().context("no Hub in PostgreSQL")?;
    db.execute("UPDATE hub SET name = ?1, connectors_enabled = ?2, mobile_enabled = ?3, rev = ?4", rusqlite::params_from_iter(h.iter().map(|(_, v)| v.clone())))?;
    // The record since the cutover, as far as an audit row of SQLite can say it. The whole one stays in PostgreSQL.
    let events = sqlx::query(AssertSqlSafe(format!(
        "SELECT extract(epoch FROM received_at)::bigint, event_type, coalesce(detail->>'text', detail->>'keys', ''),
                CASE actor_kind WHEN 'user' THEN 'owner' WHEN 'device' THEN 'device:' || coalesce((SELECT optermix.uuid_to_wire(d.id, 'dv_', d.legacy_id) FROM identity.devices d WHERE d.id = a.actor_device_id), '') ELSE 'system' END,
                {OF_MACHINE} a.machine_id), coalesce(host(source_ip), '')
           FROM activity.security_audit_events a WHERE received_at >= $1::timestamptz AND event_type <> 'legacy.audit' AND (organization_id IS NULL OR organization_id = {org}) ORDER BY received_at, chain_seq"
    ))).bind(t0).fetch_all(&mut *c).await?;
    for e in &events {
        let machine: Option<String> = e.try_get(4)?;
        db.execute("INSERT INTO audit (ts, event, detail, actor, machine_id, ip) VALUES (?1, ?2, ?3, ?4, ?5, ?6)",
            rusqlite::params![e.try_get::<i64, _>(0)?, crate::store::audit::todays_name(&e.try_get::<String, _>(1)?), e.try_get::<String, _>(2)?, e.try_get::<String, _>(3)?, machine, e.try_get::<String, _>(5)?])?;
    }
    for (what, sql) in [
        ("people", "SELECT count(*) FROM identity.users WHERE id <> $1::uuid"),
        ("devices of other people", "SELECT count(*) FROM identity.devices WHERE user_id <> $1::uuid"),
        ("organizations", "SELECT count(*) - 1 FROM identity.organizations WHERE $1::uuid IS NOT NULL"),
        ("SSH and other credentials: remove the old public keys from the servers", "SELECT count(*) FROM infrastructure.credential_references WHERE $1::uuid IS NOT NULL"),
        ("activity events", "SELECT count(*) FROM activity.activity_events WHERE $1::uuid IS NOT NULL"),
        ("knowledge entries", "SELECT count(*) FROM knowledge.knowledge_entries WHERE $1::uuid IS NOT NULL"),
    ] {
        let n: i64 = sqlx::query(sql).bind(owner).fetch_one(&mut *c).await.with_context(|| format!("count {what}"))?.try_get(0)?;
        if n > 0 {
            left.insert(what, n);
        }
    }
    Ok(left)
}

/// RS4: every credential the previous Hub would accept from the file must be one that PostgreSQL accepts now. It reads neither the
/// journal nor what `replay` decided. The rules of the previous Hub: a device that is not revoked and not at its end, with its key or
/// its previous key until that one ends; a session that is not revoked and not at its end; the owner's password.
async fn oracle(c: &mut PgConnection, db: &Connection, owner: &str, now: i64) -> Result<Vec<String>> {
    struct Good {
        keys: BTreeSet<String>,
        scopes: BTreeSet<String>,
    }
    let mut good: HashMap<String, Good> = HashMap::new();
    for r in sqlx::query(
        "SELECT optermix.uuid_to_wire(d.id, 'dv_', d.legacy_id), encode(d.public_key, 'hex'), CASE WHEN d.prev_valid_until > to_timestamp($2 / 1000.0) THEN encode(d.prev_public_key, 'hex') END, d.scopes
           FROM identity.devices d JOIN identity.users u ON u.id = d.user_id WHERE d.user_id = $1::uuid AND u.status = 'active' AND d.revoked_at IS NULL AND d.expires_at > to_timestamp($2 / 1000.0)",
    ).bind(owner).bind(now).fetch_all(&mut *c).await? {
        let keys = [r.try_get::<Option<String>, _>(1)?, r.try_get(2)?].into_iter().flatten().collect();
        good.insert(r.try_get(0)?, Good { keys, scopes: r.try_get::<Vec<String>, _>(3)?.into_iter().collect() });
    }
    let mut bad = Vec::new();
    for sql in ["SELECT id, lower(hex(pubkey)), lower(hex(prev_pubkey)), prev_valid_until, scopes, expires FROM devices WHERE revoked IS NULL", "SELECT id, lower(hex(pubkey)), '', NULL, scopes, expires FROM mobile_devices WHERE revoked IS NULL"] {
        let mut q = db.prepare(sql)?;
        let mut all = q.query([])?;
        while let Some(r) = all.next()? {
            if now >= r.get::<_, i64>(5)? {
                continue;
            }
            let id: String = r.get(0)?;
            let mut keys = vec![r.get::<_, String>(1)?];
            if r.get::<_, Option<i64>>(3)?.is_some_and(|end| now < end) {
                keys.push(r.get(2)?);
            }
            let scopes: Vec<String> = serde_json::from_str(&r.get::<_, String>(4)?)?;
            match good.get(&id) {
                None => bad.push(format!("device {id}")),
                Some(g) if !keys.iter().all(|k| g.keys.contains(k)) => bad.push(format!("an ended key of device {id}")),
                Some(g) if !scopes.iter().all(|s| g.scopes.contains(s)) => bad.push(format!("rights that device {id} no longer has")),
                Some(_) => {}
            }
        }
    }
    let live: BTreeSet<String> = sqlx::query("SELECT token_hash FROM identity.authentication_sessions WHERE user_id = $1::uuid AND revoked_at IS NULL AND expires_at > to_timestamp($2 / 1000.0)")
        .bind(owner).bind(now).fetch_all(&mut *c).await?.iter().map(|r| r.try_get(0)).collect::<Result<_, _>>()?;
    for id in db.prepare("SELECT id FROM sessions WHERE revoked = 0 AND expires > ?1")?.query_map([now / 1000], |r| r.get::<_, String>(0))? {
        let id = id?;
        if !live.contains(&id) {
            bad.push(format!("browser session {}", ids::session_tag(&id)));
        }
    }
    let hash: Option<String> = sqlx::query("SELECT password_hash FROM identity.users WHERE id = $1::uuid AND status = 'active'").bind(owner).fetch_optional(&mut *c).await?.map(|r| r.try_get(0)).transpose()?.flatten();
    if hash != Some(db.query_row("SELECT hash FROM owner", [], |r| r.get::<_, String>(0))?) {
        bad.push("the owner's old password".into());
    }
    Ok(bad)
}

/// Removes the unfinished file unless it was moved into place.
struct Unfinished(PathBuf);
impl Drop for Unfinished {
    fn drop(&mut self) {
        for side in ["", "-journal", "-wal", "-shm"] {
            let mut p = self.0.clone().into_os_string();
            p.push(side);
            let _ = std::fs::remove_file(p);
        }
    }
}

/// Runs it: `copy` is the one that was imported, `to` must not exist. Returns the report for the owner.
pub async fn run(copy: PathBuf, hub_key: PathBuf, to: &Path, live_dir: &Path, url: &str) -> Result<Value> {
    if std::fs::symlink_metadata(to).is_ok() {
        bail!("{} exists; choose a new file", to.display());
    }
    let options = PgConnectOptions::from_str(url).map_err(|_| anyhow::anyhow!("E_TARGET_URL: OPTERMIX_HUB_MIGRATE_URL is not a PostgreSQL address"))?;
    let mut conn = PgConnection::connect_with(&options).await.context("E_TARGET_URL: cannot sign in to PostgreSQL")?;
    let mut tx = conn.begin().await?;
    sqlx::raw_sql("SET TRANSACTION ISOLATION LEVEL REPEATABLE READ, READ ONLY; SET LOCAL timezone = 'UTC'").execute(&mut *tx).await?;
    let c = &mut *tx;
    if sqlx::query("SELECT count(*) FROM pg_stat_activity WHERE usename = 'optermix_app' AND datname = current_database()").fetch_one(&mut *c).await?.try_get::<i64, _>(0)? > 0 {
        bail!("E_IN_USE: stop the Hub first");
    }
    let Some(cut) = sqlx::query("SELECT applied_at::text, (row_counts->>'journal_seq')::bigint, checksum FROM platform.schema_migrations WHERE version = 'cutover-T0'").fetch_optional(&mut *c).await? else {
        bail!("E_NO_CUTOVER: this database never took over from SQLite")
    };
    let (t0, since, content): (String, i64, String) = (cut.try_get(0)?, cut.try_get::<Option<i64>, _>(1)?.context("E_NO_CUTOVER: the cutover has no place in the security journal")?, cut.try_get(2)?);
    if source_content(&Options { source: copy.clone(), hub_key, dry_run: true, sign_out_all: false }, live_dir)? != content {
        bail!("E_WRONG_COPY: this is not the copy that was imported");
    }
    // The owner on SQLite is the person the import made: the first one.
    let owner: String = sqlx::query("SELECT id::text FROM identity.users ORDER BY created_at, id LIMIT 1").fetch_one(&mut *c).await?.try_get(0)?;
    let now = crate::db::now_ms() as i64;
    blocked(c, &owner, since).await?;

    let mut work = to.as_os_str().to_owned();
    work.push(".unfinished");
    let work = PathBuf::from(work);
    crate::hubkey::write_new_private(&work, b"")?;
    let guard = Unfinished(work.clone());
    std::fs::write(&work, std::fs::read(&copy)?)?;
    let db = Connection::open(&work)?;
    db.execute_batch("PRAGMA journal_mode = DELETE; PRAGMA foreign_keys = ON; BEGIN; PRAGMA defer_foreign_keys = ON;")?;
    let replayed = replay(c, &db, &owner, since, now).await?;
    let left = ordinary(c, &db, &owner, &t0, now).await?;
    let n: u64 = replayed.values().flat_map(|k| k.values()).sum();
    audit(&db, now, "rollback_reconciled", &json!({"journal_rows": n, "since": since, "not_carried_over": left}).to_string())?;
    let bad = oracle(c, &db, &owner, now).await?;
    if !bad.is_empty() {
        bail!("E_ROLLBACK_UNSAFE: the previous Hub would accept what PostgreSQL refuses: {}", bad.join(", "));
    }
    db.execute_batch("COMMIT").context("E_ROLLBACK_UNSAFE: the file does not fit together")?;
    let whole: String = db.pragma_query_value(None, "integrity_check", |r| r.get(0))?;
    if whole != "ok" || db.prepare("PRAGMA foreign_key_check")?.exists([])? {
        bail!("E_ROLLBACK_UNSAFE: the file is damaged");
    }
    db.close().map_err(|(_, e)| e)?;
    // Never over a file that appeared meanwhile.
    std::fs::hard_link(&work, to).with_context(|| format!("write {}", to.display()))?;
    drop(guard);
    tx.rollback().await?;
    Ok(json!({
        "written": to.display().to_string(), "cutover_at": t0, "journal_rows": n, "journal": replayed, "not_carried_over": left,
        "start_the_previous_hub_not_before": crate::db::utc_stamp(((now as u64) + optermix_protocol::limits::AUTH_SKEW_MS) / 1000 + 1),
    }))
}
