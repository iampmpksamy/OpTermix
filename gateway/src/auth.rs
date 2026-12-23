//! Single-owner authentication: first-run setup guarded by a local token, Argon2id passwords,
//! server-side sessions (only a SHA-256 of the token is stored), per-session CSRF tokens,
//! expiry, idle timeout, revocation and login rate limiting. No default credentials exist.
//!
//! M08: the database and its migration live in db.rs (shared with devices and pairing); a
//! session can be stepped up (`reauth`, 10 minutes) for sensitive actions; addresses are the
//! real client address (proxy.rs) and are recorded in `audit.ip`.

use crate::db::{self, Db};
use crate::factor;
use crate::store::auth::Proof;
use crate::store::hub::Store;
use anyhow::{Context, Result, bail};
use optermix_protocol::ids::{self, IdKind};
use argon2::Argon2;
use argon2::password_hash::{PasswordHasher, PasswordVerifier, phc::PasswordHash};
use base64::Engine;
use crate::store::hub::auth as store;
use std::sync::Arc;
use serde::Serialize;
use sha2::{Digest, Sha256};
use std::collections::HashMap;
use std::net::IpAddr;
use std::path::{Path, PathBuf};
use std::sync::Mutex;

pub const MIN_PASSWORD: usize = 12;
pub const MAX_PASSWORD: usize = 1024;
pub const MAX_CODE: usize = 64;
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
    /// Held while an attempt is asked for and counted.
    turn: Mutex<()>,
    sealer: Option<Arc<factor::Sealer>>,
}

/// See [`Auth::attempt`].
struct Attempt<'a> {
    auth: &'a Auth,
    key: IpAddr,
    at: u64,
}

impl Attempt<'_> {
    /// It was no failure (right, or nothing could be checked): it does not count.
    fn right(self) {
        let gone = |l: &mut Vec<u64>| {
            if let Some(i) = l.iter().rposition(|t| *t == self.at) {
                l.remove(i);
            }
        };
        let mut per = self.auth.failures.lock().unwrap_or_else(|p| p.into_inner());
        if let Some(l) = per.get_mut(&self.key) {
            gone(l);
            if l.is_empty() {
                per.remove(&self.key);
            }
        }
        drop(per);
        gone(&mut self.auth.global_failures.lock().unwrap_or_else(|p| p.into_inner()));
    }
}

/// What came of a password, and a code where one is needed.
#[derive(Debug, PartialEq)]
pub enum Answer<T> {
    Yes(T),
    Wrong,
    /// The password is right; the person has a second factor and sent no code.
    NeedsCode,
    /// Too many failures: nothing was checked.
    Limited,
}

impl<T> Answer<T> {
    fn map<U>(self, f: impl FnOnce(T) -> U) -> Answer<U> {
        match self {
            Answer::Yes(t) => Answer::Yes(f(t)),
            Answer::Wrong => Answer::Wrong,
            Answer::NeedsCode => Answer::NeedsCode,
            Answer::Limited => Answer::Limited,
        }
    }
    #[cfg(test)]
    pub fn yes(self) -> Option<T> {
        match self {
            Answer::Yes(t) => Some(t),
            _ => None,
        }
    }
}

enum Check {
    /// The person's name and what the database checks again.
    Right(String, store::Checked),
    Wrong,
    NeedsCode,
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
            turn: Mutex::new(()),
            sealer: None,
        })
    }

    /// With the key that seals authenticator secrets.
    pub fn sealing(mut self, sealer: Arc<factor::Sealer>) -> Auth {
        self.sealer = Some(sealer);
        self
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

    /// Takes one attempt for `ip`, counted as failed until [`Attempt::right`] says otherwise; `None` when the limit is reached. Asking
    /// and counting are one step, so requests sent together cannot all pass before the first one fails, and only so many checks (each
    /// needs 19 MiB) run at a time.
    fn attempt(&self, ip: IpAddr) -> Option<Attempt<'_>> {
        let _turn = self.turn.lock().unwrap_or_else(|p| p.into_inner());
        if self.rate_limited(ip) {
            return None;
        }
        self.failed(ip);
        Some(Attempt { auth: self, key: crate::proxy::rate_key(ip), at: now() })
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

    /// Checks the password and, when the person has a second factor, `code`: six digits of the app, a recovery code or the content
    /// of the recovery file. What it returns is checked once more, and used up, by the transaction that acts on it.
    fn check(&self, username: Option<&str>, password: &str, code: Option<&str>) -> Result<Check> {
        let owner = store::owner(&self.db.lock())?;
        // As long when there is no such person.
        let right = verify_password(password, owner.as_ref().map_or(&self.dummy_hash, |o| &o.hash));
        let Some(o) = owner.filter(|o| right && username.is_none_or(|u| same(&o.username, u))) else { return Ok(Check::Wrong) };
        let factor = store::factor(&self.db.lock())?;
        let Some(f) = factor else { return Ok(Check::Right(o.username, store::Checked { hash: o.hash, proof: Proof::Nothing })) };
        let Some(code) = code.map(str::trim).filter(|c| !c.is_empty()) else { return Ok(Check::NeedsCode) };
        let proof = if let Some(digits) = factor::app_code(code) {
            let secret = self.sealer.as_ref().context("no Hub key")?.open(&f.sealed, &f.id)?;
            factor::step_of(&secret, &digits, now(), f.last_step).map(Proof::App)
        } else if let Some(h) = factor::recovery_hash(code) {
            Some(Proof::Recovery(h))
        } else {
            self.recovery_file().filter(|t| same(t, code)).map(|_| Proof::File)
        };
        Ok(proof.map_or(Check::Wrong, |proof| Check::Right(o.username, store::Checked { hash: o.hash, proof })))
    }

    /// The content of the recovery file (`optermix-hub recovery-file`), for an hour after it was made.
    fn recovery_file(&self) -> Option<String> {
        let path = self.recovery_path();
        let age = std::fs::metadata(&path).ok()?.modified().ok()?.elapsed().unwrap_or_default();
        if age.as_secs() > 3600 {
            let _ = std::fs::remove_file(&path);
            return None;
        }
        std::fs::read_to_string(path).ok().map(|t| t.trim().to_owned()).filter(|t| t.len() >= 24)
    }

    fn recovery_path(&self) -> PathBuf {
        self.setup_token_path.with_file_name(RECOVERY_FILE)
    }

    /// The recovery file is good for one use.
    fn used(&self, proof: &Proof) {
        if *proof == Proof::File {
            let _ = std::fs::remove_file(self.recovery_path());
        }
    }

    /// Token for the cookie and session on success.
    pub fn login(&self, username: &str, password: &str, code: Option<&str>, ip: IpAddr, user_agent: &str) -> Result<Answer<(String, Session)>> {
        let address = ip.to_string();
        let Some(attempt) = self.attempt(ip) else { return Ok(Answer::Limited) };
        let checked = match self.check(Some(username), password, code) {
            Ok(c) => c,
            Err(e) => {
                attempt.right();
                return Err(e);
            }
        };
        match checked {
            Check::NeedsCode => {
                attempt.right();
                // Somebody knows the password: the owner should be able to see that.
                store::failed(&self.db.lock(), store::Failed::CodeMissing, &address)?;
                return Ok(Answer::NeedsCode);
            }
            Check::Wrong => {}
            Check::Right(username, checked) => {
                let token = random_token(32);
                let csrf = random_token(32);
                let id = digest(&token);
                let t = now();
                let ua: String = user_agent.chars().take(200).collect();
                let proof = checked.proof.clone();
                // Only if the password is still the one that was checked: a change in between ends every session, and must
                // not be followed by a new one for the old password.
                if store::sign_in(&mut self.db.lock(), store::NewSession { id: &id, csrf: &csrf, now: t, expires: t + self.max_age, user_agent: &ua, ip: &address }, checked)? {
                    self.used(&proof);
                    attempt.right();
                    return Ok(Answer::Yes((token, Session { id, username, csrf, reauth_until: 0 })));
                }
            }
        }
        store::failed(&self.db.lock(), store::Failed::SignIn, &address)?;
        Ok(Answer::Wrong)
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
    pub fn reauth(&self, session_id: &str, password: &str, code: Option<&str>, ip: IpAddr) -> Result<Answer<u64>> {
        let until = db::now_ms() + optermix_protocol::limits::REAUTH_MS;
        self.act(password, code, ip, |db| store::failed(db, store::Failed::StepUp, &ip.to_string()), |db, c| store::step_up(db, session_id, until, c, &ip.to_string())).map(|a| a.map(|()| until))
    }

    /// Checks password and code, then does `act` with them. What is wrong counts like a failed sign-in and is recorded by `failed`.
    fn act(&self, password: &str, code: Option<&str>, ip: IpAddr, failed: impl Fn(&Store) -> Result<()>, act: impl FnOnce(&mut Store, store::Checked) -> Result<bool>) -> Result<Answer<()>> {
        let Some(attempt) = self.attempt(ip) else { return Ok(Answer::Limited) };
        let checked = match self.check(None, password, code) {
            Ok(c) => c,
            Err(e) => {
                attempt.right();
                return Err(e);
            }
        };
        match checked {
            Check::NeedsCode => {
                attempt.right();
                Ok(Answer::NeedsCode)
            }
            Check::Wrong => {
                failed(&self.db.lock())?;
                Ok(Answer::Wrong)
            }
            Check::Right(_, checked) => {
                let proof = checked.proof.clone();
                let done = act(&mut self.db.lock(), checked)?;
                if done {
                    self.used(&proof);
                    attempt.right();
                } else if proof == Proof::Nothing {
                    // The password changed meanwhile, or the session or device ended: not a guess.
                    attempt.right();
                } else {
                    // A code that was used a moment ago, or a recovery code that is none of the person's.
                    failed(&self.db.lock())?;
                }
                Ok(if done { Answer::Yes(()) } else { Answer::Wrong })
            }
        }
    }

    /// M10: step-up for a mobile device (`POST /api/v2/mobile/reauth`, a signed request): the
    /// owner's password (and code) again, with the same failure limits as [`Auth::reauth`]. Sets the
    /// device's `reauth_until`; `Wrong` also for a device that is gone or revoked.
    pub fn reauth_mobile(&self, device_id: &str, password: &str, code: Option<&str>, ip: IpAddr) -> Result<Answer<u64>> {
        use crate::store::hub::phones;
        let until = db::now_ms() + optermix_protocol::limits::REAUTH_MS;
        self.act(password, code, ip, |db| phones::step_up_failed(db, device_id, &ip.to_string()), |db, c| phones::step_up(db, device_id, until, c, &ip.to_string())).map(|a| a.map(|()| until))
    }

    // ---- M13-S8: the second factor

    /// Whether this Hub can have one, whether it is on, and how many recovery codes are left.
    pub fn factor_state(&self) -> Result<(bool, bool, u64)> {
        let db = self.db.lock();
        Ok((db.has_second_factors(), store::factor(&db)?.is_some(), store::recovery_codes_left(&db)?))
    }

    /// A new authenticator app that waits for its first code: its id and secret. `None`: one is in use already.
    pub fn offer_factor(&self) -> Result<Option<(String, [u8; 20])>> {
        let secret = factor::new_secret();
        // The id binds the sealed secret to its row.
        let id = crate::to_postgres::uuid_of(IdKind::Op, &ids::new_id(IdKind::Op)).context("a new id")?;
        let sealed = self.sealer.as_ref().context("no Hub key")?.seal(&secret, &id)?;
        Ok(store::offer_factor(&self.db.lock(), &store::Factor { id: id.clone(), sealed, last_step: 0 })?.then_some((id, secret)))
    }

    /// The app's first code: on success the recovery codes, shown once. A wrong code counts like a failed sign-in.
    pub fn confirm_factor(&self, session_id: &str, id: &str, code: &str, ip: IpAddr) -> Result<Option<Vec<String>>> {
        let Some(attempt) = self.attempt(ip) else { return Ok(None) };
        let offered = store::offered_factor(&self.db.lock())?.filter(|f| f.id == id);
        let step = match (&offered, factor::app_code(code)) {
            (Some(f), Some(c)) => factor::step_of(&self.sealer.as_ref().context("no Hub key")?.open(&f.sealed, &f.id)?, &c, now(), 0),
            _ => None,
        };
        let (codes, hashes) = recovery_codes();
        if let Some(step) = step
            && store::confirm_factor(&self.db.lock(), id, step, &hashes, session_id, &ip.to_string())?
        {
            attempt.right();
            return Ok(Some(codes));
        }
        Ok(None)
    }

    pub fn remove_factor(&self, ip: IpAddr) -> Result<bool> {
        store::remove_factor(&self.db.lock(), &ip.to_string())
    }

    pub fn renew_recovery_codes(&self, ip: IpAddr) -> Result<Option<Vec<String>>> {
        let (codes, hashes) = recovery_codes();
        Ok(store::new_recovery_codes(&self.db.lock(), &hashes, &ip.to_string())?.then_some(codes))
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
    pub fn change_password(&self, session_id: &str, current: &str, code: Option<&str>, new: &str, ip: IpAddr) -> Result<Answer<()>> {
        let new_hash = hash_password(new)?;
        self.act(current, code, ip, |db| store::failed(db, store::Failed::PasswordChange, &ip.to_string()), |db, c| store::change_password(db, session_id, c, &new_hash, &ip.to_string()))
    }

    pub fn audit_tail(&self, n: usize) -> Result<Vec<(u64, String, String)>> {
        crate::store::hub::audit::tail(&self.db.lock(), n)
    }
}

fn recovery_codes() -> (Vec<String>, Vec<[u8; 32]>) {
    let codes: Vec<String> = (0..factor::RECOVERY_CODES).map(|_| factor::new_recovery_code()).collect();
    let hashes = codes.iter().filter_map(|c| factor::recovery_hash(c)).collect();
    (codes, hashes)
}

/// The recovery file's name in the data folder.
pub const RECOVERY_FILE: &str = "recovery-token";

/// `optermix-hub recovery-file`: a way in for whoever lost the phone and the recovery codes and can reach the Hub's data folder. Its
/// content counts as the code of ONE sign-in, together with the password, within an hour; the second factor ends with it.
pub fn make_recovery_file(data_dir: &Path) -> Result<PathBuf> {
    let path = data_dir.join(RECOVERY_FILE);
    let _ = std::fs::remove_file(&path);
    write_private(&path, format!("{}\n", random_token(24)).as_bytes())?;
    Ok(path)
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
    use rusqlite::params;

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
        assert!(a.login("owner", "wrong password!!", None, ip, "ua").unwrap().yes().is_none());
        assert!(a.login("nobody", "correct horse battery", None, ip, "ua").unwrap().yes().is_none());
        let (token, s) = a.login("owner", "correct horse battery", None, ip, "ua").unwrap().yes().unwrap();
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
        assert!(b.login("owner", "correct horse battery", None, "127.0.0.1".parse().unwrap(), "x").unwrap().yes().is_some());
        let _ = std::fs::remove_dir_all(d);
    }

    /// M13 review: the limit was asked before the slow check and counted after it, so attempts sent together all passed.
    #[test]
    fn attempts_at_the_same_moment_share_the_limit() {
        let d = temp("burst");
        let a = Auth::open(&d, 3600, 600).unwrap();
        let t = std::fs::read_to_string(a.ensure_setup_token().unwrap().unwrap()).unwrap();
        a.setup(t.trim(), "owner", "correct horse battery").unwrap();
        let ip: IpAddr = "10.4.4.4".parse().unwrap();
        let all: Vec<_> = std::thread::scope(|s| {
            let h: Vec<_> = (0..40).map(|_| s.spawn(|| a.login("owner", "a guess at it", None, ip, "ua").unwrap())).collect();
            h.into_iter().map(|h| h.join().unwrap()).collect()
        });
        assert_eq!((all.iter().filter(|r| matches!(r, Answer::Wrong)).count(), all.iter().filter(|r| matches!(r, Answer::Limited)).count()), (PER_IP_FAILURES, 40 - PER_IP_FAILURES));
        // The right password does not use the limit up, however often.
        let ip: IpAddr = "10.4.4.5".parse().unwrap();
        for _ in 0..PER_IP_FAILURES + 2 {
            assert!(a.login("owner", "correct horse battery", None, ip, "ua").unwrap().yes().is_some());
        }
        assert!(!a.rate_limited(ip));
        let _ = std::fs::remove_dir_all(d);
    }

    #[test]
    fn repeated_failures_are_rate_limited() {
        let d = temp("rate");
        let a = Auth::open(&d, 3600, 600).unwrap();
        let ip: IpAddr = "10.0.0.9".parse().unwrap();
        for _ in 0..PER_IP_FAILURES {
            assert!(!a.rate_limited(ip));
            let _ = a.login("x", "y", None, ip, "ua");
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
        let (token, s) = a.login("owner", "correct horse battery", None, ip, "ua").unwrap().yes().unwrap();
        assert!(!a.session(&token).unwrap().unwrap().stepped_up(crate::db::now_ms()), "a new session is not stepped up");
        assert!(a.reauth(&s.id, "wrong password!!", None, ip).unwrap().yes().is_none());
        assert!(!a.session(&token).unwrap().unwrap().stepped_up(crate::db::now_ms()));
        let until = a.reauth(&s.id, "correct horse battery", None, ip).unwrap().yes().unwrap();
        let now = crate::db::now_ms();
        assert!(until > now && until <= now + optermix_protocol::limits::REAUTH_MS);
        let live = a.session(&token).unwrap().unwrap();
        assert!(live.stepped_up(now) && !live.stepped_up(until));
        // Wrong step-up passwords count like failed logins.
        for _ in 0..PER_IP_FAILURES - 1 {
            let _ = a.reauth(&s.id, "still wrong!!", None, ip);
        }
        assert!(a.rate_limited(ip));
        // A revoked session cannot step up.
        a.revoke(&s.id).unwrap();
        assert!(a.reauth(&s.id, "correct horse battery", None, "10.9.9.9".parse().unwrap()).unwrap().yes().is_none());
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
        let (t1, s1) = a.login("owner", "correct horse battery", None, ip, "one").unwrap().yes().unwrap();
        let (t2, _) = a.login("owner", "correct horse battery", None, ip, "two").unwrap().yes().unwrap();
        assert!(!a.change_password(&s1.id, "not it at all", None, "a brand new passphrase", ip).unwrap().yes().is_some());
        assert!(a.change_password(&s1.id, "correct horse battery", None, "a brand new passphrase", ip).unwrap().yes().is_some());
        assert!(a.session(&t1).unwrap().is_some());
        assert!(a.session(&t2).unwrap().is_none());
        assert!(a.login("owner", "a brand new passphrase", None, ip, "x").unwrap().yes().is_some());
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
        let (_, s) = a.login("owner", "correct horse battery", None, ip, "one").unwrap().yes().unwrap();
        let checked = match a.check(None, "correct horse battery", None).unwrap() { Check::Right(_, c) => c, _ => panic!("the right password") };
        assert!(a.change_password(&s.id, "correct horse battery", None, "a brand new passphrase", ip).unwrap().yes().is_some());
        let n = store::NewSession { id: "x", csrf: "c", now: now(), expires: now() + 60, user_agent: "", ip: "127.0.0.1" };
        assert!(!store::sign_in(&mut a.db.lock(), n, checked.clone()).unwrap());
        assert!(!store::step_up(&mut a.db.lock(), &s.id, u64::MAX >> 1, checked, "127.0.0.1").unwrap());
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
        let (_, s) = a.login("owner", "correct horse battery", None, ip, "ua").unwrap().yes().unwrap();
        for i in 0..PER_IP_FAILURES {
            assert!(!a.rate_limited(ip), "{i}");
            assert!(!a.change_password(&s.id, "guess guess guess", None, "a brand new passphrase", ip).unwrap().yes().is_some());
        }
        assert!(a.rate_limited(ip), "the sixth guess is refused before checking");
        let n: i64 = a.db.lock().query_row("SELECT COUNT(*) FROM audit WHERE event = 'password_change_failed' AND ip = '10.3.3.3'", [], |r| r.get(0)).unwrap();
        assert_eq!(n, PER_IP_FAILURES as i64);
        let _ = std::fs::remove_dir_all(d);
    }
}
