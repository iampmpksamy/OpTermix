//! M13-S5 (#110): the schema of the PostgreSQL database. `optermix-hub migrate-postgres` applies the migrations that are missing, in
//! order, each in one transaction and recorded with its SHA-256; the Hub starts only on exactly the schema it was built for.

use anyhow::{Context, Result, bail};
use sha2::{Digest, Sha256};
use sqlx::postgres::{PgConnectOptions, PgConnection};
use sqlx::{AssertSqlSafe, Connection as _, Row as _};
use std::str::FromStr;

macro_rules! migrations {
    ($($name:literal),* $(,)?) => { &[$(($name, include_str!(concat!("../migrations/", $name, ".sql")))),*] };
}

/// A released migration is never edited; a change is a new one at the end.
pub const MIGRATIONS: &[(&str, &str)] = migrations![
    "0001_ids_and_context", "0002_schema", "0003_row_security", "0004_partitions_and_checks", "0005_identity_and_emergency_access", "0006_audit_chain_and_retention", "0007_knowledge_and_search", "0008_backup_records",
    "0009_import", "0010_hub_start", "0011_hub_settings", "0012_new_hub", "0013_schema_version", "0014_one_client_per_shared_machine", "0015_second_factor", "0016_upkeep_and_checks", "0017_client_limits", "0018_nas_admin_grant", "0019_machine_tags", "0020_vault_keys",
];

/// The schema this program needs.
pub fn newest() -> &'static str {
    MIGRATIONS[MIGRATIONS.len() - 1].0
}

fn checksum(sql: &str) -> String {
    hex::encode(Sha256::digest(sql))
}

/// The migrations a database has, by the caller's role; none when it is empty.
async fn applied(c: &mut PgConnection) -> Result<Vec<(String, String)>> {
    if !sqlx::query("SELECT to_regclass('platform.schema_migrations') IS NOT NULL").fetch_one(&mut *c).await?.try_get::<bool, _>(0)? {
        return Ok(Vec::new());
    }
    sqlx::query("SELECT version, checksum FROM platform.schema_migrations WHERE kind = 'ddl' ORDER BY version").fetch_all(c).await?.iter().map(|r| Ok((r.try_get(0)?, r.try_get(1)?))).collect()
}

/// How many of [`MIGRATIONS`] a database has. An unknown one, a gap or an edited one is an error.
fn known(have: &[(String, String)]) -> Result<usize> {
    for (i, (version, sum)) in have.iter().enumerate() {
        match MIGRATIONS.get(i) {
            Some((name, _)) if name != version => bail!("the PostgreSQL database has the migration {version} where {name} belongs"),
            Some((_, sql)) if checksum(sql) != *sum => bail!("the migration {version} was applied with another content"),
            Some(_) => {}
            None => bail!("the PostgreSQL database is from a newer Hub ({version}); start that version"),
        }
    }
    Ok(have.len())
}

/// Refuses every schema but this program's own.
pub async fn check(c: &mut PgConnection) -> Result<()> {
    if known(&applied(c).await?)? != MIGRATIONS.len() {
        bail!("the PostgreSQL database is older than this Hub: make a backup, then run optermix-hub migrate-postgres");
    }
    Ok(())
}

/// Brings the database to [`newest`]; `url` signs in as `optermix_migrator`. Returns what was applied.
pub async fn migrate(url: &str) -> Result<Vec<&'static str>> {
    let options = PgConnectOptions::from_str(url).map_err(|_| anyhow::anyhow!("OPTERMIX_HUB_MIGRATE_URL is not a PostgreSQL address"))?;
    let mut c = PgConnection::connect_with(&options).await.context("cannot sign in to PostgreSQL")?;
    let user: String = sqlx::query("SELECT current_user::text").fetch_one(&mut c).await?.try_get(0)?;
    if user != "optermix_migrator" {
        bail!("signed in as {user}; migrations run as optermix_migrator");
    }
    // Two at a time would both see the same gap. The lock ends with the connection.
    sqlx::query("SELECT pg_advisory_lock(7310901)").execute(&mut c).await?;
    let first = known(&applied(&mut c).await?)?;
    let mut done = Vec::new();
    // 0001 runs before the table that records it exists: 0002 records both.
    let mut unrecorded: Vec<(&str, String)> = Vec::new();
    for (name, sql) in &MIGRATIONS[first..] {
        let mut tx = c.begin().await?;
        // The text is part of this program.
        sqlx::raw_sql(AssertSqlSafe(*sql)).execute(&mut *tx).await.with_context(|| format!("migration {name} failed and was undone"))?;
        unrecorded.push((name, checksum(sql)));
        if sqlx::query("SELECT to_regclass('platform.schema_migrations') IS NOT NULL").fetch_one(&mut *tx).await?.try_get::<bool, _>(0)? {
            for (n, sum) in unrecorded.drain(..) {
                sqlx::query("INSERT INTO platform.schema_migrations (version, kind, applied_at, checksum) VALUES ($1, 'ddl', now(), $2)").bind(n).bind(sum).execute(&mut *tx).await?;
            }
        }
        tx.commit().await?;
        done.push(*name);
    }
    Ok(done)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn every_file_is_a_migration() {
        let mut files: Vec<String> = std::fs::read_dir(concat!(env!("CARGO_MANIFEST_DIR"), "/migrations")).unwrap().filter_map(|f| f.unwrap().file_name().to_str()?.strip_suffix(".sql").map(str::to_owned)).collect();
        files.sort();
        assert_eq!(files, MIGRATIONS.iter().map(|m| m.0).collect::<Vec<_>>());
    }

    #[test]
    fn only_a_known_beginning_is_accepted() {
        let all: Vec<_> = MIGRATIONS.iter().map(|(n, s)| (n.to_string(), checksum(s))).collect();
        assert_eq!((known(&[]).unwrap(), known(&all[..3]).unwrap(), known(&all).unwrap()), (0, 3, MIGRATIONS.len()));
        let e = |h: &[(String, String)]| known(h).unwrap_err().to_string();
        assert!(e(&[&all[..], &[("9999_later".into(), "x".into())]].concat()).contains("newer Hub"));
        assert!(e(&[&all[..2], &all[3..]].concat()).contains("belongs"));
        assert!(e(&[(all[0].0.clone(), "x".into())]).contains("another content"));
    }
}
