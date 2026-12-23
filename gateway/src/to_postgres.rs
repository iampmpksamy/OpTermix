//! OpTermix M13-S4 (#109): the one import of the SQLite database (schema 3) into PostgreSQL
//! (`optermix-hub to-postgres`). Design: design/database/MIGRATION-PLAN.md.
//!
//! - It reads a **verified copy** (a set of `backup.sh`), never the live file, and changes no byte of it.
//! - It writes into an **empty** database whose migrations are applied, in **one transaction**. Every check runs before
//!   the commit, so a failure leaves the target empty.
//! - It never makes a key or an id for an object that exists: ids map to uuids, keys and hashes are copied. The
//!   mapping is SQL (`migrations/import/sqlite3-map.sql`); the comparison here reads the result back and compares it
//!   with the source by its own code.
//! - Named errors (`E_…`) say what stopped it. They name tables, columns and row numbers, never values.

use anyhow::{Context, Result, bail};
use optermix_protocol::ids::{self, IdKind};
use rusqlite::{Connection, OpenFlags, types::ValueRef};
use serde_json::{Value, json};
use sha2::{Digest, Sha256};
use sqlx::postgres::{PgConnectOptions, PgConnection};
use sqlx::{AssertSqlSafe, Connection as _, Executor as _, Row as _};
use std::collections::{BTreeMap, HashMap};
use std::path::{Path, PathBuf};
use std::str::FromStr;

const MAP: &str = include_str!("../migrations/import/sqlite3-map.sql");
/// The newest migration this import was written for.
const TARGET_SCHEMA: &str = "0012_new_hub";
const DAY_MS: i64 = 86_400_000;
/// 2020-01-01: an older audit time is a broken clock, not history.
const OLDEST_S: i64 = 1_577_836_800;

const TABLES: [&str; 15] = [
    "owner", "sessions", "audit", "hub", "devices", "pairing_windows", "pairing_requests", "machines", "machine_cores", "machine_sightings",
    "workspace_cache", "op_log", "prefs", "mobile_devices", "mobile_nonces",
];

pub struct Options {
    pub source: PathBuf,
    pub hub_key: PathBuf,
    pub dry_run: bool,
    pub sign_out_all: bool,
}

/// The uuid of a Hub id: its 16 bytes, or a version 8 uuid made from its text when it carries more than 128 bits
/// (`optermix.wire_to_uuid`; POSTGRESQL-SCHEMA.md section 2). `None` when it is not an id of `kind`.
pub fn uuid_of(kind: IdKind, id: &str) -> Option<String> {
    if !ids::is_id(kind, id) {
        return None;
    }
    let body = &id.as_bytes()[kind.prefix().len()..];
    let mut raw = [0u8; 16];
    if body[0] <= b'7' {
        let n = body.iter().fold(0u128, |n, c| (n << 5) | b"0123456789abcdefghjkmnpqrstvwxyz".iter().position(|x| x == c).unwrap_or(0) as u128);
        raw = n.to_be_bytes();
    } else {
        raw.copy_from_slice(&Sha256::digest(format!("optermix-legacy-id-v1|{id}"))[..16]);
        raw[6] = (raw[6] & 0x0f) | 0x80;
        raw[8] = (raw[8] & 0x3f) | 0x80;
    }
    let h = hex::encode(raw);
    Some(format!("{}-{}-{}-{}-{}", &h[..8], &h[8..12], &h[12..16], &h[16..20], &h[20..]))
}

type Cell = Option<String>;
type Rows = Vec<HashMap<String, Cell>>;

/// A source cell as text (blobs as hex).
fn cell(v: ValueRef<'_>) -> Result<Cell> {
    Ok(match v {
        ValueRef::Null => None,
        ValueRef::Integer(i) => Some(i.to_string()),
        ValueRef::Text(t) => Some(std::str::from_utf8(t).context("not UTF-8")?.to_owned()),
        ValueRef::Blob(b) => Some(hex::encode(b)),
        ValueRef::Real(_) => bail!("a floating-point number"),
    })
}

fn sha256_file(p: &Path) -> Result<String> {
    // read as a whole: the same file is loaded into memory anyway
    Ok(hex::encode(Sha256::digest(std::fs::read(p).with_context(|| format!("read {}", p.display()))?)))
}

fn read_table(src: &Connection, table: &str) -> Result<(Vec<String>, Vec<Vec<Cell>>)> {
    // mobile_nonces has no rowid; its order does not matter
    let order = if table == "mobile_nonces" { "" } else { " ORDER BY rowid" };
    let mut st = src.prepare(&format!("SELECT * FROM {table}{order}"))?;
    let cols: Vec<String> = st.column_names().map(str::to_owned).collect();
    let mut rows = st.query([])?;
    let mut out = Vec::new();
    while let Some(r) = rows.next()? {
        let row = (0..cols.len()).map(|i| cell(r.get_ref(i)?).with_context(|| format!("E_BAD_VALUE: {table}.{} row {}", cols[i], out.len() + 1))).collect::<Result<Vec<_>>>()?;
        out.push(row);
    }
    Ok((cols, out))
}

struct Source {
    tables: BTreeMap<&'static str, (Vec<String>, Vec<Vec<Cell>>)>,
}

impl Source {
    /// One hash of every value in every table: the same for a database and its copy, whatever their files look like.
    fn content_sha256(&self) -> String {
        let mut all = Sha256::new();
        for (t, (cols, rows)) in &self.tables {
            let mut lines: Vec<String> = rows.iter().map(|r| json!(r).to_string()).collect();
            lines.sort_unstable();
            all.update(format!("{t} {} {}\n", cols.join(","), lines.len()));
            for l in &lines {
                all.update(l);
                all.update("\n");
            }
        }
        hex::encode(all.finalize())
    }
    fn rows(&self, t: &str) -> Rows {
        let (cols, rows) = &self.tables[t];
        rows.iter().map(|r| cols.iter().cloned().zip(r.iter().cloned()).collect()).collect()
    }
    fn column(&self, t: &str, c: &str) -> Vec<Cell> {
        let (cols, rows) = &self.tables[t];
        let i = cols.iter().position(|x| x == c).unwrap_or_else(|| panic!("no column {t}.{c}"));
        rows.iter().map(|r| r[i].clone()).collect()
    }
}

/// Stage 1: opens the copy read-only and checks everything that can be checked without the target.
fn read_source(o: &Options, live_dir: &Path) -> Result<Source> {
    let path = o.source.canonicalize().with_context(|| format!("no file {}", o.source.display()))?;
    if live_dir.canonicalize().is_ok_and(|d| path.starts_with(&d) && path.parent() == Some(d.as_path())) {
        bail!("E_LIVE_PATH: {} is in the Hub's data folder; import a copy made by backup.sh", path.display());
    }
    for side in ["-wal", "-journal"] {
        let mut s = path.clone().into_os_string();
        s.push(side);
        if std::fs::metadata(&s).is_ok_and(|m| m.len() > 0) {
            bail!("E_LIVE_PATH: {} has a {side} file beside it, so it is not a finished copy", path.display());
        }
    }
    // immutable: SQLite makes no lock or side file next to the copy
    let uri = format!("file:{}?mode=ro&immutable=1", path.display().to_string().replace('%', "%25").replace('?', "%3f").replace('#', "%23"));
    let src = Connection::open_with_flags(uri, OpenFlags::SQLITE_OPEN_READ_ONLY | OpenFlags::SQLITE_OPEN_URI)?;
    let version: i64 = src.pragma_query_value(None, "user_version", |r| r.get(0)).context("E_INTEGRITY: not an SQLite database")?;
    if version != crate::db::SCHEMA_VERSION {
        bail!("E_SCHEMA_VERSION: the copy has schema {version}, only {} is imported (start the last SQLite release once to move an older one)", crate::db::SCHEMA_VERSION);
    }
    let s = Source { tables: read_tables(&src)? };
    prechecks(&s, o)?;
    Ok(s)
}

/// Every row of a whole, undamaged schema 3 database.
fn read_tables(src: &Connection) -> Result<BTreeMap<&'static str, (Vec<String>, Vec<Vec<Cell>>)>> {
    let mut have: Vec<String> = src.prepare("SELECT name FROM sqlite_master WHERE type = 'table'")?.query_map([], |r| r.get(0))?.collect::<rusqlite::Result<_>>()?;
    have.sort();
    let mut want = TABLES.map(str::to_owned).to_vec();
    want.sort();
    if have != want {
        bail!("E_UNKNOWN_TABLE: the copy has other tables than schema 3");
    }
    let ok: String = src.pragma_query_value(None, "integrity_check", |r| r.get(0))?;
    if ok != "ok" {
        bail!("E_INTEGRITY: the copy is damaged");
    }
    if src.prepare("PRAGMA foreign_key_check")?.exists([])? {
        bail!("E_FOREIGN_KEY: the copy has a reference to a row that does not exist");
    }
    let mut tables = BTreeMap::new();
    for t in TABLES {
        tables.insert(t, read_table(src, t)?);
    }
    Ok(tables)
}

/// The content hash of a finished copy, after every check of the import.
pub(crate) fn source_content(o: &Options, live_dir: &Path) -> Result<String> {
    Ok(read_source(o, live_dir)?.content_sha256())
}

fn prechecks(s: &Source, o: &Options) -> Result<()> {
    use IdKind::*;
    if s.tables["owner"].1.len() != 1 || s.tables["hub"].1.len() != 1 {
        bail!("E_NO_OWNER: the Hub was never set up; there is nothing to import");
    }
    let hub_key = std::fs::read(&o.hub_key).with_context(|| format!("read {}", o.hub_key.display()))?;
    let seed: [u8; 32] = hub_key.as_slice().try_into().map_err(|_| anyhow::anyhow!("E_HUB_KEY: {} is not a 32-byte key", o.hub_key.display()))?;
    if s.column("hub", "pubkey")[0] != Some(hex::encode(crate::hubkey::public_of(&seed))) {
        bail!("E_HUB_KEY: {} is not the key of this database", o.hub_key.display());
    }
    for (t, c, k) in [
        ("hub", "hub_id", Hub), ("devices", "id", Device), ("mobile_devices", "id", Device), ("mobile_nonces", "device_id", Device), ("pairing_windows", "id", PairingWindow),
        ("pairing_requests", "id", PairingRequest), ("pairing_requests", "window_id", PairingWindow), ("pairing_requests", "device_id", Device),
        ("pairing_requests", "mobile_device_id", Device), ("pairing_requests", "machine_id", Machine), ("machines", "id", Machine), ("machines", "owner_device", Device),
        ("machine_cores", "machine_id", Machine), ("machine_sightings", "id", Sighting), ("machine_sightings", "seen_by", Machine), ("machine_sightings", "linked_machine", Machine),
        ("workspace_cache", "machine_id", Machine), ("audit", "machine_id", Machine),
    ] {
        if let Some(i) = s.column(t, c).iter().position(|v| v.as_deref().is_some_and(|v| !ids::is_id(k, v))) {
            bail!("E_BAD_ID: {t}.{c} row {}", i + 1);
        }
    }
    if let Some(i) = s.column("audit", "actor").iter().position(|a| a.as_deref().and_then(|a| a.strip_prefix("device:")).is_some_and(|d| !ids::is_id(Device, d))) {
        bail!("E_BAD_ID: audit.actor row {}", i + 1);
    }
    for c in ["id", "pubkey"] {
        let desktop = s.column("devices", c);
        if s.column("mobile_devices", c).iter().any(|m| desktop.contains(m)) {
            bail!("E_DUP_DEVICE: a device is in both devices and mobile_devices");
        }
    }
    for (t, c, n) in [("devices", "pubkey", 32), ("devices", "prev_pubkey", 32), ("mobile_devices", "pubkey", 65)] {
        if let Some(i) = s.column(t, c).iter().position(|k| k.as_deref().is_some_and(|k| k.len() != 2 * n)) {
            bail!("E_KEY_LENGTH: {t}.{c} row {} is not {n} bytes", i + 1);
        }
    }
    for t in ["devices", "mobile_devices"] {
        let fprs = s.column(t, "pubkey_fpr");
        for (i, k) in s.column(t, "pubkey").iter().enumerate() {
            if k.as_deref().and_then(ids::hex_decode).map(|k| ids::fingerprint(&k)) != fprs[i] {
                bail!("E_FINGERPRINT: {t} row {} has a fingerprint that is not its key's", i + 1);
            }
        }
    }
    for (t, c) in [
        ("devices", "capabilities"), ("devices", "scopes"), ("mobile_devices", "scopes"), ("machines", "capabilities"), ("machines", "roots"), ("workspace_cache", "value"),
        ("op_log", "result"), ("prefs", "value"), ("pairing_requests", "mobile"),
    ] {
        if let Some(i) = s.column(t, c).iter().position(|v| v.as_deref().is_some_and(|v| serde_json::from_str::<Value>(v).is_err())) {
            bail!("E_BAD_JSON: {t}.{c} row {}", i + 1);
        }
    }
    let latest = (crate::db::now_s() as i64) + 86_400;
    if let Some(i) = s.column("audit", "ts").iter().position(|t| !t.as_deref().and_then(|t| t.parse::<i64>().ok()).is_some_and(|t| (OLDEST_S..=latest).contains(&t))) {
        bail!("E_AUDIT_TIME: audit row {} is before 2020 or in the future", i + 1);
    }
    Ok(())
}

/// COPY's CSV, each row led by its number.
fn csv(rows: &[Vec<Cell>], from: usize) -> String {
    let mut out = String::new();
    for (n, r) in rows.iter().enumerate() {
        out.push_str(&(from + n + 1).to_string());
        for c in r {
            out.push(',');
            match c {
                None => out.push_str("\\N"),
                Some(v) => {
                    out.push('"');
                    out.push_str(&v.replace('"', "\"\""));
                    out.push('"');
                }
            }
        }
        out.push('\n');
    }
    out
}

async fn one_i64(c: &mut PgConnection, sql: &str) -> Result<i64> {
    Ok(sqlx::query(AssertSqlSafe(sql.to_owned())).fetch_one(c).await?.try_get(0)?)
}

/// Stage 3: the right schema, and nothing in it but what the migrations themselves put there.
async fn check_target(c: &mut PgConnection) -> Result<()> {
    let user: String = sqlx::query("SELECT session_user::text").fetch_one(&mut *c).await?.try_get(0)?;
    if user != "optermix_migrator" {
        bail!("E_TARGET_ROLE: signed in as {user}; the import runs as optermix_migrator");
    }
    let last: Option<String> = sqlx::query("SELECT max(version) FROM platform.schema_migrations WHERE kind = 'ddl'").fetch_one(&mut *c).await.context("E_TARGET_SCHEMA: no OpTermix schema in the target")?.try_get(0)?;
    if last.as_deref() != Some(TARGET_SCHEMA) {
        bail!("E_TARGET_SCHEMA: the target is at {}, this program needs {TARGET_SCHEMA}", last.unwrap_or_default());
    }
    if one_i64(c, "SELECT CASE WHEN pg_try_advisory_lock(7310902) THEN 1 ELSE 0 END::bigint").await? != 1 {
        bail!("E_BUSY: another import is running");
    }
    let tables = sqlx::query(
        "SELECT format('%I.%I', n.nspname, c.relname) FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
          WHERE c.relkind IN ('r','p') AND NOT c.relispartition AND n.nspname IN ('identity','infrastructure','synchronization','activity','orchestration','knowledge','platform')
            AND format('%I.%I', n.nspname, c.relname) NOT IN ('identity.roles','platform.retention_policies','platform.schema_migrations','platform.backup_records')",
    )
    .fetch_all(&mut *c)
    .await?;
    for t in tables {
        let t: String = t.try_get(0)?;
        if one_i64(c, &format!("SELECT count(*) FROM {t}")).await? != 0 {
            bail!("E_TARGET_NOT_EMPTY: {t} has rows; the import needs a new database");
        }
    }
    if one_i64(c, "SELECT count(*) FROM platform.schema_migrations WHERE kind <> 'ddl'").await? != 0 {
        bail!("E_TARGET_NOT_EMPTY: an import was done here before");
    }
    Ok(())
}

#[derive(Clone, Copy)]
enum K {
    Text,
    Int,
    /// Unix ms, where 0 and NULL both mean "never".
    Ms,
    Json,
    /// An address; what cannot be parsed becomes NULL.
    Ip,
    Id(IdKind),
}

fn never(v: &Cell) -> Cell {
    v.clone().filter(|v| v != "0")
}

fn json_eq(a: &Value, b: &Value) -> bool {
    match (a, b) {
        (Value::Number(x), Value::Number(y)) => x == y || x.as_f64() == y.as_f64(),
        (Value::Array(x), Value::Array(y)) => x.len() == y.len() && x.iter().zip(y).all(|(x, y)| json_eq(x, y)),
        (Value::Object(x), Value::Object(y)) => x.len() == y.len() && x.iter().all(|(k, v)| y.get(k).is_some_and(|w| json_eq(v, w))),
        _ => a == b,
    }
}

/// Whether the target cell says what the source cell says.
fn same(k: K, source: &Cell, target: &Cell) -> bool {
    let ip = |v: &Cell| v.as_deref().and_then(|v| std::net::IpAddr::from_str(v).ok());
    match k {
        K::Text | K::Int => source == target,
        K::Ms => never(source) == *target,
        K::Json => match (source, target) {
            (None, None) => true,
            (Some(a), Some(b)) => matches!((serde_json::from_str::<Value>(a), serde_json::from_str::<Value>(b)), (Ok(a), Ok(b)) if json_eq(&a, &b)),
            _ => false,
        },
        K::Ip => ip(source) == ip(target) && target.is_some() == ip(source).is_some(),
        K::Id(kind) => source.as_deref().map(|s| uuid_of(kind, s)) == target.clone().map(Some),
    }
}

struct Compare {
    name: &'static str,
    source: Rows,
    /// Gives every compared column as text, under the source's column name, and the key.
    target: String,
    key: &'static str,
    cols: Vec<(&'static str, K)>,
}

const MS: &str = "(extract(epoch FROM $) * 1000)::bigint";
const S: &str = "extract(epoch FROM $)::bigint";

/// `a=b` pairs: source column = target expression; `ms:`/`s:` convert a time, `ip:` an address.
pub(crate) fn select(pairs: &[(&str, &str)], from: &str) -> String {
    let cols: Vec<String> = pairs
        .iter()
        .map(|(name, e)| {
            let e = match e.split_once(':') {
                Some(("ms", c)) => MS.replace('$', c),
                Some(("s", c)) => S.replace('$', c),
                Some(("ip", c)) => format!("host({c})"),
                Some(("hex", c)) => format!("encode({c}, 'hex')"),
                Some(("bool", c)) => format!("{c}::int"),
                _ => (*e).to_owned(),
            };
            format!("({e})::text AS \"{name}\"")
        })
        .collect();
    format!("SELECT {} FROM {from}", cols.join(", "))
}

fn comparisons(s: &Source, o: &Options, now_ms: i64) -> Vec<Compare> {
    use IdKind::*;
    use K::{Id, Int, Ip, Json, Ms, Text};
    let num = |v: &Cell| v.as_deref().and_then(|v| v.parse::<i64>().ok()).unwrap_or(0);
    let mut out = Vec::new();
    let mut add = |name, source: Rows, key, spec: &[(&'static str, &str, K)], from: &str| {
        let mut pairs: Vec<(&str, &str)> = spec.iter().map(|(c, e, _)| (*c, *e)).collect();
        if !pairs.iter().any(|(c, _)| *c == key) {
            pairs.push((key, "1"));
        }
        out.push(Compare { name, source, target: select(&pairs, from), key, cols: spec.iter().map(|(c, _, k)| (*c, *k)).collect() });
    };
    // Adds `uuid`, the row's id, so that the stored uuid is compared with the one computed here from the wire id.
    let with_uuid = |mut rows: Rows| {
        for r in &mut rows {
            let id = r["id"].clone();
            r.insert("uuid".into(), id);
        }
        rows
    };
    add("owner", s.rows("owner"), "id", &[("username", "username", Text), ("hash", "password_hash", Text), ("created", "s:created_at", Int)], "identity.users");
    let live: Rows = if o.sign_out_all { vec![] } else { s.rows("sessions").into_iter().filter(|r| r["revoked"].as_deref() == Some("0") && num(&r["expires"]) > now_ms / 1000).collect() };
    add("sessions", live, "id", &[
        ("id", "token_hash", Text), ("csrf", "csrf", Text), ("created", "s:created_at", Int), ("last_seen", "s:last_seen_at", Int), ("expires", "s:expires_at", Int),
        ("user_agent", "user_agent", Text), ("address", "ip:address", Ip), ("reauth_until", "ms:reauth_until", Ms),
    ], "identity.authentication_sessions");
    add("hub", s.rows("hub"), "id", &[
        ("hub_id", "hub_id", Id(Hub)), ("name", "name", Text), ("pubkey", "hex:public_key", Text), ("connectors_enabled", "bool:connectors_enabled", Int),
        ("mobile_enabled", "bool:mobile_enabled", Int), ("created", "ms:created_at", Ms), ("rev", "rev", Int),
    ], "platform.hub_instance");
    add("devices", with_uuid(s.rows("devices")), "id", &[
        ("id", "legacy_id", Text), ("uuid", "id", Id(Device)), ("kind", "kind", Text), ("name", "name", Text), ("os", "os", Text), ("arch", "arch", Text), ("app_version", "app_version", Text),
        ("connector_version", "connector_version", Text), ("pubkey", "hex:public_key", Text), ("pubkey_fpr", "public_key_fpr", Text), ("prev_pubkey", "hex:prev_public_key", Text),
        ("prev_valid_until", "ms:prev_valid_until", Ms), ("key_store", "key_store", Text), ("scopes", "to_jsonb(scopes)", Json), ("capabilities", "capabilities", Json),
        ("created", "ms:created_at", Ms), ("approved", "ms:approved_at", Ms), ("approved_by_session", "approved_by_session_hash", Text), ("key_rotated", "ms:key_rotated_at", Ms),
        ("expires", "ms:expires_at", Ms), ("last_seen", "ms:last_seen_at", Ms), ("last_ip", "ip:last_ip", Ip), ("revoked", "ms:revoked_at", Ms), ("revoked_reason", "revoked_reason", Text), ("rev", "rev", Int),
    ], "identity.devices WHERE key_alg = 'ed25519'");
    add("mobile_devices", with_uuid(s.rows("mobile_devices")), "id", &[
        ("id", "legacy_id", Text), ("uuid", "id", Id(Device)), ("form", "form", Text), ("name", "name", Text), ("os", "os", Text), ("os_version", "os_version", Text), ("model", "model", Text),
        ("app_version", "app_version", Text), ("alg", "key_alg", Text), ("pubkey", "hex:public_key", Text), ("pubkey_fpr", "public_key_fpr", Text), ("key_store", "key_store", Text), ("scopes", "to_jsonb(scopes)", Json),
        ("created", "ms:created_at", Ms), ("approved", "ms:approved_at", Ms), ("approved_by_session", "approved_by_session_hash", Text), ("expires", "ms:expires_at", Ms),
        ("last_seen", "ms:last_seen_at", Ms), ("last_ip", "ip:last_ip", Ip), ("reauth_until", "ms:reauth_until", Ms), ("revoked", "ms:revoked_at", Ms), ("revoked_reason", "revoked_reason", Text), ("rev", "rev", Int),
    ], "identity.devices WHERE key_alg = 'p256'");
    let nonces = s.rows("mobile_nonces").into_iter().filter(|r| num(&r["expires"]) > now_ms).map(|mut r| {
        let k = format!("{} {}", r["device_id"].as_deref().and_then(|d| uuid_of(Device, d)).unwrap_or_default(), r["nonce"].as_deref().unwrap_or_default());
        r.insert("k".into(), Some(k));
        r
    }).collect();
    add("mobile_nonces", nonces, "k", &[("k", "device_id || ' ' || nonce", Text), ("expires", "ms:expires_at", Ms)], "identity.device_request_nonces");
    add("pairing_windows", with_uuid(s.rows("pairing_windows")), "id", &[
        ("id", "legacy_id", Text), ("uuid", "id", Id(PairingWindow)), ("code_hash", "code_hash", Text), ("created", "ms:created_at", Ms), ("expires", "ms:expires_at", Ms), ("failures", "failures", Int),
        ("closed", "ms:closed_at", Ms), ("opened_by_session", "opened_by_session_hash", Text),
    ], "identity.pairing_windows");
    let machines = s.column("machines", "id");
    let requests = with_uuid(s.rows("pairing_requests")).into_iter().map(|mut r| {
        let dev = r["device_id"].clone().or(r["mobile_device_id"].clone());
        r.insert("device".into(), dev);
        if !machines.contains(&r["machine_id"]) {
            r.insert("machine_id".into(), None); // the machine is gone: documented loss, counted in the report
        }
        r
    }).collect();
    add("pairing_requests", requests, "id", &[
        ("id", "legacy_id", Text), ("uuid", "id", Id(PairingRequest)), ("window_id", "window_id", Id(PairingWindow)), ("pubkey", "hex:public_key", Text), ("pubkey_fpr", "public_key_fpr", Text), ("nonce", "nonce", Text),
        ("name", "name", Text), ("kind", "kind", Text), ("os", "os", Text), ("arch", "arch", Text), ("app_version", "app_version", Text), ("connector_version", "connector_version", Text), ("key_store", "key_store", Text),
        ("core_id", "core_id", Text), ("core_name", "core_name", Text), ("core_version", "core_version", Text), ("source_ip", "ip:source_ip", Ip), ("created", "ms:created_at", Ms), ("expires", "ms:expires_at", Ms),
        ("state", "state", Text), ("deny_reason", "deny_reason", Text), ("device", "device_id", Id(Device)), ("machine_id", "machine_id", Id(Machine)), ("mobile", "mobile", Json),
    ], "identity.pairing_requests");
    add("machines", with_uuid(s.rows("machines")).into_iter().map(|mut r| {
        if r["route"].as_deref() != Some("hub-ssh") {
            // only an SSH connection has these; other routes have none in practice, and a stray value is not carried over
            r.insert("hub_alias".into(), None);
            r.insert("host_key_fpr".into(), None);
        }
        r
    }).collect(), "id", &[
        ("id", "m.legacy_id", Text), ("uuid", "m.id", Id(Machine)), ("display_name", "display_name", Text), ("role", "role", Text), ("route", "route", Text), ("owner_device", "owner_device_id", Id(Device)),
        ("hub_alias", "c.hub_alias", Text), ("host_key_fpr", "c.host_key_fpr", Text), ("core_id", "core_id", Text), ("core_name", "core_name", Text), ("core_version", "core_version", Text), ("os", "os", Text),
        ("arch", "arch", Text), ("hostname", "hostname", Text), ("app_version", "app_version", Text), ("capabilities", "capabilities", Json), ("roots", "roots", Json), ("state", "state", Text),
        ("state_since", "ms:state_since", Ms), ("why", "why", Text), ("identity_note", "identity_note", Text), ("reviewed", "bool:reviewed", Int), ("created", "ms:created_at", Ms),
        ("last_seen", "ms:last_seen_at", Ms), ("rev", "m.rev", Int), ("deleted", "ms:deleted_at", Ms),
    ], "infrastructure.machines m LEFT JOIN infrastructure.ssh_connections c ON c.machine_id = m.id");
    add("machine_cores", s.rows("machine_cores"), "core_id", &[
        ("core_id", "core_id", Text), ("machine_id", "machine_id", Id(Machine)), ("first_seen", "ms:first_seen_at", Ms), ("last_seen", "ms:last_seen_at", Ms), ("retired", "ms:retired_at", Ms),
    ], "infrastructure.machine_cores");
    add("machine_sightings", with_uuid(s.rows("machine_sightings")), "id", &[
        ("id", "legacy_id", Text), ("uuid", "id", Id(Sighting)), ("seen_by", "seen_by", Id(Machine)), ("alias", "alias", Text), ("core_id", "core_id", Text), ("host", "host", Text), ("target", "target", Text),
        ("version", "version", Text), ("state", "state", Text), ("last_seen", "ms:last_seen_at", Ms), ("status", "status", Text), ("linked_machine", "linked_machine_id", Id(Machine)),
    ], "infrastructure.machine_sightings");
    add("workspace_cache", s.rows("workspace_cache").into_iter().map(|mut r| {
        let k = r["machine_id"].as_deref().and_then(|m| uuid_of(Machine, m));
        r.insert("k".into(), k);
        r
    }).collect(), "k", &[
        ("k", "machine_id", Text), ("core_id", "core_id", Text), ("version", "version", Int), ("value", "value", Json), ("sha256", "sha256", Text), ("fetched", "ms:fetched_at", Ms),
    ], "infrastructure.space_layout_cache");
    // An operation on no machine has an empty machine, one on the Hub's own core has the core's id: neither is a machine id.
    let ops = s.rows("op_log").into_iter().filter(|r| num(&r["created"]) > now_ms - DAY_MS).map(|mut r| {
        if !r["machine_id"].as_deref().is_some_and(|m| ids::is_id(Machine, m)) {
            r.insert("machine_id".into(), None);
        }
        r
    }).collect();
    add("op_log", ops, "op_id", &[
        ("op_id", "op_id", Text), ("actor", "actor", Text), ("machine_id", "machine_id", Id(Machine)), ("kind", "kind", Text), ("created", "ms:created_at", Ms), ("status", "status", Text),
        ("result", "result", Json), ("payload_sha256", "payload_sha256", Text),
    ], "synchronization.operation_receipts");
    add("prefs", s.rows("prefs"), "key", &[("key", "key", Text), ("value", "value", Json), ("rev", "rev", Int), ("updated", "ms:updated_at", Ms), ("updated_by", "updated_by", Text)], "identity.user_preferences");
    // An audit row has no key of its own: its place in its chain is one.
    let mut seq = [0u64; 2];
    let audit = s.rows("audit").into_iter().map(|mut r| {
        let instance = matches!(r["event"].as_deref(), Some("setup" | "db_migrated" | "hub_renamed" | "connectors_enabled" | "mobile_enabled"));
        seq[instance as usize] += 1;
        r.insert("k".into(), Some(format!("{} {}", if instance { "instance" } else { "org" }, seq[instance as usize])));
        r
    }).collect();
    add("audit", audit, "k", &[
        ("k", "CASE WHEN organization_id IS NULL THEN 'instance ' ELSE 'org ' END || chain_seq", Text), ("ts", "s:occurred_at", Int), ("event", "detail->>'legacy_event'", Text), ("detail", "legacy_detail", Text),
        ("actor", "detail->>'legacy_actor'", Text), ("machine_id", "machine_id", Id(Machine)), ("ip", "ip:source_ip", Ip),
    ], "activity.security_audit_events WHERE event_type = 'legacy.audit'");
    out
}

/// Stages 5 to 7: reads every row back and compares it field by field. Returns the number of fields compared.
async fn compare(c: &mut PgConnection, list: &[Compare]) -> Result<(u64, BTreeMap<&'static str, usize>)> {
    let (mut fields, mut counts, mut problems) = (0, BTreeMap::new(), Vec::new());
    for t in list {
        let rows = sqlx::query(AssertSqlSafe(t.target.clone())).fetch_all(&mut *c).await.with_context(|| format!("read back {}", t.name))?;
        counts.insert(t.name, rows.len());
        let mut by_key = HashMap::with_capacity(rows.len());
        for r in &rows {
            by_key.insert(r.try_get::<Option<String>, _>(t.key)?, r);
        }
        if rows.len() != t.source.len() || by_key.len() != rows.len() {
            problems.push(format!("{}: {} rows, expected {}", t.name, rows.len(), t.source.len()));
            continue;
        }
        for s in &t.source {
            let Some(r) = by_key.get(&s[t.key]) else {
                problems.push(format!("{}: a row is missing", t.name));
                break;
            };
            for (col, k) in &t.cols {
                fields += 1;
                if !same(*k, &s[*col], &r.try_get(*col)?) {
                    problems.push(format!("{}.{col} differs", t.name));
                }
            }
        }
    }
    if !problems.is_empty() {
        let n = problems.len();
        problems.dedup();
        problems.truncate(10);
        bail!("E_COMPARE: {n} difference(s): {}", problems.join("; "));
    }
    Ok((fields, counts))
}

/// Rows the import adds (MIGRATION-PLAN.md section 3.1) and rules that no foreign key expresses.
async fn check_additions(c: &mut PgConnection, s: &Source) -> Result<()> {
    let live = s.column("machines", "deleted").iter().filter(|d| d.is_none()).count() as i64;
    let routes = s.column("machines", "route");
    let count = |f: &dyn Fn(&str) -> bool| routes.iter().filter(|r| r.as_deref().is_some_and(f)).count() as i64;
    for (what, sql, want) in [
        ("users", "SELECT count(*) FROM identity.users WHERE is_instance_admin AND status = 'active'", 1),
        ("organizations", "SELECT count(*) FROM identity.organizations", 1),
        ("memberships", "SELECT count(*) FROM identity.memberships WHERE role_code = 'owner' AND status = 'active'", 1),
        ("workspaces", "SELECT count(*) FROM infrastructure.workspaces WHERE kind = 'personal' AND history_authorized_at IS NULL", 1),
        ("grants of live machines", "SELECT count(*) FROM infrastructure.machine_grants g JOIN infrastructure.machines m ON m.id = g.machine_id WHERE m.deleted_at IS NULL", live),
        ("grants", "SELECT count(*) FROM infrastructure.machine_grants", live),
        ("machine links", "SELECT count(*) FROM infrastructure.machine_links", count(&|r| r != "none")),
        ("SSH connections", "SELECT count(*) FROM infrastructure.ssh_connections", count(&|r| r == "hub-ssh")),
        ("devices of another person", "SELECT count(*) FROM identity.devices WHERE user_id <> (SELECT o FROM import_stage.consts)", 0),
        ("security journal", "SELECT count(*) FROM platform.security_journal", 0),
    ] {
        let have = one_i64(c, sql).await.with_context(|| format!("check {what}"))?;
        if have != want {
            bail!("E_COMPARE: {what}: {have}, expected {want}");
        }
    }
    Ok(())
}

async fn transform(c: &mut PgConnection, s: &Source, o: &Options, now_ms: i64, source_sha: &str) -> Result<()> {
    c.execute("SET LOCAL timezone = 'UTC'").await?;
    c.execute("CREATE TABLE import_stage.consts (o uuid, org uuid, now_t timestamptz, now_ms bigint, source_sha256 text)").await?;
    sqlx::query("INSERT INTO import_stage.consts VALUES (uuidv7(), uuidv7(), to_timestamp($1 / 1000.0), $1, $2)").bind(now_ms).bind(source_sha).execute(&mut *c).await?;
    for (t, (cols, rows)) in &s.tables {
        let defs: Vec<String> = cols.iter().map(|c| format!("\"{c}\" text")).collect();
        c.execute(AssertSqlSafe(format!("CREATE TABLE import_stage.{t} (_rowid bigint, {})", defs.join(", ")))).await?;
        let mut copy = c.copy_in_raw(&format!("COPY import_stage.{t} FROM STDIN WITH (FORMAT csv, NULL '\\N')")).await?;
        for (i, part) in rows.chunks(2000).enumerate() {
            copy.send(csv(part, i * 2000).into_bytes()).await?;
        }
        if copy.finish().await? != rows.len() as u64 {
            bail!("{t}: not every row arrived");
        }
    }
    if o.sign_out_all {
        c.execute("DELETE FROM import_stage.sessions").await?;
    }
    // months of the old audit, and the next two
    let first: i64 = s.column("audit", "ts").iter().filter_map(|t| t.as_deref()?.parse().ok()).min().unwrap_or(now_ms / 1000);
    let months = one_i64(c, &format!("SELECT ((extract(year FROM age(date_trunc('month', now()), date_trunc('month', to_timestamp({first})))) * 12 + extract(month FROM age(date_trunc('month', now()), date_trunc('month', to_timestamp({first}))))) + 3)::bigint")).await?;
    c.execute(AssertSqlSafe(format!("SELECT platform.ensure_partitions((to_timestamp({first}) AT TIME ZONE 'UTC')::date, {months}::int)"))).await?;
    sqlx::raw_sql(MAP).execute(&mut *c).await?;
    Ok(())
}

/// Runs the import. `url` is never printed. Returns the report (counts and hashes, no values).
pub async fn run(o: &Options, live_dir: &Path, url: &str) -> Result<Value> {
    let started = std::time::Instant::now();
    let before = sha256_file(&o.source)?;
    let key_before = sha256_file(&o.hub_key)?;
    let s = read_source(o, live_dir)?;
    let options = PgConnectOptions::from_str(url).map_err(|_| anyhow::anyhow!("E_TARGET_URL: OPTERMIX_HUB_MIGRATE_URL is not a PostgreSQL address"))?;
    let mut conn = PgConnection::connect_with(&options).await.context("E_TARGET_URL: cannot sign in to PostgreSQL")?;
    check_target(&mut conn).await?;
    let now_ms = crate::db::now_ms() as i64;
    let list = comparisons(&s, o, now_ms);
    let mut tx = conn.begin().await?;
    transform(&mut tx, &s, o, now_ms, &before).await.context("E_TRANSFORM_FAILED: the target stays empty")?;
    let (fields, counts) = compare(&mut tx, &list).await?;
    check_additions(&mut tx, &s).await?;
    if sha256_file(&o.source)? != before || sha256_file(&o.hub_key)? != key_before {
        bail!("E_SOURCE_CHANGED: the copy changed during the import");
    }
    let lost = s.column("pairing_requests", "machine_id").iter().filter(|m| m.is_some() && !s.column("machines", "id").contains(m)).count();
    let report = json!({
        "source_sha256": before, "hub_key_sha256": key_before, "dry_run": o.dry_run, "rows": counts, "fields_compared": fields, "differences": 0,
        "source_rows": s.tables.iter().map(|(t, (_, r))| (*t, r.len())).collect::<BTreeMap<_, _>>(),
        "pairing_requests_of_forgotten_machines": lost, "seconds": started.elapsed().as_secs(),
    });
    // The raw rows hold hashes and addresses: they do not stay in the database.
    let staged = sqlx::query("SELECT format('DROP TABLE import_stage.%I', relname) FROM pg_class WHERE relnamespace = 'import_stage'::regnamespace AND relkind = 'r'
        UNION ALL SELECT format('DROP FUNCTION %s', oid::regprocedure) FROM pg_proc WHERE pronamespace = 'import_stage'::regnamespace").fetch_all(&mut *tx).await?;
    for d in staged {
        let d: String = d.try_get(0)?;
        tx.execute(AssertSqlSafe(d)).await?;
    }
    // `close-sqlite` compares the live file with this: what was written to it after the copy would be lost.
    let mut kept = report["rows"].clone();
    kept[CONTENT] = json!(s.content_sha256());
    sqlx::query("INSERT INTO platform.schema_migrations (version, kind, applied_at, checksum, source_sha256, row_counts, validated_at) VALUES ('sqlite-import', 'sqlite_import', now(), $1, $2, $3::jsonb, clock_timestamp())")
        .bind(hex::encode(Sha256::digest(MAP))).bind(&before).bind(kept.to_string()).execute(&mut *tx).await?;
    if o.dry_run {
        tx.rollback().await?;
    } else {
        tx.commit().await?;
    }
    Ok(report)
}

/// The key of the source's content hash in `schema_migrations.row_counts`.
const CONTENT: &str = "source_content_sha256";

/// `optermix-hub close-sqlite`: the last step before the Hub starts on PostgreSQL (MIGRATION-PLAN.md section 7, steps 4 and 6). It closes
/// the live gateway.db for every Hub on SQLite, but only when all that is in it was imported, and records the time. Safe to repeat.
pub async fn close_sqlite(data_dir: &Path, url: &str) -> Result<Value> {
    let path = data_dir.join(crate::db::DB_FILE);
    let options = PgConnectOptions::from_str(url).map_err(|_| anyhow::anyhow!("E_TARGET_URL: OPTERMIX_HUB_MIGRATE_URL is not a PostgreSQL address"))?;
    let mut conn = PgConnection::connect_with(&options).await.context("E_TARGET_URL: cannot sign in to PostgreSQL")?;
    if one_i64(&mut conn, "SELECT has_table_privilege('platform.schema_migrations', 'INSERT')::int::bigint").await? != 1 {
        bail!("E_TARGET_ROLE: this runs as optermix_migrator, like the import");
    }
    let imported: Option<String> = sqlx::query("SELECT row_counts->>$1 FROM platform.schema_migrations WHERE kind = 'sqlite_import'").bind(CONTENT).fetch_optional(&mut conn).await?.map(|r| r.try_get(0)).transpose()?.flatten();
    let Some(imported) = imported else { bail!("E_NOT_IMPORTED: this PostgreSQL database holds no import; run to-postgres first") };
    let db = Connection::open_with_flags(&path, OpenFlags::SQLITE_OPEN_READ_WRITE).with_context(|| format!("no file {}", path.display()))?;
    db.busy_timeout(std::time::Duration::from_secs(1))?;
    // One file without side files, so that a Hub that refuses it changes nothing. SQLite allows this only when nobody else has it open.
    let mode: String = db.pragma_update_and_check(None, "journal_mode", "DELETE", |r| r.get(0)).context("E_IN_USE: stop the Hub first")?;
    if mode != "delete" {
        bail!("E_IN_USE: stop the Hub first");
    }
    db.execute_batch("BEGIN EXCLUSIVE").context("E_IN_USE: stop the Hub first")?;
    let version: i64 = db.pragma_query_value(None, "user_version", |r| r.get(0))?;
    if version != crate::db::SCHEMA_VERSION && version != crate::db::FENCED {
        bail!("E_SCHEMA_VERSION: gateway.db has schema {version}");
    }
    let content = Source { tables: read_tables(&db)? }.content_sha256();
    if content != imported {
        bail!("E_SOURCE_CHANGED: gateway.db changed after the copy that was imported, or it is another Hub's; import a new copy into an empty database");
    }
    db.pragma_update(None, "user_version", crate::db::FENCED)?;
    db.execute_batch("COMMIT")?;
    sqlx::query("INSERT INTO platform.schema_migrations (version, kind, applied_at, checksum, row_counts) SELECT 'cutover-T0', 'cutover', clock_timestamp(), $1, jsonb_build_object('journal_seq', coalesce(max(seq), 0)) FROM platform.security_journal ON CONFLICT (version) DO NOTHING").bind(&content).execute(&mut conn).await?;
    let at: String = sqlx::query("SELECT to_char(applied_at AT TIME ZONE 'UTC', 'YYYY-MM-DD\"T\"HH24:MI:SS\"Z\"') FROM platform.schema_migrations WHERE version = 'cutover-T0'").fetch_one(&mut conn).await?.try_get(0)?;
    Ok(json!({"closed": path.display().to_string(), "content_sha256": content, "cutover_at": at}))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ids_map_to_uuids() {
        let raw = [0x01, 0x23, 0x45, 0x67, 0x89, 0xab, 0xcd, 0xef, 0xfe, 0xdc, 0xba, 0x98, 0x76, 0x54, 0x32, 0x10];
        assert_eq!(uuid_of(IdKind::Device, &ids::encode_id(IdKind::Device, raw)).unwrap(), "01234567-89ab-cdef-fedc-ba9876543210");
        assert_eq!(uuid_of(IdKind::Device, &ids::encode_id(IdKind::Device, [0xff; 16])).unwrap(), "ffffffff-ffff-ffff-ffff-ffffffffffff");
        // above 128 bits: version 8, variant 10
        let u = uuid_of(IdKind::Machine, "mc_zzzzzzzzzzzzzzzzzzzzzzzzzz").unwrap();
        assert_eq!((&u[14..15], "89ab".contains(&u[19..20])), ("8", true));
        assert_eq!(uuid_of(IdKind::Machine, "dv_00000000000000000000000000"), None);
        assert_eq!(uuid_of(IdKind::Machine, "mc_0000000000000000000000000l"), None);
    }

    #[test]
    fn cells_compare_by_meaning() {
        let v = |s: &str| Some(s.to_owned());
        assert!(same(K::Ms, &v("0"), &None) && same(K::Ms, &None, &None) && !same(K::Ms, &v("5"), &None));
        assert!(same(K::Json, &v(r#"{"b":1.0,"a":[1]}"#), &v(r#"{"a": [1], "b": 1}"#)) && !same(K::Json, &v("[1]"), &v("[2]")));
        assert!(same(K::Ip, &v("2001:DB8:0::2"), &v("2001:db8::2")) && same(K::Ip, &v("not-an-ip"), &None) && !same(K::Ip, &v("192.0.2.1"), &None));
        assert!(!same(K::Text, &v(""), &None));
    }

    #[test]
    fn rows_keep_their_numbers_across_parts() {
        let row = |s: &str| vec![Some(s.to_owned()), None];
        assert_eq!(csv(&[row("a\"b\n"), row("")], 0), "1,\"a\"\"b\n\",\\N\n2,\"\",\\N\n");
        assert_eq!(csv(&[row("x"), row("y")], 2000), "2001,\"x\",\\N\n2002,\"y\",\\N\n");
    }
}
