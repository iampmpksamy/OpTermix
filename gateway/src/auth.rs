//! Single-owner authentication: first-run setup guarded by a local token, Argon2id passwords,
//! server-side sessions (only a SHA-256 of the token is stored), per-session CSRF tokens,
//! expiry, idle timeout, revocation and login rate limiting. No default credentials exist.
//!
//! M08: the database and its migration live in db.rs (shared with devices and pairing); a
//! session can be stepped up (`reauth`, 10 minutes) for sensitive actions; addresses are the
//! real client address (proxy.rs) and are recorded in `audit.ip`.

use crate::db::{self, Db};
use anyhow::{Result, bail};
use argon2::Argon2;
use argon2::password_hash::{PasswordHasher, PasswordVerifier, phc::PasswordHash};
use base64::Engine;
use crate::store::auth as store;
use rusqlite::{Connection, params};
use std::sync::Arc;
use serde::Serialize;
use sha2::{Digest, Sha256};
use std::collections::HashMap;
use std::net::IpAddr;
use std::path::{Path, PathBuf};
use std::sync::Mutex;

pub const MIN_PASSWORD: usize = 12;
pub const MAX_PASSWORD: usize = 1024;
/// Failed logins allowed per address in WINDOW, and for everyone together.
const PER_IP_FAILURES: usize = 5;
const GLOBAL_FAILURES: usize = 30;
const WINDOW: u64 = 600;
/// Addresses with failures kept in memory before old ones are dropped (each entry is one
/// address, or one IPv6 /64, with at least one failure inside WINDOW).
const MAX_TRACKED: usize = 10_000;

pub fn now() -> u64 {
    db::now_s()
}

pub fn random_token(bytes: usize) -> String {
    let mut buf = vec![0u8; bytes];
    rand::fill(&mut buf[..]);
    base64::engine::general_purpose::URL_SAFE_NO_PAD.encode(buf)
}

fn digest(token: &str) -> String {
    hex::encode(Sha256::digest(token.as_bytes()))
}

/// Equal-length comparison without early exit (tokens and CSRF values).
pub fn same(a: &str, b: &str) -> bool {
    let (a, b) = (a.as_bytes(), b.as_bytes());
    a.len() == b.len() && a.iter().zip(b).fold(0u8, |acc, (x, y)| acc | (x ^ y)) == 0
}

pub fn hash_password(password: &str) -> Result<String> {
    Ok(Argon2::default().hash_password(password.as_bytes()).map_err(|e| anyhow::anyhow!("hash: {e}"))?.to_string())
}

pub fn verify_password(password: &str, phc: &str) -> bool {
    PasswordHash::new(phc).is_ok_and(|h| Argon2::default().verify_password(password.as_bytes(), &h).is_ok())
}

pub fn password_problem(password: &str) -> Option<&'static str> {
    if password.chars().count() < MIN_PASSWORD {
        Some("Use at least 12 characters")
    } else if password.len() > MAX_PASSWORD {
        Some("That password is too long")
    } else {
        None
    }
}

#[derive(Clone, Debug, Serialize)]
pub struct SessionInfo {
    pub id: String,
    pub created: u64,
    pub last_seen: u64,
    pub expires: u64,
    pub user_agent: String,
    pub address: String,
    pub current: bool,
}

#[derive(Clone, Debug)]
pub struct Session {
    pub id: String,
    pub username: String,
    pub csrf: String,
    /// Step-up valid until (Unix ms); 0 when never stepped up.
    pub reauth_until: u64,
}

impl Session {
    /// A step-up of 10 minutes or less is in force.
    pub fn stepped_up(&self, now_ms: u64) -> bool {
        self.reauth_until > now_ms
    }
}

pub struct Auth {
    pub(crate) db: Arc<Db>,
    setup_token_path: PathBuf,
    failures: Mutex<HashMap<IpAddr, Vec<u64>>>,
    global_failures: Mutex<Vec<u64>>,
    max_age: u64,
    idle: u64,
    /// A real Argon2id hash verified against when the username is wrong, so timing does not
    /// tell an attacker whether the owner's name was right.
    dummy_hash: String,
}

impl Auth {
    /// Opens (creating or migrating) the database itself: tests and tools.
    #[cfg(test)]
    pub fn open(data_dir: &Path, max_age: u64, idle: u64) -> Result<Auth> {
        let o = db::open(data_dir, None)?;
        Auth::new(o.db, data_dir, max_age, idle)
    }

    pub fn new(db: Arc<Db>, data_dir: &Path, max_age: u64, idle: u64) -> Result<Auth> {
        Ok(Auth {
            db,
            setup_token_path: data_dir.join("setup-token"),
            failures: Mutex::new(HashMap::new()),
            global_failures: Mutex::new(Vec::new()),
            max_age,
            idle,
            dummy_hash: hash_password(&random_token(24))?,
        })
    }

    pub fn needs_setup(&self) -> Result<bool> {
        Ok(store::owner(&self.db.lock())?.is_none())
    }

    /// First run: writes a one-time setup token readable only by the gateway's user. Whoever
    /// can read it (the person who deployed the gateway) can create the owner account; someone
    /// who merely reaches the web page first cannot.
    pub fn ensure_setup_token(&self) -> Result<Option<PathBuf>> {
        if !self.needs_setup()? {
            let _ = std::fs::remove_file(&self.setup_token_path);
            return Ok(None);
        }
        if !self.setup_token_path.exists() {
            let token = random_token(24);
            write_private(&self.setup_token_path, format!("{token}\n").as_bytes())?;
        }
        Ok(Some(self.setup_token_path.clone()))
    }

    pub fn setup(&self, token: &str, username: &str, password: &str) -> Result<()> {
        let expected = std::fs::read_to_string(&self.setup_token_path).unwrap_or_default();
        if expected.trim().is_empty() || !same(expected.trim(), token.trim()) {
            bail!("setup token");
        }
        let hash = hash_password(password)?;
        if !store::create_owner(&mut self.db.lock(), username, &hash, now())? {
            bail!("already set up");
        }
        let _ = std::fs::remove_file(&self.setup_token_path);
        Ok(())
    }

    /// True: too many failures from this address (an IPv6 address's /64) or overall; answer 429
    /// without checking the password. Asking never adds an entry: only failures do, so a flood
    /// of distinct client addresses (behind a trusted proxy, or an IPv6 range) cannot grow the
    /// table (review finding: unbounded growth).
    pub fn rate_limited(&self, ip: IpAddr) -> bool {
        let key = crate::proxy::rate_key(ip);
        let cutoff = now().saturating_sub(WINDOW);
        let mine = {
            let mut per = self.failures.lock().unwrap_or_else(|p| p.into_inner());
            match per.get_mut(&key) {
                Some(list) => {
                    list.retain(|t| *t > cutoff);
                    let n = list.len();
                    if n == 0 {
                        per.remove(&key);
                    }
                    n
                }
                None => 0,
            }
        };
        let mut global = self.global_failures.lock().unwrap_or_else(|p| p.into_inner());
        global.retain(|t| *t > cutoff);
        mine >= PER_IP_FAILURES || global.len() >= GLOBAL_FAILURES
    }

    /// Counts a failed password check (login, setup, step-up, password change) against `ip` and
    /// overall. Past MAX_TRACKED addresses, those with no failure inside WINDOW are dropped.
    pub fn failed(&self, ip: IpAddr) {
        let key = crate::proxy::rate_key(ip);
        let t = now();
        let cutoff = t.saturating_sub(WINDOW);
        {
            let mut per = self.failures.lock().unwrap_or_else(|p| p.into_inner());
            if per.len() >= MAX_TRACKED {
                per.retain(|_, v| {
                    v.retain(|x| *x > cutoff);
                    !v.is_empty()
                });
            }
            let list = per.entry(key).or_default();
            list.retain(|x| *x > cutoff);
            list.push(t);
        }
        let mut global = self.global_failures.lock().unwrap_or_else(|p| p.into_inner());
        global.retain(|x| *x > cutoff);
        global.push(t);
    }

    #[cfg(test)]
    fn tracked(&self) -> usize {
        self.failures.lock().unwrap().len()
    }

    /// Returns (token for the cookie, session) on success.
    pub fn login(&self, username: &str, password: &str, ip: IpAddr, user_agent: &str) -> Result<Option<(String, Session)>> {
        let owner = store::owner(&self.db.lock())?;
        let ok = match &owner {
            Some(o) => {
                let pw = verify_password(password, &o.hash);
                same(&o.username, username) && pw
            }
            None => {
                verify_password(password, &self.dummy_hash);
                false
            }
        };
        let address = ip.to_string();
        if let Some(o) = owner.filter(|_| ok) {
            let token = random_token(32);
            let csrf = random_token(32);
            let id = digest(&token);
            let t = now();
            let ua: String = user_agent.chars().take(200).collect();
            // Only if the password is still the one that was checked: a change in between ends every session, and must
            // not be followed by a new one for the old password.
            if store::sign_in(&mut self.db.lock(), store::NewSession { id: &id, csrf: &csrf, now: t, expires: t + self.max_age, user_agent: &ua, ip: &address }, &o.hash)? {
                return Ok(Some((token, Session { id, username: o.username, csrf, reauth_until: 0 })));
            }
        }
        self.failed(ip);
        store::failed(&self.db.lock(), store::Failed::SignIn, &address)?;
        Ok(None)
    }

    /// The live session for a cookie token, refreshing its idle clock.
    pub fn session(&self, token: &str) -> Result<Option<Session>> {
        self.live(token, true)
    }

    /// [`Auth::session`] without refreshing the idle clock (M08 S5, TM-12): the open sockets'
    /// 30 s re-check. Revoked, expired and idle sessions are refused all the same.
    pub fn session_peek(&self, token: &str) -> Result<Option<Session>> {
        self.live(token, false)
    }

    fn live(&self, token: &str, refresh: bool) -> Result<Option<Session>> {
        let id = digest(token);
        let t = now();
        let db = self.db.lock();
        let Some(s) = store::session(&db, &id)? else { return Ok(None) };
        let idle = t.saturating_sub(s.last_seen);
        if s.revoked || t >= s.expires || idle > self.idle {
            return Ok(None);
        }
        if refresh && idle >= 30 {
            store::touch(&db, &id, t)?;
        }
        Ok(Some(Session { id, username: s.username, csrf: s.csrf, reauth_until: s.reauth_until }))
    }

    /// Step-up: checks the owner's password again and, if right, lets this session perform
    /// sensitive actions until `now + 10 min` (returned, Unix ms). A wrong password counts as a
    /// failed login for `ip` (the same limits; the caller checks `rate_limited` first).
    pub fn reauth(&self, session_id: &str, password: &str, ip: IpAddr) -> Result<Option<u64>> {
        let Some(hash) = self.check_password(password)? else {
            self.failed(ip);
            store::failed(&self.db.lock(), store::Failed::StepUp, &ip.to_string())?;
            return Ok(None);
        };
        let until = db::now_ms() + optermix_protocol::limits::REAUTH_MS;
        Ok(store::step_up(&mut self.db.lock(), session_id, until, &hash, &ip.to_string())?.then_some(until))
    }

    /// The owner's stored hash when `password` matches it. Takes as long when there is no owner.
    fn check_password(&self, password: &str) -> Result<Option<String>> {
        let hash = store::owner(&self.db.lock())?.map(|o| o.hash);
        let ok = verify_password(password, hash.as_deref().unwrap_or(&self.dummy_hash));
        Ok(hash.filter(|_| ok))
    }

    /// M10: step-up for a mobile device (`POST /api/v2/mobile/reauth`, a signed request): the
    /// owner's password again, with the same failure limits as [`Auth::reauth`]. Sets the
    /// device's `reauth_until`; None for a wrong password or a device that is gone or revoked.
    pub fn reauth_mobile(&self, device_id: &str, password: &str, ip: IpAddr) -> Result<Option<u64>> {
        let hash = self.check_password(password)?;
        let actor = format!("device:{device_id}");
        let audit_as = |db: &Connection, event: &str| db::audit(db, &db::Audit { event, detail: device_id, actor: &actor, machine_id: None, ip: &ip.to_string() });
        let Some(hash) = hash else {
            self.failed(ip);
            audit_as(&self.db.lock(), "reauth_failed")?;
            return Ok(None);
        };
        let until = db::now_ms() + optermix_protocol::limits::REAUTH_MS;
        let db = self.db.lock();
        let n = db.execute("UPDATE mobile_devices SET reauth_until = ?1 WHERE id = ?2 AND revoked IS NULL AND EXISTS (SELECT 1 FROM owner WHERE hash = ?3)", params![until as i64, device_id, hash])?;
        if n == 0 {
            return Ok(None);
        }
        audit_as(&db, "reauth")?;
        Ok(Some(until))
    }

    pub fn revoke(&self, id: &str) -> Result<bool> {
        store::revoke(&mut self.db.lock(), id)
    }

    pub fn revoke_others(&self, keep: &str) -> Result<usize> {
        store::revoke_others(&self.db.lock(), keep)
    }

    pub fn sessions(&self, current: &str) -> Result<Vec<SessionInfo>> {
        let t = now();
        let all = store::sessions(&self.db.lock(), t)?;
        Ok(all
            .into_iter()
            .filter(|s| t.saturating_sub(s.last_seen) <= self.idle)
            .map(|s| SessionInfo { current: s.id == current, id: s.id, created: s.created, last_seen: s.last_seen, expires: s.expires, user_agent: s.user_agent, address: s.address })
            .collect())
    }

    /// Changes the password after checking the current one; every other session is revoked.
    /// A wrong current password counts as a failed login for `ip` (the same limits as login and
    /// step-up; the caller checks `rate_limited` first) and is audited `password_change_failed`.
    pub fn change_password(&self, session_id: &str, current: &str, new: &str, ip: IpAddr) -> Result<bool> {
        let Some(hash) = self.check_password(current)? else {
            self.failed(ip);
            store::failed(&self.db.lock(), store::Failed::PasswordChange, &ip.to_string())?;
            return Ok(false);
        };
        let new_hash = hash_password(new)?;
        store::change_password(&mut self.db.lock(), session_id, &hash, &new_hash, &ip.to_string())
    }

    pub fn audit_tail(&self, n: usize) -> Result<Vec<(u64, String, String)>> {
        crate::store::audit::tail(&self.db.lock(), n)
    }
}

fn write_private(path: &Path, bytes: &[u8]) -> Result<()> {
    use std::io::Write;
    let mut o = std::fs::OpenOptions::new();
    o.write(true).create_new(true);
    #[cfg(unix)]
    {
        use std::os::unix::fs::OpenOptionsExt;
        o.mode(0o600);
    }
    o.open(path)?.write_all(bytes)?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    fn temp(name: &str) -> PathBuf {
        let d = std::env::temp_dir().join(format!("rea-gw-auth-{name}-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&d);
        d
    }

    #[test]
    fn setup_needs_the_local_token_and_happens_once() {
        let d = temp("setup");
        let a = Auth::open(&d, 3600, 600).unwrap();
        let path = a.ensure_setup_token().unwrap().unwrap();
        let token = std::fs::read_to_string(&path).unwrap();
        assert!(a.setup("wrong", "owner", "correct horse battery").is_err());
        a.setup(token.trim(), "owner", "correct horse battery").unwrap();
        assert!(!path.exists(), "the token is single-use");
        assert!(a.setup(token.trim(), "intruder", "another long password").is_err());
        assert!(!a.needs_setup().unwrap());
        let _ = std::fs::remove_dir_all(d);
    }

    #[test]
    fn sessions_expire_revoke_and_store_no_token() {
        let d = temp("sessions");
        let a = Auth::open(&d, 3600, 600).unwrap();
        let t = std::fs::read_to_string(a.ensure_setup_token().unwrap().unwrap()).unwrap();
        a.setup(t.trim(), "owner", "correct horse battery").unwrap();
        let ip: IpAddr = "127.0.0.1".parse().unwrap();
        assert!(a.login("owner", "wrong password!!", ip, "ua").unwrap().is_none());
        assert!(a.login("nobody", "correct horse battery", ip, "ua").unwrap().is_none());
        let (token, s) = a.login("owner", "correct horse battery", ip, "ua").unwrap().unwrap();
        assert_eq!(a.session(&token).unwrap().unwrap().id, s.id);
        // The database holds a digest, never the cookie value.
        let stored: i64 = a.db.lock().query_row("SELECT COUNT(*) FROM sessions WHERE id = ?1", params![token], |r| r.get(0)).unwrap();
        assert_eq!(stored, 0);
        assert!(a.revoke(&s.id).unwrap());
        assert!(a.session(&token).unwrap().is_none());
        let _ = std::fs::remove_dir_all(d);
    }

    #[test]
    fn backup_is_a_working_copy() {
        let d = temp("backup");
        let a = Auth::open(&d, 3600, 600).unwrap();
        let t = std::fs::read_to_string(a.ensure_setup_token().unwrap().unwrap()).unwrap();
        a.setup(t.trim(), "owner", "correct horse battery").unwrap();
        let copy = d.join("copy.db");
        let key_copy = crate::db::backup(&d, &copy).unwrap().expect("the key is copied too");
        assert!(crate::db::backup(&d, &copy).is_err(), "never overwrites");
        let restored = d.join("restored");
        std::fs::create_dir_all(&restored).unwrap();
        std::fs::copy(&copy, restored.join("gateway.db")).unwrap();
        // The key copy goes back with the database (the restored Hub keeps its identity).
        std::fs::copy(&key_copy, restored.join("hub.key")).unwrap();
        let b = Auth::open(&restored, 3600, 600).unwrap();
        assert!(!b.needs_setup().unwrap());
        assert!(b.login("owner", "correct horse battery", "127.0.0.1".parse().unwrap(), "x").unwrap().is_some());
        let _ = std::fs::remove_dir_all(d);
    }

    #[test]
    fn repeated_failures_are_rate_limited() {
        let d = temp("rate");
        let a = Auth::open(&d, 3600, 600).unwrap();
        let ip: IpAddr = "10.0.0.9".parse().unwrap();
        for _ in 0..PER_IP_FAILURES {
            assert!(!a.rate_limited(ip));
            let _ = a.login("x", "y", ip, "ua");
        }
        assert!(a.rate_limited(ip));
        assert!(!a.rate_limited("10.0.0.10".parse().unwrap()));
        let _ = std::fs::remove_dir_all(d);
    }

    #[test]
    fn asking_about_addresses_never_grows_the_failure_table() {
        let d = temp("bounded");
        let a = Auth::open(&d, 3600, 600).unwrap();
        // 20,000 distinct clients asked about (a flood behind the trusted proxy): nothing kept.
        for i in 0..20_000u32 {
            let ip = IpAddr::from([10, (i >> 16) as u8, (i >> 8) as u8, i as u8]);
            assert!(!a.rate_limited(ip));
        }
        assert_eq!(a.tracked(), 0);
        // A failure creates one entry; an expired one is dropped when asked about again.
        let ip: IpAddr = "10.200.0.1".parse().unwrap();
        a.failed(ip);
        assert_eq!(a.tracked(), 1);
        a.failures.lock().unwrap().get_mut(&ip).unwrap()[0] = now() - WINDOW - 1;
        assert!(!a.rate_limited(ip));
        assert_eq!(a.tracked(), 0, "an address whose failures aged out is forgotten");
        // Past MAX_TRACKED, failures older than WINDOW are pruned before a new entry is added.
        {
            let mut per = a.failures.lock().unwrap();
            for i in 0..MAX_TRACKED as u32 {
                per.insert(IpAddr::from([172, 16 + (i >> 16) as u8, (i >> 8) as u8, i as u8]), vec![1]);
            }
        }
        a.failed("10.200.0.2".parse().unwrap());
        assert_eq!(a.tracked(), 1, "stale entries pruned");
        let _ = std::fs::remove_dir_all(d);
    }

    #[test]
    fn an_ipv6_client_cannot_dodge_the_limit_inside_its_64() {
        let d = temp("v6");
        let a = Auth::open(&d, 3600, 600).unwrap();
        for i in 0..PER_IP_FAILURES as u16 {
            let ip = IpAddr::from([0x2001, 0xdb8, 0, 7, i, i, i, 1]);
            assert!(!a.rate_limited(ip));
            a.failed(ip);
        }
        assert!(a.rate_limited("2001:db8:0:7:ffff::9".parse().unwrap()), "the same /64");
        assert!(!a.rate_limited("2001:db8:0:8::1".parse().unwrap()), "another /64");
        let _ = std::fs::remove_dir_all(d);
    }

    #[test]
    fn step_up_needs_the_password_lasts_ten_minutes_and_counts_failures() {
        let d = temp("reauth");
        let a = Auth::open(&d, 3600, 600).unwrap();
        let t = std::fs::read_to_string(a.ensure_setup_token().unwrap().unwrap()).unwrap();
        a.setup(t.trim(), "owner", "correct horse battery").unwrap();
        let ip: IpAddr = "10.1.2.3".parse().unwrap();
        let (token, s) = a.login("owner", "correct horse battery", ip, "ua").unwrap().unwrap();
        assert!(!a.session(&token).unwrap().unwrap().stepped_up(crate::db::now_ms()), "a new session is not stepped up");
        assert!(a.reauth(&s.id, "wrong password!!", ip).unwrap().is_none());
        assert!(!a.session(&token).unwrap().unwrap().stepped_up(crate::db::now_ms()));
        let until = a.reauth(&s.id, "correct horse battery", ip).unwrap().unwrap();
        let now = crate::db::now_ms();
        assert!(until > now && until <= now + optermix_protocol::limits::REAUTH_MS);
        let live = a.session(&token).unwrap().unwrap();
        assert!(live.stepped_up(now) && !live.stepped_up(until));
        // Wrong step-up passwords count like failed logins.
        for _ in 0..PER_IP_FAILURES - 1 {
            let _ = a.reauth(&s.id, "still wrong!!", ip);
        }
        assert!(a.rate_limited(ip));
        // A revoked session cannot step up.
        a.revoke(&s.id).unwrap();
        assert!(a.reauth(&s.id, "correct horse battery", "10.9.9.9".parse().unwrap()).unwrap().is_none());
        let ips: Vec<String> = a.db.lock().prepare("SELECT ip FROM audit WHERE event IN ('login', 'reauth', 'reauth_failed')").unwrap().query_map([], |r| r.get(0)).unwrap().map(Result::unwrap).collect();
        assert!(!ips.is_empty() && ips.iter().all(|i| i == "10.1.2.3"), "audit rows carry the client address: {ips:?}");
        let _ = std::fs::remove_dir_all(d);
    }

    #[test]
    fn password_change_checks_the_old_one_and_ends_other_sessions() {
        let d = temp("pw");
        let a = Auth::open(&d, 3600, 600).unwrap();
        let t = std::fs::read_to_string(a.ensure_setup_token().unwrap().unwrap()).unwrap();
        a.setup(t.trim(), "owner", "correct horse battery").unwrap();
        let ip: IpAddr = "127.0.0.1".parse().unwrap();
        let (t1, s1) = a.login("owner", "correct horse battery", ip, "one").unwrap().unwrap();
        let (t2, _) = a.login("owner", "correct horse battery", ip, "two").unwrap().unwrap();
        assert!(!a.change_password(&s1.id, "not it at all", "a brand new passphrase", ip).unwrap());
        assert!(a.change_password(&s1.id, "correct horse battery", "a brand new passphrase", ip).unwrap());
        assert!(a.session(&t1).unwrap().is_some());
        assert!(a.session(&t2).unwrap().is_none());
        assert!(a.login("owner", "a brand new passphrase", ip, "x").unwrap().is_some());
        let _ = std::fs::remove_dir_all(d);
    }

    /// A password change that lands between the check of a password and the new session wins.
    #[test]
    fn a_password_changed_meanwhile_opens_nothing() {
        let d = temp("pwrace");
        let a = Auth::open(&d, 3600, 600).unwrap();
        let t = std::fs::read_to_string(a.ensure_setup_token().unwrap().unwrap()).unwrap();
        a.setup(t.trim(), "owner", "correct horse battery").unwrap();
        let ip: IpAddr = "127.0.0.1".parse().unwrap();
        let (_, s) = a.login("owner", "correct horse battery", ip, "one").unwrap().unwrap();
        let checked = a.check_password("correct horse battery").unwrap().unwrap();
        assert!(a.change_password(&s.id, "correct horse battery", "a brand new passphrase", ip).unwrap());
        let n = store::NewSession { id: "x", csrf: "c", now: now(), expires: now() + 60, user_agent: "", ip: "127.0.0.1" };
        assert!(!store::sign_in(&mut a.db.lock(), n, &checked).unwrap());
        assert!(!store::step_up(&mut a.db.lock(), &s.id, u64::MAX >> 1, &checked, "127.0.0.1").unwrap());
        assert_eq!(a.sessions(&s.id).unwrap().len(), 1);
        let _ = std::fs::remove_dir_all(d);
    }

    #[test]
    fn wrong_current_passwords_count_like_failed_logins() {
        // Review finding: POST /api/v1/auth/password allowed unlimited guesses with a session.
        let d = temp("pwlimit");
        let a = Auth::open(&d, 3600, 600).unwrap();
        let t = std::fs::read_to_string(a.ensure_setup_token().unwrap().unwrap()).unwrap();
        a.setup(t.trim(), "owner", "correct horse battery").unwrap();
        let ip: IpAddr = "10.3.3.3".parse().unwrap();
        let (_, s) = a.login("owner", "correct horse battery", ip, "ua").unwrap().unwrap();
        for i in 0..PER_IP_FAILURES {
            assert!(!a.rate_limited(ip), "{i}");
            assert!(!a.change_password(&s.id, "guess guess guess", "a brand new passphrase", ip).unwrap());
        }
        assert!(a.rate_limited(ip), "the sixth guess is refused before checking");
        let n: i64 = a.db.lock().query_row("SELECT COUNT(*) FROM audit WHERE event = 'password_change_failed' AND ip = '10.3.3.3'", [], |r| r.get(0)).unwrap();
        assert_eq!(n, PER_IP_FAILURES as i64);
        let _ = std::fs::remove_dir_all(d);
    }
}
