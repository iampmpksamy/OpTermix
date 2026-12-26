//! M14-S5 (#120): groups and tags of machines. Everybody signed in reads what concerns the machines they see; Owner and Administrator
//! change them (authz.rs `Manage`). A Hub on SQLite has neither: `managed: false`.

use crate::AppState;
use crate::api_v2::{change, client_ip, fail, internal, owner, parse, stepped_up};
use crate::store::groups::{Change, Done};
use axum::Json;
use axum::body::Bytes;
use axum::extract::{ConnectInfo, Path, State};
use axum::http::{HeaderMap, StatusCode};
use axum::response::{IntoResponse, Response};
use serde::Deserialize;
use serde_json::{Value, json};
use std::collections::BTreeSet;
use std::net::SocketAddr;

const NAME_MAX: usize = 40;
const MEMBERS_MAX: usize = 1000;
const TAGS_MAX: usize = 20;

/// One line of text that shows what it says.
fn named(s: &str) -> Option<String> {
    let s = s.trim();
    (!s.is_empty() && s.chars().count() <= NAME_MAX && optermix_protocol::sanitize::display(s, NAME_MAX) == s).then(|| s.to_owned())
}

/// In one order, once each. A tag is typed with or without its `#`.
fn tags_of(v: &[String]) -> Option<Vec<String>> {
    let out: BTreeSet<String> = v.iter().map(|t| t.trim().trim_start_matches('#').to_lowercase()).collect();
    let good = |t: &String| (1..=32).contains(&t.len()) && t.as_bytes()[0].is_ascii_alphanumeric() && t.bytes().all(|b| b.is_ascii_alphanumeric() || b"._-".contains(&b));
    (out.len() <= TAGS_MAX && out.iter().all(good)).then(|| out.into_iter().collect())
}

/// `GET /api/v2/machine-groups`: the groups with their machines, and the tags of every machine, as far as the person sees the machines.
pub async fn list(State(st): State<AppState>, headers: HeaderMap) -> Response {
    if let Err(r) = owner(&st, &headers) {
        return r;
    }
    let aud = match crate::authz::Audience::of(&st) {
        Ok(a) => a,
        Err(e) => return internal(e),
    };
    let labels = st.db.lock().labels();
    match labels {
        Ok(None) => Json(json!({"managed": false, "groups": [], "tags": {}})).into_response(),
        Ok(Some(l)) => {
            let groups: Vec<Value> = l
                .groups
                .iter()
                .filter_map(|g| {
                    let machines: Vec<&String> = g.machines.iter().filter(|m| aud.machine(m)).collect();
                    // Who does not manage machines sees a group only through a machine of theirs, and not how many people it opens.
                    (aud.lead || !machines.is_empty()).then(|| json!({"group_id": g.id, "name": g.name, "rev": g.rev, "machines": machines, "people": aud.lead.then_some(g.people)}))
                })
                .collect();
            let tags: serde_json::Map<String, Value> = l.tags.into_iter().filter(|(m, _)| aud.machine(m)).map(|(m, t)| (m, json!(t))).collect();
            Json(json!({"managed": true, "groups": groups, "tags": tags})).into_response()
        }
        Err(e) => internal(e),
    }
}

fn invalid(m: &str) -> Response {
    fail(StatusCode::UNPROCESSABLE_ENTITY, "invalid", m, Value::Null)
}

const BAD_NAME: &str = "A group has a name of at most 40 characters";

fn answer(st: &AppState, r: anyhow::Result<Option<Done>>, ok: StatusCode, key: &str) -> Response {
    match r {
        Ok(Some(Done::Yes(id, machines))) => {
            // Who sees one of these machines hears of its new `rev`, and reads the labels again.
            machines.iter().for_each(|m| crate::corewatch::publish_machine(st, m));
            (ok, Json(json!({key: id}))).into_response()
        }
        Ok(None) => fail(StatusCode::CONFLICT, "needs_postgres", "Groups and tags need a Hub that keeps its data in PostgreSQL", Value::Null),
        Ok(Some(Done::NoGroup)) => fail(StatusCode::NOT_FOUND, "not_found", "No such group", Value::Null),
        Ok(Some(Done::NoMachine)) => fail(StatusCode::NOT_FOUND, "no_such_machine", "No such machine", Value::Null),
        Ok(Some(Done::Taken)) => fail(StatusCode::CONFLICT, "name_taken", "There is a group with this name", Value::Null),
        Ok(Some(Done::Changed)) => fail(StatusCode::CONFLICT, "rev_mismatch", "This was changed meanwhile", Value::Null),
        Ok(Some(Done::StepUp)) => fail(StatusCode::FORBIDDEN, "reauth_required", "People have access through this group: confirm your password first (step-up, valid 10 minutes)", Value::Null),
        Ok(Some(Done::OtherClient)) => fail(StatusCode::CONFLICT, "other_client", "Programs on this machine share one account, and people of two clients would use it", Value::Null),
        Err(e) => internal(e),
    }
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct New {
    name: String,
    #[serde(default)]
    machines: Vec<String>,
}

/// `POST /api/v2/machine-groups {name, machines?}`. A new group opens nothing to anybody.
pub async fn create(State(st): State<AppState>, ConnectInfo(peer): ConnectInfo<SocketAddr>, headers: HeaderMap, body: Bytes) -> Response {
    if let Err(r) = change(&st, &headers) {
        return r;
    }
    let b: New = match parse(&body) {
        Ok(b) => b,
        Err(r) => return r,
    };
    let Some(name) = named(&b.name) else { return invalid(BAD_NAME) };
    if b.machines.len() > MEMBERS_MAX {
        return invalid("Too many machines at once");
    }
    let ip = client_ip(&st, peer, &headers).to_string();
    let r = st.db.lock().group_create(&name, &b.machines, &ip);
    answer(&st, r, StatusCode::CREATED, "group_id")
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Edit {
    #[serde(default)]
    name: Option<String>,
    #[serde(default)]
    machines: Option<Vec<String>>,
    base_rev: u64,
}

/// `PATCH /api/v2/machine-groups/{id} {name?, machines?, base_rev}`. `machines` is the whole list. A machine that enters a group which
/// people have access through needs the step-up, like giving that access itself.
pub async fn edit(State(st): State<AppState>, ConnectInfo(peer): ConnectInfo<SocketAddr>, headers: HeaderMap, Path(id): Path<String>, body: Bytes) -> Response {
    let s = match change(&st, &headers) {
        Ok(s) => s,
        Err(r) => return r,
    };
    let b: Edit = match parse(&body) {
        Ok(b) => b,
        Err(r) => return r,
    };
    let name = match b.name.as_deref().map(named) {
        Some(None) => return invalid(BAD_NAME),
        Some(n) => n,
        None => None,
    };
    if b.machines.as_ref().is_some_and(|m| m.len() > MEMBERS_MAX) {
        return invalid("Too many machines at once");
    }
    let ip = client_ip(&st, peer, &headers).to_string();
    let r = st.db.lock().group_change(&id, Change { name, machines: b.machines }, b.base_rev, s.stepped_up(crate::db::now_ms()), &ip);
    answer(&st, r, StatusCode::OK, "group_id")
}

/// `DELETE /api/v2/machine-groups/{id}` (step-up): the access given through it ends too. The machines stay.
pub async fn delete(State(st): State<AppState>, ConnectInfo(peer): ConnectInfo<SocketAddr>, headers: HeaderMap, Path(id): Path<String>) -> Response {
    if let Err(r) = stepped_up(&st, &headers) {
        return r;
    }
    let ip = client_ip(&st, peer, &headers).to_string();
    let r = st.db.lock().group_delete(&id, &ip);
    answer(&st, r, StatusCode::OK, "group_id")
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Tags {
    tags: Vec<String>,
    /// As the caller saw them.
    was: Vec<String>,
}

/// `PUT /api/v2/machines/{id}/tags {tags, was}`: 409 `rev_mismatch` when they are not `was` any more.
pub async fn tag(State(st): State<AppState>, ConnectInfo(peer): ConnectInfo<SocketAddr>, headers: HeaderMap, Path(id): Path<String>, body: Bytes) -> Response {
    if let Err(r) = change(&st, &headers) {
        return r;
    }
    let b: Tags = match parse(&body) {
        Ok(b) => b,
        Err(r) => return r,
    };
    let Some(tags) = tags_of(&b.tags) else { return invalid("At most 20 tags of letters, digits, dots and dashes, each at most 32 long") };
    let ip = client_ip(&st, peer, &headers).to_string();
    let r = st.db.lock().tag(&id, tags, b.was, &ip);
    answer(&st, r, StatusCode::OK, "machine_id")
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn names_and_tags_are_checked() {
        let t = |v: &[&str]| tags_of(&v.iter().map(|s| s.to_string()).collect::<Vec<_>>());
        assert_eq!(t(&["#Prod", "backup", "prod", " v1.2 "]).unwrap(), ["backup", "prod", "v1.2"]);
        assert_eq!(t(&[]).unwrap(), Vec::<String>::new());
        for bad in [&[""][..], &["#"], &["two words"], &["-x"], &["ünï"], &["<b>"]] {
            assert_eq!(t(bad), None, "{bad:?}");
        }
        let many: Vec<String> = (0..21).map(|i| format!("t{i}")).collect();
        assert!(tags_of(&many).is_none() && tags_of(&many[..20]).is_some() && t(&[&"x".repeat(33)]).is_none());
        assert_eq!(named("  Büro 1 ").as_deref(), Some("Büro 1"));
        for bad in ["", "  ", "a\nb", "a\u{202e}b", &"x".repeat(41)] {
            assert_eq!(named(bad), None, "{bad:?}");
        }
    }
}
