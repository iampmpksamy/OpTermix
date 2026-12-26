//! What every terminal socket shares: the limit on open ones, the 30 s re-check of its session, and the label of who holds control. The
//! socket itself is `rea-terminal.v2` (attach_v2.rs, relay.rs). `rea-terminal.v1` and the other machine routes of `/api/v1` were removed
//! in M14-S7 (#122).

use crate::AppState;
use crate::api;
use axum::http::{HeaderMap, header};
use optermix_protocol::sanitize;
use std::sync::Arc;
use std::sync::atomic::{AtomicUsize, Ordering};
use tokio::sync::Semaphore;

/// How many terminal sockets are open, and the limit on them.
pub struct Terminals {
    limit: Arc<Semaphore>,
    max: usize,
    open: Arc<AtomicUsize>,
}

/// Counts one open terminal socket until dropped.
pub struct OpenGuard(Arc<AtomicUsize>);

impl Drop for OpenGuard {
    fn drop(&mut self) {
        self.0.fetch_sub(1, Ordering::Relaxed);
    }
}

impl Terminals {
    pub fn new(max: usize) -> Self {
        Terminals { limit: Arc::new(Semaphore::new(max)), max, open: Arc::new(AtomicUsize::new(0)) }
    }

    pub fn in_use(&self) -> usize {
        self.open.load(Ordering::Relaxed).min(self.max)
    }

    pub fn limit(&self) -> Arc<Semaphore> {
        self.limit.clone()
    }

    pub fn opened(&self) -> OpenGuard {
        self.open.fetch_add(1, Ordering::Relaxed);
        OpenGuard(self.open.clone())
    }
}

/// The socket's upgrade guard again, for the 30 s re-check: no device credential, the exact
/// Origin, and the same live session (the same cookie parser as the upgrade). Revoked, expired
/// and idle sessions fail it. Only `active` (input was typed since the last re-check) refreshes
/// the session's idle clock: an open page by itself never keeps a session alive (TM-12).
pub fn still_valid(st: &AppState, headers: &HeaderMap, session_id: &str, active: bool) -> bool {
    // M10: a mobile device's socket (its upgrade was a verified signed request) stays while its
    // device is live; it has no cookie session and no Origin.
    if let Some(ok) = crate::mobile::socket_still_valid(st, headers, session_id) {
        return ok;
    }
    if api::device_credential(headers) || !api::origin_ok(st, headers) {
        return false;
    }
    let s = if active { api::session(st, headers) } else { api::session_peek(st, headers) };
    s.is_ok_and(|s| s.id == session_id)
}

/// A short label for a lease holder from the browser's User-Agent ("Firefox · Linux").
pub fn client_label(headers: &HeaderMap) -> String {
    // M10: a phone or tablet is labelled by its device name ("Tab A8 · tablet").
    if let Some(l) = crate::mobile::label(headers) {
        return l;
    }
    let ua = headers.get(header::USER_AGENT).and_then(|v| v.to_str().ok()).unwrap_or("");
    let browser = [("Edg/", "Edge"), ("Firefox/", "Firefox"), ("Chrome/", "Chrome"), ("Safari/", "Safari"), ("node", "Node")].iter().find(|(k, _)| ua.contains(k)).map(|(_, n)| *n).unwrap_or("Browser");
    let os = [("Android", "Android"), ("iPhone", "iPhone"), ("iPad", "iPad"), ("Windows", "Windows"), ("Mac OS X", "macOS"), ("Linux", "Linux")].iter().find(|(k, _)| ua.contains(k)).map(|(_, n)| *n);
    let label = match os {
        Some(os) => format!("{browser} · {os}"),
        None => browser.to_owned(),
    };
    sanitize::holder_label(&label)
}

#[cfg(test)]
mod tests {
    use super::*;
    use axum::http::HeaderValue;

    #[test]
    fn holder_labels_come_from_the_user_agent() {
        let mut h = HeaderMap::new();
        assert_eq!(client_label(&h), "Browser");
        h.insert(header::USER_AGENT, HeaderValue::from_static("Mozilla/5.0 (X11; Linux x86_64; rv:140.0) Gecko/20100101 Firefox/140.0"));
        assert_eq!(client_label(&h), "Firefox · Linux");
        h.insert(header::USER_AGENT, HeaderValue::from_static("Mozilla/5.0 (Linux; Android 15) AppleWebKit/537.36 Chrome/140.0 Mobile Safari/537.36"));
        assert_eq!(client_label(&h), "Chrome · Android");
    }

    #[test]
    fn the_open_count_follows_the_guards() {
        let t = Terminals::new(2);
        let a = t.opened();
        let b = t.opened();
        assert_eq!(t.in_use(), 2);
        drop(a);
        assert_eq!(t.in_use(), 1);
        drop(b);
        assert_eq!(t.in_use(), 0);
        assert!(t.limit().try_acquire_owned().is_ok());
    }

    #[test]
    fn the_re_check_needs_the_origin_and_the_same_session() {
        let dir = crate::db::tests::temp("ws-recheck");
        let st = crate::State::for_tests(&dir, false);
        let t = std::fs::read_to_string(st.auth.ensure_setup_token().unwrap().unwrap()).unwrap();
        st.auth.setup(t.trim(), "owner", "correct horse battery").unwrap();
        let (token, s) = st.auth.login("owner", "correct horse battery", None, "127.0.0.1".parse().unwrap(), "test").unwrap().yes().unwrap();
        let mut h = HeaderMap::new();
        h.insert(header::COOKIE, HeaderValue::from_str(&format!("{}={token}", st.cfg.cookie_name())).unwrap());
        assert!(!still_valid(&st, &h, &s.id, false), "no Origin");
        h.insert(header::ORIGIN, HeaderValue::from_static("http://127.0.0.1:8787"));
        assert!(still_valid(&st, &h, &s.id, false));
        assert!(still_valid(&st, &h, &s.id, true));
        assert!(!still_valid(&st, &h, "another-session", false));
        h.insert(header::ORIGIN, HeaderValue::from_static("https://evil.example"));
        assert!(!still_valid(&st, &h, &s.id, false), "another Origin");
        h.insert(header::ORIGIN, HeaderValue::from_static("http://127.0.0.1:8787"));
        h.insert("x-rea-device", HeaderValue::from_static("dv_x"));
        assert!(!still_valid(&st, &h, &s.id, false), "a device credential");
        h.remove("x-rea-device");
        st.auth.revoke(&s.id).unwrap();
        assert!(!still_valid(&st, &h, &s.id, false), "revoked");
        assert!(!still_valid(&st, &h, &s.id, true), "revoked");
        let _ = std::fs::remove_dir_all(dir);
    }

    /// TM-12: an open socket's 30 s re-check does not keep an idle session alive; a session idle
    /// past `session_idle` (600 s in tests) is refused by it, and only typed input counts.
    #[test]
    fn the_re_check_does_not_refresh_the_idle_clock() {
        let dir = crate::db::tests::temp("ws-idle");
        let st = crate::State::for_tests(&dir, false);
        let t = std::fs::read_to_string(st.auth.ensure_setup_token().unwrap().unwrap()).unwrap();
        st.auth.setup(t.trim(), "owner", "correct horse battery").unwrap();
        let (token, s) = st.auth.login("owner", "correct horse battery", None, "127.0.0.1".parse().unwrap(), "test").unwrap().yes().unwrap();
        let mut h = HeaderMap::new();
        h.insert(header::COOKIE, HeaderValue::from_str(&format!("{}={token}", st.cfg.cookie_name())).unwrap());
        h.insert(header::ORIGIN, HeaderValue::from_static("http://127.0.0.1:8787"));
        let last_seen = |st: &crate::AppState| -> i64 { st.db.lock().query_row("SELECT last_seen FROM sessions WHERE id = ?1", [&s.id], |r| r.get(0)).unwrap() };
        let set_last_seen = |st: &crate::AppState, v: i64| st.db.lock().execute("UPDATE sessions SET last_seen = ?1 WHERE id = ?2", rusqlite::params![v, s.id]).unwrap();
        let now = crate::auth::now() as i64;
        // Idle for 5 minutes: the re-check passes but leaves the clock alone (20 re-checks).
        set_last_seen(&st, now - 300);
        for _ in 0..20 {
            assert!(still_valid(&st, &h, &s.id, false));
        }
        assert_eq!(last_seen(&st), now - 300, "an open page is not activity");
        // Idle past session_idle: the re-check refuses it (the socket closes with 4401).
        set_last_seen(&st, now - 601);
        assert!(!still_valid(&st, &h, &s.id, false));
        // Typed input since the last re-check is activity.
        set_last_seen(&st, now - 300);
        assert!(still_valid(&st, &h, &s.id, true));
        assert!(last_seen(&st) >= now, "input refreshed it");
        let _ = std::fs::remove_dir_all(dir);
    }
}
