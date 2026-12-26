//! `/api/v1`: explicit, validated operations only. Reads need a session; every change also needs
//! an allowed `Origin` and the session's CSRF token (header `x-csrf-token`). Errors are JSON
//! `{"error": {"code", "message"}}`; the response carries `x-request-id`.

use crate::auth::{self, Session};
use crate::config::valid_name;
use crate::AppState;
use axum::extract::{ConnectInfo, Path, State};
use axum::http::{HeaderMap, HeaderValue, StatusCode, header};
use axum::response::{IntoResponse, Response};
use axum::routing::{delete, get, post};
use axum::{Json, Router};
use serde::Deserialize;
use serde_json::{Value, json};
use std::net::SocketAddr;
use std::time::Duration;

pub const MAX_BODY: usize = 256 * 1024;

pub struct ApiError(StatusCode, &'static str, String);

impl IntoResponse for ApiError {
    fn into_response(self) -> Response {
        (self.0, Json(json!({"error": {"code": self.1, "message": self.2}}))).into_response()
    }
}

pub fn err(status: StatusCode, code: &'static str, message: impl Into<String>) -> ApiError {
    ApiError(status, code, message.into())
}
fn bad(message: impl Into<String>) -> ApiError {
    err(StatusCode::BAD_REQUEST, "bad_request", message)
}
/// Internal failures are logged with detail but answered without it (no paths or core internals).
fn internal(e: anyhow::Error) -> ApiError {
    tracing::warn!("request failed: {e:#}");
    err(StatusCode::INTERNAL_SERVER_ERROR, "internal", "Something went wrong on the gateway")
}

type R<T> = Result<T, ApiError>;

pub fn routes() -> Router<AppState> {
    Router::new()
        .route("/health", get(health))
        .route("/ready", get(ready))
        .route("/setup", get(setup_status).post(setup))
        .route("/auth/login", post(login))
        .route("/auth/logout", post(logout))
        .route("/auth/me", get(me))
        .route("/auth/password", post(password))
        .route("/sessions", get(sessions))
        .route("/sessions/{id}", delete(revoke))
        .route("/admin/info", get(admin_info))
}

// ---- guards ---------------------------------------------------------------------------------

fn cookie<'a>(headers: &'a HeaderMap, name: &str) -> Option<&'a str> {
    headers.get_all(header::COOKIE).iter().filter_map(|v| v.to_str().ok()).flat_map(|v| v.split(';')).find_map(|c| {
        let (k, v) = c.trim().split_once('=')?;
        (k == name).then_some(v)
    })
}

/// A browser sends `Origin` on every cross-site-capable request; it must be one we serve.
pub fn origin_ok(st: &AppState, headers: &HeaderMap) -> bool {
    headers.get(header::ORIGIN).and_then(|o| o.to_str().ok()).is_some_and(|o| st.cfg.origins.iter().any(|a| a == o))
}

fn auth_scheme(v: &HeaderValue) -> Option<String> {
    v.to_str().ok().map(|v| v.split_whitespace().next().unwrap_or("").to_ascii_lowercase())
}

/// A device credential on a client API (M08, TM-10): an `x-rea-device*` header, or an
/// `Authorization` header with a device scheme (`Rea-Device`, `Signature`, `Ed25519`, and M10's
/// `Rea-Mobile`). Client APIs take the owner's cookie session only. Refused on every cookie
/// route of `/api/v1` and `/api/v2`. (`Basic` and, on `/api/v1`, `Bearer` headers that a reverse
/// proxy or forward-auth layer passes upstream are left alone, as in 0.7.0.)
///
/// M10 (ADR-21): the one exception is a `Rea-Mobile` request that mobile.rs `guard` verified for
/// a route on its list. The guards below take that request's task-local context before they
/// look at any header, so they never reach this check for it. Anywhere else (`/api/v1`, a route
/// the middleware does not cover, a socket's re-check) the scheme is refused here.
pub fn device_credential(headers: &HeaderMap) -> bool {
    headers.keys().any(|k| k.as_str().starts_with("x-rea-device"))
        || headers.get_all(header::AUTHORIZATION).iter().any(|v| auth_scheme(v).is_some_and(|s| matches!(s.as_str(), "rea-device" | "signature" | "ed25519" | "rea-mobile")))
}

/// `/api/v2` only: a `Bearer` scheme (reserved there for future mobile clients) or an
/// `Authorization` header that is not text. `/api/v1` keeps 0.7.0's behaviour for these (a
/// forward-auth proxy such as oauth2-proxy may pass a bearer token upstream).
pub fn bearer_credential(headers: &HeaderMap) -> bool {
    headers.get_all(header::AUTHORIZATION).iter().any(|v| auth_scheme(v).is_none_or(|s| s == "bearer"))
}

/// The answer to a refused device (or, on `/api/v2`, bearer) credential.
pub fn device_credential_refused() -> ApiError {
    err(StatusCode::UNAUTHORIZED, "device_credential_refused", "Device credentials are not accepted here; sign in as the owner")
}

pub fn session(st: &AppState, headers: &HeaderMap) -> R<Session> {
    // M10: a verified mobile request (mobile.rs `guard`, listed routes only).
    if let Some(m) = crate::mobile::current() {
        return Ok(m.session());
    }
    if device_credential(headers) {
        return Err(device_credential_refused());
    }
    let token = cookie(headers, st.cfg.cookie_name()).ok_or_else(|| err(StatusCode::UNAUTHORIZED, "unauthenticated", "Sign in first"))?;
    st.auth.session(token).map_err(internal)?.ok_or_else(|| err(StatusCode::UNAUTHORIZED, "unauthenticated", "Your session ended; sign in again"))
}

/// [`session`] without refreshing the session's idle clock (M08 S5, TM-12): the 30 s re-check of
/// open sockets, so an open page by itself never keeps a session alive.
pub fn session_peek(st: &AppState, headers: &HeaderMap) -> R<Session> {
    if let Some(m) = crate::mobile::current() {
        return Ok(m.session());
    }
    if device_credential(headers) {
        return Err(device_credential_refused());
    }
    let token = cookie(headers, st.cfg.cookie_name()).ok_or_else(|| err(StatusCode::UNAUTHORIZED, "unauthenticated", "Sign in first"))?;
    st.auth.session_peek(token).map_err(internal)?.ok_or_else(|| err(StatusCode::UNAUTHORIZED, "unauthenticated", "Your session ended; sign in again"))
}

/// For changes: a session, an allowed Origin, and that session's CSRF token.
pub fn change_guard(st: &AppState, headers: &HeaderMap) -> R<Session> {
    // M10: a verified mobile request needs no Origin and no CSRF token: its signature covers the
    // method, the route and the body, and mobile.rs `guard` refused any cookie or Origin.
    if let Some(m) = crate::mobile::current() {
        return Ok(m.session());
    }
    // M08: a device credential is refused as such (401) before the Origin check.
    if device_credential(headers) {
        return Err(device_credential_refused());
    }
    if !origin_ok(st, headers) {
        return Err(err(StatusCode::FORBIDDEN, "bad_origin", "Request from an origin this gateway does not serve"));
    }
    let s = session(st, headers)?;
    let sent = headers.get("x-csrf-token").and_then(|v| v.to_str().ok()).unwrap_or("");
    if !auth::same(sent, &s.csrf) {
        return Err(err(StatusCode::FORBIDDEN, "bad_csrf", "Missing or wrong CSRF token"));
    }
    Ok(s)
}

fn set_cookie(st: &AppState, value: &str, max_age: u64) -> HeaderValue {
    let secure = if st.cfg.cookie_secure { "; Secure" } else { "" };
    HeaderValue::from_str(&format!("{}={value}; Path=/; HttpOnly; SameSite=Strict; Max-Age={max_age}{secure}", st.cfg.cookie_name())).unwrap()
}

// ---- health, setup, auth --------------------------------------------------------------------

async fn health() -> Json<Value> {
    Json(json!({"status": "ok"}))
}

async fn ready(State(st): State<AppState>) -> Response {
    let ok = st.core.get().await.is_ok();
    let code = if ok { StatusCode::OK } else { StatusCode::SERVICE_UNAVAILABLE };
    (code, Json(json!({"ready": ok}))).into_response()
}

async fn setup_status(State(st): State<AppState>) -> R<Json<Value>> {
    Ok(Json(json!({"needs_setup": st.auth.needs_setup().map_err(internal)?})))
}

#[derive(Deserialize)]
struct SetupBody {
    token: String,
    username: String,
    password: String,
}

async fn setup(State(st): State<AppState>, ConnectInfo(peer): ConnectInfo<SocketAddr>, headers: HeaderMap, Json(b): Json<SetupBody>) -> R<Json<Value>> {
    if !origin_ok(&st, &headers) {
        return Err(err(StatusCode::FORBIDDEN, "bad_origin", "Request from an origin this gateway does not serve"));
    }
    // M08: the real client behind a trusted proxy (REA_GW_TRUSTED_PROXIES), else the peer.
    if st.auth.rate_limited(crate::proxy::of(&st.cfg, peer, &headers)) {
        return Err(err(StatusCode::TOO_MANY_REQUESTS, "rate_limited", "Too many attempts; wait ten minutes"));
    }
    if !valid_name(&b.username) {
        return Err(bad("Use letters, digits, - _ or . for the name (up to 64)"));
    }
    if let Some(p) = auth::password_problem(&b.password) {
        return Err(bad(p));
    }
    let (token, user, pw) = (b.token, b.username, b.password);
    let st2 = st.clone();
    tokio::task::spawn_blocking(move || st2.auth.setup(&token, &user, &pw))
        .await
        .map_err(|e| internal(e.into()))?
        .map_err(|_| err(StatusCode::FORBIDDEN, "setup_refused", "Wrong setup token, or the gateway is already set up"))?;
    Ok(Json(json!({"ok": true})))
}

#[derive(Deserialize)]
struct LoginBody {
    username: String,
    password: String,
    /// M13-S8: the authenticator app's code, a recovery code or the recovery file's content.
    #[serde(default)]
    code: Option<String>,
}

async fn login(State(st): State<AppState>, ConnectInfo(peer): ConnectInfo<SocketAddr>, headers: HeaderMap, Json(b): Json<LoginBody>) -> R<Response> {
    if !origin_ok(&st, &headers) {
        return Err(err(StatusCode::FORBIDDEN, "bad_origin", "Request from an origin this gateway does not serve"));
    }
    // M08: the real client behind a trusted proxy, so one address's failures never lock out
    // everyone behind the same tunnel (TM-28).
    let ip = crate::proxy::of(&st.cfg, peer, &headers);
    if st.auth.rate_limited(ip) {
        return Err(err(StatusCode::TOO_MANY_REQUESTS, "rate_limited", "Too many failed sign-ins; wait ten minutes"));
    }
    if b.password.len() > auth::MAX_PASSWORD || b.username.len() > 64 || b.code.as_ref().is_some_and(|c| c.len() > auth::MAX_CODE) {
        return Err(bad("Too long"));
    }
    let ua = headers.get(header::USER_AGENT).and_then(|v| v.to_str().ok()).unwrap_or("").to_owned();
    let b_code = b.code.is_some();
    let st2 = st.clone();
    let result = tokio::task::spawn_blocking(move || st2.auth.login(&b.username, &b.password, b.code.as_deref(), ip, &ua)).await.map_err(|e| internal(e.into()))?.map_err(internal)?;
    let (token, s) = match result {
        auth::Answer::Yes(r) => r,
        auth::Answer::Limited => return Err(err(StatusCode::TOO_MANY_REQUESTS, "rate_limited", "Too many failed sign-ins; wait ten minutes")),
        auth::Answer::NeedsCode => return Err(err(StatusCode::UNAUTHORIZED, "second_factor_required", "Enter the code from your authenticator app, or a recovery code")),
        auth::Answer::Wrong => return Err(err(StatusCode::UNAUTHORIZED, "bad_credentials", if b_code { "Wrong name, password or code" } else { "Wrong name or password" })),
    };
    let mut res = Json(json!({"username": s.username, "csrf": s.csrf})).into_response();
    res.headers_mut().insert(header::SET_COOKIE, set_cookie(&st, &token, st.cfg.session_max));
    Ok(res)
}

async fn logout(State(st): State<AppState>, headers: HeaderMap) -> R<Response> {
    let s = change_guard(&st, &headers)?;
    st.auth.revoke(&s.id).map_err(internal)?;
    let mut res = Json(json!({"ok": true})).into_response();
    res.headers_mut().insert(header::SET_COOKIE, set_cookie(&st, "", 0));
    Ok(res)
}

async fn me(State(st): State<AppState>, headers: HeaderMap) -> R<Json<Value>> {
    let s = session(&st, &headers)?;
    Ok(Json(json!({"username": s.username, "csrf": s.csrf})))
}

#[derive(Deserialize)]
struct PasswordBody {
    current: String,
    new: String,
    #[serde(default)]
    code: Option<String>,
}

async fn password(State(st): State<AppState>, ConnectInfo(peer): ConnectInfo<SocketAddr>, headers: HeaderMap, Json(b): Json<PasswordBody>) -> R<Json<Value>> {
    let s = change_guard(&st, &headers)?;
    // M08 (review finding): a wrong current password counts like a failed sign-in for this
    // address, so a stolen or unattended session cannot guess the password without limit.
    let ip = crate::proxy::of(&st.cfg, peer, &headers);
    if st.auth.rate_limited(ip) {
        return Err(err(StatusCode::TOO_MANY_REQUESTS, "rate_limited", "Too many wrong passwords; wait ten minutes"));
    }
    if b.current.len() > auth::MAX_PASSWORD || b.code.as_ref().is_some_and(|c| c.len() > auth::MAX_CODE) {
        return Err(bad("Too long"));
    }
    if let Some(p) = auth::password_problem(&b.new) {
        return Err(bad(p));
    }
    let st2 = st.clone();
    let ok = tokio::task::spawn_blocking(move || st2.auth.change_password(&s.id, &b.current, b.code.as_deref(), &b.new, ip)).await.map_err(|e| internal(e.into()))?.map_err(internal)?;
    match ok {
        auth::Answer::Yes(()) => {}
        auth::Answer::Limited => return Err(err(StatusCode::TOO_MANY_REQUESTS, "rate_limited", "Too many failed attempts; wait ten minutes")),
        auth::Answer::NeedsCode => return Err(err(StatusCode::FORBIDDEN, "second_factor_required", "Enter the code from your authenticator app, or a recovery code")),
        auth::Answer::Wrong => return Err(err(StatusCode::FORBIDDEN, "bad_credentials", "The current password or the code is wrong")),
    }
    Ok(Json(json!({"ok": true, "other_sessions": "revoked"})))
}

async fn sessions(State(st): State<AppState>, headers: HeaderMap) -> R<Json<Value>> {
    let s = session(&st, &headers)?;
    Ok(Json(json!({"sessions": st.auth.sessions(&s.id).map_err(internal)?})))
}

async fn revoke(State(st): State<AppState>, headers: HeaderMap, Path(id): Path<String>) -> R<Json<Value>> {
    change_guard(&st, &headers)?;
    if id.len() != 64 || !id.bytes().all(|b| b.is_ascii_hexdigit()) {
        return Err(bad("Not a session id"));
    }
    let done = st.auth.revoke(&id).map_err(internal)?;
    // Its terminals' WebSockets notice within their next session check.
    Ok(Json(json!({"revoked": done})))
}

async fn admin_info(State(st): State<AppState>, headers: HeaderMap) -> R<Json<Value>> {
    session(&st, &headers)?;
    let core = match st.core.get().await {
        Ok(c) => {
            let status = c.call("server.status", json!({}), Duration::from_secs(10)).await.unwrap_or(Value::Null);
            json!({"connected": true, "version": c.hello["version"], "generation": c.hello["generation"],
                   "session": st.core.session(), "live": status["live"], "uptime_ms": status["uptime_ms"]})
        }
        Err(_) => json!({"connected": false, "session": st.core.session()}),
    };
    let audit: Vec<Value> = st.auth.audit_tail(20).map_err(internal)?.into_iter().map(|(ts, e, d)| json!({"ts": ts, "event": e, "detail": d})).collect();
    Ok(Json(json!({
        "gateway": env!("CARGO_PKG_VERSION"),
        "core": core,
        "origins": st.cfg.origins,
        "roots": st.cfg.roots.iter().map(|r| json!({"machine": r.machine, "path": r.path})).collect::<Vec<_>>(),
        "cookie_secure": st.cfg.cookie_secure,
        "terminal_connections": st.terminals.in_use(),
        "audit": audit,
    })))
}

/// An ssh target as herdr-core takes it: `alias`, `user@host` or `user@host:port`. Never an
/// option (`-o…`), a path, spaces or shell characters; OpenSSH still checks the host key.
pub fn valid_target(t: &str) -> bool {
    !t.is_empty() && t.len() <= 255 && !t.starts_with('-') && t.chars().all(|c| c.is_ascii_alphanumeric() || "._-@:[]".contains(c))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ssh_targets_cannot_be_options_or_shell() {
        for ok in ["vps", "rea@127.0.0.1:2222", "box-1.lan", "u@[::1]:22"] {
            assert!(valid_target(ok), "{ok}");
        }
        for bad in ["-oProxyCommand=sh", "a b", "a;b", "$(x)", "a|b", "/path", ""] {
            assert!(!valid_target(bad), "{bad}");
        }
    }

    #[test]
    fn device_credentials_are_recognised_and_proxy_basic_auth_is_not() {
        let mut h = HeaderMap::new();
        assert!(!device_credential(&h) && !bearer_credential(&h));
        h.insert(header::AUTHORIZATION, HeaderValue::from_static("Basic dXNlcjpwYXNz"));
        assert!(!device_credential(&h) && !bearer_credential(&h), "a reverse proxy's basic auth passes through");
        for v in ["Rea-Device dv_x sig", "Signature keyId=x", "ed25519 x"] {
            h.insert(header::AUTHORIZATION, HeaderValue::from_static(v));
            assert!(device_credential(&h), "{v}");
        }
        // Bearer: refused on /api/v2 only; /api/v1 keeps 0.7.0's behaviour (forward-auth proxies).
        for v in ["Bearer abc", "bearer abc"] {
            h.insert(header::AUTHORIZATION, HeaderValue::from_static(v));
            assert!(!device_credential(&h) && bearer_credential(&h), "{v}");
        }
        h.insert(header::AUTHORIZATION, HeaderValue::from_bytes(b"\xffbinary").unwrap());
        assert!(!device_credential(&h) && bearer_credential(&h), "not text: refused on /api/v2 only");
        let mut h = HeaderMap::new();
        h.insert("x-rea-device-id", HeaderValue::from_static("dv_x"));
        assert!(device_credential(&h));
    }

    #[test]
    fn cookies_are_found_by_exact_name() {
        let mut h = HeaderMap::new();
        h.insert(header::COOKIE, HeaderValue::from_static("x_rea_session=evil; __Host-rea_session=good; other=1"));
        assert_eq!(cookie(&h, "__Host-rea_session"), Some("good"));
        assert_eq!(cookie(&h, "rea_session"), None);
    }
}
