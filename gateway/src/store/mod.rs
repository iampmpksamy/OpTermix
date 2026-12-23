//! OpTermix M13-S4b (#109): the Hub's storage operations, one function per operation, for SQLite and for PostgreSQL.
//!
//! **The Hub runs on SQLite only.** The areas move here one by one; PostgreSQL is reached by the tests until every area
//! is here and the cutover (S4c) switches it on.
//!
//! What must not change (many callers rely on it): the Hub writes through ONE connection at a time, and publishes a
//! change on its bus while it still holds that connection, so clients see changes in commit order. PostgreSQL therefore
//! gets the same shape: one session behind the same lock, and every operation is one blocking call and one transaction.
//! The caller's thread waits, as it does for SQLite today.

pub mod ops;
pub mod prefs;

#[cfg(test)]
pub mod tests {
    /// A person of scripts/m13/store-test.sh who is in no organization.
    pub const OTHER: &str = "00000000-0000-7000-8000-000000000099";

    /// The throwaway database of scripts/m13/store-test.sh; without its address these tests are skipped.
    pub fn postgres() -> Option<super::pg::Pg> {
        let Ok(url) = std::env::var("OPTERMIX_TEST_PG") else {
            assert!(std::env::var("CI_STORE_TEST").is_err(), "the store test has no database");
            eprintln!("skipped: no OPTERMIX_TEST_PG");
            return None;
        };
        Some(super::pg::Pg::open(&url).unwrap())
    }
}

// Used by the tests only until the cutover.
#[allow(dead_code)]
pub mod pg {
    use anyhow::{Context, Result, anyhow};
    use futures_util::future::BoxFuture;
    use sqlx::postgres::{PgConnectOptions, PgConnection};
    use sqlx::{Connection as _, Row as _};
    use std::str::FromStr;
    use std::sync::mpsc;

    /// The person and the organization a call acts for. PostgreSQL checks the membership itself (row-level security).
    #[derive(Clone, Debug)]
    pub struct Scope {
        pub user: String,
        pub org: String,
    }

    type Job = Box<dyn for<'c> FnOnce(&'c mut PgConnection) -> BoxFuture<'c, Fate> + Send>;

    /// What a job says about the connection it used.
    enum Fate {
        Good,
        Lost,
    }

    /// One PostgreSQL session on a thread of its own, so that code inside and outside the async runtime can use it.
    pub struct Pg {
        jobs: mpsc::Sender<Job>,
        pub scope: Scope,
    }

    fn lost(e: &sqlx::Error) -> bool {
        matches!(e, sqlx::Error::Io(_) | sqlx::Error::Protocol(_) | sqlx::Error::WorkerCrashed) || e.as_database_error().and_then(|d| d.code()).is_some_and(|c| c.starts_with("57P") || c.starts_with("08"))
    }

    impl Pg {
        /// Signs in as `optermix_app` and refuses a database or role that is not safe to serve from.
        pub fn open(url: &str) -> Result<Pg> {
            let options = PgConnectOptions::from_str(url).map_err(|_| anyhow!("the PostgreSQL address is not valid"))?.application_name("optermix-hub");
            let (jobs, inbox) = mpsc::channel::<Job>();
            let (ready, opened) = mpsc::channel();
            std::thread::Builder::new().name("postgres".into()).spawn(move || {
                let rt = match tokio::runtime::Builder::new_current_thread().enable_all().build() {
                    Ok(rt) => rt,
                    Err(e) => return drop(ready.send(Err(anyhow!(e)))),
                };
                let mut conn = match rt.block_on(start(&options)) {
                    Ok((c, scope)) => {
                        let _ = ready.send(Ok(scope));
                        Some(c)
                    }
                    Err(e) => return drop(ready.send(Err(e))),
                };
                while let Ok(job) = inbox.recv() {
                    if conn.is_none() {
                        // The safety check runs again: the role or the schema may have changed meanwhile.
                        conn = rt.block_on(start(&options)).map(|(c, _)| c).inspect_err(|e| tracing::warn!("PostgreSQL: {e:#}")).ok();
                    }
                    // Without a connection the job is dropped; its caller gets an error.
                    if let Some(c) = &mut conn
                        && matches!(rt.block_on(job(c)), Fate::Lost)
                    {
                        conn = None;
                    }
                }
            })?;
            let scope = opened.recv().context("the PostgreSQL thread ended")??;
            Ok(Pg { jobs, scope })
        }

        /// Runs `f` as one transaction in `scope`. An error rolls it back. A commit whose answer was lost is an error too:
        /// the caller must not assume that nothing was written.
        pub fn tx<T, F>(&self, scope: &Scope, f: F) -> Result<T>
        where
            T: Send + 'static,
            F: for<'c> FnOnce(&'c mut PgConnection) -> BoxFuture<'c, Result<T>> + Send + 'static,
        {
            let (answer, wait) = mpsc::channel();
            let scope = scope.clone();
            let job: Job = Box::new(move |c| {
                Box::pin(async move {
                    let r = async {
                        let mut tx = c.begin().await?;
                        sqlx::query("SELECT set_config('optermix.user_id', $1, true), set_config('optermix.org_id', $2, true)").bind(&scope.user).bind(&scope.org).execute(&mut *tx).await?;
                        let v = f(&mut tx).await?;
                        tx.commit().await?;
                        Ok(v)
                    }
                    .await;
                    let fate = match &r {
                        Err(e) if e_lost(e) => Fate::Lost,
                        _ => Fate::Good,
                    };
                    let _ = answer.send(r);
                    fate
                })
            });
            self.jobs.send(job).map_err(|_| anyhow!("the PostgreSQL thread ended"))?;
            wait.recv().map_err(|_| anyhow!("PostgreSQL is not reachable"))?
        }
    }

    fn e_lost(e: &anyhow::Error) -> bool {
        e.chain().filter_map(|c| c.downcast_ref::<sqlx::Error>()).any(lost)
    }

    async fn start(options: &PgConnectOptions) -> Result<(PgConnection, Scope)> {
        let mut c = PgConnection::connect_with(options).await.context("cannot sign in to PostgreSQL")?;
        let problems: Vec<String> = sqlx::query("SELECT optermix.startup_problems()").fetch_all(&mut c).await.context("the start-up check cannot run")?.iter().map(|r| r.try_get(0)).collect::<Result<_, _>>()?;
        if !problems.is_empty() {
            return Err(anyhow!("PostgreSQL is not safe to use: {}", problems.join("; ")));
        }
        // The first organization and its owner: what the import made (MIGRATION-PLAN.md section 3.1).
        let r = sqlx::query("SELECT user_id::text, organization_id::text FROM optermix.first_owner()").fetch_optional(&mut c).await?.ok_or_else(|| anyhow!("the database has no owner; import the Hub's data first"))?;
        Ok((c, Scope { user: r.try_get(0)?, org: r.try_get(1)? }))
    }

    /// A security audit event of the scope's organization. The database sets its place in the chain.
    pub struct Event<'a> {
        pub event_type: &'a str,
        pub outcome: &'a str,
        /// `device:<dv_>` acts as that device; everyone else here is the scope's person.
        pub actor: &'a str,
        pub machine_id: Option<&'a str>,
        pub ip: &'a str,
        pub detail: serde_json::Value,
    }

    pub async fn audit(c: &mut PgConnection, e: Event<'_>) -> Result<()> {
        use crate::to_postgres::uuid_of;
        use optermix_protocol::ids::IdKind;
        let device = match e.actor.strip_prefix("device:") {
            Some(d) => Some(uuid_of(IdKind::Device, d).ok_or_else(|| anyhow!("not a device id"))?),
            None => None,
        };
        let machine = e.machine_id.map(|m| uuid_of(IdKind::Machine, m).ok_or_else(|| anyhow!("not a machine id"))).transpose()?;
        let ip = std::net::IpAddr::from_str(e.ip).ok().map(|i| i.to_string());
        sqlx::query(
            "INSERT INTO activity.security_audit_events (id, received_at, occurred_at, organization_id, event_type, outcome, actor_kind, actor_user_id, actor_device_id, machine_id, source_ip, detail)
             VALUES (uuidv7(), clock_timestamp(), clock_timestamp(), optermix.setting_org(), $1, $2, $3, CASE WHEN $3 = 'user' THEN optermix.setting_user() END, $4::uuid, $5::uuid, $6::inet, $7::jsonb)",
        )
        .bind(e.event_type)
        .bind(e.outcome)
        .bind(if device.is_some() { "device" } else { "user" })
        .bind(device)
        .bind(machine)
        .bind(ip)
        .bind(e.detail.to_string())
        .execute(c)
        .await?;
        Ok(())
    }
}
