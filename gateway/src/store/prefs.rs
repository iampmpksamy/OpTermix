//! Shared preferences: SQLite `prefs`, PostgreSQL `identity.user_preferences`. What a preference means and which keys
//! exist is in `crate::prefs`; here is only how rows are read and changed.

use crate::db::{self, Audit};
use crate::prefs::{Actor, Changed};
use anyhow::Result;
use optermix_protocol::prefs as rp;
use optermix_protocol::wire_connector::{PrefChange, PrefResult};
use rusqlite::{Connection, OptionalExtension, params};
use serde_json::Value;

/// Every stored key with its value and rev, also keys that are never shown.
pub fn all(db: &Connection) -> Result<Vec<(String, Value, u64)>> {
    let mut q = db.prepare("SELECT key, value, rev FROM prefs ORDER BY key")?;
    let rows = q.query_map([], |r| Ok((r.get::<_, String>(0)?, r.get::<_, String>(1)?, r.get::<_, i64>(2)?)))?;
    rows.map(|r| r.map(|(k, v, rev)| (k, serde_json::from_str(&v).unwrap_or(Value::Null), rev.max(0) as u64)).map_err(Into::into)).collect()
}

/// One key's value and rev (`null`, 0 for a key never written).
pub fn current(db: &Connection, key: &str) -> Result<(Value, u64)> {
    let row: Option<(String, i64)> = db.query_row("SELECT value, rev FROM prefs WHERE key = ?1", params![key], |r| Ok((r.get(0)?, r.get(1)?))).optional()?;
    Ok(match row {
        Some((v, rev)) => (serde_json::from_str(&v).unwrap_or(Value::Null), rev.max(0) as u64),
        None => (Value::Null, 0),
    })
}

/// The compare-and-set rule of one key: the answer, and the rev to store when it is a change.
fn decide(c: &PrefChange, cur: Value, rev: u64) -> (PrefResult, Option<u64>) {
    if rp::same(&c.key, &c.value, &cur) {
        // Nothing to choose between: the Hub already holds this preference.
        (PrefResult { key: c.key.clone(), ok: true, rev, current: None }, None)
    } else if c.base_rev == rev {
        (PrefResult { key: c.key.clone(), ok: true, rev: rev + 1, current: None }, Some(rev + 1))
    } else {
        (PrefResult { key: c.key.clone(), ok: false, rev, current: Some(cur) }, None)
    }
}

fn keys(changed: &[Changed]) -> Vec<&str> {
    changed.iter().map(|c| c.key.as_str()).collect()
}

/// Applies already-checked changes in one transaction, with one audit event (keys only) when any key changed.
pub fn apply(db: &mut Connection, changes: &[PrefChange], actor: Actor<'_>, now: u64) -> Result<(Vec<PrefResult>, Vec<Changed>)> {
    let tx = db.transaction()?;
    let (mut results, mut changed) = (Vec::with_capacity(changes.len()), Vec::new());
    for c in changes {
        let (cur, rev) = current(&tx, &c.key)?;
        let (result, next) = decide(c, cur, rev);
        if let Some(next) = next {
            tx.execute(
                "INSERT INTO prefs (key, value, rev, updated, updated_by) VALUES (?1, ?2, ?3, ?4, ?5) \
                 ON CONFLICT(key) DO UPDATE SET value = excluded.value, rev = excluded.rev, updated = excluded.updated, updated_by = excluded.updated_by",
                params![c.key, c.value.to_string(), next as i64, now as i64, actor.updated_by()],
            )?;
            changed.push(Changed { key: c.key.clone(), value: c.value.clone(), rev: next });
        }
        results.push(result);
    }
    if !changed.is_empty() {
        let (who, machine, ip) = actor.audit();
        db::audit(&tx, &Audit { event: "prefs_changed", detail: &keys(&changed).join(","), actor: &who, machine_id: machine, ip })?;
    }
    tx.commit()?;
    Ok((results, changed))
}

/// The same three operations on PostgreSQL.
#[allow(dead_code)] // until the cutover (S4c)
pub mod pg {
    use super::*;
    use crate::store::pg::{Event, Pg, Scope, audit};
    use anyhow::Context;
    use serde_json::json;
    use sqlx::Row as _;
    use sqlx::postgres::{PgConnection, PgRow};

    fn value_rev(r: &PgRow, at: usize) -> Result<(Value, u64)> {
        let (v, rev): (String, i64) = (r.try_get(at)?, r.try_get(at + 1)?);
        Ok((serde_json::from_str(&v)?, rev.max(0) as u64))
    }

    pub fn all(pg: &Pg, scope: &Scope) -> Result<Vec<(String, Value, u64)>> {
        pg.tx(scope, |c| {
            Box::pin(async move {
                let rows = sqlx::query("SELECT key, value::text, rev FROM identity.user_preferences ORDER BY key COLLATE \"C\"").fetch_all(c).await?;
                rows.iter().map(|r| value_rev(r, 1).and_then(|(v, rev)| Ok((r.try_get(0)?, v, rev)))).collect()
            })
        })
    }

    async fn locked(c: &mut PgConnection, key: &str) -> Result<(Value, u64)> {
        let row = sqlx::query("SELECT value::text, rev FROM identity.user_preferences WHERE key = $1 FOR UPDATE").bind(key).fetch_optional(c).await?;
        row.map_or(Ok((Value::Null, 0)), |r| value_rev(&r, 0))
    }

    pub fn current(pg: &Pg, scope: &Scope, key: &str) -> Result<(Value, u64)> {
        let key = key.to_owned();
        pg.tx(scope, move |c| Box::pin(async move { locked(c, &key).await }))
    }

    pub fn apply(pg: &Pg, scope: &Scope, changes: &[PrefChange], actor: Actor<'_>, now: u64) -> Result<(Vec<PrefResult>, Vec<Changed>)> {
        let changes = changes.to_vec();
        let by = actor.updated_by();
        let (who, machine, ip) = actor.audit();
        let (machine, ip) = (machine.map(str::to_owned), ip.to_owned());
        pg.tx(scope, move |c| {
            Box::pin(async move {
                let (mut results, mut changed) = (Vec::with_capacity(changes.len()), Vec::new());
                for ch in &changes {
                    let (cur, rev) = locked(c, &ch.key).await?;
                    let (result, next) = decide(ch, cur, rev);
                    if let Some(next) = next {
                        // The WHERE keeps the rule true even if another session wrote the key's first value meanwhile.
                        let done = sqlx::query(
                            "INSERT INTO identity.user_preferences AS p (user_id, key, value, rev, updated_at, updated_by) VALUES (optermix.setting_user(), $1, $2::jsonb, $3, to_timestamp($4 / 1000.0), $5)
                             ON CONFLICT (user_id, key) DO UPDATE SET value = excluded.value, rev = excluded.rev, updated_at = excluded.updated_at, updated_by = excluded.updated_by WHERE p.rev = excluded.rev - 1",
                        )
                        .bind(&ch.key)
                        .bind(ch.value.to_string())
                        .bind(next as i64)
                        .bind(now as i64)
                        .bind(&by)
                        .execute(&mut *c)
                        .await
                        .context("store a preference")?;
                        anyhow::ensure!(done.rows_affected() == 1, "a preference changed during the write");
                        changed.push(Changed { key: ch.key.clone(), value: ch.value.clone(), rev: next });
                    }
                    results.push(result);
                }
                if !changed.is_empty() {
                    audit(c, Event { event_type: "preferences.changed", outcome: "success", actor: &who, machine_id: machine.as_deref(), ip: &ip, detail: json!({"keys": keys(&changed)}) }).await?;
                }
                Ok((results, changed))
            })
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::store::pg::{Pg, Scope};
    use optermix_protocol::ids::{IdKind, new_id};
    use serde_json::json;

    /// The two databases behind one face: the same steps must give the same answers.
    enum Any {
        Lite(Connection),
        Pg(Pg, Scope),
    }

    impl Any {
        fn apply(&mut self, c: &[PrefChange], a: Actor<'_>) -> (Vec<PrefResult>, Vec<Changed>) {
            match self {
                Any::Lite(db) => apply(db, c, a, 1_700_000_000_123),
                Any::Pg(pg, s) => pg::apply(pg, s, c, a, 1_700_000_000_123),
            }
            .unwrap()
        }
        fn all(&self) -> Vec<(String, Value, u64)> {
            match self {
                Any::Lite(db) => all(db),
                Any::Pg(pg, s) => pg::all(pg, s),
            }
            .unwrap()
        }
        fn current(&self, k: &str) -> (Value, u64) {
            match self {
                Any::Lite(db) => current(db, k),
                Any::Pg(pg, s) => pg::current(pg, s, k),
            }
            .unwrap()
        }
    }

    fn ch(key: &str, value: Value, base_rev: u64) -> PrefChange {
        PrefChange { key: key.into(), value, base_rev }
    }

    const OWNER: Actor<'static> = Actor::Owner { session_tag: "0123abcd", ip: "192.0.2.1" };

    fn story(db: &mut Any) {
        assert_eq!((db.all(), db.current("theme")), (vec![], (Value::Null, 0)));
        let (r, changed) = db.apply(&[ch("theme", json!("ink"), 0), ch("font", json!("Mono ✦ \"x\""), 0)], OWNER);
        assert!(r.iter().all(|x| x.ok && x.rev == 1) && changed.len() == 2, "{r:?}");
        let (dv, mc) = (new_id(IdKind::Device), new_id(IdKind::Machine));
        let (r, changed) = db.apply(&[ch("theme", json!("paper"), 0), ch("font", json!("Other"), 1)], Actor::Device { device_id: &dv, machine_id: &mc, ip: "" });
        assert_eq!((r[0].ok, r[0].rev, r[0].current.clone()), (false, 1, Some(json!("ink"))));
        assert_eq!((r[1].ok, r[1].rev, changed.len()), (true, 2, 1));
        // The value it holds already: ok whatever the base, no new rev. One key twice: the second sees the first.
        let (r, changed) = db.apply(&[ch("theme", json!("ink"), 7), ch("terminal_line_height", json!(1.2), 0), ch("terminal_line_height", Value::Null, 1)], OWNER);
        assert_eq!((r[0].rev, r[1].rev, r[2].rev, r.iter().all(|x| x.ok), changed.len()), (1, 1, 2, true, 2));
        assert_eq!(db.all(), vec![("font".into(), json!("Other"), 2), ("terminal_line_height".into(), Value::Null, 2), ("theme".into(), json!("ink"), 1)]);
        assert_eq!(db.current("font"), (json!("Other"), 2));
    }

    #[test]
    fn preferences_on_sqlite() {
        let dir = crate::db::tests::temp("store-prefs");
        let opened = crate::db::open(&dir, None).unwrap();
        story(&mut Any::Lite(std::mem::replace(&mut *opened.db.lock(), Connection::open_in_memory().unwrap())));
        let _ = std::fs::remove_dir_all(dir);
    }

    /// Needs a throwaway database: scripts/m13/store-test.sh sets the address.
    #[test]
    fn preferences_on_postgres() {
        let Ok(url) = std::env::var("OPTERMIX_TEST_PG") else {
            assert!(std::env::var("CI_STORE_TEST").is_err(), "the store test has no database");
            return eprintln!("skipped: no OPTERMIX_TEST_PG");
        };
        let pg = Pg::open(&url).unwrap();
        let scope = pg.scope.clone();
        let mut db = Any::Pg(pg, scope.clone());
        story(&mut db);
        let Any::Pg(pg, _) = db else { unreachable!() };
        // A failure rolls everything back: this device id cannot be written to the audit.
        assert!(super::pg::apply(&pg, &scope, &[ch("theme", json!("moss"), 1)], Actor::Device { device_id: "not-an-id", machine_id: "mc_x", ip: "" }, 1).is_err());
        assert_eq!(super::pg::current(&pg, &scope, "theme").unwrap(), (json!("ink"), 1));
        // Another person reads nothing and writes nothing.
        let other = Scope { user: "00000000-0000-7000-8000-000000000099".into(), org: scope.org.clone() };
        assert!(super::pg::all(&pg, &other).unwrap().is_empty());
        assert!(super::pg::apply(&pg, &other, &[ch("theme", json!("moss"), 0)], OWNER, 1).is_err());
        // A lost connection: that call fails, the next one signs in again.
        let cut = pg.tx::<(), _>(&scope, |c| Box::pin(async move { sqlx::query("SELECT pg_terminate_backend(pg_backend_pid())").execute(c).await.map(|_| ()).map_err(Into::into) }));
        assert!(cut.is_err());
        assert_eq!(super::pg::current(&pg, &scope, "font").unwrap(), (json!("Other"), 2));
        // Usable from inside the async runtime as well, as the Hub's handlers will.
        tokio::runtime::Runtime::new().unwrap().block_on(async { assert_eq!(super::pg::all(&pg, &scope).unwrap().len(), 3) });
    }
}
