//! Operation receipts: which `op_id` ran and what was answered. SQLite `op_log`, PostgreSQL
//! `synchronization.operation_receipts`. The rules a client sees are in `crate::workspace_ops::op_begin`.

use anyhow::Result;
use optermix_protocol::limits;
use rusqlite::{Connection, OptionalExtension, params};
use serde_json::{Value, json};

/// The status of an operation that has not answered yet; otherwise it is the HTTP status of the answer.
pub const RUNNING: &str = "running";
/// The stored status of an operation that was cut short: nobody knows whether it happened.
const UNKNOWN: &str = "202";

/// An operation about to run.
#[derive(Clone, Copy)]
pub struct NewOp<'a> {
    pub op_id: &'a str,
    pub actor: &'a str,
    /// A machine id; other text (none, or the id of the Hub's own core) names no machine.
    pub machine_id: &'a str,
    pub kind: &'a str,
    pub payload_sha256: &'a str,
}

/// When a running operation counts as cut short: it began before this process did, or longer than `stale_ms` ago.
#[derive(Clone, Copy)]
pub struct Clock {
    pub now: u64,
    pub started: u64,
    pub stale_ms: u64,
}

#[derive(Clone, Debug, PartialEq)]
pub struct Receipt {
    pub status: String,
    pub result: Option<Value>,
    pub payload_sha256: String,
}

#[derive(Debug, PartialEq)]
pub enum Begin {
    /// Not seen before: it is held as running now.
    New,
    /// Not seen before and too old to run: nothing was stored.
    NotFresh,
    Seen(Receipt),
}

/// The answer kept for an operation that was cut short.
fn unknown(op_id: &str) -> Value {
    json!({"status": "unknown", "op_id": op_id})
}

/// What to do with a stored receipt: `true` when it was cut short and becomes "unknown".
fn cut_short(r: &Receipt, sha: &str, created: u64, c: Clock) -> bool {
    r.status == RUNNING && r.payload_sha256 == sha && (created < c.started || c.now.saturating_sub(created) > c.stale_ms)
}

/// Looks an operation up and, when it is new and `fresh`, holds it. Receipts older than the time a client may repeat an
/// operation are removed first.
pub fn begin(db: &mut Connection, op: NewOp<'_>, fresh: bool, c: Clock) -> Result<Begin> {
    let tx = db.transaction()?;
    tx.execute("DELETE FROM op_log WHERE created < ?1", params![c.now.saturating_sub(limits::OP_DEDUPE_MS) as i64])?;
    let row = tx
        .query_row("SELECT status, result, payload_sha256, created FROM op_log WHERE op_id = ?1", params![op.op_id], |r| {
            Ok((Receipt { status: r.get(0)?, result: r.get::<_, Option<String>>(1)?.and_then(|t| serde_json::from_str(&t).ok()), payload_sha256: r.get(2)? }, r.get::<_, i64>(3)?.max(0) as u64))
        })
        .optional()?;
    let out = match row {
        None if !fresh => Begin::NotFresh,
        None => {
            tx.execute(
                "INSERT INTO op_log (op_id, actor, machine_id, kind, created, status, result, payload_sha256) VALUES (?1, ?2, ?3, ?4, ?5, ?6, NULL, ?7)",
                params![op.op_id, op.actor, op.machine_id, op.kind, c.now as i64, RUNNING, op.payload_sha256],
            )?;
            Begin::New
        }
        Some((r, created)) if cut_short(&r, op.payload_sha256, created, c) => {
            let body = unknown(op.op_id);
            tx.execute("UPDATE op_log SET status = ?1, result = ?2 WHERE op_id = ?3", params![UNKNOWN, body.to_string(), op.op_id])?;
            Begin::Seen(Receipt { status: UNKNOWN.into(), result: Some(body), ..r })
        }
        Some((r, _)) => Begin::Seen(r),
    };
    tx.commit()?;
    Ok(out)
}

/// Stores the answer.
pub fn finish(db: &Connection, op_id: &str, status: u16, result: &Value) -> Result<()> {
    db.execute("UPDATE op_log SET status = ?1, result = ?2 WHERE op_id = ?3", params![status.to_string(), result.to_string(), op_id])?;
    Ok(())
}

pub fn known(db: &Connection, op_id: &str) -> Result<bool> {
    Ok(db.query_row("SELECT 1 FROM op_log WHERE op_id = ?1", params![op_id], |_| Ok(())).optional()?.is_some())
}

/// Forgets an operation that never left the Hub, unless it was answered.
pub fn forget(db: &Connection, op_id: &str) -> Result<()> {
    db.execute("DELETE FROM op_log WHERE op_id = ?1 AND status = ?2", params![op_id, RUNNING])?;
    Ok(())
}

/// The same operations on PostgreSQL.
#[allow(dead_code)] // until the cutover (S4c)
pub mod pg {
    use super::*;
    use crate::store::pg::{Pg, Scope};
    use crate::to_postgres::uuid_of;
    use optermix_protocol::ids::IdKind;
    use sqlx::Row as _;

    pub fn begin(pg: &Pg, scope: &Scope, op: NewOp<'_>, fresh: bool, c: Clock) -> Result<Begin> {
        let (op_id, actor, kind, sha) = (op.op_id.to_owned(), op.actor.to_owned(), op.kind.to_owned(), op.payload_sha256.to_owned());
        let machine = uuid_of(IdKind::Machine, op.machine_id);
        pg.tx(scope, move |db| {
            Box::pin(async move {
                sqlx::query("DELETE FROM synchronization.operation_receipts WHERE created_at < to_timestamp($1 / 1000.0)").bind(c.now.saturating_sub(limits::OP_DEDUPE_MS) as i64).execute(&mut *db).await?;
                let row = sqlx::query("SELECT status, result::text, payload_sha256, (extract(epoch FROM created_at) * 1000)::bigint FROM synchronization.operation_receipts WHERE op_id = $1 FOR UPDATE")
                    .bind(&op_id)
                    .fetch_optional(&mut *db)
                    .await?;
                let Some(row) = row else {
                    if !fresh {
                        return Ok(Begin::NotFresh);
                    }
                    // An op_id another organization used is an error here, never its answer.
                    sqlx::query(
                        "INSERT INTO synchronization.operation_receipts (op_id, organization_id, actor, machine_id, kind, created_at, status, payload_sha256)
                         VALUES ($1, optermix.setting_org(), $2, $3::uuid, $4, to_timestamp($5 / 1000.0), $6, $7)",
                    )
                    .bind(&op_id)
                    .bind(&actor)
                    .bind(machine)
                    .bind(&kind)
                    .bind(c.now as i64)
                    .bind(RUNNING)
                    .bind(&sha)
                    .execute(&mut *db)
                    .await?;
                    return Ok(Begin::New);
                };
                let r = Receipt { status: row.try_get(0)?, result: row.try_get::<Option<String>, _>(1)?.map(|t| serde_json::from_str(&t)).transpose()?, payload_sha256: row.try_get(2)? };
                if !cut_short(&r, &sha, row.try_get::<i64, _>(3)?.max(0) as u64, c) {
                    return Ok(Begin::Seen(r));
                }
                let body = unknown(&op_id);
                sqlx::query("UPDATE synchronization.operation_receipts SET status = $2, result = $3::jsonb WHERE op_id = $1").bind(&op_id).bind(UNKNOWN).bind(body.to_string()).execute(&mut *db).await?;
                Ok(Begin::Seen(Receipt { status: UNKNOWN.into(), result: Some(body), ..r }))
            })
        })
    }

    pub fn finish(pg: &Pg, scope: &Scope, op_id: &str, status: u16, result: &Value) -> Result<()> {
        let (op_id, result) = (op_id.to_owned(), result.to_string());
        pg.tx(scope, move |db| {
            Box::pin(async move {
                sqlx::query("UPDATE synchronization.operation_receipts SET status = $2, result = $3::jsonb WHERE op_id = $1").bind(op_id).bind(status.to_string()).bind(result).execute(db).await?;
                Ok(())
            })
        })
    }

    pub fn known(pg: &Pg, scope: &Scope, op_id: &str) -> Result<bool> {
        let op_id = op_id.to_owned();
        pg.tx(scope, move |db| Box::pin(async move { Ok(sqlx::query("SELECT 1 FROM synchronization.operation_receipts WHERE op_id = $1").bind(op_id).fetch_optional(db).await?.is_some()) }))
    }

    pub fn forget(pg: &Pg, scope: &Scope, op_id: &str) -> Result<()> {
        let op_id = op_id.to_owned();
        pg.tx(scope, move |db| {
            Box::pin(async move {
                sqlx::query("DELETE FROM synchronization.operation_receipts WHERE op_id = $1 AND status = $2").bind(op_id).bind(RUNNING).execute(db).await?;
                Ok(())
            })
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::store::pg::{Pg, Scope};
    use optermix_protocol::ids::{IdKind, new_id};

    enum Any {
        Lite(Connection),
        Pg(Pg, Scope),
    }

    impl Any {
        fn begin(&mut self, op: NewOp<'_>, fresh: bool, now: u64) -> Begin {
            let c = Clock { now, started: T, stale_ms: 120_000 };
            match self {
                Any::Lite(db) => begin(db, op, fresh, c),
                Any::Pg(pg, s) => pg::begin(pg, s, op, fresh, c),
            }
            .unwrap()
        }
        fn finish(&self, id: &str, status: u16, v: &Value) {
            match self {
                Any::Lite(db) => finish(db, id, status, v),
                Any::Pg(pg, s) => pg::finish(pg, s, id, status, v),
            }
            .unwrap()
        }
        fn known(&self, id: &str) -> bool {
            match self {
                Any::Lite(db) => known(db, id),
                Any::Pg(pg, s) => pg::known(pg, s, id),
            }
            .unwrap()
        }
        fn forget(&self, id: &str) {
            match self {
                Any::Lite(db) => forget(db, id),
                Any::Pg(pg, s) => pg::forget(pg, s, id),
            }
            .unwrap()
        }
    }

    /// The start of "this process".
    const T: u64 = 1_700_000_000_000;

    fn op<'a>(op_id: &'a str, machine_id: &'a str, sha: &'a str) -> NewOp<'a> {
        NewOp { op_id, actor: "owner", machine_id, kind: "workspace.edit", payload_sha256: sha }
    }

    fn story(db: &mut Any) {
        let id = |_: u8| new_id(IdKind::Op);
        let (a, b, c, d, mc) = (id(1), id(2), id(3), id(4), new_id(IdKind::Machine));
        // Too old to run: nothing is stored. Then new, running, answered; a repeat gets the answer whatever its age.
        assert_eq!((db.begin(op(&a, &mc, "s1"), false, T + 1), db.known(&a)), (Begin::NotFresh, false));
        assert_eq!((db.begin(op(&a, &mc, "s1"), true, T + 1), db.known(&a)), (Begin::New, true));
        let running = Receipt { status: "running".into(), result: None, payload_sha256: "s1".into() };
        assert_eq!(db.begin(op(&a, &mc, "s1"), true, T + 2), Begin::Seen(running.clone()));
        let answer = json!({"ok": true, "id": "w1", "n": 1.5, "text": "ünï \"x\"", "none": null});
        db.finish(&a, 201, &answer);
        assert_eq!(db.begin(op(&a, &mc, "s1"), false, T + 3), Begin::Seen(Receipt { status: "201".into(), result: Some(answer.clone()), payload_sha256: "s1".into() }));
        // Another body under the same id: the caller sees the stored one, nothing changes.
        assert_eq!(db.begin(op(&a, &mc, "other"), true, T + 3), Begin::Seen(Receipt { status: "201".into(), result: Some(answer), payload_sha256: "s1".into() }));
        // Running for too long, or since before this process: unknown, and it stays so. No machine, and a core's id.
        assert_eq!(db.begin(op(&b, "", "s1"), true, T + 10), Begin::New);
        assert_eq!(db.begin(op(&b, "", "s1"), true, T + 10 + 120_000), Begin::Seen(running.clone()));
        let gone = Begin::Seen(Receipt { status: "202".into(), result: Some(json!({"status": "unknown", "op_id": b})), payload_sha256: "s1".into() });
        assert_eq!(db.begin(op(&b, "", "s1"), true, T + 11 + 120_000), gone);
        assert_eq!(db.begin(op(&b, "", "s1"), false, T + 11 + 120_000), gone);
        assert_eq!(db.begin(op(&c, &"5f".repeat(16), "s1"), true, T - 5), Begin::New);
        assert!(matches!(db.begin(op(&c, &"5f".repeat(16), "s1"), true, T + 5), Begin::Seen(Receipt { status, .. }) if status == "202"));
        // Forgotten only while it runs.
        assert_eq!(db.begin(op(&d, &mc, "s1"), true, T + 20), Begin::New);
        db.forget(&d);
        db.forget(&a);
        assert_eq!((db.known(&d), db.known(&a)), (false, true));
        // A day later the old receipts are gone, the new one stays.
        assert_eq!(db.begin(op(&d, &mc, "s1"), true, T + limits::OP_DEDUPE_MS + 5), Begin::New);
        assert_eq!((db.known(&a), db.known(&c), db.known(&b), db.known(&d)), (false, false, true, true));
    }

    #[test]
    fn receipts_on_sqlite() {
        let dir = crate::db::tests::temp("store-ops");
        let opened = crate::db::open(&dir, None).unwrap();
        story(&mut Any::Lite(std::mem::replace(&mut *opened.db.lock(), Connection::open_in_memory().unwrap())));
        let _ = std::fs::remove_dir_all(dir);
    }

    #[test]
    fn receipts_on_postgres() {
        let Some(pg) = crate::store::tests::postgres() else { return };
        let scope = pg.scope.clone();
        let mut db = Any::Pg(pg, scope.clone());
        story(&mut db);
        // Someone outside the organization neither finds a receipt nor writes one.
        let Any::Pg(pg, _) = db else { unreachable!() };
        let (mine, theirs, c) = (new_id(IdKind::Op), new_id(IdKind::Op), Clock { now: T, started: T, stale_ms: 1 });
        assert_eq!(super::pg::begin(&pg, &scope, op(&mine, "", "s"), true, c).unwrap(), Begin::New);
        let other = Scope { user: crate::store::tests::OTHER.into(), org: scope.org.clone() };
        assert!(!super::pg::known(&pg, &other, &mine).unwrap());
        assert!(super::pg::begin(&pg, &other, op(&mine, "", "s"), true, c).is_err() && super::pg::begin(&pg, &other, op(&theirs, "", "s"), true, c).is_err());
        super::pg::forget(&pg, &other, &mine).unwrap();
        assert!(super::pg::known(&pg, &scope, &mine).unwrap());
    }
}
