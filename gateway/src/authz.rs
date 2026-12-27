//! OpTermix M14-S1 (#116): who may do what. Design: design/architecture/CONTROL-PLANE.md section 6 and TO-BE.md section 10.
//!
//! - [`ROUTES`] declares for every route what a caller needs. [`gate`] sits on both routers and refuses a route that is not declared, so a
//!   new route is closed until somebody writes down what it needs. A test compares the table with the routers.
//! - [`authorize`] is the chain of the design, steps 1 to 5: identity, membership, role, machine grant, device class. Steps 6 (the machine's
//!   own policy) and 7 (the control lease) are decided by the machine.
//!
//! `gate` runs the chain before the handler, so a handler cannot forget it. The handlers still check the session, the Origin, the CSRF
//! token and the step-up, and give those answers. A Hub on SQLite has no grants: its one owner may do everything.
//!
//! `Filtered` routes and the live connection show what [`Audience`] allows.

use crate::AppState;
use crate::store::rights::{Of, Rights, Seen, SeenMachine};
use axum::Json;
use axum::extract::{FromRequestParts, MatchedPath, RawPathParams, Request, State};
use axum::http::{Method, StatusCode};
use axum::middleware::Next;
use axum::response::{IntoResponse, Response};
use serde_json::json;
use std::collections::BTreeSet;
use std::time::Duration;
use tokio::time::Interval;

/// What a grant can allow on a machine: the names of `infrastructure.machine_grants.capabilities`. The machine's own switches of the
/// same meaning are called `layout_edit` (arrange) and `git_write` (commit) on the wire.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
#[rustfmt::skip]
pub enum Cap { View, Arrange, Control, Start, End, Files, FilesWrite, Git, Commit, AgentAnswer }

impl Cap {
    #[rustfmt::skip]
    fn name(self) -> &'static str {
        match self {
            View => "view", Arrange => "arrange", Control => "control", Start => "start", End => "end", Files => "files", FilesWrite => "files_write",
            Git => "git", Commit => "commit", AgentAnswer => "agent_answer",
        }
    }
}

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
use Cap::{AgentAnswer, Arrange, Commit, Control, End, Files, FilesWrite, Git, Start, View};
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
    ("GET", "/api/v2/vault", Filtered),
    ("POST", "/api/v2/vault/kit", Instance),
    ("POST", "/api/v2/vault/kit/check", Instance),
    ("POST", "/api/v2/vault/open", Instance),
    ("POST", "/api/v2/vault/empty", Instance),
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
    // `vault_use` from M15 on, when the vault holds the credentials; no grant has it before.
    ("POST", "/api/v2/machines/{id}/connect", Manage),
    ("GET", "/api/v2/machines/{id}/review-preview", Manage),
    ("GET", "/api/v2/machines/{id}/merge-preview", Manage),
    ("POST", "/api/v2/machines/{id}/merge", Manage),
    ("GET", "/api/v2/machine-groups", Filtered),
    ("POST", "/api/v2/machine-groups", Manage),
    ("PATCH", "/api/v2/machine-groups/{id}", Manage),
    ("DELETE", "/api/v2/machine-groups/{id}", Manage),
    ("PUT", "/api/v2/machines/{id}/tags", Manage),
    ("GET", "/api/v2/machines/{id}/grants", Manage),
    ("POST", "/api/v2/machines/{id}/grants", Manage),
    ("DELETE", "/api/v2/machines/{id}/grants/{grant_id}", Manage),
    ("GET", "/api/v2/machines/{id}/workspace", Machine(&[View])),
    ("POST", "/api/v2/machines/{id}/workspace/ops", Machine(&[Arrange])),
    ("POST", "/api/v2/machines/{id}/terminals", Machine(&[Start])),
    ("GET", "/api/v2/terminals", Filtered),
    ("GET", "/api/v2/terminals/{id}/{address}", Machine(&[View])),
    ("DELETE", "/api/v2/terminals/{id}/{address}", Machine(&[End])),
    ("POST", "/api/v2/terminals/{id}/{address}/lease", Machine(&[Control])),
    ("POST", "/api/v2/terminals/{id}/{address}/seen", Machine(&[View])),
    ("POST", "/api/v2/terminals/{id}/{address}/pin", Machine(&[View])),
    ("GET", "/api/v2/agents", Filtered),
    ("GET", "/api/v2/inbox", Filtered),
    ("POST", "/api/v2/inbox/{id}/seen", Machine(&[View])),
    // And `approve` from M22 on, with the record of the approval.
    ("POST", "/api/v2/inbox/{id}/answer", Machine(&[AgentAnswer])),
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

fn refuse(status: StatusCode, code: &str, message: &str) -> Response {
    (status, Json(json!({"error": {"code": code, "message": message}}))).into_response()
}

/// On both routers, inside the check of a phone's signature: deny by default, the device class, then the person's rights.
pub async fn gate(State(st): State<AppState>, req: Request, next: Next) -> Response {
    let path = req.extensions().get::<MatchedPath>().map(|m| m.as_str().to_owned()).unwrap_or_default();
    let Some(need) = need(req.method(), &path) else {
        if ROUTES.iter().any(|(_, p, _)| *p == path) {
            return refuse(StatusCode::METHOD_NOT_ALLOWED, "method_not_allowed", "This route does not take this method");
        }
        tracing::error!("{} {path} has no line in authz.rs ROUTES", req.method());
        return refuse(StatusCode::FORBIDDEN, "not_declared", "This route is closed");
    };
    let class = if crate::mobile::current().is_some() { Class::Handheld } else { Class::Full };
    if !class.may(need) {
        return refuse(StatusCode::FORBIDDEN, "mobile_not_allowed", "This route is not open to phones and tablets");
    }
    if !matches!(need, Manage | Instance | Machine(_)) {
        return next.run(req).await;
    }
    // Nobody is signed in: the handler says so, as it always did.
    if crate::api::session_peek(&st, req.headers()).is_err() {
        return next.run(req).await;
    }
    let (mut parts, body) = req.into_parts();
    let id = match RawPathParams::from_request_parts(&mut parts, &()).await {
        Ok(p) => p.iter().find(|(k, _)| *k == "id").map(|(_, v)| v.to_owned()),
        Err(_) => None,
    };
    let said = decide(&st, need, &path, id.as_deref(), class);
    match said {
        Ok(Decision::Allow) => next.run(Request::from_parts(parts, body)).await,
        Ok(Decision::SignIn) => refuse(StatusCode::UNAUTHORIZED, "unauthenticated", "Sign in first"),
        Ok(Decision::Hidden) if path.contains("/terminals/") || path.contains("/attach/") => refuse(StatusCode::NOT_FOUND, "not_found", "No such terminal"),
        Ok(Decision::Hidden) if path.contains("/inbox/") => refuse(StatusCode::NOT_FOUND, "not_found", "No such item: it was seen or changed already"),
        Ok(Decision::Hidden) => refuse(StatusCode::NOT_FOUND, "not_found", "No such machine"),
        Ok(Decision::Forbidden) => refuse(StatusCode::FORBIDDEN, "not_permitted", "You do not have the permission for this"),
        Err(e) => {
            tracing::error!("rights of {path}: {e:#}");
            refuse(StatusCode::SERVICE_UNAVAILABLE, "unavailable", "The Hub cannot check your permission now")
        }
    }
}

/// What an open terminal may do now (M14-S8): look, and type. Asked again every [`STREAM_CHECK`], because the gate sees only the upgrade.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Open {
    pub view: bool,
    pub control: bool,
}

/// Within the 5 s that a revocation may take (OD-10).
pub const STREAM_CHECK: Duration = Duration::from_secs(4);
/// A database that does not answer keeps an open terminal at most this many checks: under the 30 s of OD-10.
pub const STREAM_MISSES: u8 = 6;

/// The rights of one open terminal.
pub struct StreamRights {
    core: String,
    class: Class,
    now: Open,
    misses: u8,
    every: Interval,
    /// A Hub on SQLite: nothing can change.
    fixed: bool,
}

impl StreamRights {
    /// When a socket opens. A database that does not answer opens nothing.
    pub fn new(st: &AppState, core: &str, mobile: bool) -> StreamRights {
        let class = if mobile { Class::Handheld } else { Class::Full };
        let (now, fixed) = match ask(st, core, class) {
            Ok(Some(o)) => (o, false),
            Ok(None) => (Open { view: true, control: true }, true),
            Err(_) => (Open { view: false, control: false }, false),
        };
        let mut every = tokio::time::interval(STREAM_CHECK);
        every.set_missed_tick_behavior(tokio::time::MissedTickBehavior::Delay);
        every.reset();
        StreamRights { core: core.to_owned(), class, now, misses: 0, every, fixed }
    }

    pub fn now(&self) -> Open {
        self.now
    }

    /// Waits until the rights are other than before. Safe to drop at any time.
    pub async fn changed(&mut self, st: &AppState) -> Open {
        if self.fixed {
            std::future::pending::<()>().await;
        }
        loop {
            self.every.tick().await;
            let asked = ask(st, &self.core, self.class);
            if let Some(next) = self.after(asked) {
                return next;
            }
        }
    }

    fn after(&mut self, asked: anyhow::Result<Option<Open>>) -> Option<Open> {
        let next = match asked {
            Ok(o) => {
                self.misses = 0;
                o.unwrap_or(self.now)
            }
            Err(e) => {
                tracing::warn!("rights of an open terminal: {e:#}");
                self.misses += 1;
                if self.misses < STREAM_MISSES { self.now } else { Open { view: false, control: false } }
            }
        };
        (next != self.now).then(|| {
            self.now = next;
            next
        })
    }
}

fn ask(st: &AppState, core: &str, class: Class) -> anyhow::Result<Option<Open>> {
    // A machine that is gone is no reason to allow anything here: there is no handler behind this that would answer.
    let may = |r: &Rights, caps| r.found && judge(r, Machine(caps), class) == Decision::Allow;
    Ok(st.db.lock().rights(Some(Of::Core(core)))?.map(|r| {
        let view = may(&r, &[View]);
        Open { view, control: view && may(&r, &[Control]) }
    }))
}

/// Whose machines and terminals a person sees (M14-S3): in the lists, and in the live connection.
#[derive(Clone, Debug, PartialEq)]
pub struct Audience {
    /// Everything, now and what is added: the owner of a Hub on SQLite, or an Owner or Administrator who may look at every machine.
    all: bool,
    /// Still a member of the organization.
    pub member: bool,
    /// Owner or Administrator: knows of every machine and group.
    pub lead: bool,
    machines: BTreeSet<String>,
    /// Machines and cores whose terminals, layouts and agents they may look at.
    view: BTreeSet<String>,
}

impl Audience {
    pub fn of(st: &AppState) -> anyhow::Result<Audience> {
        Ok(st.db.lock().seen()?.map_or(Audience { all: true, member: true, lead: true, machines: BTreeSet::new(), view: BTreeSet::new() }, |s| Audience::from_seen(&s)))
    }

    fn from_seen(s: &Seen) -> Audience {
        let role = s.role.as_deref().and_then(Role::of);
        let who = Principal { role, instance_admin: false, class: Class::Full };
        let looks = |m: &SeenMachine| authorize(Some(&who), Machine(&[View]), m.grant.as_deref()) == Decision::Allow;
        let lead = role.is_some_and(Role::leads);
        Audience {
            all: lead && s.machines.iter().all(looks),
            member: role.is_some(),
            lead,
            // An Auditor has no machines, whatever was granted.
            machines: s.machines.iter().filter(|m| lead || looks(m)).map(|m| m.id.clone()).collect(),
            view: s.machines.iter().filter(|m| looks(m)).flat_map(|m| std::iter::once(&m.id).chain(&m.cores)).cloned().collect(),
        }
    }

    #[cfg(test)]
    pub fn test(machines: &[&str], view: &[&str]) -> Audience {
        let set = |x: &[&str]| x.iter().map(|s| s.to_string()).collect();
        Audience { all: false, member: true, lead: false, machines: set(machines), view: set(view) }
    }

    #[cfg(test)]
    pub fn test_all() -> Audience {
        Audience { all: true, ..Audience::test(&[], &[]) }
    }

    pub fn all(&self) -> bool {
        self.all
    }

    /// The machine itself: its row in the lists.
    pub fn machine(&self, id: &str) -> bool {
        self.all || self.machines.contains(id)
    }

    /// What is on it. `id`: of the machine or of a core.
    pub fn views(&self, id: &str) -> bool {
        self.all || self.view.contains(id)
    }
}

/// For a handler whose body asks for more than its route: the same chain for one more capability on the same machine.
#[allow(clippy::result_large_err)] // an early answer, as everywhere
pub fn also(st: &AppState, machine: &str, caps: &'static [Cap]) -> Result<(), Response> {
    let class = if crate::mobile::current().is_some() { Class::Handheld } else { Class::Full };
    let said = st.db.lock().rights(Some(Of::Machine(machine))).map(|r| r.map_or(Decision::Allow, |r| judge(&r, Machine(caps), class)));
    match said {
        Ok(Decision::Allow) => Ok(()),
        Ok(_) => Err(refuse(StatusCode::FORBIDDEN, "not_permitted", "You do not have the permission for this")),
        Err(e) => {
            tracing::error!("rights on a machine: {e:#}");
            Err(refuse(StatusCode::SERVICE_UNAVAILABLE, "unavailable", "The Hub cannot check your permission now"))
        }
    }
}

/// The rights of the Hub's person for this request, and the chain over them.
fn decide(st: &AppState, need: Need, path: &str, id: Option<&str>, class: Class) -> anyhow::Result<Decision> {
    let item = path.contains("/inbox/").then(|| id.and_then(|i| st.watch.inbox_ref(i).map(|(core, _)| core).or_else(|| st.watch.offline_item(i)))).flatten();
    let of = match (need, id) {
        (Machine(_), Some(_)) if path.contains("/inbox/") => item.as_deref().map(Of::Core),
        (Machine(_), Some(id)) if path.contains("/machines/") => Some(Of::Machine(id)),
        (Machine(_), Some(id)) => Some(Of::Core(id)),
        _ => None,
    };
    let Some(r) = st.db.lock().rights(of)? else { return Ok(Decision::Allow) };
    Ok(judge(&r, need, class))
}

/// The chain over what the database said.
fn judge(r: &Rights, need: Need, class: Class) -> Decision {
    let who = Principal { role: r.role.as_deref().and_then(Role::of), instance_admin: r.instance_admin, class };
    // A machine that is not there, was forgotten or is another organization's: Owner and Administrator get the handler's own answer
    // (404 or 410), which row security keeps the same for all three; nobody else learns anything.
    if matches!(need, Machine(_)) && !r.found {
        return if who.role.is_some_and(Role::leads) { Decision::Allow } else { Decision::Hidden };
    }
    authorize(Some(&who), need, r.grant.as_deref())
}

// ---- the chain ------------------------------------------------------------------------------------

/// Roles of an organization (`identity.roles`). They allow a kind of action; a machine needs a grant as well, the owner's too.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Role {
    Owner,
    Admin,
    Operator,
    Viewer,
    Auditor,
}

impl Role {
    fn of(code: &str) -> Option<Role> {
        Some(match code {
            "owner" => Role::Owner,
            "admin" => Role::Admin,
            "operator" => Role::Operator,
            "viewer" => Role::Viewer,
            "auditor" => Role::Auditor,
            _ => return None,
        })
    }

    fn leads(self) -> bool {
        matches!(self, Role::Owner | Role::Admin)
    }
}

/// `identity.devices.capability_class`.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Class {
    /// A browser or a desktop.
    Full,
    Handheld,
    /// A watch: looks, and nothing else.
    #[cfg_attr(not(test), expect(dead_code, reason = "no watch pairs before M27"))]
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
pub fn authorize(who: Option<&Principal>, need: Need, grant: Option<&[String]>) -> Decision {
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
    let leads = role.leads();
    let Machine(caps) = need else { return if leads { class } else { Decision::Forbidden } };
    let role_allows = match role {
        Role::Owner | Role::Admin | Role::Operator => true,
        Role::Viewer => caps == [View],
        Role::Auditor => false,
    };
    // Owner and Administrator see that the machine exists; the others learn it only from a grant.
    let refused = if leads || grant.is_some() { Decision::Forbidden } else { Decision::Hidden };
    if !role_allows || !caps.iter().all(|c| grant.is_some_and(|g| g.iter().any(|x| x == c.name()))) { refused } else { class }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn names(caps: &[Cap]) -> Vec<String> {
        caps.iter().map(|c| c.name().to_owned()).collect()
    }

    fn all() -> Vec<String> {
        names(&[View, Arrange, Control, Start, End, Files, FilesWrite, Git, Commit, AgentAnswer])
    }

    fn declared() -> Vec<(String, String)> {
        let mut out: Vec<_> = crate::api_v2::tests::declared_routes().into_iter().map(|(m, p)| (m.to_string(), format!("/api/v2{p}"))).collect();
        out.extend(crate::api_v2::tests::routes_in(include_str!("api.rs")).into_iter().map(|(m, p)| (m.to_string(), format!("/api/v1{p}"))));
        out
    }

    /// CONTROL-PLANE section 11 item 1.
    #[test]
    fn every_route_says_what_it_needs_and_no_line_is_left_over() {
        let routes = declared();
        assert!(routes.len() > 80, "the routers parsed: {}", routes.len());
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
        let all = all();
        let view = names(&[View]);
        for (m, p, n) in ROUTES {
            let at = format!("{m} {p}");
            assert_eq!(authorize(Some(&owner), *n, Some(&all)), Decision::Allow, "{at}");
            if matches!(n, Public | Device | Link) {
                continue;
            }
            assert_eq!(authorize(None, *n, Some(&all)), Decision::SignIn, "{at}: not signed in");
            let stranger = Principal { role: None, ..owner };
            let auditor = Principal { role: Some(Role::Auditor), instance_admin: false, ..owner };
            let glance = Principal { class: Class::Glance, ..owner };
            match n {
                Machine(caps) => {
                    // Another organization's machine, and one that does not exist, whatever the grant says.
                    assert_eq!((authorize(Some(&stranger), *n, Some(&all)), authorize(Some(&stranger), *n, None)), (Decision::Hidden, Decision::Hidden), "{at}");
                    assert_eq!(authorize(Some(&auditor), *n, Some(&all)), Decision::Forbidden, "{at}: role");
                    // Item 10: the owner without a grant.
                    assert_eq!(authorize(Some(&owner), *n, None), Decision::Forbidden, "{at}: owner without a grant");
                    for missing in *caps {
                        let rest: Vec<String> = all.iter().filter(|c| *c != missing.name()).cloned().collect();
                        assert_eq!(authorize(Some(&owner), *n, Some(&rest)), Decision::Forbidden, "{at} without {missing:?}");
                    }
                    if *caps != [View] {
                        assert_eq!(authorize(Some(&glance), *n, Some(&all)), Decision::Forbidden, "{at}: device class");
                    }
                }
                Manage => {
                    assert_eq!(authorize(Some(&stranger), *n, Some(&all)), Decision::Hidden, "{at}");
                    for role in [Role::Operator, Role::Viewer, Role::Auditor] {
                        assert_eq!(authorize(Some(&Principal { role: Some(role), ..owner }), *n, Some(&all)), Decision::Forbidden, "{at}: {role:?}");
                    }
                    assert_eq!(authorize(Some(&Principal { role: Some(Role::Admin), instance_admin: false, ..owner }), *n, None), Decision::Allow, "{at}: administrator");
                    assert_eq!(authorize(Some(&glance), *n, None), Decision::Forbidden, "{at}: device class");
                }
                Instance => assert_eq!(authorize(Some(&Principal { instance_admin: false, ..owner }), *n, Some(&all)), Decision::Forbidden, "{at}"),
                _ => {}
            }
        }
        // The Instance Administrator gets nobody's content by that flag; an operator does not learn of a machine without a grant.
        assert_eq!(authorize(Some(&Principal { role: None, ..owner }), Machine(&[View]), None), Decision::Hidden);
        let operator = Principal { role: Some(Role::Operator), instance_admin: false, ..owner };
        assert_eq!((authorize(Some(&operator), Machine(&[Control]), None), authorize(Some(&operator), Machine(&[Control]), Some(&view))), (Decision::Hidden, Decision::Forbidden));
        let viewer = Principal { role: Some(Role::Viewer), ..operator };
        assert_eq!((authorize(Some(&viewer), Machine(&[View]), Some(&all)), authorize(Some(&viewer), Machine(&[Control]), Some(&all))), (Decision::Allow, Decision::Forbidden));
    }

    /// What the gate makes of the database's answer.
    #[test]
    fn a_machine_that_is_not_there_is_the_leaders_only() {
        let r = |role: &str, found: bool, grant: Option<Vec<String>>| Rights { role: Some(role.into()), instance_admin: false, found, grant };
        let look = Machine(&[View]);
        for (rights, want) in [
            (r("owner", false, None), Decision::Allow), // the handler answers 404 or 410
            (r("operator", false, None), Decision::Hidden),
            (r("operator", true, None), Decision::Hidden),
            (r("operator", true, Some(vec![])), Decision::Forbidden),
            (r("operator", true, Some(all())), Decision::Allow),
            (r("owner", true, None), Decision::Forbidden),
            (r("something new", true, Some(all())), Decision::Hidden),
            (Rights::default(), Decision::Hidden),
        ] {
            assert_eq!(judge(&rights, look, Class::Full), want, "{rights:?}");
        }
    }

    #[test]
    fn an_audience_holds_what_the_role_and_the_grants_allow() {
        let m = |id: &str, core: &str, grant: Option<&[Cap]>| SeenMachine { id: id.into(), cores: vec![core.into()], grant: grant.map(names) };
        let three = || vec![m("a", "ca", Some(&[View])), m("b", "cb", Some(&[Files])), m("c", "cc", None)];
        let of = |role: Option<&str>, machines| Audience::from_seen(&Seen { role: role.map(Into::into), machines });
        let see = |a: &Audience| (["a", "b", "c", "new"].map(|x| a.machine(x)), ["a", "ca", "b", "cb", "c", "cc", "new"].map(|x| a.views(x)));
        let only_a = [true, true, false, false, false, false, false];
        assert_eq!(see(&of(Some("owner"), three())), ([true, true, true, false], only_a), "every machine's row, the terminals of one");
        assert_eq!(see(&of(Some("operator"), three())), ([true, false, false, false], only_a));
        assert_eq!(see(&of(Some("viewer"), three())), ([true, false, false, false], only_a));
        for (role, member) in [(Some("auditor"), true), (None, false)] {
            let x = of(role, three());
            assert_eq!((see(&x), x.member), (([false; 4], [false; 7]), member), "{role:?}");
        }
        let full = of(Some("owner"), vec![m("a", "ca", Some(&[View]))]);
        assert!(full.all() && full.machine("new") && full.views("new") && of(Some("owner"), vec![]).all());
        assert!(!of(Some("operator"), vec![m("a", "ca", Some(&[View]))]).all(), "a machine added later is not theirs");
    }

    #[tokio::test]
    async fn an_open_terminal_follows_the_grant_and_outlasts_a_short_silence_of_the_database() {
        let (all, look, none) = (Open { view: true, control: true }, Open { view: true, control: false }, Open { view: false, control: false });
        let mut r = StreamRights { core: String::new(), class: Class::Full, now: all, misses: 0, every: tokio::time::interval(STREAM_CHECK), fixed: false };
        let down = || Err(anyhow::anyhow!("no answer"));
        assert_eq!((r.after(Ok(Some(all))), r.after(Ok(Some(look))), r.after(Ok(Some(look)))), (None, Some(look), None));
        for _ in 1..STREAM_MISSES {
            assert_eq!(r.after(down()), None);
        }
        assert_eq!(r.after(Ok(Some(look))), None, "it answers again: counted from the start");
        for _ in 1..STREAM_MISSES {
            assert_eq!(r.after(down()), None);
        }
        assert_eq!(r.after(down()), Some(none));
        assert!(STREAM_CHECK * u32::from(STREAM_MISSES) < Duration::from_secs(30) && STREAM_CHECK < Duration::from_secs(5));
    }

    #[tokio::test]
    async fn a_route_without_a_line_is_closed() {
        use axum::{Router, body::Body, middleware, routing::get};
        use tower::ServiceExt;
        let dir = crate::db::tests::temp("authz-gate");
        let st = crate::State::for_tests_with(&dir, true, |_| ());
        let app = Router::new().nest("/api/v2", Router::new().route("/forgotten", get(|| async { "open" })).route("/hub", get(|| async { "hub" }).put(|| async { "open" })).route_layer(middleware::from_fn_with_state(st.clone(), gate)));
        for (m, uri, want) in [("GET", "/api/v2/forgotten", 403), ("PUT", "/api/v2/hub", 405), ("GET", "/api/v2/hub", 200), ("HEAD", "/api/v2/hub", 200)] {
            let res = app.clone().oneshot(Request::builder().method(m).uri(uri).body(Body::empty()).unwrap()).await.unwrap();
            assert_eq!(res.status().as_u16(), want, "{m} {uri}");
        }
        let _ = std::fs::remove_dir_all(dir);
    }
}
