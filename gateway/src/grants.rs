//! M14-S2 (#117): who may use a machine. The Access page of the web app: list, give, change and take away. Owner and Administrator
//! (authz.rs `Manage`), each change with a step-up and in the audit. A Hub on SQLite has one owner with every right and no list.

use crate::AppState;
use crate::api_v2::{client_ip, fail, internal, live_machine, owner, parse, stepped_up};
use crate::store::grants::{Given, GrantRow, NewGrant};
use axum::Json;
use axum::body::Bytes;
use axum::extract::{ConnectInfo, Path, State};
use axum::http::{HeaderMap, StatusCode};
use axum::response::{IntoResponse, Response};
use serde::Deserialize;
use serde_json::{Value, json};
use std::net::SocketAddr;

/// Every capability that can be given, as the database names it and as the wire does (CONTROL-PLANE.md section 6.1), and what it is
/// of no use without. `vault_use`, `tasks` and `approve` come with what they open: given today they would silently start to work later.
const CAPS: [(&str, &str, Option<&str>); 11] = [
    ("view", "view", None),
    ("arrange", "layout_edit", Some("view")),
    ("control", "control", Some("view")),
    ("start", "start", Some("view")),
    ("end", "end", Some("view")),
    ("files", "files", Some("view")),
    ("files_write", "files_write", Some("files")),
    ("git", "git", Some("view")),
    ("commit", "git_write", Some("git")),
    ("agent_answer", "agent_answer", Some("view")),
    ("nas_admin", "nas_admin", None),
];
const REASON_MAX: usize = 200;

/// The wire's names as the database's, in one order; what is wrong with the request otherwise.
fn checked(caps: &[String], expires: Option<u64>, now: u64) -> Result<Vec<String>, &'static str> {
    if caps.iter().any(|c| !CAPS.iter().any(|k| k.1 == c)) {
        return Err("One of these permissions does not exist, or cannot be given yet");
    }
    let has = |stored: &str| CAPS.iter().any(|k| k.0 == stored && caps.iter().any(|c| c == k.1));
    let out: Vec<&(&str, &str, Option<&str>)> = CAPS.iter().filter(|k| has(k.0)).collect();
    if out.is_empty() {
        return Err("Choose at least one permission");
    }
    if out.iter().any(|k| k.2.is_some_and(|n| !has(n))) {
        return Err("One of these permissions needs another one: looking comes first, then reading files and seeing Git changes");
    }
    if has("nas_admin") && out.len() > 1 {
        return Err("Managing a NAS is given on its own");
    }
    if has("nas_admin") && expires.is_none() {
        return Err("Managing a NAS needs an end");
    }
    if expires.is_some_and(|t| t <= now || t > i64::MAX as u64 / 2_000_000) {
        return Err("The end must be in the future");
    }
    Ok(out.iter().map(|k| k.0.to_owned()).collect())
}

/// What a role can use at all (authz.rs `authorize`): more would look given and be refused.
pub fn role_allows(role: &str, caps: &[String]) -> bool {
    match role {
        "owner" | "admin" => true,
        "operator" => !caps.iter().any(|c| c == "nas_admin"),
        "viewer" => caps == ["view"],
        _ => false,
    }
}

fn shown(g: &GrantRow) -> Value {
    let caps: Vec<&str> = g.capabilities.iter().map(|c| CAPS.iter().find(|k| k.0 == c).map_or(c.as_str(), |k| k.1)).collect();
    json!({"grant_id": g.id, "member_id": g.member_id, "capabilities": caps, "issued_at": g.issued, "expires_at": g.expires, "reason": g.reason, "granted_by": g.issued_by, "group_id": g.group.as_ref().map(|x| &x.0), "group": g.group.as_ref().map(|x| &x.1)})
}

/// `GET /api/v2/machines/{id}/grants`: the people of the organization and the live grants on the machine. `managed: false` on SQLite.
pub async fn list(State(st): State<AppState>, headers: HeaderMap, Path(id): Path<String>) -> Response {
    if let Err(r) = owner(&st, &headers) {
        return r;
    }
    if let Err(r) = live_machine(&st, &id) {
        return r;
    }
    match st.db.lock().grants(&id) {
        Ok(None) => Json(json!({"managed": false, "people": [], "grants": []})).into_response(),
        Ok(Some((people, grants))) => Json(json!({"managed": true, "people": people, "grants": grants.iter().map(shown).collect::<Vec<_>>()})).into_response(),
        Err(e) => internal(e),
    }
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Give {
    /// For every machine of this group, now and later.
    #[serde(default)]
    group_id: Option<String>,
    member_id: String,
    capabilities: Vec<String>,
    #[serde(default)]
    expires_at: Option<u64>,
    #[serde(default)]
    reason: String,
    /// What the person has now, as the caller sees it.
    #[serde(default)]
    replaces: Vec<String>,
}

fn no_lists() -> Response {
    fail(StatusCode::CONFLICT, "needs_postgres", "Giving access needs a Hub that keeps its data in PostgreSQL", Value::Null)
}

/// `POST /api/v2/machines/{id}/grants` (step-up): the person may do exactly this on the machine from now on. What they had, listed in
/// `replaces`, ends in the same moment; 409 `grants_changed` when that is not what they have.
pub async fn give(State(st): State<AppState>, ConnectInfo(peer): ConnectInfo<SocketAddr>, headers: HeaderMap, Path(id): Path<String>, body: Bytes) -> Response {
    if let Err(r) = stepped_up(&st, &headers) {
        return r;
    }
    let b: Give = match parse(&body) {
        Ok(b) => b,
        Err(r) => return r,
    };
    if let Err(r) = live_machine(&st, &id) {
        return r;
    }
    let capabilities = match checked(&b.capabilities, b.expires_at, crate::db::now_ms()) {
        Ok(c) => c,
        Err(m) => return fail(StatusCode::UNPROCESSABLE_ENTITY, "invalid", m, Value::Null),
    };
    let reason = b.reason.trim();
    if reason.chars().count() > REASON_MAX || reason.chars().any(char::is_control) {
        return fail(StatusCode::UNPROCESSABLE_ENTITY, "invalid", "The reason is one line of at most 200 characters", Value::Null);
    }
    let ip = client_ip(&st, peer, &headers).to_string();
    let n = NewGrant { machine_id: id, group_id: b.group_id, member_id: b.member_id, capabilities, expires: b.expires_at, reason: (!reason.is_empty()).then(|| reason.to_owned()), replaces: b.replaces };
    let given = st.db.lock().give(n, &ip);
    match given {
        Ok(None) => no_lists(),
        Ok(Some(Given::Yes(grant))) => (StatusCode::CREATED, Json(json!({"grant_id": grant}))).into_response(),
        Ok(Some(Given::NoMachine)) => fail(StatusCode::NOT_FOUND, "not_found", "No such machine", Value::Null),
        Ok(Some(Given::NoGroup)) => fail(StatusCode::NOT_FOUND, "no_such_group", "This machine is not in that group", Value::Null),
        Ok(Some(Given::NoPerson)) => fail(StatusCode::NOT_FOUND, "no_such_person", "This person is not an active member", Value::Null),
        Ok(Some(Given::Role)) => fail(StatusCode::UNPROCESSABLE_ENTITY, "role_too_small", "The role of this person does not allow that much", Value::Null),
        Ok(Some(Given::NotNas)) => fail(StatusCode::UNPROCESSABLE_ENTITY, "not_a_nas", "This is given on a single machine that is a NAS", Value::Null),
        Ok(Some(Given::Changed)) => fail(StatusCode::CONFLICT, "grants_changed", "The access of this person was changed meanwhile", Value::Null),
        Ok(Some(Given::OtherClient)) => fail(StatusCode::CONFLICT, "other_client", "Programs on this machine share one account, and people of another client use it", Value::Null),
        Err(e) => internal(e),
    }
}

/// `DELETE /api/v2/machines/{id}/grants/{grant_id}` (step-up). Open terminals lose it within 5 seconds; programs keep running.
pub async fn revoke(State(st): State<AppState>, ConnectInfo(peer): ConnectInfo<SocketAddr>, headers: HeaderMap, Path((id, grant)): Path<(String, String)>) -> Response {
    if let Err(r) = stepped_up(&st, &headers) {
        return r;
    }
    if let Err(r) = live_machine(&st, &id) {
        return r;
    }
    let ip = client_ip(&st, peer, &headers).to_string();
    let ended = st.db.lock().end_grant(&id, &grant, &ip);
    match ended {
        Ok(None) => no_lists(),
        Ok(Some(true)) => Json(json!({"grant_id": grant, "revoked": true})).into_response(),
        Ok(Some(false)) => fail(StatusCode::NOT_FOUND, "not_found", "This access is gone already", Value::Null),
        Err(e) => internal(e),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_request_is_checked_before_the_database_sees_it() {
        let ask = |caps: &[&str], end| checked(&caps.iter().map(|c| c.to_string()).collect::<Vec<_>>(), end, 1000);
        assert_eq!(ask(&["git_write", "view", "git", "layout_edit", "view"], None).unwrap(), ["view", "arrange", "git", "commit"], "the database's names, once, in one order");
        assert_eq!(ask(&["nas_admin"], Some(1001)).unwrap(), ["nas_admin"]);
        for (caps, end) in [(&["vault_use"][..], None), (&["tasks"], None), (&["approve"], None), (&["arrange"], None), (&["commit"], None), (&[], None), (&["control"], None), (&["view", "files_write"], None), (&["view", "git_write"], None), (&["nas_admin"], None), (&["view", "nas_admin"], Some(2000)), (&["view"], Some(1000)), (&["view"], Some(u64::MAX))] {
            assert!(ask(caps, end).is_err(), "{caps:?} {end:?}");
        }
    }

    #[test]
    fn every_capability_the_hub_asks_for_can_be_given() {
        let source = include_str!("authz.rs");
        for (stored, _, needs) in CAPS {
            assert!(stored == "nas_admin" || source.contains(&format!("=> \"{stored}\"")), "{stored} opens nothing");
            assert!(needs.is_none_or(|n| CAPS.iter().any(|k| k.0 == n)));
        }
        assert_eq!(CAPS.len(), 11);
    }

    #[test]
    fn a_role_is_not_given_what_it_cannot_use() {
        let l = |c: &[&str]| c.iter().map(|x| x.to_string()).collect::<Vec<_>>();
        for (role, look, work, nas) in [("owner", true, true, true), ("admin", true, true, true), ("operator", true, true, false), ("viewer", true, false, false), ("auditor", false, false, false), ("new", false, false, false)] {
            assert_eq!((role_allows(role, &l(&["view"])), role_allows(role, &l(&["view", "control"])), role_allows(role, &l(&["nas_admin"]))), (look, work, nas), "{role}");
        }
    }
}
