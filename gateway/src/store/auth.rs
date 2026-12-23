//! The owner, browser sessions and the Hub's settings. SQLite `owner`, `sessions`, `hub`; PostgreSQL `identity.users`,
//! `identity.authentication_sessions`, `platform.hub_instance`. Passwords are checked in `crate::auth`, never here; only
//! hashes come in.

use crate::db::{self, Audit};
use anyhow::Result;
use rusqlite::{Connection, OptionalExtension, params};

#[derive(Clone, Debug, PartialEq)]
pub struct Owner {
    pub username: String,
    pub hash: String,
}

/// A stored session, whether or not it is still valid.
#[derive(Clone, Debug, PartialEq)]
pub struct SessionRow {
    pub username: String,
    pub csrf: String,
    pub last_seen: u64,
    pub expires: u64,
    pub revoked: bool,
    /// Unix ms; 0 when never stepped up.
    pub reauth_until: u64,
}

/// One line of the session list.
#[derive(Clone, Debug, PartialEq)]
pub struct Listed {
    pub id: String,
    pub created: u64,
    pub last_seen: u64,
    pub expires: u64,
    pub user_agent: String,
    pub address: String,
}

#[derive(Clone, Copy)]
pub struct NewSession<'a> {
    /// SHA-256 of the cookie's token.
    pub id: &'a str,
    pub csrf: &'a str,
    pub now: u64,
    pub expires: u64,
    pub user_agent: &'a str,
    pub ip: &'a str,
}

/// What a step-up, a sign-in or a password change failed at; the name of its audit event.
#[derive(Clone, Copy)]
pub enum Failed {
    SignIn,
    StepUp,
    PasswordChange,
}

impl Failed {
    fn event(self) -> &'static str {
        match self {
            Failed::SignIn => "login_failed",
            Failed::StepUp => "reauth_failed",
            Failed::PasswordChange => "password_change_failed",
        }
    }
}

/// One setting of the Hub.
#[derive(Clone, Copy)]
pub enum Setting<'a> {
    Name(&'a str),
    Connectors(bool),
    Mobile(bool),
}

impl Setting<'_> {
    fn audit(&self) -> (&'static str, &'static str) {
        let on = |b: &bool| if *b { "on" } else { "off" };
        match self {
            Setting::Name(_) => ("hub_renamed", ""),
            Setting::Connectors(b) => ("connectors_enabled", on(b)),
            Setting::Mobile(b) => ("mobile_enabled", on(b)),
        }
    }
}

/// Enough of a session's id to tell sessions apart in the audit.
fn short(id: &str) -> &str {
    &id[..12.min(id.len())]
}

fn by_owner(db: &Connection, event: &str, detail: &str, ip: &str) -> Result<()> {
    db::audit(db, &Audit { event, detail, actor: "owner", machine_id: None, ip })
}

pub fn owner(db: &Connection) -> Result<Option<Owner>> {
    Ok(db.query_row("SELECT username, hash FROM owner WHERE id = 1", [], |r| Ok(Owner { username: r.get(0)?, hash: r.get(1)? })).optional()?)
}

/// Creates the owner of a new Hub. `false`: there is one already, nothing changed.
pub fn create_owner(db: &mut Connection, username: &str, hash: &str, now: u64) -> Result<bool> {
    let tx = db.transaction()?;
    if owner(&tx)?.is_some() {
        return Ok(false);
    }
    tx.execute("INSERT INTO owner (id, username, hash, created) VALUES (1, ?1, ?2, ?3)", params![username, hash, now as i64])?;
    by_owner(&tx, "setup", username, "")?;
    tx.commit()?;
    Ok(true)
}

/// Stores a session for a password that matched `verified`. `false`: the password was changed since it was checked, so
/// nothing was stored. Sessions that ended more than a day ago are removed.
pub fn sign_in(db: &mut Connection, s: NewSession<'_>, verified: &str) -> Result<bool> {
    let tx = db.transaction()?;
    if owner(&tx)?.is_none_or(|o| o.hash != verified) {
        return Ok(false);
    }
    tx.execute(
        "INSERT INTO sessions (id, csrf, created, last_seen, expires, user_agent, address, revoked) VALUES (?1, ?2, ?3, ?3, ?4, ?5, ?6, 0)",
        params![s.id, s.csrf, s.now as i64, s.expires as i64, s.user_agent, s.ip],
    )?;
    by_owner(&tx, "login", s.ip, s.ip)?;
    tx.execute("DELETE FROM sessions WHERE expires < ?1", params![s.now.saturating_sub(86400) as i64])?;
    tx.commit()?;
    Ok(true)
}

/// Records a wrong password.
pub fn failed(db: &Connection, what: Failed, ip: &str) -> Result<()> {
    by_owner(db, what.event(), if matches!(what, Failed::SignIn) { ip } else { "" }, ip)
}

pub fn session(db: &Connection, id: &str) -> Result<Option<SessionRow>> {
    Ok(db
        .query_row("SELECT o.username, s.csrf, s.last_seen, s.expires, s.revoked, s.reauth_until FROM sessions s JOIN owner o ON o.id = 1 WHERE s.id = ?1", params![id], |r| {
            let n = |i| r.get::<_, i64>(i).map(|v| v.max(0) as u64);
            Ok(SessionRow { username: r.get(0)?, csrf: r.get(1)?, last_seen: n(2)?, expires: n(3)?, revoked: n(4)? != 0, reauth_until: n(5)? })
        })
        .optional()?)
}

/// Moves a session's idle clock.
pub fn touch(db: &Connection, id: &str, now: u64) -> Result<()> {
    db.execute("UPDATE sessions SET last_seen = ?1 WHERE id = ?2", params![now as i64, id])?;
    Ok(())
}

/// Lets a session do sensitive things until `until` (Unix ms), for a password that matched `verified`. `false`: the session
/// ended, or the password was changed since it was checked.
pub fn step_up(db: &mut Connection, id: &str, until: u64, verified: &str, ip: &str) -> Result<bool> {
    let tx = db.transaction()?;
    if tx.execute("UPDATE sessions SET reauth_until = ?1 WHERE id = ?2 AND revoked = 0 AND EXISTS (SELECT 1 FROM owner WHERE hash = ?3)", params![until as i64, id, verified])? == 0 {
        return Ok(false);
    }
    by_owner(&tx, "reauth", short(id), ip)?;
    tx.commit()?;
    Ok(true)
}

/// Ends one session. `false`: it was not a running one.
pub fn revoke(db: &mut Connection, id: &str) -> Result<bool> {
    let tx = db.transaction()?;
    let n = tx.execute("UPDATE sessions SET revoked = 1 WHERE id = ?1 AND revoked = 0", params![id])?;
    by_owner(&tx, "revoke", short(id), "")?;
    tx.commit()?;
    Ok(n > 0)
}

/// Ends every session but one.
pub fn revoke_others(db: &Connection, keep: &str) -> Result<usize> {
    Ok(db.execute("UPDATE sessions SET revoked = 1 WHERE id != ?1 AND revoked = 0", params![keep])?)
}

/// The sessions that are neither ended nor expired, the last used first.
pub fn sessions(db: &Connection, now: u64) -> Result<Vec<Listed>> {
    let mut q = db.prepare("SELECT id, created, last_seen, expires, user_agent, address FROM sessions WHERE revoked = 0 AND expires > ?1 ORDER BY last_seen DESC")?;
    let rows = q.query_map(params![now as i64], |r| {
        let n = |i| r.get::<_, i64>(i).map(|v| v.max(0) as u64);
        Ok(Listed { id: r.get(0)?, created: n(1)?, last_seen: n(2)?, expires: n(3)?, user_agent: r.get(4)?, address: r.get(5)? })
    })?;
    Ok(rows.filter_map(Result::ok).collect())
}

/// Stores a new password hash and ends every other session, for a password that matched `verified`. `false`: another change
/// was faster, nothing changed.
pub fn change_password(db: &mut Connection, keep: &str, verified: &str, new: &str, ip: &str) -> Result<bool> {
    let tx = db.transaction()?;
    if tx.execute("UPDATE owner SET hash = ?1 WHERE id = 1 AND hash = ?2", params![new, verified])? == 0 {
        return Ok(false);
    }
    revoke_others(&tx, keep)?;
    by_owner(&tx, "password_changed", "", ip)?;
    tx.commit()?;
    Ok(true)
}

/// Changes one setting of the Hub.
pub fn set(db: &mut Connection, s: Setting<'_>, ip: &str) -> Result<()> {
    let tx = db.transaction()?;
    match s {
        Setting::Name(n) => tx.execute("UPDATE hub SET name = ?1, rev = rev + 1 WHERE id = 1", params![n])?,
        Setting::Connectors(on) => tx.execute("UPDATE hub SET connectors_enabled = ?1, rev = rev + 1 WHERE id = 1", params![on as i64])?,
        Setting::Mobile(on) => tx.execute("UPDATE hub SET mobile_enabled = ?1, rev = rev + 1 WHERE id = 1", params![on as i64])?,
    };
    let (event, detail) = s.audit();
    by_owner(&tx, event, detail, ip)?;
    tx.commit()?;
    Ok(())
}

/// The same operations on PostgreSQL. The scope's person is the owner. Ended sessions stay for as long as the audit that names
/// them (`optermix.run_retention`), so signing in removes nothing. A new Hub gets its owner another way (S4c).
#[allow(dead_code)] // until the cutover (S4c)
pub mod pg {
    use super::*;
    use crate::store::audit::pg::{Event, write};
    use crate::store::pg::{Pg, Scope};
    use serde_json::json;
    use sqlx::Row as _;
    use sqlx::postgres::{PgConnection, PgRow};

    async fn by_owner(c: &mut PgConnection, event: &str, detail: &str, ip: &str) -> Result<()> {
        write(c, Event { event, actor: "owner", machine_id: None, ip, detail: json!({"text": detail}) }).await
    }

    fn n(r: &PgRow, i: usize) -> Result<u64> {
        Ok(r.try_get::<Option<i64>, _>(i)?.unwrap_or(0).max(0) as u64)
    }

    /// A new Hub's owner exists from its first start, without a password; the first set-up gives them their name and one.
    pub fn create_owner(pg: &Pg, scope: &Scope, username: &str, hash: &str, now: u64) -> Result<bool> {
        let (username, hash) = (username.to_owned(), hash.to_owned());
        pg.tx(scope, move |c| {
            Box::pin(async move {
                let r = sqlx::query("UPDATE identity.users SET username = $1, password_hash = $2, password_changed_at = to_timestamp($3), updated_at = clock_timestamp(), rev = rev + 1 WHERE id = optermix.setting_user() AND password_hash IS NULL")
                    .bind(&username)
                    .bind(hash)
                    .bind(now as i64)
                    .execute(&mut *c)
                    .await?;
                if r.rows_affected() == 0 {
                    return Ok(false);
                }
                by_owner(c, "setup", &username, "").await?;
                Ok(true)
            })
        })
    }

    pub fn hub(pg: &Pg, scope: &Scope) -> Result<crate::db::HubRow> {
        pg.tx(scope, |c| {
            Box::pin(async move {
                let r = sqlx::query("SELECT optermix.uuid_to_wire(hub_id, 'hb_', hub_legacy_id), name, public_key, connectors_enabled, mobile_enabled FROM platform.hub_instance").fetch_one(c).await?;
                Ok(crate::db::HubRow { hub_id: r.try_get(0)?, name: r.try_get(1)?, pubkey: r.try_get(2)?, connectors_enabled: r.try_get(3)?, mobile_enabled: r.try_get(4)? })
            })
        })
    }

    /// The name the Hub's settings give it; no event, as on SQLite.
    pub fn rename_hub(pg: &Pg, scope: &Scope, name: &str) -> Result<()> {
        let name = name.to_owned();
        pg.tx(scope, |c| {
            Box::pin(async move {
                sqlx::query("UPDATE platform.hub_instance SET name = $1, rev = rev + 1").bind(name).execute(c).await?;
                Ok(())
            })
        })
    }

    pub fn owner(pg: &Pg, scope: &Scope) -> Result<Option<Owner>> {
        pg.tx(scope, |c| {
            Box::pin(async move {
                let r = sqlx::query("SELECT username, password_hash FROM identity.users WHERE id = optermix.setting_user() AND status = 'active' AND password_hash IS NOT NULL").fetch_optional(c).await?;
                r.map(|r| Ok(Owner { username: r.try_get(0)?, hash: r.try_get(1)? })).transpose()
            })
        })
    }

    /// Whether `hash` is still the password; keeps it so until the transaction ends.
    pub async fn still(c: &mut PgConnection, hash: &str) -> Result<bool> {
        Ok(sqlx::query("SELECT 1 FROM identity.users WHERE id = optermix.setting_user() AND status = 'active' AND password_hash = $1 FOR UPDATE").bind(hash).fetch_optional(c).await?.is_some())
    }

    pub fn sign_in(pg: &Pg, scope: &Scope, s: NewSession<'_>, verified: &str) -> Result<bool> {
        let (id, csrf, ua, ip, verified) = (s.id.to_owned(), s.csrf.to_owned(), s.user_agent.to_owned(), s.ip.to_owned(), verified.to_owned());
        let (now, expires) = (s.now as i64, s.expires as i64);
        pg.tx(scope, move |c| {
            Box::pin(async move {
                if !still(c, &verified).await? {
                    return Ok(false);
                }
                sqlx::query(
                    "INSERT INTO identity.authentication_sessions (token_hash, user_id, assurance, csrf, created_at, last_seen_at, expires_at, user_agent, address)
                     VALUES ($1, optermix.setting_user(), 'password', $2, to_timestamp($3), to_timestamp($3), to_timestamp($4), $5, $6::inet)",
                )
                .bind(&id)
                .bind(&csrf)
                .bind(now)
                .bind(expires)
                .bind(&ua)
                .bind(&ip)
                .execute(&mut *c)
                .await?;
                by_owner(c, "login", &ip, &ip).await?;
                Ok(true)
            })
        })
    }

    pub fn failed(pg: &Pg, scope: &Scope, what: Failed, ip: &str) -> Result<()> {
        let ip = ip.to_owned();
        pg.tx(scope, move |c| Box::pin(async move { by_owner(c, what.event(), if matches!(what, Failed::SignIn) { &ip } else { "" }, &ip).await }))
    }

    pub fn session(pg: &Pg, scope: &Scope, id: &str) -> Result<Option<SessionRow>> {
        let id = id.to_owned();
        pg.tx(scope, move |c| {
            Box::pin(async move {
                let r = sqlx::query(
                    "SELECT u.username, s.csrf, extract(epoch FROM s.last_seen_at)::bigint, extract(epoch FROM s.expires_at)::bigint, s.revoked_at IS NOT NULL, (extract(epoch FROM s.reauth_until) * 1000)::bigint
                       FROM identity.authentication_sessions s JOIN identity.users u ON u.id = s.user_id WHERE s.token_hash = $1 AND u.status = 'active'",
                )
                .bind(id)
                .fetch_optional(c)
                .await?;
                r.map(|r| Ok(SessionRow { username: r.try_get(0)?, csrf: r.try_get(1)?, last_seen: n(&r, 2)?, expires: n(&r, 3)?, revoked: r.try_get(4)?, reauth_until: n(&r, 5)? })).transpose()
            })
        })
    }

    pub fn touch(pg: &Pg, scope: &Scope, id: &str, now: u64) -> Result<()> {
        let id = id.to_owned();
        pg.tx(scope, move |c| {
            Box::pin(async move {
                sqlx::query("UPDATE identity.authentication_sessions SET last_seen_at = to_timestamp($2) WHERE token_hash = $1").bind(id).bind(now as i64).execute(c).await?;
                Ok(())
            })
        })
    }

    pub fn step_up(pg: &Pg, scope: &Scope, id: &str, until: u64, verified: &str, ip: &str) -> Result<bool> {
        let (id, verified, ip) = (id.to_owned(), verified.to_owned(), ip.to_owned());
        pg.tx(scope, move |c| {
            Box::pin(async move {
                if !still(c, &verified).await? {
                    return Ok(false);
                }
                let done = sqlx::query("UPDATE identity.authentication_sessions SET reauth_until = to_timestamp($2 / 1000.0) WHERE token_hash = $1 AND revoked_at IS NULL").bind(&id).bind(until as i64).execute(&mut *c).await?;
                if done.rows_affected() == 0 {
                    return Ok(false);
                }
                by_owner(c, "reauth", short(&id), &ip).await?;
                Ok(true)
            })
        })
    }

    /// Ends the sessions a condition names; says why.
    async fn end(c: &mut PgConnection, id: &str, others: bool, why: &str) -> Result<usize> {
        let r = sqlx::query("UPDATE identity.authentication_sessions SET revoked_at = clock_timestamp(), revoked_by_user_id = optermix.setting_user(), revoke_reason = $3 WHERE (token_hash = $1) <> $2 AND revoked_at IS NULL")
            .bind(id)
            .bind(others)
            .bind(why)
            .execute(c)
            .await?;
        Ok(r.rows_affected() as usize)
    }

    pub fn revoke(pg: &Pg, scope: &Scope, id: &str) -> Result<bool> {
        let id = id.to_owned();
        pg.tx(scope, move |c| {
            Box::pin(async move {
                let ended = end(c, &id, false, "sign_out").await? > 0;
                by_owner(c, "revoke", short(&id), "").await?;
                Ok(ended)
            })
        })
    }

    pub fn revoke_others(pg: &Pg, scope: &Scope, keep: &str) -> Result<usize> {
        let keep = keep.to_owned();
        pg.tx(scope, move |c| Box::pin(async move { end(c, &keep, true, "sign_out").await }))
    }

    pub fn sessions(pg: &Pg, scope: &Scope, now: u64) -> Result<Vec<Listed>> {
        pg.tx(scope, move |c| {
            Box::pin(async move {
                let rows = sqlx::query(
                    "SELECT token_hash, extract(epoch FROM created_at)::bigint, extract(epoch FROM last_seen_at)::bigint, extract(epoch FROM expires_at)::bigint, user_agent, coalesce(host(address), '')
                       FROM identity.authentication_sessions WHERE revoked_at IS NULL AND expires_at > to_timestamp($1) ORDER BY last_seen_at DESC",
                )
                .bind(now as i64)
                .fetch_all(c)
                .await?;
                rows.iter().map(|r| Ok(Listed { id: r.try_get(0)?, created: n(r, 1)?, last_seen: n(r, 2)?, expires: n(r, 3)?, user_agent: r.try_get(4)?, address: r.try_get(5)? })).collect()
            })
        })
    }

    pub fn change_password(pg: &Pg, scope: &Scope, keep: &str, verified: &str, new: &str, ip: &str) -> Result<bool> {
        let (keep, verified, new, ip) = (keep.to_owned(), verified.to_owned(), new.to_owned(), ip.to_owned());
        pg.tx(scope, move |c| {
            Box::pin(async move {
                if !still(c, &verified).await? {
                    return Ok(false);
                }
                let done = sqlx::query("UPDATE identity.users SET password_hash = $1, password_changed_at = clock_timestamp(), updated_at = clock_timestamp(), rev = rev + 1 WHERE id = optermix.setting_user()").bind(&new).execute(&mut *c).await?;
                anyhow::ensure!(done.rows_affected() == 1, "the password was not stored");
                end(c, &keep, true, "password_changed").await?;
                by_owner(c, "password_changed", "", &ip).await?;
                Ok(true)
            })
        })
    }

    pub fn set(pg: &Pg, scope: &Scope, s: Setting<'_>, ip: &str) -> Result<()> {
        let (name, connectors, mobile) = match s {
            Setting::Name(n) => (Some(n.to_owned()), None, None),
            Setting::Connectors(b) => (None, Some(b), None),
            Setting::Mobile(b) => (None, None, Some(b)),
        };
        let (event, detail) = s.audit();
        let ip = ip.to_owned();
        pg.tx(scope, move |c| {
            Box::pin(async move {
                let done = sqlx::query("UPDATE platform.hub_instance SET name = coalesce($1, name), connectors_enabled = coalesce($2, connectors_enabled), mobile_enabled = coalesce($3, mobile_enabled), rev = rev + 1 WHERE id = 1")
                    .bind(name)
                    .bind(connectors)
                    .bind(mobile)
                    .execute(&mut *c)
                    .await?;
                anyhow::ensure!(done.rows_affected() == 1, "the Hub's settings were not stored");
                by_owner(c, event, detail, &ip).await
            })
        })
    }

    /// Name, desktop connections, phones, and the row's revision.
    #[cfg(test)]
    pub fn settings(pg: &Pg, scope: &Scope) -> Result<(String, bool, bool, i64)> {
        pg.tx(scope, |c| {
            Box::pin(async move {
                let r = sqlx::query("SELECT name, connectors_enabled, mobile_enabled, rev FROM platform.hub_instance").fetch_one(c).await?;
                Ok((r.try_get(0)?, r.try_get(1)?, r.try_get(2)?, r.try_get(3)?))
            })
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::store::audit;
    use crate::store::pg::{Pg, Scope};

    enum Any {
        Lite(Connection),
        Pg(Pg, Scope),
    }

    /// Calls the same operation on whichever database this is.
    macro_rules! on {
        ($db:expr, $f:ident $(, $a:expr)*) => {
            match $db {
                Any::Lite(db) => $f(db $(, $a)*),
                Any::Pg(p, s) => pg::$f(p, s $(, $a)*),
            }
            .unwrap()
        };
    }

    const T: u64 = 1_900_000_000;
    const IP: &str = "192.0.2.7";

    fn new<'a>(id: &'a str, now: u64) -> NewSession<'a> {
        NewSession { id, csrf: "csrf-1", now, expires: now + 3600, user_agent: "Browser ✓", ip: IP }
    }

    /// `hash-1` is the owner's password at the start.
    fn story(db: &mut Any) {
        let (a, b, c) = ("a".repeat(64), "b".repeat(64), "c".repeat(64));
        assert_eq!(on!(db, owner), Some(Owner { username: "owner".into(), hash: "hash-1".into() }));
        assert!(!on!(db, sign_in, new(&c, T), "hash-0"), "a password that is no longer the stored one");
        assert_eq!(on!(db, session, &c), None);
        assert!(on!(db, sign_in, new(&a, T), "hash-1") && on!(db, sign_in, new(&b, T + 1), "hash-1") && on!(db, sign_in, new(&c, T + 2), "hash-1"));
        let row = SessionRow { username: "owner".into(), csrf: "csrf-1".into(), last_seen: T, expires: T + 3600, revoked: false, reauth_until: 0 };
        assert_eq!(on!(db, session, &a), Some(row.clone()));
        on!(db, touch, &a, T + 50);
        assert!(!on!(db, step_up, &a, 1_900_000_600_123, "hash-0", IP), "the password changed meanwhile");
        assert!(on!(db, step_up, &a, 1_900_000_600_123, "hash-1", IP));
        assert_eq!(on!(db, session, &a), Some(SessionRow { last_seen: T + 50, reauth_until: 1_900_000_600_123, ..row.clone() }));
        let ids = |l: Vec<Listed>| l.into_iter().map(|s| s.id).collect::<Vec<_>>();
        let list = on!(db, sessions, T + 60);
        assert_eq!(list[0], Listed { id: a.clone(), created: T, last_seen: T + 50, expires: T + 3600, user_agent: "Browser ✓".into(), address: IP.into() });
        assert_eq!(ids(list), [a.clone(), c.clone(), b.clone()]);
        // One ended: gone from the list, still readable as ended, cannot step up, cannot be ended twice.
        assert!(on!(db, revoke, &b) && !on!(db, revoke, &b) && !on!(db, step_up, &b, 1_900_000_600_123, "hash-1", IP));
        assert_eq!((ids(on!(db, sessions, T + 60)), on!(db, session, &b).unwrap().revoked), (vec![a.clone(), c.clone()], true));
        // A new password ends the others, and only once from the same old one.
        assert!(on!(db, change_password, &a, "hash-1", "hash-2", IP) && !on!(db, change_password, &a, "hash-1", "hash-3", IP));
        assert_eq!((on!(db, owner).unwrap().hash, ids(on!(db, sessions, T + 60))), ("hash-2".into(), vec![a.clone()]));
        assert!(!on!(db, sign_in, new(&"d".repeat(64), T + 3), "hash-1") && on!(db, sign_in, new(&"e".repeat(64), T + 3), "hash-2"));
        assert_eq!((on!(db, revoke_others, &a), on!(db, revoke_others, &a)), (1, 0));
        assert!(ids(on!(db, sessions, T + 3600)).is_empty(), "expired");
        for f in [Failed::SignIn, Failed::StepUp, Failed::PasswordChange] {
            on!(db, failed, f, IP);
        }
        on!(db, set, Setting::Connectors(true), IP);
        on!(db, set, Setting::Mobile(true), IP);
        on!(db, set, Setting::Connectors(false), IP);
        on!(db, set, Setting::Name("Büro Hub"), IP);
        // The audit says the same on both, newest first.
        let tail: Vec<(String, String)> = match db {
            Any::Lite(db) => audit::tail(db, 14),
            Any::Pg(p, s) => audit::pg::tail(p, s, 14),
        }
        .unwrap()
        .into_iter()
        .map(|(_, e, d)| (e, d))
        .collect();
        let short = |c: &str| c.repeat(12);
        let want = [
            ("hub_renamed", ""), ("connectors_enabled", "off"), ("mobile_enabled", "on"), ("connectors_enabled", "on"), ("password_change_failed", ""), ("reauth_failed", ""), ("login_failed", IP),
            ("login", IP), ("password_changed", ""), ("revoke", &short("b")), ("revoke", &short("b")), ("reauth", &short("a")), ("login", IP), ("login", IP),
        ];
        assert_eq!(tail, want.map(|(e, d)| (e.to_owned(), d.to_owned())));
    }

    #[test]
    fn sign_in_on_sqlite() {
        let dir = crate::db::tests::temp("store-auth");
        let opened = crate::db::open(&dir, None).unwrap();
        let mut db = opened.db.take();
        assert_eq!(owner(&db).unwrap(), None);
        assert!(create_owner(&mut db, "owner", "hash-1", T).unwrap() && !create_owner(&mut db, "other", "hash-9", T).unwrap());
        let mut db = Any::Lite(db);
        story(&mut db);
        let Any::Lite(db) = db else { unreachable!() };
        let hub: (String, i64, i64, i64) = db.query_row("SELECT name, connectors_enabled, mobile_enabled, rev FROM hub", [], |r| Ok((r.get(0)?, r.get(1)?, r.get(2)?, r.get(3)?))).unwrap();
        assert_eq!(hub, ("Büro Hub".into(), 0, 1, 5));
        let _ = std::fs::remove_dir_all(dir);
    }

    #[test]
    fn sign_in_on_postgres() {
        let Some(p) = crate::store::tests::postgres() else { return };
        let scope = p.scope.clone();
        let mut db = Any::Pg(p, scope.clone());
        story(&mut db);
        let Any::Pg(p, _) = db else { unreachable!() };
        assert_eq!(super::pg::settings(&p, &scope).unwrap(), ("Büro Hub".into(), false, true, 5));
        // Another person: no owner, no session, no setting, and nothing of the audit.
        let other = Scope { user: crate::store::tests::OTHER.into(), org: scope.org.clone() };
        let a = "a".repeat(64);
        assert_eq!((super::pg::session(&p, &other, &a).unwrap(), super::pg::sessions(&p, &other, T).unwrap().len(), audit::pg::tail(&p, &other, 5).unwrap().len()), (None, 0, 0));
        assert!(!super::pg::change_password(&p, &other, &a, "hash-2", "stolen", IP).unwrap());
        assert!(super::pg::set(&p, &other, Setting::Mobile(false), IP).is_err());
        assert_eq!(super::pg::owner(&p, &scope).unwrap().unwrap().hash, "hash-2");
        assert_eq!(super::pg::revoke_others(&p, &other, "x").unwrap(), 0);
        assert!(!super::pg::session(&p, &scope, &a).unwrap().unwrap().revoked);
    }
}
