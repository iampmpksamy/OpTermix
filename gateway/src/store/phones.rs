//! Paired phones, tablets and watches, and the nonces of their signed requests: SQLite `mobile_devices`, `mobile_nonces`;
//! PostgreSQL `identity.devices` (key type `p256`), `identity.device_request_nonces`. Signatures are checked in
//! `crate::mobile`, never here. A phone's row is made by an approved pairing, which has its own file.

use crate::db::{self, Audit};
use anyhow::Result;
use crate::store::auth::Checked;
use rusqlite::{Connection, OptionalExtension, Row, params};

#[derive(Clone, Debug, PartialEq)]
pub struct MobileRow {
    pub id: String,
    pub form: String,
    pub name: String,
    pub os: String,
    pub os_version: String,
    pub model: String,
    pub app_version: String,
    pub pubkey: Vec<u8>,
    pub pubkey_fpr: String,
    pub key_store: String,
    /// JSON list of words.
    pub scopes: String,
    pub created: u64,
    pub approved: u64,
    pub expires: u64,
    pub last_seen: Option<u64>,
    pub last_ip: String,
    /// Unix ms; 0 when never stepped up.
    pub reauth_until: u64,
    pub revoked: Option<u64>,
    pub revoked_reason: Option<String>,
    pub rev: u64,
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Revoked {
    NotFound,
    /// Nothing changed.
    Before,
    Now,
}

/// A request whose signature was verified and whose nonce was not seen yet.
#[derive(Clone, Copy)]
pub struct Request<'a> {
    pub device: &'a str,
    pub nonce: &'a str,
    /// The nonce is kept until then: after it, the request's own time no longer passes.
    pub keep_until: u64,
    pub now: u64,
    /// Remove nonces that no longer matter.
    pub purge: bool,
    /// Record where the device was seen, and how long its credential lasts from now on.
    pub seen: Option<(&'a str, u64)>,
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Accepted {
    Yes,
    /// The nonce came before.
    Replay,
    /// The device was revoked since its row was read.
    Revoked,
}

const COLUMNS: &str = "id, form, name, os, os_version, model, app_version, pubkey, pubkey_fpr, key_store, scopes, created, approved, expires, last_seen, last_ip, reauth_until, revoked, revoked_reason, rev";

fn from_row(r: &Row<'_>) -> rusqlite::Result<MobileRow> {
    let n = |i: usize| r.get::<_, i64>(i).map(|v| v.max(0) as u64);
    let o = |i: usize| r.get::<_, Option<i64>>(i).map(|v| v.map(|v| v.max(0) as u64));
    Ok(MobileRow {
        id: r.get(0)?,
        form: r.get(1)?,
        name: r.get(2)?,
        os: r.get(3)?,
        os_version: r.get(4)?,
        model: r.get(5)?,
        app_version: r.get(6)?,
        pubkey: r.get(7)?,
        pubkey_fpr: r.get(8)?,
        key_store: r.get(9)?,
        scopes: r.get(10)?,
        created: n(11)?,
        approved: n(12)?,
        expires: n(13)?,
        last_seen: o(14)?,
        last_ip: r.get(15)?,
        reauth_until: n(16)?,
        revoked: o(17)?,
        revoked_reason: r.get(18)?,
        rev: n(19)?,
    })
}

pub fn get(db: &Connection, id: &str) -> Result<Option<MobileRow>> {
    Ok(db.query_row(&format!("SELECT {COLUMNS} FROM mobile_devices WHERE id = ?1"), params![id], from_row).optional()?)
}

/// Every phone, revoked ones too, the oldest first.
pub fn list(db: &Connection) -> Result<Vec<MobileRow>> {
    Ok(db.prepare(&format!("SELECT {COLUMNS} FROM mobile_devices ORDER BY created"))?.query_map([], from_row)?.collect::<rusqlite::Result<_>>()?)
}

/// Renames a phone that is still at `base_rev`. `false`: it is not, or it is gone.
pub fn rename(db: &mut Connection, id: &str, name: &str, base_rev: u64, ip: &str) -> Result<bool> {
    let tx = db.transaction()?;
    if tx.execute("UPDATE mobile_devices SET name = ?1, rev = rev + 1 WHERE id = ?2 AND rev = ?3", params![name, id, base_rev as i64])? == 0 {
        return Ok(false);
    }
    db::audit(&tx, &Audit { event: "device_renamed", detail: id, actor: "owner", machine_id: None, ip })?;
    tx.commit()?;
    Ok(true)
}

/// Revokes a phone; its step-up ends with it. `actor` is `owner` or the phone itself.
pub fn revoke(db: &mut Connection, id: &str, reason: &str, actor: &str, ip: &str, now: u64) -> Result<Revoked> {
    let tx = db.transaction()?;
    match get(&tx, id)? {
        None => return Ok(Revoked::NotFound),
        Some(d) if d.revoked.is_some() => return Ok(Revoked::Before),
        Some(_) => {}
    }
    tx.execute("UPDATE mobile_devices SET revoked = ?1, revoked_reason = ?2, reauth_until = 0, rev = rev + 1 WHERE id = ?3", params![now as i64, reason, id])?;
    tx.execute("DELETE FROM mobile_nonces WHERE device_id = ?1", params![id])?;
    db::audit(&tx, &Audit { event: "device_revoked", detail: &format!("{id} {reason} mobile"), actor, machine_id: None, ip })?;
    tx.commit()?;
    Ok(Revoked::Now)
}

fn by_phone(db: &Connection, event: &str, id: &str, ip: &str) -> Result<()> {
    db::audit(db, &Audit { event, detail: id, actor: &format!("device:{id}"), machine_id: None, ip })
}

/// Lets a phone do sensitive things until `until`, for an owner's password that matched `verified`. `false`: the phone is
/// gone or revoked, or the password was changed since it was checked.
pub fn step_up(db: &mut Connection, id: &str, until: u64, verified: impl Into<Checked>, ip: &str) -> Result<bool> {
    let tx = db.transaction()?;
    if tx.execute("UPDATE mobile_devices SET reauth_until = ?1 WHERE id = ?2 AND revoked IS NULL AND EXISTS (SELECT 1 FROM owner WHERE hash = ?3)", params![until as i64, id, verified.into().hash])? == 0 {
        return Ok(false);
    }
    by_phone(&tx, "reauth", id, ip)?;
    tx.commit()?;
    Ok(true)
}

/// Records a wrong password in a phone's step-up.
pub fn step_up_failed(db: &Connection, id: &str, ip: &str) -> Result<()> {
    by_phone(db, "reauth_failed", id, ip)
}

/// Whether this device sent this nonce before.
pub fn nonce_seen(db: &Connection, device: &str, nonce: &str) -> Result<bool> {
    Ok(db.query_row("SELECT 1 FROM mobile_nonces WHERE device_id = ?1 AND nonce = ?2", params![device, nonce], |_| Ok(())).optional()?.is_some())
}

/// Takes a request once: its nonce is stored, or the request is refused.
pub fn accept(db: &mut Connection, r: Request<'_>) -> Result<Accepted> {
    let tx = db.transaction()?;
    if r.purge {
        tx.execute("DELETE FROM mobile_nonces WHERE expires <= ?1", params![r.now as i64])?;
    }
    if tx.query_row("SELECT 1 FROM mobile_devices WHERE id = ?1 AND revoked IS NULL", params![r.device], |_| Ok(())).optional()?.is_none() {
        return Ok(Accepted::Revoked);
    }
    if tx.execute("INSERT OR IGNORE INTO mobile_nonces (device_id, nonce, expires) VALUES (?1, ?2, ?3)", params![r.device, r.nonce, r.keep_until as i64])? != 1 {
        return Ok(Accepted::Replay);
    }
    if let Some((ip, expires)) = r.seen {
        tx.execute("UPDATE mobile_devices SET last_seen = ?1, last_ip = ?2, expires = ?3 WHERE id = ?4", params![r.now as i64, ip, expires as i64, r.device])?;
    }
    tx.commit()?;
    Ok(Accepted::Yes)
}

/// The same operations on PostgreSQL. Row-level security shows a person only their own phones and nonces.
#[allow(dead_code)] // until the cutover (S4c)
pub mod pg {
    use super::*;
    use crate::store::audit::pg::{Event, write};
    use crate::store::auth::pg::passes;
    use crate::store::pg::{Pg, Scope};
    use crate::to_postgres::uuid_of;
    use optermix_protocol::ids::IdKind;
    use serde_json::json;
    use sqlx::postgres::{PgConnection, PgRow};
    use sqlx::{AssertSqlSafe, Row as _};

    const SELECT: &str = "SELECT optermix.uuid_to_wire(id, 'dv_', legacy_id), coalesce(form, ''), name, os, coalesce(os_version, ''), coalesce(model, ''), app_version, public_key, public_key_fpr, key_store,
        to_jsonb(scopes)::text, (extract(epoch FROM created_at) * 1000)::bigint, (extract(epoch FROM approved_at) * 1000)::bigint, (extract(epoch FROM expires_at) * 1000)::bigint,
        (extract(epoch FROM last_seen_at) * 1000)::bigint, coalesce(host(last_ip), ''), (extract(epoch FROM reauth_until) * 1000)::bigint, (extract(epoch FROM revoked_at) * 1000)::bigint, revoked_reason, rev
        FROM identity.devices WHERE key_alg = 'p256'";

    fn from_row(r: &PgRow) -> Result<MobileRow> {
        let o = |i: usize| r.try_get::<Option<i64>, _>(i).map(|v| v.map(|v| v.max(0) as u64));
        let n = |i: usize| o(i).map(|v| v.unwrap_or(0));
        Ok(MobileRow {
            id: r.try_get(0)?,
            form: r.try_get(1)?,
            name: r.try_get(2)?,
            os: r.try_get(3)?,
            os_version: r.try_get(4)?,
            model: r.try_get(5)?,
            app_version: r.try_get(6)?,
            pubkey: r.try_get(7)?,
            pubkey_fpr: r.try_get(8)?,
            key_store: r.try_get(9)?,
            scopes: r.try_get(10)?,
            created: n(11)?,
            approved: n(12)?,
            expires: n(13)?,
            last_seen: o(14)?,
            last_ip: r.try_get(15)?,
            reauth_until: n(16)?,
            revoked: o(17)?,
            revoked_reason: r.try_get(18)?,
            rev: n(19)?,
        })
    }

    pub fn get(pg: &Pg, scope: &Scope, id: &str) -> Result<Option<MobileRow>> {
        let Some(u) = uuid_of(IdKind::Device, id) else { return Ok(None) };
        pg.tx(scope, move |c| Box::pin(async move { sqlx::query(AssertSqlSafe(format!("{SELECT} AND id = $1::uuid"))).bind(u).fetch_optional(c).await?.as_ref().map(from_row).transpose() }))
    }

    pub fn list(pg: &Pg, scope: &Scope) -> Result<Vec<MobileRow>> {
        pg.tx(scope, |c| Box::pin(async move { sqlx::query(AssertSqlSafe(format!("{SELECT} ORDER BY created_at, id"))).fetch_all(c).await?.iter().map(from_row).collect() }))
    }

    pub fn rename(pg: &Pg, scope: &Scope, id: &str, name: &str, base_rev: u64, ip: &str) -> Result<bool> {
        let Some(u) = uuid_of(IdKind::Device, id) else { return Ok(false) };
        let (id, name, ip) = (id.to_owned(), name.to_owned(), ip.to_owned());
        pg.tx(scope, move |c| {
            Box::pin(async move {
                let n = sqlx::query("UPDATE identity.devices SET name = $2, rev = rev + 1 WHERE id = $1::uuid AND key_alg = 'p256' AND rev = $3").bind(u).bind(name).bind(base_rev as i64).execute(&mut *c).await?;
                if n.rows_affected() == 0 {
                    return Ok(false);
                }
                write(c, Event { event: "device_renamed", actor: "owner", machine_id: None, ip: &ip, detail: json!({"text": id}) }).await?;
                Ok(true)
            })
        })
    }

    /// Whether the phone may act; holds its row, so that a revocation waits for this transaction or this one for it.
    async fn live(c: &mut PgConnection, uuid: &str) -> Result<Option<bool>> {
        let r = sqlx::query("SELECT revoked_at IS NULL FROM identity.devices WHERE id = $1::uuid AND key_alg = 'p256' FOR UPDATE").bind(uuid).fetch_optional(c).await?;
        Ok(r.map(|r| r.try_get(0)).transpose()?)
    }

    pub fn revoke(pg: &Pg, scope: &Scope, id: &str, reason: &str, actor: &str, ip: &str, now: u64) -> Result<Revoked> {
        let Some(u) = uuid_of(IdKind::Device, id) else { return Ok(Revoked::NotFound) };
        let (id, reason, actor, ip) = (id.to_owned(), reason.to_owned(), actor.to_owned(), ip.to_owned());
        pg.tx(scope, move |c| {
            Box::pin(async move {
                match live(c, &u).await? {
                    None => return Ok(Revoked::NotFound),
                    Some(false) => return Ok(Revoked::Before),
                    Some(true) => {}
                }
                let done = sqlx::query("UPDATE identity.devices SET revoked_at = to_timestamp($2 / 1000.0), revoked_reason = $3, reauth_until = NULL, rev = rev + 1 WHERE id = $1::uuid").bind(&u).bind(now as i64).bind(&reason).execute(&mut *c).await?;
                anyhow::ensure!(done.rows_affected() == 1, "the revocation was not stored");
                sqlx::query("DELETE FROM identity.device_request_nonces WHERE device_id = $1::uuid").bind(&u).execute(&mut *c).await?;
                write(c, Event { event: "device_revoked", actor: &actor, machine_id: None, ip: &ip, detail: json!({"text": format!("{id} {reason} mobile"), "device_id": id, "reason": reason}) }).await?;
                Ok(Revoked::Now)
            })
        })
    }

    pub fn step_up(pg: &Pg, scope: &Scope, id: &str, until: u64, verified: impl Into<Checked>, ip: &str) -> Result<bool> {
        let Some(u) = uuid_of(IdKind::Device, id) else { return Ok(false) };
        let (id, verified, ip) = (id.to_owned(), verified.into(), ip.to_owned());
        pg.tx(scope, move |c| {
            Box::pin(async move {
                if live(c, &u).await? != Some(true) || passes(c, &verified, &ip).await?.is_none() {
                    return Ok(false);
                }
                let done = sqlx::query("UPDATE identity.devices SET reauth_until = to_timestamp($2 / 1000.0) WHERE id = $1::uuid").bind(&u).bind(until as i64).execute(&mut *c).await?;
                anyhow::ensure!(done.rows_affected() == 1, "the step-up was not stored");
                write(c, Event { event: "reauth", actor: &format!("device:{id}"), machine_id: None, ip: &ip, detail: json!({"text": id}) }).await?;
                Ok(true)
            })
        })
    }

    pub fn step_up_failed(pg: &Pg, scope: &Scope, id: &str, ip: &str) -> Result<()> {
        let (id, ip) = (id.to_owned(), ip.to_owned());
        pg.tx(scope, move |c| Box::pin(async move { write(c, Event { event: "reauth_failed", actor: &format!("device:{id}"), machine_id: None, ip: &ip, detail: json!({"text": id}) }).await }))
    }

    pub fn nonce_seen(pg: &Pg, scope: &Scope, device: &str, nonce: &str) -> Result<bool> {
        let Some(u) = uuid_of(IdKind::Device, device) else { return Ok(false) };
        let nonce = nonce.to_owned();
        pg.tx(scope, move |c| Box::pin(async move { Ok(sqlx::query("SELECT 1 FROM identity.device_request_nonces WHERE device_id = $1::uuid AND nonce = $2").bind(u).bind(nonce).fetch_optional(c).await?.is_some()) }))
    }

    pub fn accept(pg: &Pg, scope: &Scope, r: Request<'_>) -> Result<Accepted> {
        let Some(u) = uuid_of(IdKind::Device, r.device) else { return Ok(Accepted::Revoked) };
        let (nonce, keep, now, purge, seen) = (r.nonce.to_owned(), r.keep_until as i64, r.now as i64, r.purge, r.seen.map(|(ip, e)| (ip.to_owned(), e as i64)));
        pg.tx(scope, move |c| {
            Box::pin(async move {
                if purge {
                    sqlx::query("DELETE FROM identity.device_request_nonces WHERE expires_at <= to_timestamp($1 / 1000.0)").bind(now).execute(&mut *c).await?;
                }
                if live(c, &u).await? != Some(true) {
                    return Ok(Accepted::Revoked);
                }
                let new = sqlx::query("INSERT INTO identity.device_request_nonces (device_id, nonce, expires_at) VALUES ($1::uuid, $2, to_timestamp($3 / 1000.0)) ON CONFLICT DO NOTHING").bind(&u).bind(&nonce).bind(keep).execute(&mut *c).await?;
                if new.rows_affected() != 1 {
                    return Ok(Accepted::Replay);
                }
                if let Some((ip, expires)) = seen {
                    sqlx::query("UPDATE identity.devices SET last_seen_at = to_timestamp($2 / 1000.0), last_ip = $3::inet, expires_at = to_timestamp($4 / 1000.0) WHERE id = $1::uuid")
                        .bind(&u)
                        .bind(now)
                        .bind(ip.parse::<std::net::IpAddr>().ok().map(|i| i.to_string()))
                        .bind(expires)
                        .execute(&mut *c)
                        .await?;
                }
                Ok(Accepted::Yes)
            })
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::store::audit;
    use crate::store::pg::{Pg, Scope};
    use optermix_protocol::ids::{IdKind, encode_id};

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
    const IP: &str = "192.0.2.9";

    /// A phone and a watch; scripts/m13/store-test.sh makes the same rows on PostgreSQL. `hash-p` is the owner's password.
    fn ids() -> (String, String) {
        (encode_id(IdKind::Device, [0x41; 16]), encode_id(IdKind::Device, [0x42; 16]))
    }

    fn story(db: &mut Any, hash: &str) {
        let (a, b) = ids();
        let none = encode_id(IdKind::Device, [7; 16]);
        let want = MobileRow {
            id: a.clone(), form: "phone".into(), name: "Phone".into(), os: "android".into(), os_version: "16".into(), model: "M1".into(), app_version: "0.15.0".into(), pubkey: vec![4; 65], pubkey_fpr: "FP".into(),
            key_store: "strongbox".into(), scopes: r#"["mobile"]"#.into(), created: T - DAY, approved: T - DAY, expires: T + 90 * DAY, last_seen: None, last_ip: String::new(), reauth_until: 0, revoked: None,
            revoked_reason: None, rev: 1,
        };
        assert_eq!((on!(db, get, &a), on!(db, get, &none), on!(db, get, "dv_x")), (Some(want.clone()), None, None));
        assert_eq!(on!(db, list).into_iter().filter(|d| d.id == a || d.id == b).map(|d| (d.id, d.form)).collect::<Vec<_>>(), [(a.clone(), "phone".to_owned()), (b.clone(), "watch".to_owned())]);
        assert!(!on!(db, rename, &a, "No", 5, IP) && !on!(db, rename, &none, "No", 1, IP) && on!(db, rename, &a, "என் போன்", 1, IP));
        // A request once: the same nonce again is a replay, for another device it is its own.
        let r = Request { device: &a, nonce: "n1", keep_until: T + 100, now: T, purge: false, seen: Some((IP, T + 95 * DAY)) };
        assert!(!on!(db, nonce_seen, &a, "n1"));
        assert_eq!(on!(db, accept, r), Accepted::Yes);
        assert_eq!((on!(db, nonce_seen, &a, "n1"), on!(db, nonce_seen, &b, "n1")), (true, false));
        assert_eq!(on!(db, accept, Request { now: T + 1, seen: Some(("2001:db8::9", 0)), ..r }), Accepted::Replay);
        assert_eq!(on!(db, accept, Request { device: &b, seen: None, ..r }), Accepted::Yes);
        assert_eq!(on!(db, accept, Request { device: &none, nonce: "n2", ..r }), Accepted::Revoked);
        let seen = MobileRow { name: "என் போன்".into(), rev: 2, last_seen: Some(T), last_ip: IP.into(), expires: T + 95 * DAY, ..want };
        assert_eq!(on!(db, get, &a), Some(seen.clone()), "a replay changes nothing");
        // Nonces that no longer matter go, the others stay.
        assert_eq!(on!(db, accept, Request { nonce: "n3", keep_until: T + 300, now: T + 100, purge: true, seen: None, ..r }), Accepted::Yes);
        assert_eq!((on!(db, nonce_seen, &a, "n1"), on!(db, nonce_seen, &a, "n3"), on!(db, nonce_seen, &b, "n1")), (false, true, false));
        // Step-up only with the password that is still the owner's.
        assert!(!on!(db, step_up, &a, T + 500, "old-hash", IP) && !on!(db, step_up, &none, T + 500, hash, IP) && on!(db, step_up, &a, T + 500, hash, IP));
        assert_eq!(on!(db, get, &a), Some(MobileRow { reauth_until: T + 500, ..seen.clone() }));
        on!(db, step_up_failed, &a, IP);
        // Revoked: no request, no step-up any more, and only once.
        let actor = format!("device:{a}");
        assert_eq!((on!(db, revoke, &a, "self", &actor, IP, T + 200), on!(db, revoke, &a, "owner", "owner", IP, T + 201), on!(db, revoke, &none, "x", "owner", IP, T)), (Revoked::Now, Revoked::Before, Revoked::NotFound));
        assert_eq!(on!(db, get, &a), Some(MobileRow { revoked: Some(T + 200), revoked_reason: Some("self".into()), rev: 3, ..seen }), "its step-up ended");
        assert_eq!((on!(db, accept, Request { nonce: "n4", ..r }), on!(db, nonce_seen, &a, "n3"), on!(db, step_up, &a, T + 900, hash, IP)), (Accepted::Revoked, false, false));
        let tail: Vec<(String, String)> = match db {
            Any::Lite(db) => audit::tail(db, 4),
            Any::Pg(p, s) => audit::pg::tail(p, s, 4),
        }
        .unwrap()
        .into_iter()
        .map(|(_, e, d)| (e, d))
        .collect();
        assert_eq!(tail, [("device_revoked", format!("{a} self mobile")), ("reauth_failed", a.clone()), ("reauth", a.clone()), ("device_renamed", a.clone())].map(|(e, d)| (e.to_owned(), d)));
    }

    #[test]
    fn phones_on_sqlite() {
        let dir = crate::db::tests::temp("store-phones");
        let opened = crate::db::open(&dir, None).unwrap();
        let mut db = opened.db.take();
        crate::store::auth::create_owner(&mut db, "owner", "hash-p", 1).unwrap();
        let (a, b) = ids();
        for (id, form, key, at) in [(a, "phone", 4u8, T - DAY), (b, "watch", 5, T - DAY + 1)] {
            db.execute(
                "INSERT INTO mobile_devices (id, form, name, os, os_version, model, app_version, alg, pubkey, pubkey_fpr, key_store, created, approved, approved_by_session, expires) VALUES (?1, ?2, 'Phone', 'android', '16', 'M1', '0.15.0', 'p256', ?3, 'FP', 'strongbox', ?4, ?4, 's', ?5)",
                params![id, form, vec![key; 65], at as i64, (T + 90 * DAY) as i64],
            )
            .unwrap();
        }
        story(&mut Any::Lite(db), "hash-p");
        let _ = std::fs::remove_dir_all(dir);
    }

    #[test]
    fn phones_on_postgres() {
        let Some(p) = crate::store::tests::postgres() else { return };
        let scope = p.scope.clone();
        let hash = crate::store::auth::pg::owner(&p, &scope).unwrap().unwrap().hash;
        let mut db = Any::Pg(p, scope.clone());
        story(&mut db, &hash);
        let Any::Pg(p, _) = db else { unreachable!() };
        // A desktop is not a phone, and the other way round.
        let (_, b) = ids();
        assert_eq!((crate::store::devices::pg::get(&p, &scope, &b).unwrap(), super::pg::get(&p, &scope, &encode_id(IdKind::Device, [2; 16])).unwrap()), (None, None));
        // Another person: no phone, no request in its name, no revocation.
        let other = Scope { user: crate::store::tests::OTHER.into(), org: scope.org.clone() };
        assert_eq!((super::pg::list(&p, &other).unwrap().len(), super::pg::get(&p, &other, &b).unwrap()), (0, None));
        let r = Request { device: &b, nonce: "x", keep_until: T, now: T, purge: true, seen: None };
        assert_eq!(super::pg::accept(&p, &other, r).unwrap(), Accepted::Revoked);
        assert_eq!(super::pg::revoke(&p, &other, &b, "x", "owner", "", T).unwrap(), Revoked::NotFound);
        assert!(!super::pg::step_up(&p, &other, &b, T, hash.as_str(), "").unwrap());
        assert_eq!(super::pg::get(&p, &scope, &b).unwrap().unwrap().revoked, None);
    }
}
