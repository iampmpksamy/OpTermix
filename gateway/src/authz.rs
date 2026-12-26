//! OpTermix M14-S1 (#116): who may do what. Design: design/architecture/CONTROL-PLANE.md section 6 and TO-BE.md section 10.
//!
//! - [`ROUTES`] declares for every route what a caller needs. [`gate`] sits on both routers and refuses a route that is not declared, so a
//!   new route is closed until somebody writes down what it needs. A test compares the table with the routers.
//! - [`authorize`] is the chain of the design, steps 1 to 5: identity, membership, role, machine grant, device class. Steps 6 (the machine's
//!   own policy) and 7 (the control lease) are decided by the machine.
//!
//! **What holds today.** A Hub has one person, its owner, with every right to every machine. The gate and the device class are enforced;
//! the handlers still ask `session` and `change_guard`, and get the chain with the grants in the next part of this slice.

use axum::Json;
use axum::extract::{MatchedPath, Request};
use axum::http::{Method, StatusCode};
use axum::middleware::Next;
use axum::response::{IntoResponse, Response};
use serde_json::json;

/// What a grant can allow on a machine: the names of `infrastructure.machine_grants.capabilities`. The machine's own switches of the
/// same meaning are called `layout_edit` (arrange) and `git_write` (commit) on the wire.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
#[rustfmt::skip]
pub enum Cap { View, Arrange, Control, Start, End, Files, FilesWrite, Git, Commit, AgentAnswer, VaultUse, Approve }

/// What a route needs.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Need {
    /// Nothing: health, the Hub's public identity, signing in, the first setup (its token is checked by the handler).
    Public,
    /// The signature of a device or a pairing request, checked by the handler. No person is signed in.
    Device,
    /// The connector's handshake: both sides prove their keys.
    Link,
    /// A signed-in person, for what is their own: session, password, preferences, their own devices.
    Own,
    /// A signed-in person; the answer holds only what they may see (lists and the live connection).
    Filtered,
    /// Owner or Administrator: machines, pairing of others, the organization's switches.
    Manage,
    /// The person who runs the Hub itself. Gives no access to anybody's content.
    Instance,
    /// Every one of these on the machine that the route names.
    Machine(&'static [Cap]),
}
use Cap::{AgentAnswer, Approve, Arrange, Commit, Control, End, Files, FilesWrite, Git, Start, VaultUse, View};
use Need::{Device, Filtered, Instance, Link, Machine, Manage, Own, Public};

/// Every route of the Hub: method, path as the router has it, need. Adding a line is a security decision.
#[rustfmt::skip]
pub const ROUTES: &[(&str, &str, Need)] = &[
    ("GET", "/api/v1/health", Public),
    ("GET", "/api/v1/ready", Public),
    ("GET", "/api/v1/setup", Public),
    ("POST", "/api/v1/setup", Public),
    ("POST", "/api/v1/auth/login", Public),
    ("POST", "/api/v1/auth/logout", Own),
    ("GET", "/api/v1/auth/me", Own),
    ("POST", "/api/v1/auth/password", Own),
    ("GET", "/api/v1/sessions", Own),
    ("DELETE", "/api/v1/sessions/{id}", Own),
    ("GET", "/api/v1/admin/info", Instance),
    // The machine routes of the first web app; M14-S7 (#122) removes them.
    ("GET", "/api/v1/machines", Filtered),
    ("POST", "/api/v1/machines", Manage),
    ("POST", "/api/v1/machines/{name}/connect", Machine(&[VaultUse])),
    ("DELETE", "/api/v1/machines/{name}", Manage),
    ("GET", "/api/v1/terminals", Filtered),
    ("POST", "/api/v1/terminals", Machine(&[Start])),
    ("DELETE", "/api/v1/terminals/{*address}", Machine(&[End])),
    ("GET", "/api/v1/attach/{*address}", Machine(&[View])),
    ("GET", "/api/v1/agents", Filtered),
    ("GET", "/api/v1/files/roots", Machine(&[Files])),
    ("GET", "/api/v1/files/list", Machine(&[Files])),
    ("GET", "/api/v1/files/preview", Machine(&[Files])),
    ("POST", "/api/v1/files/change", Machine(&[Files, FilesWrite])),
    ("GET", "/api/v1/git/status", Machine(&[Git])),
    ("GET", "/api/v1/git/diff", Machine(&[Git])),
    ("POST", "/api/v1/git/stage", Machine(&[Git, Commit])),
    ("POST", "/api/v1/git/commit", Machine(&[Git, Commit])),
    ("GET", "/api/v1/git/worktrees", Machine(&[Git])),

    ("GET", "/api/v2/hub", Public),
    ("POST", "/api/v2/auth/reauth", Own),
    ("GET", "/api/v2/auth/mfa", Own),
    ("POST", "/api/v2/auth/mfa/totp", Own),
    ("DELETE", "/api/v2/auth/mfa/totp", Own),
    ("POST", "/api/v2/auth/mfa/totp/confirm", Own),
    ("POST", "/api/v2/auth/recovery-codes", Own),
    ("GET", "/api/v2/settings/ecosystem", Manage),
    ("PUT", "/api/v2/settings/ecosystem", Instance),
    ("GET", "/api/v2/runtime", Filtered),
    ("POST", "/api/v2/pairing/windows", Own),
    ("DELETE", "/api/v2/pairing/windows/current", Own),
    ("GET", "/api/v2/pairing/requests", Own),
    ("POST", "/api/v2/pairing/requests", Device),
    ("POST", "/api/v2/pairing/requests/{id}/approve", Own),
    ("POST", "/api/v2/pairing/requests/{id}/deny", Own),
    ("POST", "/api/v2/pairing/requests/{id}/poll", Device),
    ("POST", "/api/v2/device/self/revoke", Device),
    ("GET", "/api/v2/devices", Own),
    ("PATCH", "/api/v2/devices/{id}", Own),
    ("POST", "/api/v2/devices/{id}/revoke", Own),
    ("GET", "/api/v2/connector", Link),
    ("POST", "/api/v2/mobile/pairing/requests", Device),
    ("POST", "/api/v2/mobile/pairing/requests/{id}/poll", Device),
    ("POST", "/api/v2/mobile/self/revoke", Device),
    ("POST", "/api/v2/mobile/hello", Own),
    ("POST", "/api/v2/mobile/reauth", Own),
    ("GET", "/api/v2/sync/status", Filtered),
    ("GET", "/api/v2/events", Filtered),
    ("GET", "/api/v2/attach/{id}/{*address}", Machine(&[View])),
    ("GET", "/api/v2/machines", Filtered),
    ("POST", "/api/v2/machines", Manage),
    ("GET", "/api/v2/machines/{id}", Machine(&[View])),
    ("PATCH", "/api/v2/machines/{id}", Manage),
    ("DELETE", "/api/v2/machines/{id}", Manage),
    ("POST", "/api/v2/machines/{id}/review", Manage),
    ("POST", "/api/v2/machines/{id}/rebind", Manage),
    ("POST", "/api/v2/machines/host-key", Manage),
    ("GET", "/api/v2/machines/sightings", Manage),
    ("GET", "/api/v2/machines/import/preview", Manage),
    ("POST", "/api/v2/machines/import/commit", Manage),
    ("POST", "/api/v2/machines/{id}/connect", Machine(&[VaultUse])),
    ("GET", "/api/v2/machines/{id}/review-preview", Manage),
    ("GET", "/api/v2/machines/{id}/merge-preview", Manage),
    ("POST", "/api/v2/machines/{id}/merge", Manage),
    ("GET", "/api/v2/machines/{id}/workspace", Machine(&[View])),
    ("POST", "/api/v2/machines/{id}/workspace/ops", Machine(&[Arrange])),
    ("POST", "/api/v2/machines/{id}/terminals", Machine(&[Start])),
    ("GET", "/api/v2/terminals", Filtered),
    ("GET", "/api/v2/terminals/{id}/{address}", Machine(&[View])),
    ("POST", "/api/v2/terminals/{id}/{address}/lease", Machine(&[Control])),
    ("POST", "/api/v2/terminals/{id}/{address}/seen", Machine(&[View])),
    ("POST", "/api/v2/terminals/{id}/{address}/pin", Machine(&[View])),
    ("GET", "/api/v2/agents", Filtered),
    ("GET", "/api/v2/inbox", Filtered),
    ("POST", "/api/v2/inbox/{id}/seen", Machine(&[View])),
    ("POST", "/api/v2/inbox/{id}/answer", Machine(&[AgentAnswer, Approve])),
    ("GET", "/api/v2/prefs", Own),
    ("PATCH", "/api/v2/prefs", Own),
    ("GET", "/api/v2/machines/{id}/files/roots", Machine(&[Files])),
    ("GET", "/api/v2/machines/{id}/files/list", Machine(&[Files])),
    ("GET", "/api/v2/machines/{id}/files/stat", Machine(&[Files])),
    ("GET", "/api/v2/machines/{id}/files/preview", Machine(&[Files])),
    ("GET", "/api/v2/machines/{id}/files/download", Machine(&[Files])),
    ("POST", "/api/v2/machines/{id}/files/change", Machine(&[Files, FilesWrite])),
    ("POST", "/api/v2/machines/{id}/files/upload", Machine(&[Files, FilesWrite])),
    ("GET", "/api/v2/machines/{id}/git/status", Machine(&[Git])),
    ("GET", "/api/v2/machines/{id}/git/diff", Machine(&[Git])),
    ("GET", "/api/v2/machines/{id}/git/branches", Machine(&[Git])),
    ("POST", "/api/v2/machines/{id}/git/stage", Machine(&[Git, Commit])),
    ("POST", "/api/v2/machines/{id}/git/unstage", Machine(&[Git, Commit])),
    ("POST", "/api/v2/machines/{id}/git/commit", Machine(&[Git, Commit])),
    ("GET", "/api/v2/machines/{id}/git/worktrees", Machine(&[Git])),
    ("POST", "/api/v2/machines/{id}/git/worktrees", Machine(&[Git, Commit])),
];

/// The need of a route; `HEAD` is answered by the `GET` handler.
pub fn need(method: &Method, path: &str) -> Option<Need> {
    let m = if method == Method::HEAD { "GET" } else { method.as_str() };
    ROUTES.iter().find(|(rm, rp, _)| *rm == m && *rp == path).map(|r| r.2)
}

/// On both routers, inside the check of a phone's signature: deny by default, then the device class.
pub async fn gate(req: Request, next: Next) -> Response {
    let path = req.extensions().get::<MatchedPath>().map(|m| m.as_str().to_owned()).unwrap_or_default();
    let refuse = |status: StatusCode, code: &str, message: &str| (status, Json(json!({"error": {"code": code, "message": message}}))).into_response();
    let Some(need) = need(req.method(), &path) else {
        if ROUTES.iter().any(|(_, p, _)| *p == path) {
            return refuse(StatusCode::METHOD_NOT_ALLOWED, "method_not_allowed", "This route does not take this method");
        }
        tracing::error!("{} {path} has no line in authz.rs ROUTES", req.method());
        return refuse(StatusCode::FORBIDDEN, "not_declared", "This route is closed");
    };
    if crate::mobile::current().is_some() && !Class::Handheld.may(need) {
        return refuse(StatusCode::FORBIDDEN, "mobile_not_allowed", "This route is not open to phones and tablets");
    }
    next.run(req).await
}

// ---- the chain ------------------------------------------------------------------------------------

/// Roles of an organization (`identity.roles`). They allow a kind of action; a machine needs a grant as well, the owner's too.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
#[cfg_attr(not(test), expect(dead_code, reason = "the handlers ask the chain in the next part of M14-S1"))]
pub enum Role {
    Owner,
    Admin,
    Operator,
    Viewer,
    Auditor,
}

/// `identity.devices.capability_class`.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
#[cfg_attr(not(test), expect(dead_code, reason = "the handlers ask the chain in the next part of M14-S1"))]
pub enum Class {
    /// A browser or a desktop.
    Full,
    Handheld,
    /// A watch: looks, and nothing else.
    Glance,
}

impl Class {
    /// Step 5. mobile.rs `ALLOWED` is narrower still: it names the single routes a phone's signature opens.
    pub fn may(self, need: Need) -> bool {
        match (self, need) {
            (Class::Full, _) | (_, Public | Device | Own | Filtered) => true,
            (_, Link | Manage | Instance) => false,
            (Class::Handheld, Machine(caps)) => caps.iter().all(|c| matches!(c, View | Control)),
            (Class::Glance, Machine(caps)) => caps == [View],
        }
    }
}

#[cfg(test)]
mod chain {
    use super::*;

    /// Who asks: known after step 1.
    #[derive(Clone, Copy, Debug)]
    pub struct Principal {
        /// The role in the organization, and for its client, that the object belongs to. `None`: no active membership there.
        pub role: Option<Role>,
        pub instance_admin: bool,
        pub class: Class,
    }

    #[derive(Clone, Copy, Debug, PartialEq, Eq)]
    pub enum Decision {
        Allow,
        /// 401
        SignIn,
        /// 404, the same as for something that does not exist.
        Hidden,
        /// 403
        Forbidden,
    }

    /// Steps 1 to 5. `grant`: the capabilities of the person's live grants on the machine, `None` without any.
    pub fn authorize(who: Option<&Principal>, need: Need, grant: Option<&[Cap]>) -> Decision {
        if matches!(need, Public | Device | Link) {
            return Decision::Allow; // the handler checks the token, signature or handshake
        }
        let Some(p) = who else { return Decision::SignIn };
        let class = if p.class.may(need) { Decision::Allow } else { Decision::Forbidden };
        if matches!(need, Own | Filtered) {
            return class;
        }
        if need == Instance {
            return if p.instance_admin { class } else { Decision::Forbidden };
        }
        let Some(role) = p.role else { return Decision::Hidden };
        let leads = matches!(role, Role::Owner | Role::Admin);
        let Machine(caps) = need else { return if leads { class } else { Decision::Forbidden } };
        let role_allows = match role {
            Role::Owner | Role::Admin | Role::Operator => true,
            Role::Viewer => caps == [View],
            Role::Auditor => false,
        };
        // Owner and Administrator see that the machine exists; the others learn it only from a grant.
        let refused = if leads || grant.is_some() { Decision::Forbidden } else { Decision::Hidden };
        if !role_allows || !caps.iter().all(|c| grant.is_some_and(|g| g.contains(c))) { refused } else { class }
    }
}

#[cfg(test)]
mod tests {
    use super::chain::*;
    use super::*;

    const ALL: &[Cap] = &[View, Arrange, Control, Start, End, Files, FilesWrite, Git, Commit, AgentAnswer, VaultUse, Approve];

    fn declared() -> Vec<(String, String)> {
        let mut out: Vec<_> = crate::api_v2::tests::declared_routes().into_iter().map(|(m, p)| (m.to_string(), format!("/api/v2{p}"))).collect();
        out.extend(crate::api_v2::tests::routes_in(include_str!("api.rs")).into_iter().map(|(m, p)| (m.to_string(), format!("/api/v1{p}"))));
        out
    }

    /// CONTROL-PLANE section 11 item 1.
    #[test]
    fn every_route_says_what_it_needs_and_no_line_is_left_over() {
        let routes = declared();
        assert!(routes.len() > 95, "the routers parsed: {}", routes.len());
        for (m, p) in &routes {
            assert!(ROUTES.iter().any(|(rm, rp, _)| rm == m && rp == p), "{m} {p} has no line in ROUTES");
        }
        for (i, (m, p, _)) in ROUTES.iter().enumerate() {
            assert!(routes.iter().any(|(rm, rp)| rm == m && rp == p), "{m} {p} is not a route");
            assert!(!ROUTES[..i].iter().any(|(rm, rp, _)| rm == m && rp == p), "{m} {p} twice");
        }
    }

    #[test]
    fn what_a_phone_may_call_fits_its_class() {
        for (m, p, _) in crate::mobile::ALLOWED {
            let n = need(&m.parse().unwrap(), &format!("/api/v2{p}")).unwrap();
            assert!(Class::Handheld.may(n), "{m} {p} needs {n:?}");
        }
        assert!(!Class::Glance.may(Machine(&[Control])) && !Class::Handheld.may(Machine(&[Start])) && !Class::Handheld.may(Manage));
    }

    /// CONTROL-PLANE section 11 item 2: one step missing at a time, for every kind of route.
    #[test]
    fn each_missing_step_is_a_refusal() {
        let owner = Principal { role: Some(Role::Owner), instance_admin: true, class: Class::Full };
        for (m, p, n) in ROUTES {
            let at = format!("{m} {p}");
            assert_eq!(authorize(Some(&owner), *n, Some(ALL)), Decision::Allow, "{at}");
            if matches!(n, Public | Device | Link) {
                continue;
            }
            assert_eq!(authorize(None, *n, Some(ALL)), Decision::SignIn, "{at}: not signed in");
            let stranger = Principal { role: None, ..owner };
            let auditor = Principal { role: Some(Role::Auditor), instance_admin: false, ..owner };
            let glance = Principal { class: Class::Glance, ..owner };
            match n {
                Machine(caps) => {
                    // Another organization's machine, and one that does not exist, whatever the grant says.
                    assert_eq!((authorize(Some(&stranger), *n, Some(ALL)), authorize(Some(&stranger), *n, None)), (Decision::Hidden, Decision::Hidden), "{at}");
                    assert_eq!(authorize(Some(&auditor), *n, Some(ALL)), Decision::Forbidden, "{at}: role");
                    // Item 10: the owner without a grant.
                    assert_eq!(authorize(Some(&owner), *n, None), Decision::Forbidden, "{at}: owner without a grant");
                    for missing in *caps {
                        let rest: Vec<Cap> = ALL.iter().copied().filter(|c| c != missing).collect();
                        assert_eq!(authorize(Some(&owner), *n, Some(&rest)), Decision::Forbidden, "{at} without {missing:?}");
                    }
                    if *caps != [View] {
                        assert_eq!(authorize(Some(&glance), *n, Some(ALL)), Decision::Forbidden, "{at}: device class");
                    }
                }
                Manage => {
                    assert_eq!(authorize(Some(&stranger), *n, Some(ALL)), Decision::Hidden, "{at}");
                    for role in [Role::Operator, Role::Viewer, Role::Auditor] {
                        assert_eq!(authorize(Some(&Principal { role: Some(role), ..owner }), *n, Some(ALL)), Decision::Forbidden, "{at}: {role:?}");
                    }
                    assert_eq!(authorize(Some(&Principal { role: Some(Role::Admin), instance_admin: false, ..owner }), *n, None), Decision::Allow, "{at}: administrator");
                    assert_eq!(authorize(Some(&glance), *n, None), Decision::Forbidden, "{at}: device class");
                }
                Instance => assert_eq!(authorize(Some(&Principal { instance_admin: false, ..owner }), *n, Some(ALL)), Decision::Forbidden, "{at}"),
                _ => {}
            }
        }
        // The Instance Administrator gets nobody's content by that flag; an operator does not learn of a machine without a grant.
        assert_eq!(authorize(Some(&Principal { role: None, ..owner }), Machine(&[View]), None), Decision::Hidden);
        let operator = Principal { role: Some(Role::Operator), instance_admin: false, ..owner };
        assert_eq!((authorize(Some(&operator), Machine(&[Control]), None), authorize(Some(&operator), Machine(&[Control]), Some(&[View]))), (Decision::Hidden, Decision::Forbidden));
        let viewer = Principal { role: Some(Role::Viewer), ..operator };
        assert_eq!((authorize(Some(&viewer), Machine(&[View]), Some(ALL)), authorize(Some(&viewer), Machine(&[Control]), Some(ALL))), (Decision::Allow, Decision::Forbidden));
    }

    #[tokio::test]
    async fn a_route_without_a_line_is_closed() {
        use axum::{Router, body::Body, middleware, routing::get};
        use tower::ServiceExt;
        let app = Router::new().nest("/api/v2", Router::new().route("/forgotten", get(|| async { "open" })).route("/hub", get(|| async { "hub" }).put(|| async { "open" })).route_layer(middleware::from_fn(gate)));
        for (m, uri, want) in [("GET", "/api/v2/forgotten", 403), ("PUT", "/api/v2/hub", 405), ("GET", "/api/v2/hub", 200), ("HEAD", "/api/v2/hub", 200)] {
            let res = app.clone().oneshot(Request::builder().method(m).uri(uri).body(Body::empty()).unwrap()).await.unwrap();
            assert_eq!(res.status().as_u16(), want, "{m} {uri}");
        }
    }
}
