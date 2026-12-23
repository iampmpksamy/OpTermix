//! Pairing windows and requests, and what an approval makes of them. SQLite `pairing_windows`, `pairing_requests`;
//! PostgreSQL `identity.pairing_windows`, `identity.pairing_requests`. Signatures, rate limits and what a person sees are in
//! `crate::pairing` and `crate::mobile`.
//!
//! The rules kept here, each in one transaction: a window pairs one device; five wrong codes close it; a request's nonce is
//! taken once; a key belongs to one device; a core belongs to the first live device that registered it.

use crate::db::{self, Audit};
use anyhow::Result;
use optermix_protocol::{ids, limits};
use rusqlite::{Connection, OptionalExtension, Row, Transaction, TransactionBehavior, params};
use serde_json::{Value, json};

/// The kind of a phone's, tablet's or watch's pairing request.
pub const MOBILE_KIND: &str = "mobile";

#[derive(Clone, Debug, PartialEq)]
pub struct WindowRow {
    pub id: String,
    pub code_hash: String,
    pub created: u64,
    pub expires: u64,
    pub failures: u32,
    pub closed: Option<u64>,
}

#[derive(Clone, Debug, PartialEq)]
pub struct RequestRow {
    pub id: String,
    pub window_id: String,
    pub pubkey: Vec<u8>,
    pub pubkey_fpr: String,
    pub name: String,
    /// `desktop`, `server` or [`MOBILE_KIND`].
    pub kind: String,
    pub os: String,
    pub arch: String,
    pub app_version: String,
    pub connector_version: String,
    pub key_store: String,
    /// Empty for a phone, like the core's name and version.
    pub core_id: String,
    pub core_name: String,
    pub core_version: String,
    pub source_ip: String,
    pub created: u64,
    pub expires: u64,
    pub state: String,
    pub deny_reason: Option<String>,
    /// The device an approval made: a desktop, or a phone when the kind says so.
    pub device_id: Option<String>,
    pub machine_id: Option<String>,
    /// A phone's `{form, os_version, model}` (JSON).
    pub mobile: Option<String>,
}

#[derive(Clone, Copy)]
pub struct NewWindow<'a> {
    pub id: &'a str,
    pub code_hash: &'a str,
    pub now: u64,
    pub expires: u64,
    pub session_id: &'a str,
}

/// A request whose signature was verified. Its row, still without a window's answer.
#[derive(Clone, Copy)]
pub struct NewRequest<'a> {
    pub row: &'a RequestRow,
    pub nonce: &'a str,
    /// SHA-256 of the code the device sent.
    pub code_hash: &'a str,
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Submitted {
    Stored,
    /// The window closed or expired meanwhile.
    NoWindow,
    WrongCode { closed: bool },
    Replay,
    KeyInUse,
}

/// The owner's yes to one request.
#[derive(Clone, Copy)]
pub struct Approval<'a> {
    pub request_id: &'a str,
    /// The name the owner gave, or the request's own.
    pub name: Option<&'a str>,
    pub session_id: &'a str,
    /// Phones and tablets are on.
    pub mobile_active: bool,
    /// Fresh ids for the device and, when its core is new here, its machine.
    pub device_id: &'a str,
    pub machine_id: &'a str,
    pub now: u64,
    pub ip: &'a str,
}

#[derive(Clone, Debug, PartialEq)]
pub enum Decision {
    NotFound,
    Expired,
    /// Decided before: its state.
    NotPending(String),
    /// Not a phone's request although it says so.
    Malformed,
    KeyInUse,
    /// The core belongs to another live device.
    IdentityConflict,
    Denied,
    /// `replaced`: the expired device that had this core.
    Approved { machine_id: Option<String>, replaced: Option<String> },
}

/// Why a pending request cannot be decided any more; `None` when it can.
fn undecidable(r: &RequestRow, now: u64) -> Option<Decision> {
    match r.state.as_str() {
        "pending" if r.expires > now => None,
        "pending" | "expired" => Some(Decision::Expired),
        s => Some(Decision::NotPending(s.to_owned())),
    }
}

/// What a phone said about itself, checked again: its form, system version and model.
fn phone_of(r: &RequestRow) -> Option<(String, String, String)> {
    let meta: Value = serde_json::from_str(r.mobile.as_deref()?).ok()?;
    let text = |k: &str| meta.get(k).and_then(Value::as_str).unwrap_or("").to_owned();
    let form = text("form");
    (matches!(form.as_str(), "phone" | "tablet" | "watch") && r.pubkey.len() == limits::MOBILE_PUBKEY_BYTES).then(|| (form, text("os_version"), text("model")))
}

fn requested_detail(r: &RequestRow) -> String {
    format!("{} {}{}", r.id, r.pubkey_fpr, if r.kind == MOBILE_KIND { " mobile" } else { "" })
}

fn window_from(r: &Row<'_>) -> rusqlite::Result<WindowRow> {
    Ok(WindowRow { id: r.get(0)?, code_hash: r.get(1)?, created: r.get::<_, i64>(2)? as u64, expires: r.get::<_, i64>(3)? as u64, failures: r.get::<_, i64>(4)? as u32, closed: r.get::<_, Option<i64>>(5)?.map(|v| v as u64) })
}

fn window(db: &Connection, sql_where: &str, p: impl rusqlite::Params) -> Result<Option<WindowRow>> {
    Ok(db.query_row(&format!("SELECT id, code_hash, created, expires, failures, closed FROM pairing_windows WHERE {sql_where}"), p, window_from).optional()?)
}

fn requests(db: &Connection, sql_where: &str, p: impl rusqlite::Params) -> Result<Vec<RequestRow>> {
    let mut q = db.prepare(&format!(
        "SELECT id, window_id, pubkey, pubkey_fpr, name, kind, os, arch, app_version, connector_version, key_store, core_id, core_name, core_version, source_ip, created, expires, state, deny_reason,
                COALESCE(device_id, mobile_device_id), machine_id, mobile FROM pairing_requests WHERE {sql_where}"
    ))?;
    let rows = q.query_map(p, |r| {
        Ok(RequestRow {
            id: r.get(0)?,
            window_id: r.get(1)?,
            pubkey: r.get(2)?,
            pubkey_fpr: r.get(3)?,
            name: r.get(4)?,
            kind: r.get(5)?,
            os: r.get(6)?,
            arch: r.get(7)?,
            app_version: r.get(8)?,
            connector_version: r.get(9)?,
            key_store: r.get(10)?,
            core_id: r.get(11)?,
            core_name: r.get(12)?,
            core_version: r.get(13)?,
            source_ip: r.get(14)?,
            created: r.get::<_, i64>(15)? as u64,
            expires: r.get::<_, i64>(16)? as u64,
            state: r.get(17)?,
            deny_reason: r.get(18)?,
            device_id: r.get(19)?,
            machine_id: r.get(20)?,
            mobile: r.get(21)?,
        })
    })?;
    Ok(rows.collect::<rusqlite::Result<_>>()?)
}

fn write(db: &mut Connection) -> Result<Transaction<'_>> {
    Ok(db.transaction_with_behavior(TransactionBehavior::Immediate)?)
}

fn event(db: &Connection, event: &str, detail: &str, actor: &str, machine_id: Option<&str>, ip: &str) -> Result<()> {
    db::audit(db, &Audit { event, detail, actor, machine_id, ip })
}

/// The open window: not closed and not expired.
pub fn current_window(db: &Connection, now: u64) -> Result<Option<WindowRow>> {
    window(db, "closed IS NULL AND expires > ?1 ORDER BY created DESC LIMIT 1", params![now as i64])
}

pub fn request(db: &Connection, id: &str) -> Result<Option<RequestRow>> {
    Ok(requests(db, "id = ?1", params![id])?.into_iter().next())
}

/// The open window, or the newest one that expired without being closed (its requests may outlive it), with its requests
/// that can still be decided. `true`: the window is open.
pub fn pending(db: &Connection, now: u64) -> Result<Option<(WindowRow, bool, Vec<RequestRow>)>> {
    let (w, open) = match current_window(db, now)? {
        Some(w) => (w, true),
        None => match window(db, "closed IS NULL ORDER BY created DESC LIMIT 1", [])? {
            Some(w) => (w, false),
            None => return Ok(None),
        },
    };
    let rows = requests(db, "window_id = ?1 AND state = 'pending' AND expires > ?2 ORDER BY created", params![w.id, now as i64])?;
    Ok(Some((w, open, rows)))
}

/// Closes every open window and denies its pending requests.
fn close_all(db: &Connection, now: u64) -> Result<usize> {
    db.execute("UPDATE pairing_requests SET state = 'denied', deny_reason = 'window_closed' WHERE state = 'pending' AND window_id IN (SELECT id FROM pairing_windows WHERE closed IS NULL)", [])?;
    Ok(db.execute("UPDATE pairing_windows SET closed = ?1 WHERE closed IS NULL", params![now as i64])?)
}

/// Opens a window; an older one ends.
pub fn open_window(db: &mut Connection, w: NewWindow<'_>, ip: &str) -> Result<()> {
    let tx = write(db)?;
    close_all(&tx, w.now)?;
    tx.execute(
        "INSERT INTO pairing_windows (id, code_hash, created, expires, failures, closed, opened_by_session) VALUES (?1, ?2, ?3, ?4, 0, NULL, ?5)",
        params![w.id, w.code_hash, w.now as i64, w.expires as i64, w.session_id],
    )?;
    event(&tx, "pairing_window_opened", w.id, "owner", None, ip)?;
    tx.commit()?;
    Ok(())
}

/// Ends the open window. `false`: there was none.
pub fn close_window(db: &mut Connection, why: &str, ip: &str, now: u64) -> Result<bool> {
    let tx = write(db)?;
    let n = close_all(&tx, now)?;
    if n > 0 {
        event(&tx, "pairing_window_closed", why, "owner", None, ip)?;
    }
    tx.commit()?;
    Ok(n > 0)
}

/// Whether a paired device has this key, or had it before its last rotation.
fn key_in_use(db: &Connection, key: &[u8]) -> Result<bool> {
    let n: i64 = db.query_row("SELECT (SELECT COUNT(*) FROM devices WHERE pubkey = ?1 OR prev_pubkey = ?1) + (SELECT COUNT(*) FROM mobile_devices WHERE pubkey = ?1)", params![key], |r| r.get(0))?;
    Ok(n > 0)
}

/// Takes a request into the window its row names, if the code is that window's.
pub fn submit(db: &mut Connection, n: NewRequest<'_>) -> Result<Submitted> {
    let (r, now) = (n.row, n.row.created);
    let tx = write(db)?;
    let Some(w) = window(&tx, "id = ?1 AND closed IS NULL AND expires > ?2", params![r.window_id, now as i64])? else { return Ok(Submitted::NoWindow) };
    if !crate::auth::same(n.code_hash, &w.code_hash) {
        let failures = w.failures + 1;
        tx.execute("UPDATE pairing_windows SET failures = ?1 WHERE id = ?2", params![failures as i64, w.id])?;
        event(&tx, "pairing_bad_code", &format!("{} failure {failures}", w.id), "system", None, &r.source_ip)?;
        let closed = failures >= limits::PAIRING_MAX_FAILURES;
        if closed {
            close_all(&tx, now)?;
            event(&tx, "pairing_window_closed", &format!("{} {failures} wrong codes", w.id), "system", None, &r.source_ip)?;
        }
        tx.commit()?;
        return Ok(Submitted::WrongCode { closed });
    }
    if tx.query_row("SELECT 1 FROM pairing_requests WHERE nonce = ?1", params![n.nonce], |_| Ok(())).optional()?.is_some() {
        event(&tx, "pairing_replay", &w.id, "system", None, &r.source_ip)?;
        tx.commit()?;
        return Ok(Submitted::Replay);
    }
    if key_in_use(&tx, &r.pubkey)? {
        return Ok(Submitted::KeyInUse);
    }
    tx.execute(
        "INSERT INTO pairing_requests (id, window_id, pubkey, pubkey_fpr, nonce, name, kind, os, arch, app_version, connector_version, key_store, core_id, core_name, core_version, source_ip, created, expires, state, mobile)
         VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11, ?12, ?13, ?14, ?15, ?16, ?17, ?18, 'pending', ?19)",
        params![
            r.id, r.window_id, r.pubkey, r.pubkey_fpr, n.nonce, r.name, r.kind, r.os, r.arch, r.app_version, r.connector_version, r.key_store, r.core_id, r.core_name, r.core_version, r.source_ip, r.created as i64,
            r.expires as i64, r.mobile
        ],
    )?;
    event(&tx, "pairing_requested", &requested_detail(r), "system", None, &r.source_ip)?;
    tx.commit()?;
    Ok(Submitted::Stored)
}

/// Marks requests nobody decided in time.
pub fn expire(db: &Connection, now: u64) -> Result<usize> {
    Ok(db.execute("UPDATE pairing_requests SET state = 'expired' WHERE state = 'pending' AND expires <= ?1", params![now as i64])?)
}

/// What a device's poll finds: the request as it was, and whether this poll is the one that collects the approval.
pub fn collect(db: &mut Connection, id: &str, now: u64) -> Result<Option<(RequestRow, bool)>> {
    let tx = write(db)?;
    expire(&tx, now)?;
    let Some(r) = request(&tx, id)? else { return Ok(None) };
    let first = tx.execute("UPDATE pairing_requests SET state = 'claimed' WHERE id = ?1 AND state = 'approved'", params![id])? == 1;
    tx.commit()?;
    Ok(Some((r, first)))
}

/// Records a poll that came a second time.
pub fn poll_replayed(db: &Connection, id: &str, ip: &str) -> Result<()> {
    event(db, "pairing_replay", &format!("{id} poll"), "system", None, ip)
}

fn set_state(db: &Connection, id: &str, state: &str, reason: Option<&str>) -> Result<()> {
    db.execute("UPDATE pairing_requests SET state = ?1, deny_reason = ?2 WHERE id = ?3", params![state, reason, id])?;
    Ok(())
}

/// The owner's no.
pub fn deny(db: &mut Connection, id: &str, ip: &str, now: u64) -> Result<Decision> {
    let tx = write(db)?;
    let Some(r) = request(&tx, id)? else { return Ok(Decision::NotFound) };
    if let Some(d) = undecidable(&r, now) {
        if d == Decision::Expired {
            set_state(&tx, id, "expired", None)?;
            tx.commit()?;
        }
        return Ok(d);
    }
    set_state(&tx, id, "denied", Some("owner"))?;
    event(&tx, "pairing_denied", &format!("{id} owner"), "owner", None, ip)?;
    tx.commit()?;
    Ok(Decision::Denied)
}

/// The machine a core is bound to: the one that has it now, else the one its history names. Its id, route and device.
fn machine_for_core(db: &Connection, core_id: &str) -> Result<Option<(String, String, Option<String>)>> {
    let row = |r: &Row<'_>| Ok((r.get(0)?, r.get(1)?, r.get(2)?));
    let now = db.query_row("SELECT id, route, owner_device FROM machines WHERE core_id = ?1 AND deleted IS NULL", params![core_id], row).optional()?;
    if now.is_some() {
        return Ok(now);
    }
    Ok(db.query_row("SELECT m.id, m.route, m.owner_device FROM machine_cores c JOIN machines m ON m.id = c.machine_id WHERE c.core_id = ?1 AND m.deleted IS NULL", params![core_id], row).optional()?)
}

/// The owner's yes: makes the device, makes or links its machine, and ends the window. A refusal that is final for the
/// request is stored with its reason.
pub fn approve(db: &mut Connection, a: Approval<'_>) -> Result<Decision> {
    let now = a.now as i64;
    let tx = write(db)?;
    let Some(r) = request(&tx, a.request_id)? else { return Ok(Decision::NotFound) };
    if let Some(d) = undecidable(&r, a.now) {
        if d == Decision::Expired {
            set_state(&tx, &r.id, "expired", None)?;
            tx.commit()?;
        }
        return Ok(d);
    }
    let Some(w) = window(&tx, "id = ?1", params![r.window_id])? else { return Ok(Decision::NotFound) };
    if w.closed.is_some() {
        return Ok(Decision::NotPending("window_closed".into()));
    }
    let name = a.name.unwrap_or(&r.name);
    let expires = (a.now + limits::CREDENTIAL_LIFETIME_MS) as i64;
    let phone = r.kind == MOBILE_KIND;
    if phone && !a.mobile_active {
        // Phones were turned off after the request arrived: nothing is made.
        return Ok(Decision::NotFound);
    }
    let (mut replaced, mut linked) = (None, None);
    if !phone && let Some((mid, route, owner)) = machine_for_core(&tx, &r.core_id)? {
        // A core belongs to the first live device that registered it (TM-08). A device whose credential expired never
        // connects again, so its computer may pair again: the old device is revoked here and can never come back.
        let owner = owner.map(|dv| crate::store::devices::get(&tx, &dv)).transpose()?.flatten();
        let live = owner.as_ref().is_some_and(|d| d.revoked.is_none() && a.now < d.expires);
        if live || route != "connector" {
            set_state(&tx, &r.id, "denied", Some("identity_conflict"))?;
            event(&tx, "pairing_denied", &format!("{} identity_conflict", r.id), "owner", Some(&mid), a.ip)?;
            tx.commit()?;
            return Ok(Decision::IdentityConflict);
        }
        replaced = owner.filter(|d| d.revoked.is_none()).map(|d| d.id);
        linked = Some(mid);
    }
    if key_in_use(&tx, &r.pubkey)? {
        set_state(&tx, &r.id, "denied", Some("key_in_use"))?;
        tx.commit()?;
        return Ok(Decision::KeyInUse);
    }
    let mut machine_id = None;
    if phone {
        let Some((form, os_version, model)) = phone_of(&r) else { return Ok(Decision::Malformed) };
        tx.execute(
            "INSERT INTO mobile_devices (id, form, name, os, os_version, model, app_version, alg, pubkey, pubkey_fpr, key_store, scopes, created, approved, approved_by_session, expires, last_ip, rev)
             VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, 'p256', ?8, ?9, ?10, ?11, ?12, ?12, ?13, ?14, ?15, 1)",
            params![a.device_id, form, name, r.os, os_version, model, r.app_version, r.pubkey, r.pubkey_fpr, r.key_store, json!([optermix_protocol::wire_mobile::SCOPE]).to_string(), now, a.session_id, expires, r.source_ip],
        )?;
        tx.execute("UPDATE pairing_requests SET state = 'approved', mobile_device_id = ?1 WHERE id = ?2", params![a.device_id, r.id])?;
    } else {
        if let Some(old) = &replaced {
            tx.execute("UPDATE devices SET revoked = ?1, revoked_reason = 'replaced', rev = rev + 1 WHERE id = ?2 AND revoked IS NULL", params![now, old])?;
            event(&tx, "device_revoked", &format!("{old} replaced (expired; {} pairs again)", r.id), "owner", linked.as_deref(), a.ip)?;
        }
        tx.execute(
            "INSERT INTO devices (id, kind, name, os, arch, app_version, connector_version, pubkey, pubkey_fpr, key_store, scopes, capabilities, created, approved, approved_by_session, expires, last_ip, rev)
             VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, '[\"connector\"]', '{}', ?11, ?11, ?12, ?13, ?14, 1)",
            params![a.device_id, r.kind, name, r.os, r.arch, r.app_version, r.connector_version, r.pubkey, r.pubkey_fpr, r.key_store, now, a.session_id, expires, r.source_ip],
        )?;
        let mid = match linked {
            Some(mid) => {
                tx.execute(
                    "UPDATE machines SET owner_device = ?1, route = 'connector', role = ?2, core_id = ?3, core_name = ?4, core_version = ?5, os = ?6, arch = ?7, app_version = ?8,
                            state = 'offline', state_since = ?9, identity_note = NULL, reviewed = 0, rev = rev + 1 WHERE id = ?10",
                    params![a.device_id, r.kind, r.core_id, r.core_name, r.core_version, r.os, r.arch, r.app_version, now, mid],
                )?;
                mid
            }
            None => {
                tx.execute(
                    "INSERT INTO machines (id, display_name, role, route, owner_device, core_id, core_name, core_version, os, arch, app_version, state, state_since, reviewed, created, rev)
                     VALUES (?1, ?2, ?3, 'connector', ?4, ?5, ?6, ?7, ?8, ?9, ?10, 'offline', ?11, 0, ?11, 1)",
                    params![a.machine_id, name, r.kind, a.device_id, r.core_id, r.core_name, r.core_version, r.os, r.arch, r.app_version, now],
                )?;
                a.machine_id.to_owned()
            }
        };
        tx.execute(
            "INSERT INTO machine_cores (core_id, machine_id, first_seen, last_seen, retired) VALUES (?1, ?2, ?3, ?3, NULL)
             ON CONFLICT(core_id) DO UPDATE SET machine_id = excluded.machine_id, last_seen = excluded.last_seen, retired = NULL",
            params![r.core_id, mid, now],
        )?;
        tx.execute("UPDATE pairing_requests SET state = 'approved', device_id = ?1, machine_id = ?2 WHERE id = ?3", params![a.device_id, mid, r.id])?;
        machine_id = Some(mid);
    }
    // One device per window: it closes and its other requests are denied.
    tx.execute("UPDATE pairing_requests SET state = 'denied', deny_reason = 'window_closed' WHERE window_id = ?1 AND state = 'pending'", params![w.id])?;
    tx.execute("UPDATE pairing_windows SET closed = ?1 WHERE id = ?2", params![now, w.id])?;
    event(&tx, "pairing_approved", &format!("{} {}{}", r.id, a.device_id, if phone { " mobile" } else { "" }), "owner", machine_id.as_deref(), a.ip)?;
    tx.commit()?;
    Ok(Decision::Approved { machine_id, replaced })
}

/// The same operations on PostgreSQL. A request comes from a device nobody knows yet: it is kept for the person whose Hub this
/// is, the scope's.
#[allow(dead_code)] // until the cutover (S4c)
pub mod pg {
    use super::*;
    use crate::store::audit::pg::{Event, write as audit};
    use crate::store::pg::{Pg, Scope};
    use crate::to_postgres::uuid_of;
    use anyhow::Context;
    use optermix_protocol::ids::IdKind;
    use sqlx::postgres::{PgConnection, PgRow};
    use sqlx::{AssertSqlSafe, Row as _};

    async fn event(c: &mut PgConnection, event: &str, detail: &str, actor: &str, machine_id: Option<&str>, ip: &str) -> Result<()> {
        audit(c, Event { event, actor, machine_id, ip, detail: json!({"text": detail}) }).await
    }

    fn n(r: &PgRow, i: usize) -> Result<u64> {
        Ok(r.try_get::<i64, _>(i)?.max(0) as u64)
    }

    async fn window(c: &mut PgConnection, sql_where: &str, id: Option<&str>, now: u64) -> Result<Option<WindowRow>> {
        let sql = format!(
            "SELECT optermix.uuid_to_wire(id, 'pw_', legacy_id), code_hash, (extract(epoch FROM created_at) * 1000)::bigint, (extract(epoch FROM expires_at) * 1000)::bigint, failures, (extract(epoch FROM closed_at) * 1000)::bigint
               FROM identity.pairing_windows WHERE ($1::uuid IS NULL OR id = $1::uuid) AND ($2::bigint IS NOT NULL) AND {sql_where}"
        );
        let r = sqlx::query(AssertSqlSafe(sql)).bind(id).bind(now as i64).fetch_optional(c).await?;
        r.map(|r| Ok(WindowRow { id: r.try_get(0)?, code_hash: r.try_get(1)?, created: n(&r, 2)?, expires: n(&r, 3)?, failures: r.try_get::<i32, _>(4)? as u32, closed: r.try_get::<Option<i64>, _>(5)?.map(|v| v as u64) })).transpose()
    }

    const OPEN: &str = "closed_at IS NULL AND expires_at > to_timestamp($2 / 1000.0) ORDER BY created_at DESC LIMIT 1";

    const REQUEST: &str = "SELECT optermix.uuid_to_wire(r.id, 'pr_', r.legacy_id), optermix.uuid_to_wire(w.id, 'pw_', w.legacy_id), r.public_key, r.public_key_fpr, r.name, r.kind, r.os, r.arch, r.app_version, r.connector_version,
        r.key_store, r.core_id, r.core_name, r.core_version, coalesce(host(r.source_ip), ''), (extract(epoch FROM r.created_at) * 1000)::bigint, (extract(epoch FROM r.expires_at) * 1000)::bigint, r.state, r.deny_reason,
        (SELECT optermix.uuid_to_wire(d.id, 'dv_', d.legacy_id) FROM identity.devices d WHERE d.id = r.device_id), (SELECT optermix.uuid_to_wire(m.id, 'mc_', m.legacy_id) FROM infrastructure.machines m WHERE m.id = r.machine_id),
        r.mobile::text FROM identity.pairing_requests r JOIN identity.pairing_windows w ON w.id = r.window_id WHERE";

    fn request_from(r: &PgRow) -> Result<RequestRow> {
        Ok(RequestRow {
            id: r.try_get(0)?,
            window_id: r.try_get(1)?,
            pubkey: r.try_get(2)?,
            pubkey_fpr: r.try_get(3)?,
            name: r.try_get(4)?,
            kind: r.try_get(5)?,
            os: r.try_get(6)?,
            arch: r.try_get(7)?,
            app_version: r.try_get(8)?,
            connector_version: r.try_get(9)?,
            key_store: r.try_get(10)?,
            core_id: r.try_get(11)?,
            core_name: r.try_get(12)?,
            core_version: r.try_get(13)?,
            source_ip: r.try_get(14)?,
            created: n(r, 15)?,
            expires: n(r, 16)?,
            state: r.try_get(17)?,
            deny_reason: r.try_get(18)?,
            device_id: r.try_get(19)?,
            machine_id: r.try_get(20)?,
            mobile: r.try_get(21)?,
        })
    }

    async fn one(c: &mut PgConnection, uuid: &str) -> Result<Option<RequestRow>> {
        // the row is held, so that two answers to one request come one after the other
        sqlx::query(AssertSqlSafe(format!("{REQUEST} r.id = $1::uuid FOR UPDATE OF r"))).bind(uuid).fetch_optional(c).await?.as_ref().map(request_from).transpose()
    }

    fn uuid(kind: IdKind, id: &str) -> Result<String> {
        uuid_of(kind, id).context("not an id")
    }

    pub fn current_window(pg: &Pg, scope: &Scope, now: u64) -> Result<Option<WindowRow>> {
        pg.tx(scope, move |c| Box::pin(async move { window(c, OPEN, None, now).await }))
    }

    pub fn request(pg: &Pg, scope: &Scope, id: &str) -> Result<Option<RequestRow>> {
        let Some(u) = uuid_of(IdKind::PairingRequest, id) else { return Ok(None) };
        pg.tx(scope, move |c| Box::pin(async move { one(c, &u).await }))
    }

    pub fn pending(pg: &Pg, scope: &Scope, now: u64) -> Result<Option<(WindowRow, bool, Vec<RequestRow>)>> {
        pg.tx(scope, move |c| {
            Box::pin(async move {
                let (w, open) = match window(c, OPEN, None, now).await? {
                    Some(w) => (w, true),
                    None => match window(c, "closed_at IS NULL ORDER BY created_at DESC LIMIT 1", None, now).await? {
                        Some(w) => (w, false),
                        None => return Ok(None),
                    },
                };
                let rows = sqlx::query(AssertSqlSafe(format!("{REQUEST} r.window_id = $1::uuid AND r.state = 'pending' AND r.expires_at > to_timestamp($2 / 1000.0) ORDER BY r.created_at, r.id")))
                    .bind(uuid(IdKind::PairingWindow, &w.id)?)
                    .bind(now as i64)
                    .fetch_all(c)
                    .await?;
                Ok(Some((w, open, rows.iter().map(request_from).collect::<Result<_>>()?)))
            })
        })
    }

    async fn close_all(c: &mut PgConnection, now: u64) -> Result<u64> {
        sqlx::query("UPDATE identity.pairing_requests SET state = 'denied', deny_reason = 'window_closed' WHERE state = 'pending' AND window_id IN (SELECT id FROM identity.pairing_windows WHERE closed_at IS NULL)").execute(&mut *c).await?;
        Ok(sqlx::query("UPDATE identity.pairing_windows SET closed_at = to_timestamp($1 / 1000.0) WHERE closed_at IS NULL").bind(now as i64).execute(c).await?.rows_affected())
    }

    pub fn open_window(pg: &Pg, scope: &Scope, w: NewWindow<'_>, ip: &str) -> Result<()> {
        let (u, id, hash, session, ip) = (uuid(IdKind::PairingWindow, w.id)?, w.id.to_owned(), w.code_hash.to_owned(), w.session_id.to_owned(), ip.to_owned());
        let (now, expires) = (w.now, w.expires as i64);
        pg.tx(scope, move |c| {
            Box::pin(async move {
                close_all(c, now).await?;
                sqlx::query("INSERT INTO identity.pairing_windows (id, opened_by_user_id, opened_by_session_hash, code_hash, created_at, expires_at) VALUES ($1::uuid, optermix.setting_user(), $2, $3, to_timestamp($4 / 1000.0), to_timestamp($5 / 1000.0))")
                    .bind(u)
                    .bind(session)
                    .bind(hash)
                    .bind(now as i64)
                    .bind(expires)
                    .execute(&mut *c)
                    .await?;
                event(c, "pairing_window_opened", &id, "owner", None, &ip).await
            })
        })
    }

    pub fn close_window(pg: &Pg, scope: &Scope, why: &str, ip: &str, now: u64) -> Result<bool> {
        let (why, ip) = (why.to_owned(), ip.to_owned());
        pg.tx(scope, move |c| {
            Box::pin(async move {
                let n = close_all(c, now).await?;
                if n > 0 {
                    event(c, "pairing_window_closed", &why, "owner", None, &ip).await?;
                }
                Ok(n > 0)
            })
        })
    }

    async fn key_in_use(c: &mut PgConnection, key: &[u8]) -> Result<bool> {
        Ok(sqlx::query("SELECT 1 FROM identity.devices WHERE public_key = $1 OR prev_public_key = $1 LIMIT 1").bind(key).fetch_optional(c).await?.is_some())
    }

    pub fn submit(pg: &Pg, scope: &Scope, q: NewRequest<'_>) -> Result<Submitted> {
        let (r, nonce, code) = (q.row.clone(), q.nonce.to_owned(), q.code_hash.to_owned());
        let (wu, ru) = (uuid(IdKind::PairingWindow, &r.window_id)?, uuid(IdKind::PairingRequest, &r.id)?);
        pg.tx(scope, move |c| {
            Box::pin(async move {
                let now = r.created;
                let Some(w) = window(c, "closed_at IS NULL AND expires_at > to_timestamp($2 / 1000.0) FOR UPDATE", Some(&wu), now).await? else { return Ok(Submitted::NoWindow) };
                if !crate::auth::same(&code, &w.code_hash) {
                    let failures = w.failures + 1;
                    sqlx::query("UPDATE identity.pairing_windows SET failures = $2 WHERE id = $1::uuid").bind(&wu).bind(failures as i32).execute(&mut *c).await?;
                    event(c, "pairing_bad_code", &format!("{} failure {failures}", w.id), "system", None, &r.source_ip).await?;
                    let closed = failures >= limits::PAIRING_MAX_FAILURES;
                    if closed {
                        close_all(c, now).await?;
                        event(c, "pairing_window_closed", &format!("{} {failures} wrong codes", w.id), "system", None, &r.source_ip).await?;
                    }
                    return Ok(Submitted::WrongCode { closed });
                }
                if sqlx::query("SELECT 1 FROM identity.pairing_requests WHERE nonce = $1").bind(&nonce).fetch_optional(&mut *c).await?.is_some() {
                    event(c, "pairing_replay", &w.id, "system", None, &r.source_ip).await?;
                    return Ok(Submitted::Replay);
                }
                if key_in_use(c, &r.pubkey).await? {
                    return Ok(Submitted::KeyInUse);
                }
                sqlx::query(
                    "INSERT INTO identity.pairing_requests (id, window_id, public_key, public_key_fpr, nonce, name, kind, os, arch, app_version, connector_version, key_store, core_id, core_name, core_version, source_ip,
                                                            created_at, expires_at, state, mobile)
                     VALUES ($1::uuid, $2::uuid, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16::inet, to_timestamp($17 / 1000.0), to_timestamp($18 / 1000.0), 'pending', $19::jsonb)",
                )
                .bind(&ru)
                .bind(&wu)
                .bind(&r.pubkey)
                .bind(&r.pubkey_fpr)
                .bind(&nonce)
                .bind(&r.name)
                .bind(&r.kind)
                .bind(&r.os)
                .bind(&r.arch)
                .bind(&r.app_version)
                .bind(&r.connector_version)
                .bind(&r.key_store)
                .bind(&r.core_id)
                .bind(&r.core_name)
                .bind(&r.core_version)
                .bind(r.source_ip.parse::<std::net::IpAddr>().ok().map(|i| i.to_string()))
                .bind(r.created as i64)
                .bind(r.expires as i64)
                .bind(&r.mobile)
                .execute(&mut *c)
                .await?;
                event(c, "pairing_requested", &requested_detail(&r), "system", None, &r.source_ip).await?;
                Ok(Submitted::Stored)
            })
        })
    }

    async fn expire_in(c: &mut PgConnection, now: u64) -> Result<usize> {
        Ok(sqlx::query("UPDATE identity.pairing_requests SET state = 'expired' WHERE state = 'pending' AND expires_at <= to_timestamp($1 / 1000.0)").bind(now as i64).execute(c).await?.rows_affected() as usize)
    }

    pub fn expire(pg: &Pg, scope: &Scope, now: u64) -> Result<usize> {
        pg.tx(scope, move |c| Box::pin(async move { expire_in(c, now).await }))
    }

    pub fn collect(pg: &Pg, scope: &Scope, id: &str, now: u64) -> Result<Option<(RequestRow, bool)>> {
        let Some(u) = uuid_of(IdKind::PairingRequest, id) else { return Ok(None) };
        pg.tx(scope, move |c| {
            Box::pin(async move {
                expire_in(c, now).await?;
                let Some(r) = one(c, &u).await? else { return Ok(None) };
                let first = sqlx::query("UPDATE identity.pairing_requests SET state = 'claimed' WHERE id = $1::uuid AND state = 'approved'").bind(&u).execute(c).await?.rows_affected() == 1;
                Ok(Some((r, first)))
            })
        })
    }

    pub fn poll_replayed(pg: &Pg, scope: &Scope, id: &str, ip: &str) -> Result<()> {
        let (detail, ip) = (format!("{id} poll"), ip.to_owned());
        pg.tx(scope, move |c| Box::pin(async move { event(c, "pairing_replay", &detail, "system", None, &ip).await }))
    }

    async fn set_state(c: &mut PgConnection, uuid: &str, state: &str, reason: Option<&str>) -> Result<()> {
        sqlx::query("UPDATE identity.pairing_requests SET state = $2, deny_reason = $3 WHERE id = $1::uuid").bind(uuid).bind(state).bind(reason).execute(c).await?;
        Ok(())
    }

    pub fn deny(pg: &Pg, scope: &Scope, id: &str, ip: &str, now: u64) -> Result<Decision> {
        let Some(u) = uuid_of(IdKind::PairingRequest, id) else { return Ok(Decision::NotFound) };
        let (id, ip) = (id.to_owned(), ip.to_owned());
        pg.tx(scope, move |c| {
            Box::pin(async move {
                let Some(r) = one(c, &u).await? else { return Ok(Decision::NotFound) };
                if let Some(d) = undecidable(&r, now) {
                    if d == Decision::Expired {
                        set_state(c, &u, "expired", None).await?;
                    }
                    return Ok(d);
                }
                set_state(c, &u, "denied", Some("owner")).await?;
                event(c, "pairing_denied", &format!("{id} owner"), "owner", None, &ip).await?;
                Ok(Decision::Denied)
            })
        })
    }

    /// What the import gives every machine (MIGRATION-PLAN.md section 3.1): how it is reached, and that its owner may use it.
    async fn link_and_grant(c: &mut PgConnection, machine: &str, device: &str) -> Result<()> {
        sqlx::query("UPDATE infrastructure.machine_links SET revoked_at = clock_timestamp() WHERE machine_id = $1::uuid AND revoked_at IS NULL").bind(machine).execute(&mut *c).await?;
        sqlx::query("INSERT INTO infrastructure.machine_links (id, organization_id, machine_id, link_kind, device_id, created_at) VALUES (uuidv7(), optermix.setting_org(), $1::uuid, 'connector', $2::uuid, clock_timestamp())").bind(machine).bind(device).execute(&mut *c).await?;
        grant_owner(c, machine, "pairing").await
    }

    /// Gives the scope's person the use of a machine, if they do not have it.
    pub async fn grant_owner(c: &mut PgConnection, machine: &str, reason: &str) -> Result<()> {
        sqlx::query(
            "INSERT INTO infrastructure.machine_grants (id, organization_id, machine_id, grantee_user_id, capabilities, issued_by, issued_at, reason)
             SELECT uuidv7(), optermix.setting_org(), $1::uuid, optermix.setting_user(), ARRAY['view','arrange','control','start','end','files','files_write','git','commit','agent_answer'], optermix.setting_user(), clock_timestamp(), $2
              WHERE NOT EXISTS (SELECT 1 FROM infrastructure.machine_grants g WHERE g.machine_id = $1::uuid AND g.grantee_user_id = optermix.setting_user() AND g.revoked_at IS NULL)",
        )
        .bind(machine)
        .bind(reason)
        .execute(c)
        .await?;
        Ok(())
    }

    pub fn approve(pg: &Pg, scope: &Scope, a: Approval<'_>) -> Result<Decision> {
        let Some(u) = uuid_of(IdKind::PairingRequest, a.request_id) else { return Ok(Decision::NotFound) };
        let (du, new_machine) = (uuid(IdKind::Device, a.device_id)?, uuid(IdKind::Machine, a.machine_id)?);
        let (name, session, device_id, ip) = (a.name.map(str::to_owned), a.session_id.to_owned(), a.device_id.to_owned(), a.ip.to_owned());
        let (now, expires, mobile_active) = (a.now, (a.now + limits::CREDENTIAL_LIFETIME_MS) as i64, a.mobile_active);
        let done = pg.tx(scope, move |c| {
            Box::pin(async move {
                let Some(r) = one(c, &u).await? else { return Ok(Decision::NotFound) };
                if let Some(d) = undecidable(&r, now) {
                    if d == Decision::Expired {
                        set_state(c, &u, "expired", None).await?;
                    }
                    return Ok(d);
                }
                let wu = uuid(IdKind::PairingWindow, &r.window_id)?;
                let Some(w) = window(c, "true FOR UPDATE", Some(&wu), now).await? else { return Ok(Decision::NotFound) };
                if w.closed.is_some() {
                    return Ok(Decision::NotPending("window_closed".into()));
                }
                let phone = r.kind == MOBILE_KIND;
                if phone && !mobile_active {
                    return Ok(Decision::NotFound);
                }
                // (uuid, wire id) of the machine this core is bound to, and of the expired device it replaces
                let (mut linked, mut replaced): (Option<(String, String)>, Option<(String, String)>) = (None, None);
                if !phone {
                    let row = sqlx::query(
                        "SELECT m.id::text, optermix.uuid_to_wire(m.id, 'mc_', m.legacy_id), m.route, d.id::text, optermix.uuid_to_wire(d.id, 'dv_', d.legacy_id), d.revoked_at IS NULL, d.expires_at > to_timestamp($2 / 1000.0), m.owner_device_id IS NOT NULL
                           FROM infrastructure.machines m LEFT JOIN identity.devices d ON d.id = m.owner_device_id
                          WHERE m.deleted_at IS NULL AND (m.core_id = $1 OR m.id = (SELECT k.machine_id FROM infrastructure.machine_cores k WHERE k.core_id = $1))
                          ORDER BY (m.core_id IS NOT DISTINCT FROM $1) DESC LIMIT 1 FOR UPDATE OF m",
                    )
                    .bind(&r.core_id)
                    .bind(now as i64)
                    .fetch_optional(&mut *c)
                    .await?;
                    if let Some(row) = row {
                        let (mu, mid, route): (String, String, String) = (row.try_get(0)?, row.try_get(1)?, row.try_get(2)?);
                        let device: Option<String> = row.try_get(3)?;
                        let unrevoked = row.try_get::<Option<bool>, _>(5)?.unwrap_or(false);
                        let live = unrevoked && row.try_get::<Option<bool>, _>(6)?.unwrap_or(false);
                        // a device this person cannot see belongs to someone else, and counts as live
                        let hidden = device.is_none() && row.try_get::<bool, _>(7)?;
                        if live || hidden || route != "connector" {
                            set_state(c, &u, "denied", Some("identity_conflict")).await?;
                            event(c, "pairing_denied", &format!("{} identity_conflict", r.id), "owner", Some(&mid), &ip).await?;
                            return Ok(Decision::IdentityConflict);
                        }
                        if let (Some(d), true) = (device, unrevoked) {
                            replaced = Some((d, row.try_get(4)?));
                        }
                        linked = Some((mu, mid));
                    }
                }
                if key_in_use(c, &r.pubkey).await? {
                    set_state(c, &u, "denied", Some("key_in_use")).await?;
                    return Ok(Decision::KeyInUse);
                }
                let meta = if phone {
                    let Some(m) = phone_of(&r) else { return Ok(Decision::Malformed) };
                    Some(m)
                } else {
                    None
                };
                if let Some((old, wire)) = &replaced {
                    let n = sqlx::query("UPDATE identity.devices SET revoked_at = to_timestamp($2 / 1000.0), revoked_reason = 'replaced', rev = rev + 1 WHERE id = $1::uuid AND revoked_at IS NULL").bind(old).bind(now as i64).execute(&mut *c).await?;
                    anyhow::ensure!(n.rows_affected() == 1, "the replaced device was not revoked");
                    event(c, "device_revoked", &format!("{wire} replaced (expired; {} pairs again)", r.id), "owner", linked.as_ref().map(|l| l.1.as_str()), &ip).await?;
                }
                let name = name.unwrap_or_else(|| r.name.clone());
                let (form, os_version, model) = meta.map_or((None, None, None), |(f, o, m)| (Some(f), Some(o), Some(m)));
                sqlx::query(
                    "INSERT INTO identity.devices (id, user_id, kind, form, capability_class, name, os, os_version, model, arch, app_version, connector_version, key_alg, public_key, public_key_fpr, key_store, scopes, created_at,
                                                   approved_at, approved_by_user_id, approved_by_session_hash, expires_at, last_ip)
                     VALUES ($1::uuid, optermix.setting_user(), $2, $3, $4, $5, $6, $7, $8, nullif($9, ''), $10, nullif($11, ''), $12, $13, $14, $15, ARRAY[$16], to_timestamp($17 / 1000.0),
                             to_timestamp($17 / 1000.0), optermix.setting_user(), $18, to_timestamp($19 / 1000.0), $20::inet)",
                )
                .bind(&du)
                .bind(&r.kind)
                .bind(&form)
                .bind(match form.as_deref() {
                    None => "full",
                    Some("watch") => "glance",
                    Some(_) => "handheld",
                })
                .bind(&name)
                .bind(&r.os)
                .bind(&os_version)
                .bind(&model)
                .bind(&r.arch)
                .bind(&r.app_version)
                .bind(&r.connector_version)
                .bind(if phone { "p256" } else { "ed25519" })
                .bind(&r.pubkey)
                .bind(&r.pubkey_fpr)
                .bind(&r.key_store)
                .bind(if phone { optermix_protocol::wire_mobile::SCOPE } else { "connector" })
                .bind(now as i64)
                .bind(&session)
                .bind(expires)
                .bind(r.source_ip.parse::<std::net::IpAddr>().ok().map(|i| i.to_string()))
                .execute(&mut *c)
                .await?;
                let mut machine: Option<(String, String)> = None;
                if !phone {
                    let (mu, mid) = match linked {
                        Some(l) => l,
                        None => (new_machine.clone(), {
                            // the wire id of the id this approval brought
                            let raw: [u8; 16] = hex::decode(new_machine.replace('-', ""))?.try_into().map_err(|_| anyhow::anyhow!("not a uuid"))?;
                            ids::encode_id(IdKind::Machine, raw)
                        }),
                    };
                    sqlx::query(
                        "INSERT INTO infrastructure.machines AS m (id, organization_id, owner_user_id, owner_device_id, display_name, role, route, core_id, core_name, core_version, os, arch, app_version, state, state_since, reviewed, created_at)
                         VALUES ($1::uuid, optermix.setting_org(), optermix.setting_user(), $2::uuid, $3, $4, 'connector', $5, $6, $7, $8, $9, $10, 'offline', to_timestamp($11 / 1000.0), false, to_timestamp($11 / 1000.0))
                         ON CONFLICT (id) DO UPDATE SET owner_user_id = excluded.owner_user_id, owner_device_id = excluded.owner_device_id, route = excluded.route, role = excluded.role, core_id = excluded.core_id,
                           core_name = excluded.core_name, core_version = excluded.core_version, os = excluded.os, arch = excluded.arch, app_version = excluded.app_version, state = excluded.state,
                           state_since = excluded.state_since, identity_note = NULL, reviewed = false, rev = m.rev + 1",
                    )
                    .bind(&mu)
                    .bind(&du)
                    .bind(&name)
                    .bind(&r.kind)
                    .bind(&r.core_id)
                    .bind(&r.core_name)
                    .bind(&r.core_version)
                    .bind(&r.os)
                    .bind(&r.arch)
                    .bind(&r.app_version)
                    .bind(now as i64)
                    .execute(&mut *c)
                    .await?;
                    sqlx::query(
                        "INSERT INTO infrastructure.machine_cores (core_id, organization_id, machine_id, first_seen_at, last_seen_at) VALUES ($1, optermix.setting_org(), $2::uuid, to_timestamp($3 / 1000.0), to_timestamp($3 / 1000.0))
                         ON CONFLICT (core_id) DO UPDATE SET machine_id = excluded.machine_id, last_seen_at = excluded.last_seen_at, retired_at = NULL",
                    )
                    .bind(&r.core_id)
                    .bind(&mu)
                    .bind(now as i64)
                    .execute(&mut *c)
                    .await?;
                    link_and_grant(c, &mu, &du).await?;
                    machine = Some((mu, mid));
                }
                sqlx::query("UPDATE identity.pairing_requests SET state = 'approved', device_id = $2::uuid, machine_id = $3::uuid WHERE id = $1::uuid").bind(&u).bind(&du).bind(machine.as_ref().map(|m| &m.0)).execute(&mut *c).await?;
                sqlx::query("UPDATE identity.pairing_requests SET state = 'denied', deny_reason = 'window_closed' WHERE window_id = $1::uuid AND state = 'pending'").bind(&wu).execute(&mut *c).await?;
                sqlx::query("UPDATE identity.pairing_windows SET closed_at = to_timestamp($2 / 1000.0) WHERE id = $1::uuid").bind(&wu).bind(now as i64).execute(&mut *c).await?;
                let machine_id = machine.map(|m| m.1);
                event(c, "pairing_approved", &format!("{} {device_id}{}", r.id, if phone { " mobile" } else { "" }), "owner", machine_id.as_deref(), &ip).await?;
                Ok(Decision::Approved { machine_id, replaced: replaced.map(|r| r.1) })
            })
        });
        // The key or the core belongs to someone this person cannot see; only the unique keys can tell. Nothing was stored.
        match done {
            Err(e) => match e.downcast_ref::<sqlx::Error>().and_then(|e| e.as_database_error()).filter(|d| d.is_unique_violation()).and_then(|d| d.constraint()) {
                Some("devices_public_key_key") => Ok(Decision::KeyInUse),
                Some("machines_core" | "machine_cores_pkey") => Ok(Decision::IdentityConflict),
                _ => Err(e),
            },
            ok => ok,
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::store::audit;
    use crate::store::pg::{Pg, Scope};
    use crate::store::{devices, phones};
    use optermix_protocol::ids::{IdKind, encode_id, fingerprint};

    enum Any {
        Lite(Connection),
        Pg(Pg, Scope),
    }

    macro_rules! on {
        ($db:expr, $f:ident $(, $a:expr)*) => {
            match $db {
                Any::Lite(db) => $f(db $(, $a)*),
                Any::Pg(p, s) => pg::$f(p, s $(, $a)*),
            }
            .unwrap()
        };
    }

    const T: u64 = 1_950_000_000_123;
    const MIN: u64 = 60_000;
    const IP: &str = "192.0.2.20";

    fn id(k: IdKind, n: u8) -> String {
        encode_id(k, [n; 16])
    }

    fn ask(n: u8, w: &str, key: u8, core: &str, at: u64) -> RequestRow {
        RequestRow {
            id: id(IdKind::PairingRequest, n), window_id: w.into(), pubkey: vec![key; 32], pubkey_fpr: fingerprint(&[key; 32]), name: "PC ✓".into(), kind: "desktop".into(), os: "linux".into(), arch: "x86_64".into(),
            app_version: "0.15.0".into(), connector_version: "0.15.0".into(), key_store: "file".into(), core_id: core.into(), core_name: "core".into(), core_version: "0.1.22".into(), source_ip: IP.into(), created: at,
            expires: at + 10 * MIN, state: "pending".into(), deny_reason: None, device_id: None, machine_id: None, mobile: None,
        }
    }

    fn phone(n: u8, w: &str, key: u8, at: u64) -> RequestRow {
        RequestRow {
            pubkey: vec![key; 65], kind: MOBILE_KIND.into(), name: "Phone".into(), os: "android".into(), arch: String::new(), connector_version: String::new(), key_store: "strongbox".into(), core_id: String::new(),
            core_name: String::new(), core_version: String::new(), mobile: Some(r#"{"form": "phone", "model": "M2", "os_version": "16"}"#.into()), ..ask(n, w, key, "", at)
        }
    }

    fn open(db: &mut Any, n: u8, at: u64) -> String {
        let w = id(IdKind::PairingWindow, n);
        on!(db, open_window, NewWindow { id: &w, code_hash: "code", now: at, expires: at + 10 * MIN, session_id: "sess" }, IP);
        w
    }

    fn send(db: &mut Any, r: &RequestRow, nonce: &str, code: &str) -> Submitted {
        on!(db, submit, NewRequest { row: r, nonce, code_hash: code })
    }

    fn yes(db: &mut Any, r: &RequestRow, dv: u8, mc: u8, at: u64) -> Decision {
        let (d, m) = (id(IdKind::Device, dv), id(IdKind::Machine, mc));
        on!(db, approve, Approval { request_id: &r.id, name: None, session_id: "sess", mobile_active: true, device_id: &d, machine_id: &m, now: at, ip: IP })
    }

    fn device(db: &mut Any, n: u8) -> Option<devices::DeviceRow> {
        match db {
            Any::Lite(db) => devices::get(db, &id(IdKind::Device, n)),
            Any::Pg(p, s) => devices::pg::get(p, s, &id(IdKind::Device, n)),
        }
        .unwrap()
    }

    fn state(db: &mut Any, r: &RequestRow) -> (String, Option<String>) {
        let r = on!(db, request, &r.id).unwrap();
        (r.state, r.deny_reason)
    }

    fn story(db: &mut Any) {
        let (c1, c2) = ("a1".repeat(16), "a2".repeat(16));
        assert_eq!((on!(db, current_window, T), on!(db, pending, T)), (None, None));
        assert_eq!(send(db, &ask(1, &id(IdKind::PairingWindow, 0x60), 0x51, &c1, T), "n0", "code"), Submitted::NoWindow);
        // One request is taken once; a second one with its nonce is a replay.
        let w1 = open(db, 0x61, T);
        let (a, b) = (ask(0x71, &w1, 0x51, &c1, T + 1), ask(0x72, &w1, 0x52, &c2, T + 2));
        assert_eq!((send(db, &a, "n1", "code"), send(db, &b, "n1", "code"), send(db, &b, "n2", "code")), (Submitted::Stored, Submitted::Replay, Submitted::Stored));
        let window = WindowRow { id: w1.clone(), code_hash: "code".into(), created: T, expires: T + 10 * MIN, failures: 0, closed: None };
        assert_eq!(on!(db, pending, T + 3), Some((window.clone(), true, vec![a.clone(), b.clone()])));
        assert_eq!(on!(db, pending, T + 10 * MIN), Some((window, false, vec![a.clone(), b.clone()])), "requests outlive their window");
        assert_eq!(on!(db, collect, &a.id, T + 4), Some((a.clone(), false)));
        // Approved: a device with its own machine, the window closed, the other request denied.
        assert_eq!(yes(db, &a, 0x81, 0x91, T + 5), Decision::Approved { machine_id: Some(id(IdKind::Machine, 0x91)), replaced: None });
        let d = device(db, 0x81).unwrap();
        assert_eq!((d.name.as_str(), d.pubkey.clone(), d.scopes.as_str(), d.expires, d.last_ip.as_str(), d.rev), ("PC ✓", vec![0x51; 32], r#"["connector"]"#, T + 5 + limits::CREDENTIAL_LIFETIME_MS, IP, 1));
        assert_eq!((state(db, &b), on!(db, current_window, T + 6)), (("denied".into(), Some("window_closed".into())), None));
        assert_eq!((yes(db, &a, 0x82, 0x92, T + 6), yes(db, &b, 0x82, 0x92, T + 6)), (Decision::NotPending("approved".into()), Decision::NotPending("denied".into())));
        // Its poll collects the approval once.
        let (r, first) = on!(db, collect, &a.id, T + 7).unwrap();
        assert_eq!((r.state.as_str(), r.device_id, r.machine_id, first), ("approved", Some(id(IdKind::Device, 0x81)), Some(id(IdKind::Machine, 0x91)), true));
        let (r, first) = on!(db, collect, &a.id, T + 8).unwrap();
        assert_eq!((r.state.as_str(), first), ("claimed", false));
        // Its key cannot pair again; its core cannot be taken by another device while it lives.
        let w2 = open(db, 0x62, T + 20);
        assert_eq!(send(db, &ask(0x73, &w2, 0x51, &c2, T + 21), "n3", "code"), Submitted::KeyInUse);
        let e = ask(0x74, &w2, 0x54, &c1, T + 22);
        assert_eq!((send(db, &e, "n4", "code"), yes(db, &e, 0x84, 0x94, T + 23)), (Submitted::Stored, Decision::IdentityConflict));
        assert_eq!((state(db, &e), device(db, 0x84)), (("denied".into(), Some("identity_conflict".into())), None));
        // Five wrong codes close the window and end what waits in it.
        let f = ask(0x75, &w2, 0x55, &c2, T + 24);
        assert_eq!(send(db, &f, "n5", "code"), Submitted::Stored);
        for i in 1..=5 {
            assert_eq!(send(db, &ask(0x76, &w2, 0x56, &c2, T + 25), "n6", "guess"), Submitted::WrongCode { closed: i == 5 });
        }
        assert_eq!((state(db, &f).0.as_str(), send(db, &ask(0x76, &w2, 0x56, &c2, T + 26), "n6", "code")), ("denied", Submitted::NoWindow));
        // The owner's no; and nobody's answer in time.
        let w3 = open(db, 0x63, T + 30);
        let (g, h) = (ask(0x77, &w3, 0x57, &c2, T + 31), ask(0x78, &w3, 0x58, &c2, T + 32));
        assert_eq!((send(db, &g, "n7", "code"), send(db, &h, "n8", "code")), (Submitted::Stored, Submitted::Stored));
        assert_eq!((on!(db, deny, &g.id, IP, T + 33), on!(db, deny, &g.id, IP, T + 33), on!(db, deny, &id(IdKind::PairingRequest, 1), IP, T)), (Decision::Denied, Decision::NotPending("denied".into()), Decision::NotFound));
        let late = h.expires;
        assert_eq!((yes(db, &h, 0x88, 0x98, late), state(db, &h).0.as_str(), on!(db, expire, late)), (Decision::Expired, "expired", 0));
        assert!(on!(db, close_window, "owner", IP, late) && !on!(db, close_window, "owner", IP, late));
        // A phone: a device without a machine; nothing while phones are off.
        let w4 = open(db, 0x64, T + 60 * MIN);
        let p = phone(0x79, &w4, 0x59, T + 60 * MIN + 1);
        assert_eq!(send(db, &p, "n9", "code"), Submitted::Stored);
        let (dv, mc) = (id(IdKind::Device, 0x89), id(IdKind::Machine, 0x99));
        let ok = Approval { request_id: &p.id, name: Some("My phone"), session_id: "sess", mobile_active: false, device_id: &dv, machine_id: &mc, now: T + 60 * MIN + 2, ip: IP };
        assert_eq!(on!(db, approve, ok), Decision::NotFound);
        assert_eq!(on!(db, approve, Approval { mobile_active: true, ..ok }), Decision::Approved { machine_id: None, replaced: None });
        let m = match db {
            Any::Lite(db) => phones::get(db, &dv),
            Any::Pg(p, s) => phones::pg::get(p, s, &dv),
        }
        .unwrap()
        .unwrap();
        assert_eq!((m.name.as_str(), m.form.as_str(), m.model.as_str(), m.os_version.as_str(), m.scopes.as_str(), m.last_ip.as_str()), ("My phone", "phone", "M2", "16", r#"["mobile"]"#, IP));
        assert_eq!(on!(db, collect, &p.id, T + 60 * MIN + 3).unwrap().0.device_id, Some(dv.clone()));
        // After 90 days the computer pairs again: the old device is revoked, its machine goes to the new one.
        let later = d.expires + 1;
        let w5 = open(db, 0x65, later);
        let again = ask(0x7a, &w5, 0x5a, &c1, later + 1);
        assert_eq!(send(db, &again, "n10", "code"), Submitted::Stored);
        assert_eq!(yes(db, &again, 0x8a, 0x9a, later + 2), Decision::Approved { machine_id: Some(id(IdKind::Machine, 0x91)), replaced: Some(id(IdKind::Device, 0x81)) });
        let old = device(db, 0x81).unwrap();
        assert_eq!((old.revoked, old.revoked_reason.as_deref()), (Some(later + 2), Some("replaced")));
        let owner = match db {
            Any::Lite(db) => devices::machine_of(db, &id(IdKind::Device, 0x8a)),
            Any::Pg(p, s) => devices::pg::machine_of(p, s, &id(IdKind::Device, 0x8a)),
        };
        assert_eq!((owner.unwrap(), device(db, 0x8a).is_some()), (Some(id(IdKind::Machine, 0x91)), true));
        on!(db, poll_replayed, &again.id, IP);
        let tail: Vec<(String, String)> = match db {
            Any::Lite(db) => audit::tail(db, 6),
            Any::Pg(p, s) => audit::pg::tail(p, s, 6),
        }
        .unwrap()
        .into_iter()
        .map(|(_, e, d)| (e, d))
        .collect();
        let want = [
            ("pairing_replay", format!("{} poll", again.id)),
            ("pairing_approved", format!("{} {}", again.id, id(IdKind::Device, 0x8a))),
            ("device_revoked", format!("{} replaced (expired; {} pairs again)", id(IdKind::Device, 0x81), again.id)),
            ("pairing_requested", format!("{} {}", again.id, fingerprint(&[0x5a; 32]))),
            ("pairing_window_opened", w5),
            ("pairing_approved", format!("{} {dv} mobile", p.id)),
        ];
        assert_eq!(tail, want.map(|(e, d)| (e.to_owned(), d)));
    }

    #[test]
    fn pairing_on_sqlite() {
        let dir = crate::db::tests::temp("store-pairing");
        let opened = crate::db::open(&dir, None).unwrap();
        let db = std::mem::replace(&mut *opened.db.lock(), Connection::open_in_memory().unwrap());
        story(&mut Any::Lite(db));
        let _ = std::fs::remove_dir_all(dir);
    }

    #[test]
    fn pairing_on_postgres() {
        let Some(p) = crate::store::tests::postgres() else { return };
        let scope = p.scope.clone();
        let mut db = Any::Pg(p, scope.clone());
        story(&mut db);
        // Someone else sees no window and no request, and cannot answer one.
        let Any::Pg(p, _) = &db else { unreachable!() };
        let other = Scope { user: crate::store::tests::OTHER.into(), org: scope.org.clone() };
        assert_eq!((super::pg::request(p, &other, &id(IdKind::PairingRequest, 0x71)).unwrap(), super::pg::pending(p, &other, T).unwrap()), (None, None));
        assert_eq!(super::pg::deny(p, &other, &id(IdKind::PairingRequest, 0x7a), IP, T).unwrap(), Decision::NotFound);
        // A key that a hidden device has (scripts/m13/store-test.sh, the other person's): refused, nothing stored.
        let at = T + 200 * 86_400_000;
        let w = open(&mut db, 0x66, at);
        let r = ask(0x7b, &w, 5, &"a5".repeat(16), at + 1);
        assert_eq!((send(&mut db, &r, "n11", "code"), yes(&mut db, &r, 0x8b, 0x9b, at + 2)), (Submitted::Stored, Decision::KeyInUse));
        assert_eq!((state(&mut db, &r).0.as_str(), device(&mut db, 0x8b)), ("pending", None));
    }
}
