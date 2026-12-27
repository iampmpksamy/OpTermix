//! M15-S1 (#124): the recovery kit of the SSH vault, as drawn on the boards `V2-Web-Vault-*`: turn the vault on, make and check a kit, make
//! a new one, open the vault after a restore, start empty. The Instance Administrator only, each step with password and code.
//!
//! The database says which root key counts; the vault process has the keys. An order that a crash cannot break: the vault has the new key
//! before the database names it, and drops the old one only after the database has let go of it.

use crate::AppState;
use crate::api_v2::{client_ip, fail, internal, owner, parse, stepped_up};
use crate::store::pg::Pg;
use crate::store::vault::{OrgKey, Roots, pg as db};
use crate::vault::{self, Said};
use anyhow::{Context, Result};
use axum::Json;
use axum::body::Bytes;
use axum::extract::{ConnectInfo, State};
use axum::http::{HeaderMap, StatusCode};
use axum::response::{IntoResponse, Response};
use base64::Engine;
use base64::engine::general_purpose::URL_SAFE_NO_PAD;
use serde::Deserialize;
use serde_json::{Value, json};
use std::net::SocketAddr;
use zeroize::Zeroizing;

/// Two browsers must not change the root key at the same time.
static TURN: tokio::sync::Mutex<()> = tokio::sync::Mutex::const_new(());

fn on_pg<T>(st: &AppState, f: impl FnOnce(&Pg) -> Result<T>) -> Result<Option<T>> {
    st.db.lock().postgres().map(f).transpose()
}

async fn ask(st: &AppState, request: Value) -> Result<Value, Response> {
    let socket = st.cfg.vault_socket.as_deref().ok_or_else(no_vault)?;
    match vault::say(socket, &request).await {
        Ok(Said::Yes(v)) => Ok(v),
        Ok(Said::No(why)) => Err(fail(StatusCode::UNPROCESSABLE_ENTITY, "vault_refused", why, Value::Null)),
        Err(e) => {
            tracing::warn!("vault: {e:#}");
            Err(fail(StatusCode::SERVICE_UNAVAILABLE, "vault_unreachable", "The vault service does not answer", Value::Null))
        }
    }
}

fn no_vault() -> Response {
    fail(StatusCode::CONFLICT, "no_vault", "This Hub has no vault service. It needs PostgreSQL and the vault container", Value::Null)
}

fn text(v: &Value, key: &str) -> Result<String> {
    v[key].as_str().map(str::to_owned).with_context(|| format!("the vault said no {key}"))
}

/// The ids of the root keys the vault has, and whether each may be used.
async fn held(st: &AppState) -> Result<Vec<(String, bool)>, Response> {
    let v = ask(st, json!({"op": "status"})).await?;
    Ok(v["keys"].as_array().into_iter().flatten().filter_map(|k| Some((k["id"].as_str()?.to_owned(), k["checked"].as_bool()?))).collect())
}

/// What the screens need: `off`, `unchecked` (a kit was made and not opened yet), `on`, `key_missing`, `unreachable`, `unavailable`.
fn state_of(roots: &Roots, held: Option<&[(String, bool)]>) -> &'static str {
    let Some(held) = held else { return "unreachable" };
    match (&roots.in_use, &roots.waiting) {
        (Some(r), _) if held.iter().any(|(id, checked)| *id == r.id && *checked) => "on",
        (Some(_), _) => "key_missing",
        // Its file is gone: only a new kit helps.
        (None, Some(w)) if held.iter().any(|(id, _)| *id == w.id) => "unchecked",
        (None, _) => "off",
    }
}

fn kit(r: &crate::store::vault::RootRow) -> Value {
    json!({"kit_id": r.id[..4].to_uppercase(), "made_at": r.made, "file": file(&r.id), "key_file": format!("vault-{}.key", r.id)})
}

fn file(id: &str) -> String {
    format!("optermix-recovery-kit-{}.txt", id[..4].to_uppercase())
}

/// `GET /api/v2/vault` → `{state, may_manage, second_factor, kit, waiting}`. Who does not run the Hub hears only `on` or `not_ready`.
pub async fn show(State(st): State<AppState>, headers: HeaderMap) -> Response {
    if let Err(r) = owner(&st, &headers) {
        return r;
    }
    let manage = match st.db.lock().rights(None) {
        Ok(r) => r.is_none_or(|r| r.instance_admin),
        Err(e) => return internal(e),
    };
    let roots = match on_pg(&st, |p| db::roots(p, &p.scope)) {
        Ok(Some(r)) if st.cfg.vault_socket.is_some() => r,
        Ok(_) => return Json(json!({"state": "unavailable", "may_manage": manage})).into_response(),
        Err(e) => return internal(e),
    };
    let held = held(&st).await.ok();
    let state = state_of(&roots, held.as_deref());
    if !manage {
        return Json(json!({"state": if state == "on" { "on" } else { "not_ready" }, "may_manage": false})).into_response();
    }
    let factor = match st.auth.factor_state() {
        Ok(f) => f.1,
        Err(e) => return internal(e),
    };
    Json(json!({"state": state, "may_manage": true, "second_factor": factor, "kit": roots.in_use.as_ref().map(kit), "waiting": roots.waiting.as_ref().map(kit)})).into_response()
}

/// Password and code, and a Hub that can have a vault.
fn may_change(st: &AppState, headers: &HeaderMap) -> Result<Roots, Response> {
    stepped_up(st, headers)?;
    if st.cfg.vault_socket.is_none() {
        return Err(no_vault());
    }
    let roots = on_pg(st, |p| db::roots(p, &p.scope)).map_err(internal)?.ok_or_else(no_vault)?;
    // With one on, the step-up above asked for its code.
    if !st.auth.factor_state().map_err(internal)?.1 {
        return Err(fail(StatusCode::CONFLICT, "needs_second_factor", "Turn on the second factor first (Settings, Security): the vault asks for a code too", Value::Null));
    }
    Ok(roots)
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Make {
    passphrase: Zeroizing<String>,
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Open {
    kit: Zeroizing<String>,
    passphrase: Zeroizing<String>,
}

fn answer(r: Result<Response, Response>) -> Response {
    r.unwrap_or_else(|r| r)
}

/// `POST /api/v2/vault/kit {passphrase}` → `{kit_id, made_at, file, kit}`, the kit shown once. The vault goes on with the key it has until
/// the new kit was checked.
pub async fn make(State(st): State<AppState>, ConnectInfo(peer): ConnectInfo<SocketAddr>, headers: HeaderMap, body: Bytes) -> Response {
    let go = async {
        let _turn = TURN.lock().await;
        let roots = may_change(&st, &headers)?;
        let b: Make = parse(&body)?;
        let held = held(&st).await?;
        if state_of(&roots, Some(&held)) == "key_missing" {
            return Err(fail(StatusCode::CONFLICT, "key_missing", "Open the vault with its recovery kit first", Value::Null));
        }
        // Kits that nobody checked are no use any more.
        for (id, _) in held.iter().filter(|(id, checked)| !checked && roots.in_use.as_ref().is_none_or(|r| r.id != *id)) {
            ask(&st, json!({"op": "discard", "id": id})).await?;
        }
        let made = crate::db::now_ms();
        let v = ask(&st, json!({"op": "create", "passphrase": *b.passphrase, "now_ms": made})).await?;
        let id = text(&v, "id").map_err(internal)?;
        let ip = client_ip(&st, peer, &headers).to_string();
        on_pg(&st, |p| db::wait(p, &p.scope, &id, made, &ip)).map_err(internal)?;
        Ok(Json(json!({"kit_id": id[..4].to_uppercase(), "made_at": made, "file": file(&id), "kit": v["kit"]})).into_response())
    };
    answer(go.await)
}

/// `POST /api/v2/vault/kit/check {kit, passphrase}` → `{kit_id, state}`: the saved copy opens. A kit that waited comes into use with its
/// key; the one in use is only tested.
pub async fn check(State(st): State<AppState>, ConnectInfo(peer): ConnectInfo<SocketAddr>, headers: HeaderMap, body: Bytes) -> Response {
    let go = async {
        let _turn = TURN.lock().await;
        let roots = may_change(&st, &headers)?;
        let b: Open = parse(&body)?;
        let id = text(&ask(&st, json!({"op": "check", "kit": *b.kit, "passphrase": *b.passphrase})).await?, "id").map_err(internal)?;
        let ip = client_ip(&st, peer, &headers).to_string();
        if roots.waiting.as_ref().is_some_and(|w| w.id == id) {
            let from = roots.in_use.as_ref().map(|r| r.id.as_str());
            let (own, old) = on_pg(&st, |p| db::org_keys(p, &p.scope, from)).map_err(internal)?.ok_or_else(no_vault)?;
            let keys = match from {
                Some(from) => {
                    let send: Vec<Value> = old.iter().map(|(org, w)| json!({"org": org, "wrapped": URL_SAFE_NO_PAD.encode(w)})).collect();
                    let v = ask(&st, json!({"op": "rewrap", "from": from, "to": id, "keys": send})).await?;
                    v["keys"].as_array().into_iter().flatten().map(|k| Ok((text(k, "org")?, URL_SAFE_NO_PAD.decode(text(k, "wrapped")?)?))).collect::<Result<Vec<OrgKey>>>()
                }
                None => {
                    let v = ask(&st, json!({"op": "new_org_key", "id": id, "org": own})).await?;
                    text(&v, "wrapped").and_then(|w| Ok(vec![(own, URL_SAFE_NO_PAD.decode(w)?)]))
                }
            }
            .map_err(internal)?;
            if on_pg(&st, |p| db::take_over(p, &p.scope, from, &id, keys, &ip)).map_err(internal)? != Some(true) {
                return Err(fail(StatusCode::CONFLICT, "vault_changed", "The vault was changed meanwhile. Try again", Value::Null));
            }
            // The old file is no use to anybody now. Left behind, the next kit change removes it.
            if ask(&st, json!({"op": "keep_only", "id": id})).await.is_err() {
                tracing::warn!("the vault keeps an earlier key file until the next change");
            }
        } else if roots.in_use.as_ref().is_some_and(|r| r.id == id) {
            on_pg(&st, |p| db::note(p, &p.scope, "vault_kit_checked", &id, &ip)).map_err(internal)?;
        } else {
            return Err(fail(StatusCode::UNPROCESSABLE_ENTITY, "other_kit", format!("This is kit {}, which this vault does not use", id[..4].to_uppercase()), Value::Null));
        }
        Ok(Json(json!({"kit_id": id[..4].to_uppercase(), "state": "on"})).into_response())
    };
    answer(go.await)
}

/// `POST /api/v2/vault/open {kit, passphrase}`: the key file is gone (a new host, a restore) and comes back from the kit.
pub async fn open(State(st): State<AppState>, ConnectInfo(peer): ConnectInfo<SocketAddr>, headers: HeaderMap, body: Bytes) -> Response {
    let go = async {
        let _turn = TURN.lock().await;
        let roots = may_change(&st, &headers)?;
        let b: Open = parse(&body)?;
        let Some(root) = &roots.in_use else { return Err(not_missing()) };
        if state_of(&roots, Some(&held(&st).await?)) != "key_missing" {
            return Err(not_missing());
        }
        ask(&st, json!({"op": "restore", "id": root.id, "kit": *b.kit, "passphrase": *b.passphrase})).await?;
        let ip = client_ip(&st, peer, &headers).to_string();
        on_pg(&st, |p| db::note(p, &p.scope, "vault_opened", &root.id, &ip)).map_err(internal)?;
        Ok(Json(json!({"state": "on"})).into_response())
    };
    answer(go.await)
}

fn not_missing() -> Response {
    fail(StatusCode::CONFLICT, "not_missing", "The vault has its key", Value::Null)
}

/// `POST /api/v2/vault/empty`: neither key nor kit is left. What the vault protected is gone; it is off afterwards.
pub async fn empty(State(st): State<AppState>, ConnectInfo(peer): ConnectInfo<SocketAddr>, headers: HeaderMap) -> Response {
    let go = async {
        let _turn = TURN.lock().await;
        let roots = may_change(&st, &headers)?;
        let state = state_of(&roots, Some(&held(&st).await?));
        let Some(root) = roots.in_use.as_ref().filter(|_| state == "key_missing") else { return Err(not_missing()) };
        let ip = client_ip(&st, peer, &headers).to_string();
        on_pg(&st, |p| db::give_up(p, &p.scope, &root.id, &ip)).map_err(internal)?;
        Ok(Json(json!({"state": "off"})).into_response())
    };
    answer(go.await)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::store::vault::RootRow;

    #[test]
    fn the_state_comes_from_both_sides() {
        let row = |id: &str| Some(RootRow { id: id.into(), made: 1 });
        let held = [("a".to_owned(), true), ("b".to_owned(), false)];
        for (in_use, waiting, want) in [(None, None, "off"), (None, row("b"), "unchecked"), (None, row("c"), "off"), (row("a"), None, "on"), (row("a"), row("b"), "on"), (row("c"), None, "key_missing"), (row("b"), None, "key_missing")] {
            let roots = Roots { in_use, waiting };
            assert_eq!(state_of(&roots, Some(&held)), want, "{roots:?}");
            assert_eq!(state_of(&roots, None), "unreachable");
        }
    }
}
