//! Paired desktops and servers: SQLite `devices`, PostgreSQL `identity.devices` (key type `ed25519`; phones have their own
//! file). Signatures are checked in `crate::devices`, never here; only public keys come in.
//!
//! A device's machine is told of a revocation here, in the same transaction: a revoked device must never leave a machine
//! that still looks usable.

use crate::db::{self, Audit};
use anyhow::Result;
use rusqlite::{Connection, OptionalExtension, Row, params};

#[derive(Clone, Debug, PartialEq)]
pub struct DeviceRow {
    pub id: String,
    pub kind: String,
    pub name: String,
    pub os: String,
    pub arch: String,
    pub app_version: String,
    pub connector_version: String,
    pub pubkey: Vec<u8>,
    pub pubkey_fpr: String,
    pub prev_pubkey: Option<Vec<u8>>,
    pub prev_valid_until: Option<u64>,
    pub key_store: String,
    /// JSON list of words.
    pub scopes: String,
    pub created: u64,
    pub approved: u64,
    pub key_rotated: Option<u64>,
    pub expires: u64,
    pub last_seen: Option<u64>,
    pub last_ip: String,
    pub revoked: Option<u64>,
    pub revoked_reason: Option<String>,
    pub rev: u64,
}

#[derive(Clone, Debug, PartialEq)]
pub enum Revoked {
    NotFound,
    /// Nothing changed.
    Before,
    /// Now, with the machine it had.
    Now(Option<String>),
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Rotated {
    Done,
    /// A paired device has that key, or had it before its last rotation.
    KeyInUse,
    /// The device's key is no longer the one that was checked, or it was revoked or expired meanwhile.
    Moved,
}

/// A checked rotation: `from` is the key whose signature was verified.
#[derive(Clone, Copy)]
pub struct Rotation<'a> {
    pub from: &'a [u8],
    pub to: &'a [u8],
    pub to_fpr: &'a str,
    pub now: u64,
    pub prev_valid_until: u64,
    pub expires: u64,
}

/// What a device said about itself when its link opened.
#[derive(Clone, Copy)]
pub struct Connected<'a> {
    pub id: &'a str,
    pub machine_id: &'a str,
    pub now: u64,
    pub ip: &'a str,
    pub app_version: &'a str,
    pub connector_version: &'a str,
    /// JSON object.
    pub capabilities: &'a str,
    pub previous_key: bool,
    /// The event is written once in this many ms per device.
    pub audit_every_ms: u64,
}

impl Connected<'_> {
    fn detail(&self) -> &'static str {
        if self.previous_key { "previous key" } else { "" }
    }
}

const COLUMNS: &str = "id, kind, name, os, arch, app_version, connector_version, pubkey, pubkey_fpr, prev_pubkey, prev_valid_until, key_store, scopes, created, approved, key_rotated, expires, last_seen, last_ip, revoked, revoked_reason, rev";

fn from_row(r: &Row<'_>) -> rusqlite::Result<DeviceRow> {
    let n = |i: usize| r.get::<_, i64>(i).map(|v| v.max(0) as u64);
    let o = |i: usize| r.get::<_, Option<i64>>(i).map(|v| v.map(|v| v.max(0) as u64));
    Ok(DeviceRow {
        id: r.get(0)?,
        kind: r.get(1)?,
        name: r.get(2)?,
        os: r.get(3)?,
        arch: r.get(4)?,
        app_version: r.get(5)?,
        connector_version: r.get(6)?,
        pubkey: r.get(7)?,
        pubkey_fpr: r.get(8)?,
        prev_pubkey: r.get(9)?,
        prev_valid_until: o(10)?,
        key_store: r.get(11)?,
        scopes: r.get(12)?,
        created: n(13)?,
        approved: n(14)?,
        key_rotated: o(15)?,
        expires: n(16)?,
        last_seen: o(17)?,
        last_ip: r.get(18)?,
        revoked: o(19)?,
        revoked_reason: r.get(20)?,
        rev: n(21)?,
    })
}

pub fn get(db: &Connection, id: &str) -> Result<Option<DeviceRow>> {
    Ok(db.query_row(&format!("SELECT {COLUMNS} FROM devices WHERE id = ?1"), params![id], from_row).optional()?)
}

/// Every device, revoked ones too, the oldest first.
pub fn list(db: &Connection) -> Result<Vec<DeviceRow>> {
    Ok(db.prepare(&format!("SELECT {COLUMNS} FROM devices ORDER BY created"))?.query_map([], from_row)?.collect::<rusqlite::Result<_>>()?)
}

/// The machine a device brings.
pub fn machine_of(db: &Connection, device_id: &str) -> Result<Option<String>> {
    Ok(db.query_row("SELECT id FROM machines WHERE owner_device = ?1 AND deleted IS NULL ORDER BY created LIMIT 1", params![device_id], |r| r.get(0)).optional()?)
}

/// Whether a device is revoked; `None` when there is no such device.
pub fn is_revoked(db: &Connection, id: &str) -> Result<Option<bool>> {
    Ok(db.query_row("SELECT revoked IS NOT NULL FROM devices WHERE id = ?1", params![id], |r| r.get(0)).optional()?)
}

/// Renames a device that is still at `base_rev`. `false`: it is not, or it is gone.
pub fn rename(db: &mut Connection, id: &str, name: &str, base_rev: u64, ip: &str) -> Result<bool> {
    let tx = db.transaction()?;
    if tx.execute("UPDATE devices SET name = ?1, rev = rev + 1 WHERE id = ?2 AND rev = ?3", params![name, id, base_rev as i64])? == 0 {
        return Ok(false);
    }
    db::audit(&tx, &Audit { event: "device_renamed", detail: id, actor: "owner", machine_id: None, ip })?;
    tx.commit()?;
    Ok(true)
}

/// Revokes a device and its machine. `actor` is `owner` or the device itself.
pub fn revoke(db: &mut Connection, id: &str, reason: &str, actor: &str, ip: &str, now: u64) -> Result<Revoked> {
    let tx = db.transaction()?;
    match is_revoked(&tx, id)? {
        None => return Ok(Revoked::NotFound),
        Some(true) => return Ok(Revoked::Before),
        Some(false) => {}
    }
    tx.execute("UPDATE devices SET revoked = ?1, revoked_reason = ?2, rev = rev + 1 WHERE id = ?3", params![now as i64, reason, id])?;
    let machine = machine_of(&tx, id)?;
    tx.execute("UPDATE machines SET state = 'revoked', state_since = ?1, rev = rev + 1 WHERE owner_device = ?2 AND deleted IS NULL", params![now as i64, id])?;
    db::audit(&tx, &Audit { event: "device_revoked", detail: &format!("{id} {reason}"), actor, machine_id: machine.as_deref(), ip })?;
    tx.commit()?;
    Ok(Revoked::Now(machine))
}

/// Stores a device's new key; the old one stays valid until `prev_valid_until`.
pub fn rotate(db: &mut Connection, id: &str, r: Rotation<'_>) -> Result<Rotated> {
    let tx = db.transaction()?;
    let taken: i64 = tx.query_row("SELECT COUNT(*) FROM devices WHERE pubkey = ?1 OR prev_pubkey = ?1", params![r.to], |x| x.get(0))?;
    if taken > 0 {
        return Ok(Rotated::KeyInUse);
    }
    let n = tx.execute(
        "UPDATE devices SET prev_pubkey = pubkey, prev_valid_until = ?1, pubkey = ?2, pubkey_fpr = ?3, key_rotated = ?4, expires = ?5, rev = rev + 1
          WHERE id = ?6 AND pubkey = ?7 AND revoked IS NULL AND expires > ?4",
        params![r.prev_valid_until as i64, r.to, r.to_fpr, r.now as i64, r.expires as i64, id, r.from],
    )?;
    if n == 0 {
        return Ok(Rotated::Moved);
    }
    let machine = machine_of(&tx, id)?;
    db::audit(&tx, &Audit { event: "device_rotated", detail: id, actor: &format!("device:{id}"), machine_id: machine.as_deref(), ip: "" })?;
    tx.commit()?;
    Ok(Rotated::Done)
}

/// Ends the old key at once. `false`: there was none.
pub fn end_previous_key(db: &Connection, id: &str) -> Result<bool> {
    Ok(db.execute("UPDATE devices SET prev_pubkey = NULL, prev_valid_until = NULL, rev = rev + 1 WHERE id = ?1 AND prev_pubkey IS NOT NULL", params![id])? > 0)
}

/// Records that a device's link opened, with an event now and then.
pub fn connected(db: &mut Connection, c: Connected<'_>) -> Result<()> {
    let tx = db.transaction()?;
    tx.execute(
        "UPDATE devices SET last_seen = ?1, last_ip = ?2, app_version = ?3, connector_version = ?4, capabilities = ?5 WHERE id = ?6",
        params![c.now as i64, c.ip, c.app_version, c.connector_version, c.capabilities, c.id],
    )?;
    let actor = format!("device:{}", c.id);
    let since = db::now_s() as i64 - (c.audit_every_ms / 1000) as i64;
    let recent: i64 = tx.query_row("SELECT COUNT(*) FROM audit WHERE event = 'device_connected' AND actor = ?1 AND ts > ?2", params![actor, since], |r| r.get(0))?;
    if recent == 0 {
        db::audit(&tx, &Audit { event: "device_connected", detail: c.detail(), actor: &actor, machine_id: Some(c.machine_id), ip: c.ip })?;
    }
    tx.commit()?;
    Ok(())
}

pub fn last_seen(db: &Connection, id: &str, now: u64) -> Result<()> {
    db.execute("UPDATE devices SET last_seen = ?1 WHERE id = ?2", params![now as i64, id])?;
    Ok(())
}

/// Stores what the device's owner allows now (JSON object).
pub fn set_capabilities(db: &Connection, id: &str, capabilities: &str) -> Result<()> {
    db.execute("UPDATE devices SET capabilities = ?1 WHERE id = ?2", params![capabilities, id])?;
    Ok(())
}

/// The same operations on PostgreSQL. Row-level security shows a person only their own devices.
#[allow(dead_code)] // until the cutover (S4c)
pub mod pg {
    use super::*;
    use crate::store::audit::pg::{Event, write};
    use crate::store::pg::{Pg, Scope};
    use crate::to_postgres::uuid_of;
    use optermix_protocol::ids::IdKind;
    use serde_json::json;
    use sqlx::postgres::{PgConnection, PgRow};
    use sqlx::{AssertSqlSafe, Row as _};

    const SELECT: &str = "SELECT optermix.uuid_to_wire(id, 'dv_', legacy_id), kind, name, os, coalesce(arch, ''), app_version, coalesce(connector_version, ''), public_key, public_key_fpr, prev_public_key,
        (extract(epoch FROM prev_valid_until) * 1000)::bigint, key_store, to_jsonb(scopes)::text, (extract(epoch FROM created_at) * 1000)::bigint, (extract(epoch FROM approved_at) * 1000)::bigint,
        (extract(epoch FROM key_rotated_at) * 1000)::bigint, (extract(epoch FROM expires_at) * 1000)::bigint, (extract(epoch FROM last_seen_at) * 1000)::bigint, coalesce(host(last_ip), ''),
        (extract(epoch FROM revoked_at) * 1000)::bigint, revoked_reason, rev FROM identity.devices WHERE key_alg = 'ed25519'";

    fn from_row(r: &PgRow) -> Result<DeviceRow> {
        let o = |i: usize| r.try_get::<Option<i64>, _>(i).map(|v| v.map(|v| v.max(0) as u64));
        let n = |i: usize| o(i).map(|v| v.unwrap_or(0));
        Ok(DeviceRow {
            id: r.try_get(0)?,
            kind: r.try_get(1)?,
            name: r.try_get(2)?,
            os: r.try_get(3)?,
            arch: r.try_get(4)?,
            app_version: r.try_get(5)?,
            connector_version: r.try_get(6)?,
            pubkey: r.try_get(7)?,
            pubkey_fpr: r.try_get(8)?,
            prev_pubkey: r.try_get(9)?,
            prev_valid_until: o(10)?,
            key_store: r.try_get(11)?,
            scopes: r.try_get(12)?,
            created: n(13)?,
            approved: n(14)?,
            key_rotated: o(15)?,
            expires: n(16)?,
            last_seen: o(17)?,
            last_ip: r.try_get(18)?,
            revoked: o(19)?,
            revoked_reason: r.try_get(20)?,
            rev: n(21)?,
        })
    }

    pub fn get(pg: &Pg, scope: &Scope, id: &str) -> Result<Option<DeviceRow>> {
        let Some(u) = uuid_of(IdKind::Device, id) else { return Ok(None) };
        pg.tx(scope, move |c| Box::pin(async move { sqlx::query(AssertSqlSafe(format!("{SELECT} AND id = $1::uuid"))).bind(u).fetch_optional(c).await?.as_ref().map(from_row).transpose() }))
    }

    pub fn list(pg: &Pg, scope: &Scope) -> Result<Vec<DeviceRow>> {
        pg.tx(scope, |c| Box::pin(async move { sqlx::query(AssertSqlSafe(format!("{SELECT} ORDER BY created_at, id"))).fetch_all(c).await?.iter().map(from_row).collect() }))
    }

    async fn machine(c: &mut PgConnection, device: &str) -> Result<Option<String>> {
        let r = sqlx::query("SELECT optermix.uuid_to_wire(id, 'mc_', legacy_id) FROM infrastructure.machines WHERE owner_device_id = $1::uuid AND deleted_at IS NULL ORDER BY created_at, id LIMIT 1").bind(device).fetch_optional(c).await?;
        r.map(|r| r.try_get(0).map_err(Into::into)).transpose()
    }

    pub fn machine_of(pg: &Pg, scope: &Scope, device_id: &str) -> Result<Option<String>> {
        let Some(u) = uuid_of(IdKind::Device, device_id) else { return Ok(None) };
        pg.tx(scope, move |c| Box::pin(async move { machine(c, &u).await }))
    }

    pub fn is_revoked(pg: &Pg, scope: &Scope, id: &str) -> Result<Option<bool>> {
        Ok(get(pg, scope, id)?.map(|d| d.revoked.is_some()))
    }

    pub fn rename(pg: &Pg, scope: &Scope, id: &str, name: &str, base_rev: u64, ip: &str) -> Result<bool> {
        let Some(u) = uuid_of(IdKind::Device, id) else { return Ok(false) };
        let (id, name, ip) = (id.to_owned(), name.to_owned(), ip.to_owned());
        pg.tx(scope, move |c| {
            Box::pin(async move {
                let n = sqlx::query("UPDATE identity.devices SET name = $2, rev = rev + 1 WHERE id = $1::uuid AND key_alg = 'ed25519' AND rev = $3").bind(u).bind(name).bind(base_rev as i64).execute(&mut *c).await?;
                if n.rows_affected() == 0 {
                    return Ok(false);
                }
                write(c, Event { event: "device_renamed", actor: "owner", machine_id: None, ip: &ip, detail: json!({"text": id}) }).await?;
                Ok(true)
            })
        })
    }

    pub fn revoke(pg: &Pg, scope: &Scope, id: &str, reason: &str, actor: &str, ip: &str, now: u64) -> Result<Revoked> {
        let Some(u) = uuid_of(IdKind::Device, id) else { return Ok(Revoked::NotFound) };
        let (id, reason, actor, ip, now) = (id.to_owned(), reason.to_owned(), actor.to_owned(), ip.to_owned(), now as i64);
        pg.tx(scope, move |c| {
            Box::pin(async move {
                let row = sqlx::query("SELECT revoked_at IS NOT NULL FROM identity.devices WHERE id = $1::uuid AND key_alg = 'ed25519' FOR UPDATE").bind(&u).fetch_optional(&mut *c).await?;
                match row.map(|r| r.try_get::<bool, _>(0)).transpose()? {
                    None => return Ok(Revoked::NotFound),
                    Some(true) => return Ok(Revoked::Before),
                    Some(false) => {}
                }
                let done = sqlx::query("UPDATE identity.devices SET revoked_at = to_timestamp($2 / 1000.0), revoked_reason = $3, rev = rev + 1 WHERE id = $1::uuid").bind(&u).bind(now).bind(&reason).execute(&mut *c).await?;
                anyhow::ensure!(done.rows_affected() == 1, "the revocation was not stored");
                let machine = machine(c, &u).await?;
                let done = sqlx::query("UPDATE infrastructure.machines SET state = 'revoked', state_since = to_timestamp($2 / 1000.0), rev = rev + 1 WHERE owner_device_id = $1::uuid AND deleted_at IS NULL").bind(&u).bind(now).execute(&mut *c).await?;
                // Seen but not changed would leave a machine that looks usable.
                anyhow::ensure!((done.rows_affected() > 0) == machine.is_some(), "the device's machine was not stored as revoked");
                write(c, Event { event: "device_revoked", actor: &actor, machine_id: machine.as_deref(), ip: &ip, detail: json!({"text": format!("{id} {reason}"), "device_id": id, "reason": reason}) }).await?;
                Ok(Revoked::Now(machine))
            })
        })
    }

    pub fn rotate(pg: &Pg, scope: &Scope, id: &str, r: Rotation<'_>) -> Result<Rotated> {
        let Some(u) = uuid_of(IdKind::Device, id) else { return Ok(Rotated::Moved) };
        let (id, from, to, fpr) = (id.to_owned(), r.from.to_vec(), r.to.to_vec(), r.to_fpr.to_owned());
        let (now, until, expires) = (r.now as i64, r.prev_valid_until as i64, r.expires as i64);
        let done = pg.tx(scope, move |c| {
            Box::pin(async move {
                if sqlx::query("SELECT 1 FROM identity.devices WHERE public_key = $1 OR prev_public_key = $1 LIMIT 1").bind(&to).fetch_optional(&mut *c).await?.is_some() {
                    return Ok(Rotated::KeyInUse);
                }
                let n = sqlx::query(
                    "UPDATE identity.devices SET prev_public_key = public_key, prev_valid_until = to_timestamp($3 / 1000.0), public_key = $4, public_key_fpr = $5, key_rotated_at = to_timestamp($6 / 1000.0),
                            expires_at = to_timestamp($7 / 1000.0), rev = rev + 1
                      WHERE id = $1::uuid AND key_alg = 'ed25519' AND public_key = $2 AND revoked_at IS NULL AND expires_at > to_timestamp($6 / 1000.0)",
                )
                .bind(&u)
                .bind(&from)
                .bind(until)
                .bind(&to)
                .bind(&fpr)
                .bind(now)
                .bind(expires)
                .execute(&mut *c)
                .await?;
                if n.rows_affected() == 0 {
                    return Ok(Rotated::Moved);
                }
                let machine = machine(c, &u).await?;
                write(c, Event { event: "device_rotated", actor: &format!("device:{id}"), machine_id: machine.as_deref(), ip: "", detail: json!({"text": id, "new_fpr": fpr}) }).await?;
                Ok(Rotated::Done)
            })
        });
        // Another person's device has the key: this person cannot see it, only the unique key can.
        match done {
            Err(e) if e.downcast_ref::<sqlx::Error>().and_then(|e| e.as_database_error()).is_some_and(|d| d.is_unique_violation()) => Ok(Rotated::KeyInUse),
            r => r,
        }
    }

    pub fn end_previous_key(pg: &Pg, scope: &Scope, id: &str) -> Result<bool> {
        let Some(u) = uuid_of(IdKind::Device, id) else { return Ok(false) };
        pg.tx(scope, move |c| {
            Box::pin(async move { Ok(sqlx::query("UPDATE identity.devices SET prev_public_key = NULL, prev_valid_until = NULL, rev = rev + 1 WHERE id = $1::uuid AND prev_public_key IS NOT NULL").bind(u).execute(c).await?.rows_affected() > 0) })
        })
    }

    pub fn connected(pg: &Pg, scope: &Scope, d: Connected<'_>) -> Result<()> {
        let Some(u) = uuid_of(IdKind::Device, d.id) else { return Ok(()) };
        let (id, mc, ip, app, connector, caps, detail) = (d.id.to_owned(), d.machine_id.to_owned(), d.ip.to_owned(), d.app_version.to_owned(), d.connector_version.to_owned(), d.capabilities.to_owned(), d.detail());
        let (now, every) = (d.now as i64, d.audit_every_ms as i64);
        pg.tx(scope, move |c| {
            Box::pin(async move {
                sqlx::query("UPDATE identity.devices SET last_seen_at = to_timestamp($2 / 1000.0), last_ip = $3::inet, app_version = $4, connector_version = $5, capabilities = $6::jsonb WHERE id = $1::uuid")
                    .bind(&u)
                    .bind(now)
                    .bind(ip.parse::<std::net::IpAddr>().ok().map(|i| i.to_string()))
                    .bind(&app)
                    .bind(&connector)
                    .bind(&caps)
                    .execute(&mut *c)
                    .await?;
                let recent = sqlx::query("SELECT 1 FROM activity.security_audit_events WHERE event_type = $1 AND actor_device_id = $2::uuid AND received_at > clock_timestamp() - make_interval(secs => $3 / 1000.0) LIMIT 1")
                    .bind(crate::store::audit::stored_name("device_connected"))
                    .bind(&u)
                    .bind(every as f64)
                    .fetch_optional(&mut *c)
                    .await?;
                if recent.is_none() {
                    write(c, Event { event: "device_connected", actor: &format!("device:{id}"), machine_id: Some(&mc), ip: &ip, detail: json!({"text": detail}) }).await?;
                }
                Ok(())
            })
        })
    }

    pub fn last_seen(pg: &Pg, scope: &Scope, id: &str, now: u64) -> Result<()> {
        let Some(u) = uuid_of(IdKind::Device, id) else { return Ok(()) };
        pg.tx(scope, move |c| {
            Box::pin(async move {
                sqlx::query("UPDATE identity.devices SET last_seen_at = to_timestamp($2 / 1000.0) WHERE id = $1::uuid").bind(u).bind(now as i64).execute(c).await?;
                Ok(())
            })
        })
    }

    pub fn set_capabilities(pg: &Pg, scope: &Scope, id: &str, capabilities: &str) -> Result<()> {
        let Some(u) = uuid_of(IdKind::Device, id) else { return Ok(()) };
        let caps = capabilities.to_owned();
        pg.tx(scope, move |c| {
            Box::pin(async move {
                sqlx::query("UPDATE identity.devices SET capabilities = $2::jsonb WHERE id = $1::uuid").bind(u).bind(caps).execute(c).await?;
                Ok(())
            })
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::store::audit;
    use crate::store::pg::{Pg, Scope};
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

    const T: u64 = 1_900_000_000_123;
    const DAY: u64 = 86_400_000;

    /// Two devices, A with a machine and B without; scripts/m13/store-test.sh makes the same rows on PostgreSQL. A's id has
    /// more than 128 bits, as an old Hub may have written one.
    fn ids() -> (String, String, String) {
        ("dv_zzzzzzzzzzzzzzzzzzzzzzzzzz".into(), encode_id(IdKind::Device, [2; 16]), encode_id(IdKind::Machine, [9; 16]))
    }

    fn sqlite(db: &Connection) {
        let (a, b, mc) = ids();
        for (id, key, at) in [(&a, [1u8; 32], T - DAY), (&b, [2; 32], T - DAY + 1)] {
            db.execute(
                "INSERT INTO devices (id, kind, name, os, arch, app_version, connector_version, pubkey, pubkey_fpr, key_store, created, approved, approved_by_session, expires) VALUES (?1, 'desktop', 'PC', 'linux', 'x86_64', '0.15.0', '0.15.0', ?2, ?3, 'file', ?4, ?4, 's', ?5)",
                params![id, key.to_vec(), fingerprint(&key), at as i64, (T + 90 * DAY) as i64],
            )
            .unwrap();
        }
        db.execute("INSERT INTO machines (id, display_name, role, route, owner_device, created, state) VALUES (?1, 'PC', 'desktop', 'connector', ?2, 1, 'online')", params![mc, a]).unwrap();
    }

    fn story(db: &mut Any) {
        let (a, b, mc) = ids();
        let none = encode_id(IdKind::Device, [7; 16]);
        let first = on!(db, get, &a).unwrap();
        let want = DeviceRow {
            id: a.clone(), kind: "desktop".into(), name: "PC".into(), os: "linux".into(), arch: "x86_64".into(), app_version: "0.15.0".into(), connector_version: "0.15.0".into(), pubkey: vec![1; 32],
            pubkey_fpr: fingerprint(&[1; 32]), prev_pubkey: None, prev_valid_until: None, key_store: "file".into(), scopes: r#"["connector"]"#.into(), created: T - DAY, approved: T - DAY, key_rotated: None,
            expires: T + 90 * DAY, last_seen: None, last_ip: String::new(), revoked: None, revoked_reason: None, rev: 1,
        };
        assert_eq!(first, want);
        assert_eq!((on!(db, get, &none), on!(db, get, "dv_x"), on!(db, is_revoked, &none), on!(db, is_revoked, &a)), (None, None, None, Some(false)));
        assert_eq!((on!(db, machine_of, &a), on!(db, machine_of, &b)), (Some(mc.clone()), None));
        assert_eq!(on!(db, list).into_iter().map(|d| d.id).filter(|d| *d == a || *d == b).collect::<Vec<_>>(), [a.clone(), b.clone()]);
        // A rename is a compare-and-set.
        assert!(!on!(db, rename, &a, "No", 7, "192.0.2.1") && !on!(db, rename, &none, "No", 1, "192.0.2.1") && on!(db, rename, &a, "Büro ✓", 1, "192.0.2.1"));
        assert_eq!(on!(db, get, &a), Some(DeviceRow { name: "Büro ✓".into(), rev: 2, ..want.clone() }));
        // Its link opens twice within the hour: one event. Then it closes.
        let c = Connected { id: &a, machine_id: &mc, now: T, ip: "2001:db8::1", app_version: "0.16.0", connector_version: "0.16.1", capabilities: r#"{"files":true}"#, previous_key: false, audit_every_ms: 3_600_000 };
        on!(db, connected, c);
        on!(db, connected, Connected { now: T + 5, ip: "not an address", ..c });
        on!(db, connected, Connected { now: T + 6, ..c });
        on!(db, last_seen, &a, T + 9);
        on!(db, set_capabilities, &a, r#"{"files":false}"#);
        let seen = DeviceRow { name: "Büro ✓".into(), rev: 2, app_version: "0.16.0".into(), connector_version: "0.16.1".into(), last_ip: "2001:db8::1".into(), last_seen: Some(T + 9), ..want };
        assert_eq!(on!(db, get, &a), Some(seen.clone()));
        // Rotation: only from the key that was checked, never to a key in use, old or new.
        let r = Rotation { from: &[1; 32], to: &[3; 32], to_fpr: "FPR3", now: T + 10, prev_valid_until: T + DAY, expires: T + 91 * DAY };
        assert_eq!(on!(db, rotate, &a, Rotation { from: &[9; 32], ..r }), Rotated::Moved);
        assert_eq!(on!(db, rotate, &a, Rotation { to: &[2; 32], ..r }), Rotated::KeyInUse);
        assert_eq!(on!(db, rotate, &a, Rotation { now: T + 90 * DAY, ..r }), Rotated::Moved, "expired");
        assert_eq!(on!(db, rotate, &a, r), Rotated::Done);
        assert_eq!(on!(db, rotate, &b, Rotation { from: &[2; 32], to: &[1; 32], ..r }), Rotated::KeyInUse, "a key before a rotation");
        let turned = DeviceRow { pubkey: vec![3; 32], pubkey_fpr: "FPR3".into(), prev_pubkey: Some(vec![1; 32]), prev_valid_until: Some(T + DAY), key_rotated: Some(T + 10), expires: T + 91 * DAY, rev: 3, ..seen };
        assert_eq!(on!(db, get, &a), Some(turned.clone()));
        assert!(on!(db, end_previous_key, &a) && !on!(db, end_previous_key, &a));
        // Revoked once, with its machine; a revoked device cannot rotate.
        let actor = format!("device:{a}");
        assert_eq!(on!(db, revoke, &a, "self", &actor, "192.0.2.2", T + 20), Revoked::Now(Some(mc.clone())));
        assert_eq!(on!(db, revoke, &a, "owner", "owner", "", T + 21), Revoked::Before);
        assert_eq!((on!(db, revoke, &b, "owner", "owner", "", T + 22), on!(db, revoke, &none, "owner", "owner", "", T)), (Revoked::Now(None), Revoked::NotFound));
        assert_eq!(on!(db, get, &a), Some(DeviceRow { prev_pubkey: None, prev_valid_until: None, revoked: Some(T + 20), revoked_reason: Some("self".into()), rev: 5, ..turned }));
        assert_eq!((on!(db, rotate, &a, Rotation { from: &[3; 32], to: &[4; 32], ..r }), on!(db, is_revoked, &a)), (Rotated::Moved, Some(true)));
        let tail: Vec<(String, String)> = match db {
            Any::Lite(db) => audit::tail(db, 5),
            Any::Pg(p, s) => audit::pg::tail(p, s, 5),
        }
        .unwrap()
        .into_iter()
        .map(|(_, e, d)| (e, d))
        .collect();
        let want = [("device_revoked", format!("{b} owner")), ("device_revoked", format!("{a} self")), ("device_rotated", a.clone()), ("device_connected", String::new()), ("device_renamed", a.clone())];
        assert_eq!(tail, want.map(|(e, d)| (e.to_owned(), d)));
    }

    #[test]
    fn devices_on_sqlite() {
        let dir = crate::db::tests::temp("store-devices");
        let opened = crate::db::open(&dir, None).unwrap();
        let db = std::mem::replace(&mut *opened.db.lock(), Connection::open_in_memory().unwrap());
        sqlite(&db);
        let mut db = Any::Lite(db);
        story(&mut db);
        let Any::Lite(db) = db else { unreachable!() };
        let m: (String, i64, i64) = db.query_row("SELECT state, state_since, rev FROM machines", [], |r| Ok((r.get(0)?, r.get(1)?, r.get(2)?))).unwrap();
        assert_eq!(m, ("revoked".into(), (T + 20) as i64, 2));
        let _ = std::fs::remove_dir_all(dir);
    }

    #[test]
    fn devices_on_postgres() {
        let Some(p) = crate::store::tests::postgres() else { return };
        let scope = p.scope.clone();
        let mut db = Any::Pg(p, scope.clone());
        story(&mut db);
        let Any::Pg(p, _) = db else { unreachable!() };
        // Another person neither sees nor changes a device; a key they may not know of is still refused.
        let other = Scope { user: crate::store::tests::OTHER.into(), org: scope.org.clone() };
        let (_, b, _) = ids();
        assert_eq!((super::pg::list(&p, &other).unwrap().into_iter().map(|d| d.name).collect::<Vec<_>>(), super::pg::get(&p, &other, &b).unwrap()), (vec!["theirs".to_owned()], None));
        assert!(!super::pg::rename(&p, &other, &b, "stolen", 2, "").unwrap());
        assert_eq!(super::pg::revoke(&p, &other, &b, "x", "owner", "", T).unwrap(), Revoked::NotFound);
        let theirs = encode_id(IdKind::Device, [5; 16]);
        let r = Rotation { from: &[5; 32], to: &[2; 32], to_fpr: "x", now: T, prev_valid_until: T, expires: T + DAY };
        assert_eq!(super::pg::rotate(&p, &other, &theirs, r).unwrap(), Rotated::KeyInUse);
        // No audit event, no change: this person is in no organization, so the event is refused and the new key with it.
        assert!(super::pg::rotate(&p, &other, &theirs, Rotation { to: &[6; 32], ..r }).is_err());
        assert_eq!(super::pg::get(&p, &other, &theirs).unwrap().unwrap().pubkey, vec![5; 32]);
    }
}
