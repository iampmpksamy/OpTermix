//! OpTermix M13-S4b (#109): the Hub's storage operations, one function per operation, for SQLite and for PostgreSQL.
//!
//! **The Hub runs on SQLite only.** The areas move here one by one; PostgreSQL is reached by the tests until every area
//! is here and the cutover (S4c) switches it on.
//!
//! What must not change (many callers rely on it): the Hub writes through ONE connection at a time, and publishes a
//! change on its bus while it still holds that connection, so clients see changes in commit order. PostgreSQL therefore
//! gets the same shape: one session behind the same lock, and every operation is one blocking call and one transaction.
//! The caller's thread waits, as it does for SQLite today.

pub mod audit;
pub mod auth;
pub mod devices;
pub mod grants;
pub mod groups;
pub mod hub;
pub mod machines;
pub mod ops;
pub mod pairing;
pub mod phones;
pub mod prefs;
pub mod rights;
pub mod sightings;
pub mod vault;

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
        Some(super::pg::Pg::open(&url, || anyhow::bail!("the test database has no owner")).unwrap())
    }
}

// Used by the tests only until the cutover.
#[allow(dead_code)]
pub mod pg {
    use anyhow::{Context, Result, anyhow};
    use futures_util::future::BoxFuture;
    use optermix_protocol::ids::IdKind;
    use sqlx::postgres::{PgConnectOptions, PgConnection};
    use sqlx::{Connection as _, Row as _};
    use std::str::FromStr;
    use std::sync::mpsc;
    use std::time::{Duration, Instant};
    use tokio::runtime::Runtime;

    /// The person and the organization a call acts for. PostgreSQL checks the membership itself (row-level security).
    #[derive(Clone, Debug)]
    pub struct Scope {
        pub user: String,
        pub org: String,
    }

    type Job = Box<dyn FnOnce(&Runtime, &mut PgConnection) -> Fate + Send>;

    /// The identity a new Hub writes into an empty database.
    pub struct NewHub {
        pub hub_id: String,
        pub name: String,
        pub public_key: Vec<u8>,
    }

    /// What a job says about the connection it used.
    enum Fate {
        Good,
        Lost,
    }

    /// One PostgreSQL session on a thread of its own, so that code inside and outside the async runtime can use it.
    pub struct Pg {
        jobs: mpsc::Sender<Job>,
        pub scope: Scope,
        upkeep: PgConnectOptions,
    }

    const CONNECT: Duration = Duration::from_secs(5);
    /// Longer than the server's own limit for a statement, so that this one is reached only when the server is silent.
    const ANSWER: Duration = Duration::from_secs(25);
    /// After a failed sign-in, calls fail at once for this long instead of each waiting for the next one.
    const PAUSE: Duration = Duration::from_secs(2);

    /// A server that stopped answering counts as a lost connection.
    async fn within<T>(f: impl Future<Output = Result<T>>) -> Result<T> {
        match tokio::time::timeout(ANSWER, f).await {
            Ok(r) => r,
            Err(_) => Err(sqlx::Error::Io(std::io::Error::new(std::io::ErrorKind::TimedOut, "PostgreSQL does not answer")).into()),
        }
    }

    fn lost(e: &sqlx::Error) -> bool {
        matches!(e, sqlx::Error::Io(_) | sqlx::Error::Protocol(_) | sqlx::Error::WorkerCrashed) || e.as_database_error().and_then(|d| d.code()).is_some_and(|c| c.starts_with("57P") || c.starts_with("08"))
    }

    impl Pg {
        /// Signs in as `optermix_app` and refuses a database or role that is not safe to serve from. `new` is asked only when
        /// the database has no Hub yet.
        pub fn open(url: &str, new: impl FnOnce() -> Result<NewHub> + Send + 'static) -> Result<Pg> {
            // The server ends what takes too long; [`within`] gives up on a server that does not answer at all.
            let options = PgConnectOptions::from_str(url).map_err(|_| anyhow!("the PostgreSQL address is not valid"))?.application_name("optermix-hub");
            let upkeep = options.clone();
            let options = options.options([("statement_timeout", "20000"), ("lock_timeout", "10000"), ("idle_in_transaction_session_timeout", "60000")]);
            let (jobs, inbox) = mpsc::channel::<Job>();
            let (ready, opened) = mpsc::channel();
            std::thread::Builder::new().name("postgres".into()).spawn(move || {
                let rt = match tokio::runtime::Builder::new_current_thread().enable_all().build() {
                    Ok(rt) => rt,
                    Err(e) => return drop(ready.send(Err(anyhow!(e)))),
                };
                let mut conn = match rt.block_on(start(&options, Some(new))) {
                    Ok((c, scope)) => {
                        let _ = ready.send(Ok(scope));
                        Some(c)
                    }
                    Err(e) => return drop(ready.send(Err(e))),
                };
                let mut tried = None;
                while let Ok(job) = inbox.recv() {
                    if conn.is_none() && !tried.is_some_and(|t: Instant| t.elapsed() < PAUSE) {
                        // The safety check runs again: the role or the schema may have changed meanwhile.
                        conn = rt.block_on(start(&options, None::<fn() -> Result<NewHub>>)).map(|(c, _)| c).inspect_err(|e| tracing::warn!("PostgreSQL: {e:#}")).ok();
                        tried = conn.is_none().then(Instant::now);
                    }
                    // Without a connection the job is dropped; its caller gets an error. So does the caller of a job that
                    // panics: its connection is given up with whatever it had begun, and the thread goes on.
                    if let Some(c) = &mut conn
                        && matches!(std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| job(&rt, c))), Ok(Fate::Lost) | Err(_))
                    {
                        conn = None;
                    }
                }
            })?;
            let scope = opened.recv().context("the PostgreSQL thread ended")??;
            Ok(Pg { jobs, scope, upkeep })
        }

        /// The daily work, on a session of its own because it may take minutes: the months ahead, what is due to expire, and whether the
        /// audit chains are whole. Returns lines for the log; an error means that something was not done.
        pub fn upkeep(&self) -> impl FnOnce() -> Result<Vec<String>> + Send + 'static {
            let options = self.upkeep.clone();
            move || {
                let rt = tokio::runtime::Builder::new_current_thread().enable_all().build()?;
                rt.block_on(async {
                    let mut c = tokio::time::timeout(CONNECT, PgConnection::connect_with(&options)).await.context("PostgreSQL does not answer")??;
                    sqlx::query("SET statement_timeout = '30min'").execute(&mut c).await?;
                    // First: without them nothing can be written soon.
                    let made: i32 = sqlx::query("SELECT platform.make_months_ahead()").fetch_one(&mut c).await?.try_get(0)?;
                    let mut said = if made > 0 { vec![format!("made {made} monthly partition(s)")] } else { Vec::new() };
                    for r in sqlx::query("SELECT data_class, sum(removed)::bigint FROM optermix.run_retention() GROUP BY data_class HAVING sum(removed) > 0").fetch_all(&mut c).await? {
                        said.push(format!("removed {} expired row(s): {}", r.try_get::<i64, _>(1)?, r.try_get::<String, _>(0)?));
                    }
                    let bad = sqlx::query("SELECT chain_id::text, problem FROM optermix.verify_audit() WHERE problem IS NOT NULL").fetch_all(&mut c).await?;
                    if let Some(r) = bad.first() {
                        return Err(anyhow!("the audit chain {} has a problem: {}", r.try_get::<String, _>(0)?, r.try_get::<String, _>(1)?));
                    }
                    said.push("done: the months ahead exist, the audit chains are whole".into());
                    Ok(said)
                })
            }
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
            let job: Job = Box::new(move |rt, c| {
                let r = rt.block_on(within(async {
                    let mut tx = c.begin().await?;
                    name(&mut tx, &scope).await?;
                    let v = f(&mut tx).await?;
                    tx.commit().await?;
                    Ok(v)
                }));
                finish(r, answer)
            });
            self.jobs.send(job).map_err(|_| anyhow!("the PostgreSQL thread ended"))?;
            wait.recv().map_err(|_| anyhow!("PostgreSQL is not reachable"))?
        }

        /// As [`Pg::tx`], for rules that are written once for both databases: `f` runs on the session's thread and takes one
        /// step at a time. Its own error type is kept; the outer error is the database's.
        pub fn steps<T, E, F>(&self, scope: &Scope, f: F) -> Result<Result<T, E>>
        where
            T: Send + 'static,
            E: Send + 'static,
            F: FnOnce(&mut PgTx<'_>) -> Result<T, E> + Send + 'static,
        {
            let (answer, wait) = mpsc::channel();
            let scope = scope.clone();
            let job: Job = Box::new(move |rt, c| {
                let r = (|| {
                    let mut tx = rt.block_on(within(async { Ok(c.begin().await?) }))?;
                    rt.block_on(within(name(&mut tx, &scope)))?;
                    let v = f(&mut PgTx { rt, c: &mut tx });
                    // a refusal changes nothing, like an error
                    if v.is_ok() { rt.block_on(within(async { Ok(tx.commit().await?) }))? } else { rt.block_on(within(async { Ok(tx.rollback().await?) }))? }
                    Ok(v)
                })();
                finish(r, answer)
            });
            self.jobs.send(job).map_err(|_| anyhow!("the PostgreSQL thread ended"))?;
            wait.recv().map_err(|_| anyhow!("PostgreSQL is not reachable"))?
        }
    }

    /// A transaction taken step by step, on the session's own thread.
    pub struct PgTx<'a> {
        rt: &'a Runtime,
        c: &'a mut PgConnection,
    }

    impl PgTx<'_> {
        pub fn run<T>(&mut self, f: impl AsyncFnOnce(&mut PgConnection) -> Result<T>) -> Result<T> {
            self.rt.block_on(within(f(self.c)))
        }
    }

    /// Says for whom the transaction acts.
    async fn name(c: &mut PgConnection, scope: &Scope) -> Result<()> {
        sqlx::query("SELECT set_config('optermix.user_id', $1, true), set_config('optermix.org_id', $2, true)").bind(&scope.user).bind(&scope.org).execute(c).await?;
        Ok(())
    }

    fn finish<T>(r: Result<T>, answer: mpsc::Sender<Result<T>>) -> Fate {
        let fate = match &r {
            Err(e) if e_lost(e) => Fate::Lost,
            _ => Fate::Good,
        };
        let _ = answer.send(r);
        fate
    }

    fn e_lost(e: &anyhow::Error) -> bool {
        e.chain().filter_map(|c| c.downcast_ref::<sqlx::Error>()).any(lost)
    }

    async fn start(options: &PgConnectOptions, new: Option<impl FnOnce() -> Result<NewHub>>) -> Result<(PgConnection, Scope)> {
        let mut c = tokio::time::timeout(CONNECT, PgConnection::connect_with(options)).await.context("PostgreSQL does not answer")?.context("cannot sign in to PostgreSQL")?;
        crate::pg_schema::check(&mut c).await?;
        // A Hub that was off for months starts with this month's partition missing.
        sqlx::query("SELECT platform.make_months_ahead()").execute(&mut c).await.context("cannot make the monthly partitions")?;
        let problems: Vec<String> = sqlx::query("SELECT optermix.startup_problems()").fetch_all(&mut c).await.context("the start-up check cannot run")?.iter().map(|r| r.try_get(0)).collect::<Result<_, _>>()?;
        if !problems.is_empty() {
            return Err(anyhow!("PostgreSQL is not safe to use: {}", problems.join("; ")));
        }
        // The first organization and its owner: what the import made (MIGRATION-PLAN.md section 3.1).
        const OWNER: &str = "SELECT user_id::text, organization_id::text FROM optermix.first_owner()";
        let mut r = sqlx::query(OWNER).fetch_optional(&mut c).await?;
        if r.is_none()
            && let Some(new) = new
        {
            let h = new()?;
            let id = crate::to_postgres::uuid_of(IdKind::Hub, &h.hub_id).context("not a Hub id")?;
            sqlx::query("SELECT optermix.new_hub($1::uuid, $2, $3, $4)").bind(id).bind(crate::store::machines::pg::legacy(&h.hub_id)).bind(h.name).bind(h.public_key).execute(&mut c).await.context("cannot make a new Hub in PostgreSQL")?;
            r = sqlx::query(OWNER).fetch_optional(&mut c).await?;
        }
        let r = r.ok_or_else(|| anyhow!("the database has no active owner"))?;
        Ok((c, Scope { user: r.try_get(0)?, org: r.try_get(1)? }))
    }
}
