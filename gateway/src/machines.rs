//! The machine registry (M08 slice S5; docs/MACHINE-REGISTRY.md): rows for the Hub container
//! core and for the Hub-SSH machines of the Hub core, keyed by `core_id` through `machine_cores`,
//! the `Machine` view of every row, and `PATCH` of the owner-editable fields.
//!
//! Rows of connector machines are created by pairing approval (S4) and kept current by the
//! connector link (S7); they are listed here as stored. Import, merge, forget, rebind and the
//! migration review are S13.
//!
//! Rules applied here:
//! - A machine is identified by the core's id, never by host name or alias. A `core_id` that
//!   already belongs to another route's machine is never taken over (the unique index would
//!   refuse it anyway): that line stays a sighting.
//! - A Hub-SSH alias that starts answering with another `core_id` is not re-bound silently: the
//!   row becomes `identity_conflict` (`identity_note = 'core_id_changed:<id>'`) until the owner
//!   rebinds (S13).
//! - A `core_id` whose machine was forgotten (tombstone) comes back as a new row in
//!   `pending_review`, never as the old row.
//! - The Hub container row follows the Hub core: if the container's core id changes (an image
//!   upgrade can reset it), the old id is retired in `machine_cores` and the row keeps its
//!   `machine_id` (the Hub owns that core; nothing else can claim it).
//!
//! Times are Unix ms; `rev` increases with every visible change.

use crate::db::Db;
use crate::store::hub::Store;
use crate::store::machines::{By, Layout, rules};
use anyhow::Result;
use optermix_protocol::ids;
use optermix_protocol::wire_sync::{Machine, MachineState, Role, Route, RootView};
use optermix_protocol::{limits, sanitize};
use serde_json::Value;

pub use crate::store::machines::{MachineRow, rules::Hello};

impl MachineRow {
    pub fn route(&self) -> Route {
        parse_route(&self.route)
    }

    /// The `Machine` clients see.
    pub fn view(&self) -> Machine {
        let roots: Vec<RootView> = serde_json::from_str::<Value>(&self.roots)
            .ok()
            .and_then(|v| v.as_array().cloned())
            .unwrap_or_default()
            .iter()
            .filter_map(|r| Some(RootView { id: r.get("id")?.as_str()?.to_owned(), label: sanitize::name(r.get("label")?.as_str()?) }))
            .collect();
        Machine {
            machine_id: self.id.clone(),
            display_name: self.display_name.clone(),
            role: parse_role(&self.role),
            route: self.route(),
            core_id: self.core_id.clone(),
            core_name: self.core_name.clone(),
            core_version: self.core_version.clone(),
            os: self.os.clone(),
            arch: self.arch.clone(),
            hostname: self.hostname.clone(),
            owner_device: self.owner_device.clone(),
            state: parse_state(&self.state),
            state_since: self.state_since,
            why: self.why.clone(),
            last_seen: self.last_seen,
            capabilities: serde_json::from_str(&self.capabilities).unwrap_or(Value::Object(Default::default())),
            roots,
            reviewed: self.reviewed,
            // TM-31 (S19): also what the desktop said in its connector's latest hello.
            lease_enforced: lease_enforced(self.route(), self.app_version.as_deref()) && !(self.route() == Route::Connector && desktop_lease_refused(&self.id)),
            app_version: self.app_version.clone(),
            rev: self.rev,
        }
    }
}

/// Whether the machine's desktop follows `rea.control` (controller_lease TRUST BOUNDARY): the
/// Hub container core has no desktop and only the Hub reaches it (enforced); a Hub-SSH machine
/// may also be reached by desktops through their own `machine.add` (cooperative only: not
/// enforced); a connector machine enforces from desktop 0.8.0 on.
pub fn lease_enforced(route: Route, app_version: Option<&str>) -> bool {
    match route {
        Route::HubCore => true,
        Route::Connector => app_version.is_some_and(|v| optermix_protocol::wire_connector::semver(v) >= (0, 8, 0)),
        Route::HubSsh | Route::None => false,
    }
}

/// One connector link (its hello): the desktop takes part in the lease (`desktop_lease_support`)
/// and is 0.8.0 or newer. link.rs uses it for the link's streams, and [`MachineRow::view`] with
/// [`note_desktop_lease`] for the machine, so the Machines page never claims enforcement the
/// terminals do not have (TM-31).
pub fn connector_lease_enforced(desktop_lease_support: bool, app_version: &str) -> bool {
    desktop_lease_support && lease_enforced(Route::Connector, Some(app_version))
}

/// TM-31 (S19): connector machines whose latest hello said `desktop_lease_support: false`. The
/// registry has no column for it (schema 2), so the Hub keeps it in memory from each hello on.
/// Before a machine's first hello after a Hub start only the version rule applies; the machine
/// is offline then, so none of its terminals can be controlled through this Hub.
static NO_DESKTOP_LEASE: std::sync::Mutex<std::collections::BTreeSet<String>> = std::sync::Mutex::new(std::collections::BTreeSet::new());

/// Records what a connector's hello said about its desktop's lease support (link.rs).
pub fn note_desktop_lease(machine_id: &str, supported: bool) {
    let mut s = NO_DESKTOP_LEASE.lock().unwrap_or_else(|e| e.into_inner());
    if supported {
        s.remove(machine_id);
    } else {
        s.insert(machine_id.to_owned());
    }
}

fn desktop_lease_refused(machine_id: &str) -> bool {
    NO_DESKTOP_LEASE.lock().unwrap_or_else(|e| e.into_inner()).contains(machine_id)
}

pub fn parse_route(s: &str) -> Route {
    match s {
        "hub-core" => Route::HubCore,
        "hub-ssh" => Route::HubSsh,
        "connector" => Route::Connector,
        _ => Route::None,
    }
}

pub fn parse_role(s: &str) -> Role {
    match s {
        "hub-container" => Role::HubContainer,
        "desktop" => Role::Desktop,
        "nas-host" => Role::NasHost,
        "ssh-server" => Role::SshServer,
        _ => Role::Server,
    }
}

pub fn role_str(r: Role) -> &'static str {
    match r {
        Role::HubContainer => "hub-container",
        Role::Desktop => "desktop",
        Role::Server => "server",
        Role::NasHost => "nas-host",
        Role::SshServer => "ssh-server",
    }
}

pub fn parse_state(s: &str) -> MachineState {
    match s {
        "online" => MachineState::Online,
        "connecting" => MachineState::Connecting,
        "needs_login" => MachineState::NeedsLogin,
        "unreachable" => MachineState::Unreachable,
        "identity_conflict" => MachineState::IdentityConflict,
        "revoked" => MachineState::Revoked,
        "no_route" => MachineState::NoRoute,
        "pending_review" => MachineState::PendingReview,
        _ => MachineState::Offline,
    }
}

pub fn state_str(s: MachineState) -> &'static str {
    match s {
        MachineState::Online => "online",
        MachineState::Offline => "offline",
        MachineState::Connecting => "connecting",
        MachineState::NeedsLogin => "needs_login",
        MachineState::Unreachable => "unreachable",
        MachineState::IdentityConflict => "identity_conflict",
        MachineState::Revoked => "revoked",
        MachineState::NoRoute => "no_route",
        MachineState::PendingReview => "pending_review",
    }
}

/// A Hub-SSH line state (`MachineView.state` of the Hub core's machine.list) as a registry state.
pub fn line_state(core_state: &str) -> MachineState {
    match core_state {
        "connected" => MachineState::Online,
        "connecting" => MachineState::Connecting,
        "needs_login" => MachineState::NeedsLogin,
        "unreachable" => MachineState::Unreachable,
        _ => MachineState::Offline,
    }
}

pub fn get(db: &Store, id: &str) -> Result<Option<MachineRow>> {
    let id = id.to_owned();
    db.rules(move |t| t.get(&id))
}

/// Live (not forgotten) machines, oldest first.
pub fn list(db: &Store) -> Result<Vec<MachineRow>> {
    db.rules(|t| t.find(By::Live))
}

/// The live machine whose current core is `core_id`.
pub fn by_core(db: &Store, core_id: &str) -> Result<Option<MachineRow>> {
    let core_id = core_id.to_owned();
    db.rules(move |t| Ok(t.find(By::Core(&core_id))?.into_iter().next()))
}

/// The live `hub-ssh` row whose Hub core name is `alias`.
pub fn hub_ssh_by_alias(db: &Store, alias: &str) -> Result<Option<MachineRow>> {
    let alias = alias.to_owned();
    db.rules(move |t| Ok(t.find(By::Alias(&alias))?.into_iter().next()))
}

/// What the Hub learned about its own container core (hello / server.status).
#[derive(Clone, Debug, Default)]
pub struct HubCoreFacts {
    pub core_id: String,
    pub core_name: String,
    pub core_version: String,
    pub hostname: String,
}

/// The registry row of the Hub container core, created or brought up to date and set online.
/// Returns its id and whether its view changed; None when another route's machine already holds
/// this core id (it is left alone and the Hub core has no row).
pub fn ensure_hub_container(db: &Store, f: &HubCoreFacts, hub_name: &str, now: u64) -> Result<Option<(String, bool)>> {
    let (f, hub_name) = (f.clone(), hub_name.to_owned());
    db.rules(move |t| rules::ensure_hub_container(t, &f, &hub_name, now))
}

/// One line of the Hub core's `machine.list`.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct SshLine {
    pub alias: String,
    pub core_id: String,
    pub host: String,
    /// How the Hub core reaches it (an ssh target; sightings only).
    pub target: String,
    pub version: String,
    pub state: String,
    pub why: Option<String>,
}

impl SshLine {
    /// A `MachineView` of machine.list, or None when it has no usable alias or core id (a machine
    /// that never connected reports no id yet).
    pub fn from_core(m: &Value) -> Option<SshLine> {
        let alias = m.get("name")?.as_str()?;
        let core_id = m.get("id")?.as_str()?;
        if !ids::is_machine_alias(alias) || !ids::is_core_id(core_id) {
            return None;
        }
        Some(SshLine {
            alias: alias.to_owned(),
            core_id: core_id.to_owned(),
            host: sanitize::display(m.get("host").and_then(Value::as_str).unwrap_or(""), limits::DEVICE_NAME_MAX_CHARS),
            target: sanitize::name(m.get("target").and_then(Value::as_str).unwrap_or("")),
            version: sanitize::display(m.get("version").and_then(Value::as_str).unwrap_or(""), limits::SHORT_TEXT_MAX_CHARS),
            state: m.get("state").and_then(Value::as_str).unwrap_or("").to_owned(),
            why: m.get("why").and_then(Value::as_str).map(|w| sanitize::display(w, limits::STATUS_MSG_MAX_CHARS)),
        })
    }
}

/// The core id herdr-core names when it refuses a line because another core answers behind the
/// alias (`a different core answers there ("<32 hex>")`, herdr-core 0.1.22).
pub fn changed_core(why: &str) -> Option<String> {
    let rest = &why[why.find("answers there (\"")? + "answers there (\"".len()..];
    let id = rest.get(..32)?;
    (ids::is_core_id(id) && rest[32..].starts_with("\")")).then(|| id.to_owned())
}

/// What [`upsert_hub_ssh`] did.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum SshUpsert {
    /// The row (its id) and whether its view changed.
    Row(String, bool),
    /// The row (its id, whether its view changed) is held: its alias answers with another core
    /// id (`identity_conflict`), or it waits for the owner (`pending_review`, `revoked`, not
    /// reviewed). The watcher must not bind the line's core to it (TM-08).
    Held(String, bool),
    /// The core id belongs to a machine of another route (a paired desktop or the Hub core): left
    /// alone, a sighting for S13.
    OtherRoute(String),
}

/// Creates or updates the `hub-ssh` row of one machine.list line.
pub fn upsert_hub_ssh(db: &Store, line: &SshLine, now: u64) -> Result<SshUpsert> {
    upsert_line(db, line, now, false)
}

/// [`upsert_hub_ssh`]; `held`: a row this line creates waits for the owner's review
/// (`pending_review`, never bound until then) whatever its core (S13 review: an alias the Hub
/// added and could not remove again).
pub fn upsert_line(db: &Store, line: &SshLine, now: u64, held: bool) -> Result<SshUpsert> {
    let line = line.clone();
    db.rules(move |t| rules::upsert_line(t, &line, now, held))
}

/// Sets a machine's state (and why); true when it changed. Online also refreshes `last_seen`.
pub fn set_state(db: &Store, id: &str, state: MachineState, why: Option<&str>, now: u64) -> Result<bool> {
    let (id, why) = (id.to_owned(), why.map(str::to_owned));
    db.rules(move |t| rules::set_state(t, &id, state, why.as_deref(), now))
}

/// At Hub start no connector link exists yet, so no connector machine is online. A row the
/// database still lists as `online` was left by the previous process, which ended without its
/// links' disconnect step (a crash, a kill, or a shutdown: axum does not wait for upgraded
/// sockets). Without this the Machines API and the first sync snapshot after a restart claimed
/// "online" for a desktop whose link had not come back (S19-PERF-1: about 0.4 s after the
/// restart, while the links returned seconds later depending on the connector's backoff; see
/// docs/evidence/m08/s19/performance/fixes.json), and for one that never comes back, for good.
/// Its link's hello sets it online again (link.rs). Held, pending and revoked rows keep their
/// state. Returns how many machines changed.
pub fn connectors_offline_at_start(db: &Store, now: u64) -> Result<usize> {
    db.rules(move |t| rules::connectors_offline_at_start(t, now))
}

// ---- connector machines (S7) ------------------------------------------------------------------------

/// The live machine that holds `core_id` now, else the live machine `machine_cores` binds it to
/// (retired or not): whoever already owns that core id.
pub fn holder_of_core(db: &Store, core_id: &str) -> Result<Option<String>> {
    let core_id = core_id.to_owned();
    db.rules(move |t| rules::holder_of_core(t, &core_id))
}

/// A connector machine reported a core the Hub does not know: held (`identity_conflict`,
/// `identity_note = 'core_id_changed:<id>'`) until the owner rebinds. True when it changed.
/// A `revoked` row is never touched (a revoked machine cannot be made rebindable), and a
/// `pending_review` row keeps its state and only records the note.
pub fn hold_identity(db: &Store, id: &str, note: &str, now: u64) -> Result<bool> {
    let (id, note) = (id.to_owned(), note.to_owned());
    db.rules(move |t| rules::hold_identity(t, &id, &note, now))
}

/// A machine that must never be routed again: its row is `revoked`, or its owning device is.
pub fn is_revoked(db: &Store, m: &MachineRow) -> Result<bool> {
    let m = m.clone();
    db.rules(move |t| rules::is_revoked(t, &m))
}

/// The machine's own core is back on its link: a hold left by a core that answered with another
/// id (and was never rebound) ends. True when it changed.
pub fn clear_identity_hold(db: &Store, id: &str, now: u64) -> Result<bool> {
    let id = id.to_owned();
    db.rules(move |t| rules::clear_identity_hold(t, &id, now))
}

/// The link saw `core_id` on `machine_id` now.
pub fn touch_core(db: &Store, core_id: &str, machine_id: &str, now: u64) -> Result<()> {
    let (core_id, machine_id) = (core_id.to_owned(), machine_id.to_owned());
    db.rules(move |t| t.touch_core(&core_id, &machine_id, now))
}

/// Why a rebind was refused.
#[derive(Debug)]
pub enum RebindError {
    NotFound,
    /// Forgotten (tombstone): `410 gone` (S13 review).
    Gone,
    /// The machine does not wait for this core id (`identity_note` names another, or none).
    NotHeld,
    /// Another machine holds that core id.
    Conflict(String),
    /// The machine, or the device that owns it, is revoked: it is never routed again.
    Revoked,
    Internal(anyhow::Error),
}

impl From<anyhow::Error> for RebindError {
    fn from(e: anyhow::Error) -> Self {
        RebindError::Internal(e)
    }
}

/// Whether [`rebind`] may run, read only (S13 review: a Hub-SSH rebind changes the Hub core first,
/// so every refusal is answered before that): the row exists (`NotFound`) and is not forgotten
/// (`Gone`), the core id is one (`NotHeld`), the row or its device is not revoked, it waits for
/// exactly this core id (`NotHeld`) and no other live machine holds that core id, current or in its
/// history (`Conflict`).
pub fn rebind_check(db: &Store, id: &str, core_id: &str) -> Result<MachineRow, RebindError> {
    let (id, core_id) = (id.to_owned(), core_id.to_owned());
    db.rules(move |t| rules::rebind_check(t, &id, &core_id))
}

/// `POST /api/v2/machines/{id}/rebind {core_id}` (step-up): the owner confirms that the held
/// machine's new core is the same machine. The old core id is retired in `machine_cores`, the new
/// one bound; the machine leaves `identity_conflict`. Audited `machine_rebound`.
pub fn rebind(db: &Store, id: &str, core_id: &str, ip: &str, now: u64) -> Result<MachineRow, RebindError> {
    let (id, core_id, ip) = (id.to_owned(), core_id.to_owned(), ip.to_owned());
    db.rules(move |t| rules::rebind(t, &id, &core_id, &ip, now))
}

/// `POST /api/v2/machines/{id}/review {accept:true}`: the owner accepts the machine (migration
/// review, MACHINE-REGISTRY.md); a `pending_review` row becomes `offline` until its route says
/// otherwise. Audited `machine_reviewed`. None: no such machine.
pub fn review(db: &Store, id: &str, ip: &str, now: u64) -> Result<Option<MachineRow>> {
    let (id, ip) = (id.to_owned(), ip.to_owned());
    db.rules(move |t| rules::review(t, &id, &ip, now))
}

// ---- S13: forget (tombstones), a forgotten desktop coming back, merge, pruning ------------------

/// Why forget or merge was refused.
#[derive(Debug)]
pub enum RegistryError {
    NotFound,
    /// Forgotten already (tombstone).
    Gone,
    RevMismatch(Box<Machine>),
    /// A rule refuses it: the REST code (409 unless `invalid`/`not_allowed`, 422) and message.
    Refused(&'static str, String),
    Internal(anyhow::Error),
}

impl From<anyhow::Error> for RegistryError {
    fn from(e: anyhow::Error) -> Self {
        RegistryError::Internal(e)
    }
}

/// Whether a connector machine's device is still paired (not revoked): it brings the machine back
/// as `pending_review` when it connects (MACHINE-REGISTRY "Duplicates, merge, forget").
pub fn device_paired(db: &Store, m: &MachineRow) -> Result<bool> {
    let m = m.clone();
    db.rules(move |t| rules::device_paired(t, &m))
}

/// `DELETE /api/v2/machines/{id}?confirm=forget` (step-up): the row gets a tombstone (`deleted`,
/// kept [`limits::TOMBSTONE_MS`]); its workspace cache and the sightings its core reported go,
/// sightings linked to it are new again; its core history stays, so that core coming back (a
/// Hub-SSH line, or its paired desktop connecting) returns as `pending_review`, never as this row
/// silently. Nothing on the machine changes. The Hub's own core is never forgotten. Returns the
/// row as it was. Audited `machine_forgotten`.
pub fn forget(db: &Store, id: &str, ip: &str, now: u64) -> Result<MachineRow, RegistryError> {
    let (id, ip) = (id.to_owned(), ip.to_owned());
    db.rules(move |t| rules::forget(t, &id, &ip, now))
}

/// A paired device whose machine was forgotten connects again: its newest tombstoned machine comes
/// back as `pending_review` with the same id (the connector's device.json names it), not reviewed,
/// its core kept unless another live machine holds it now (then the hello decides: another
/// machine's core is 4409). None: the device has no forgotten machine. Audited `machine_added`.
pub fn revive_for_device(db: &Store, device_id: &str, now: u64) -> Result<Option<String>> {
    let device_id = device_id.to_owned();
    db.rules(move |t| rules::revive_for_device(t, &device_id, now))
}

/// What a merge of `source` into `into` does (and whether it may).
#[derive(Clone, Debug)]
pub struct MergePlan {
    pub source: MachineRow,
    pub into: MachineRow,
    /// Why it is refused: (REST code, message).
    pub refused: Option<(&'static str, String)>,
    pub cores: Vec<String>,
    pub alias: Option<String>,
    pub sightings_dropped: u32,
    pub sightings_relinked: u32,
}

/// The merge rule: `source` is a stale record of the machine `into` (a server re-added under
/// another alias after its core was reset, an old desktop record whose device was revoked). The
/// live record keeps its id, name, role, route and current core; the stale one is forgotten and its
/// core history moves to `into` (retired there, so that core is never claimed by another machine
/// without the owner: a desktop reporting it gets 4409, a Hub-SSH line with it comes in as a new
/// `pending_review` row and takes the core only once the owner accepts it, an import or add of it
/// is `already_known`). Refused: a machine into itself; the Hub's own core as the stale record; a
/// stale record that is routed now (a Hub-SSH line online or connecting, a live connector link);
/// a connector record whose device is still paired (it would come back for review: revoke the
/// device first). `live_link`: the source has a live connector link.
pub fn merge_plan(db: &Store, id: &str, into: &str, live_link: bool) -> Result<MergePlan, RegistryError> {
    let (id, into) = (id.to_owned(), into.to_owned());
    db.rules(move |t| rules::merge_plan(t, &id, &into, live_link))
}

/// `POST /api/v2/machines/{id}/merge {into, base_rev}` (step-up): applies [`merge_plan`] in one
/// transaction (CAS on the stale record's `rev`). Audited `machine_merged`. Returns the plan and
/// the live record after the merge.
pub fn merge(db: &Store, id: &str, into: &str, base_rev: u64, live_link: bool, ip: &str, now: u64) -> Result<(MergePlan, MachineRow), RegistryError> {
    let (id, into, ip) = (id.to_owned(), into.to_owned(), ip.to_owned());
    db.rules(move |t| rules::merge(t, &id, &into, base_rev, live_link, &ip, now))
}

/// Tombstones older than [`limits::TOMBSTONE_MS`] go for good, with their core history, cache and
/// sightings. A connector record whose device is still paired is kept (its device.json names it;
/// it comes back as `pending_review` when that device connects). Returns how many went.
pub fn prune_tombstones(db: &Store, now: u64) -> Result<usize> {
    db.rules(move |t| rules::prune_tombstones(t, now))
}

/// Why a PATCH was refused.
#[derive(Debug)]
pub enum PatchError {
    NotFound,
    Gone,
    Invalid(String),
    RevMismatch(Box<Machine>),
    Internal(anyhow::Error),
}

impl From<anyhow::Error> for PatchError {
    fn from(e: anyhow::Error) -> Self {
        PatchError::Internal(e)
    }
}

/// `PATCH /api/v2/machines/{id} {display_name?, role?, base_rev}`: CAS on `rev`.
pub fn patch(db: &Db, id: &str, display_name: Option<&str>, role: Option<Role>, base_rev: u64, ip: &str) -> Result<Machine, PatchError> {
    let name = match display_name.map(str::trim) {
        Some(n) if n.is_empty() || n.chars().count() > limits::DEVICE_NAME_MAX_CHARS || sanitize::has_controls(n) => {
            return Err(PatchError::Invalid("a machine name is 1 to 64 printable characters".into()));
        }
        other => other.map(str::to_owned),
    };
    let (id, ip) = (id.to_owned(), ip.to_owned());
    db.lock().rules(move |t| rules::patch(t, &id, name.as_deref(), role, base_rev, &ip)).map(|m| m.view())
}

/// What a desktop's hello says about its machine.
pub fn hello(db: &Store, id: &str, h: Hello, now: u64) -> Result<()> {
    let id = id.to_owned();
    db.rules(move |t| rules::hello(t, &id, h, now))
}

/// What the machine's owner allows on it now (JSON).
pub fn set_policy(db: &Store, id: &str, capabilities: &str, roots: &str) -> Result<()> {
    let (id, capabilities, roots) = (id.to_owned(), capabilities.to_owned(), roots.to_owned());
    db.rules(move |t| rules::set_policy(t, &id, &capabilities, &roots))
}

/// The layout kept for when the machine is offline.
pub fn layout(db: &Store, id: &str) -> Result<Option<Layout>> {
    let id = id.to_owned();
    db.rules(move |t| t.layout(&id))
}

/// Keeps a layout; never for a machine forgotten meanwhile (a tombstone keeps no copy).
pub fn keep_layout(db: &Store, id: &str, l: &Layout) -> Result<bool> {
    let (id, l) = (id.to_owned(), l.clone());
    db.rules(move |t| rules::keep_layout(t, &id, &l))
}

/// True when there was one.
pub fn drop_layout(db: &Store, id: &str) -> Result<bool> {
    let id = id.to_owned();
    db.rules(move |t| t.drop_layout(&id))
}

/// Test helpers shared with import.rs and the route tests.
#[cfg(test)]
pub(crate) mod tests_support {
    use super::*;
    use crate::store::machines::{Lite, Registry};
    use rusqlite::Connection;
    use optermix_protocol::ids::IdKind;
    use rusqlite::params;

    pub fn open(name: &str) -> (std::path::PathBuf, std::sync::Arc<Db>) {
        let dir = crate::db::tests::temp(name);
        let o = crate::db::open(&dir, None).unwrap();
        (dir, o.db)
    }

    /// A reviewed machine row (`mc_…` from `tag`), its core bound in `machine_cores`.
    pub fn insert_machine(db: &Connection, tag: &str, role: &str, route: &str, core: Option<&str>, hostname: Option<&str>, alias: Option<&str>) -> String {
        let mut r = [0u8; 16];
        r.copy_from_slice(&optermix_protocol::ids::sha256(tag.as_bytes())[..16]);
        let id = ids::encode_id(IdKind::Machine, r);
        db.execute(
            "INSERT INTO machines (id, display_name, role, route, hub_alias, core_id, hostname, created, state, reviewed) VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, 1, 'offline', 1)",
            params![id, tag, role, route, alias, core, hostname],
        )
        .unwrap();
        if let Some(c) = core {
            Lite(db).bind_core(c, &id, 1).unwrap();
        }
        id
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use rusqlite::Connection;
    use optermix_protocol::ids::IdKind;
    use rusqlite::params;
    use serde_json::json;

    fn open(name: &str) -> (std::path::PathBuf, std::sync::Arc<Db>) {
        let dir = crate::db::tests::temp(name);
        let o = crate::db::open(&dir, None).unwrap();
        (dir, o.db)
    }

    const C1: &str = "0123456789abcdef0123456789abcdef";
    const C2: &str = "fedcba9876543210fedcba9876543210";
    const C3: &str = "00112233445566778899aabbccddeeff";

    fn facts(core: &str) -> HubCoreFacts {
        HubCoreFacts { core_id: core.into(), core_name: "hubhost".into(), core_version: "0.1.22".into(), hostname: "hubhost".into() }
    }

    fn line(alias: &str, core: &str, state: &str) -> SshLine {
        SshLine { alias: alias.into(), core_id: core.into(), host: format!("{alias}-host"), target: format!("rea@{alias}"), version: "0.1.22".into(), state: state.into(), why: None }
    }

    /// S7: a connector machine whose core answers with a new id is held until the owner rebinds
    /// it to exactly that id; its own core coming back ends the hold; review accepts a machine.
    #[test]
    fn a_held_connector_machine_is_rebound_only_to_the_core_it_waits_for() {
        let (dir, db) = open("mc-rebind");
        let m = "mc_00000000000000000000000001";
        let other = "mc_00000000000000000000000002";
        {
            let c = db.lock();
            c.execute("INSERT INTO machines (id, display_name, role, route, core_id, created, state, reviewed) VALUES (?1, 'A', 'desktop', 'connector', ?2, 1, 'online', 0)", params![m, C1]).unwrap();
            c.execute("INSERT INTO machine_cores (core_id, machine_id, first_seen, last_seen) VALUES (?1, ?2, 1, 1)", params![C1, m]).unwrap();
            c.execute("INSERT INTO machines (id, display_name, role, route, core_id, created, state, reviewed) VALUES (?1, 'B', 'desktop', 'connector', ?2, 1, 'offline', 1)", params![other, C3]).unwrap();
        }
        assert_eq!(holder_of_core(&db.lock(), C1).unwrap().as_deref(), Some(m));
        assert_eq!(holder_of_core(&db.lock(), C3).unwrap().as_deref(), Some(other));
        assert_eq!(holder_of_core(&db.lock(), C2).unwrap(), None);
        // Held for C2: identity_conflict with the note; a repeat changes nothing.
        let note = format!("core_id_changed:{C2}");
        assert!(hold_identity(&db.lock(), m, &note, 10).unwrap());
        assert!(!hold_identity(&db.lock(), m, &note, 11).unwrap());
        let row = get(&db.lock(), m).unwrap().unwrap();
        assert_eq!((row.state.as_str(), row.identity_note.as_deref()), ("identity_conflict", Some(note.as_str())));
        // Only the waited-for core id rebinds; another machine's core never does.
        assert!(matches!(rebind(&mut db.lock(), m, C3, "198.51.100.1", 20), Err(RebindError::NotHeld)));
        assert!(matches!(rebind(&mut db.lock(), m, "not-a-core", "198.51.100.1", 20), Err(RebindError::NotHeld)));
        assert!(matches!(rebind(&mut db.lock(), "mc_00000000000000000000000009", C2, "198.51.100.1", 20), Err(RebindError::NotFound)));
        let row = rebind(&mut db.lock(), m, C2, "198.51.100.1", 20).unwrap();
        assert_eq!((row.core_id.as_deref(), row.state.as_str(), row.identity_note), (Some(C2), "offline", None));
        let retired: Option<i64> = db.lock().query_row("SELECT retired FROM machine_cores WHERE core_id = ?1", params![C1], |r| r.get(0)).unwrap();
        assert!(retired.is_some(), "the old core id is retired");
        assert_eq!(holder_of_core(&db.lock(), C2).unwrap().as_deref(), Some(m));
        let audited: i64 = db.lock().query_row("SELECT COUNT(*) FROM audit WHERE event = 'machine_rebound' AND machine_id = ?1", params![m], |r| r.get(0)).unwrap();
        assert_eq!(audited, 1);
        // A hold left by a core that came back as itself ends.
        assert!(hold_identity(&db.lock(), m, "core_id_changed:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", 30).unwrap());
        assert!(clear_identity_hold(&db.lock(), m, 31).unwrap());
        assert_eq!(get(&db.lock(), m).unwrap().unwrap().state, "offline");
        // Review: reviewed, audited; an unknown machine is None.
        assert!(!get(&db.lock(), m).unwrap().unwrap().reviewed);
        assert!(review(&mut db.lock(), m, "198.51.100.1", 40).unwrap().unwrap().reviewed);
        assert!(review(&mut db.lock(), "mc_00000000000000000000000009", "198.51.100.1", 40).unwrap().is_none());
        let _ = std::fs::remove_dir_all(dir);
    }

    /// S19 (performance run): at Hub start a connector machine the database lists as online is
    /// offline until its link connects again ("the Hub restarted"); a held connector row, a
    /// forgotten one and a machine on another route keep their state; a second start changes
    /// nothing; the link's hello makes it online again.
    #[test]
    fn connector_machines_are_offline_after_a_hub_start_until_their_link_connects() {
        let (dir, db) = open("mc-start");
        let set = |id: &str, state: &str| {
            db.lock().execute("UPDATE machines SET state = ?1 WHERE id = ?2", params![state, id]).unwrap();
        };
        let desk = tests_support::insert_machine(&db.lock(), "s19-start-desk", "desktop", "connector", Some(C1), Some("desk"), None);
        let held = tests_support::insert_machine(&db.lock(), "s19-start-held", "desktop", "connector", Some(C2), Some("held"), None);
        let gone = tests_support::insert_machine(&db.lock(), "s19-start-gone", "desktop", "connector", Some(C3), Some("gone"), None);
        let ssh = tests_support::insert_machine(&db.lock(), "s19-start-ssh", "ssh-server", "hub-ssh", None, Some("ssh"), Some("fx"));
        set(&desk, "online");
        set(&held, "identity_conflict");
        set(&gone, "online");
        set(&ssh, "online");
        db.lock().execute("UPDATE machines SET deleted = 5 WHERE id = ?1", params![gone]).unwrap();
        assert_eq!(connectors_offline_at_start(&db.lock(), 100).unwrap(), 1);
        let row = get(&db.lock(), &desk).unwrap().unwrap();
        assert_eq!((row.state.as_str(), row.why.as_deref(), row.state_since), ("offline", Some("the Hub restarted"), Some(100)));
        assert_eq!(get(&db.lock(), &held).unwrap().unwrap().state, "identity_conflict");
        assert_eq!(get(&db.lock(), &gone).unwrap().unwrap().state, "online", "a forgotten row is left alone");
        assert_eq!(get(&db.lock(), &ssh).unwrap().unwrap().state, "online", "Hub-SSH machines follow the Hub core (corewatch)");
        assert_eq!(connectors_offline_at_start(&db.lock(), 200).unwrap(), 0);
        assert!(set_state(&db.lock(), &desk, MachineState::Online, None, 300).unwrap(), "the link's hello sets it online again");
        assert_eq!(get(&db.lock(), &desk).unwrap().unwrap().state, "online");
        let _ = std::fs::remove_dir_all(dir);
    }

    /// S7 review: a revoked machine is never made rebindable (a hello after the revoke cannot
    /// turn `revoked` into `identity_conflict`), a rebind of a revoked machine or of a machine
    /// whose device is revoked is refused, and a `pending_review` row keeps its state.
    #[test]
    fn revoked_machines_are_never_held_or_rebound() {
        let (dir, db) = open("mc-revoked");
        let m = "mc_00000000000000000000000001";
        let dev = "dv_00000000000000000000000001";
        {
            let c = db.lock();
            c.execute(
                "INSERT INTO devices (id, kind, name, os, arch, app_version, connector_version, pubkey, pubkey_fpr, key_store, created, approved, approved_by_session, expires)
                 VALUES (?1, 'desktop', 'PC', 'linux', 'x86_64', '0.8.0', '0.8.0', x'00', 'fpr', 'file', 1, 1, 'sess', 99999999999999)",
                params![dev],
            )
            .unwrap();
            c.execute("INSERT INTO machines (id, display_name, role, route, owner_device, core_id, created, state, reviewed) VALUES (?1, 'A', 'desktop', 'connector', ?2, ?3, 1, 'revoked', 1)", params![m, dev, C1]).unwrap();
        }
        let note = format!("core_id_changed:{C2}");
        assert!(!hold_identity(&db.lock(), m, &note, 10).unwrap(), "a revoked row is not held");
        let row = get(&db.lock(), m).unwrap().unwrap();
        assert_eq!((row.state.as_str(), row.identity_note.as_deref()), ("revoked", None));
        assert!(is_revoked(&db.lock(), &row).unwrap());
        // Even with a note left over from before (the race this closes), the rebind is refused.
        db.lock().execute("UPDATE machines SET identity_note = ?1 WHERE id = ?2", params![note, m]).unwrap();
        assert!(matches!(rebind(&mut db.lock(), m, C2, "198.51.100.1", 20), Err(RebindError::Revoked)));
        // The row is not revoked but its device is: refused too, and is_revoked says so.
        db.lock().execute("UPDATE machines SET state = 'identity_conflict' WHERE id = ?1", params![m]).unwrap();
        db.lock().execute("UPDATE devices SET revoked = 5 WHERE id = ?1", params![dev]).unwrap();
        let row = get(&db.lock(), m).unwrap().unwrap();
        assert!(is_revoked(&db.lock(), &row).unwrap());
        assert!(matches!(rebind(&mut db.lock(), m, C2, "198.51.100.1", 20), Err(RebindError::Revoked)));
        assert_eq!(get(&db.lock(), m).unwrap().unwrap().core_id.as_deref(), Some(C1), "nothing changed");
        // A live device's machine is not revoked.
        db.lock().execute("UPDATE devices SET revoked = NULL WHERE id = ?1", params![dev]).unwrap();
        let row = get(&db.lock(), m).unwrap().unwrap();
        assert!(!is_revoked(&db.lock(), &row).unwrap());
        // pending_review keeps its state and records the note once.
        db.lock().execute("UPDATE machines SET state = 'pending_review', identity_note = NULL, reviewed = 0 WHERE id = ?1", params![m]).unwrap();
        assert!(hold_identity(&db.lock(), m, &note, 30).unwrap());
        assert!(!hold_identity(&db.lock(), m, &note, 31).unwrap(), "a repeat changes nothing");
        let row = get(&db.lock(), m).unwrap().unwrap();
        assert_eq!((row.state.as_str(), row.identity_note.as_deref()), ("pending_review", Some(note.as_str())));
        let _ = std::fs::remove_dir_all(dir);
    }

    #[test]
    fn the_hub_container_row_is_keyed_by_core_id_and_follows_a_new_core_id() {
        let (dir, db) = open("mc-hub");
        let (id, changed) = ensure_hub_container(&mut db.lock(), &facts(C1), "My Hub", 1_000).unwrap().unwrap();
        assert!(changed && ids::is_id(IdKind::Machine, &id));
        let (again, changed) = ensure_hub_container(&mut db.lock(), &facts(C1), "My Hub", 2_000).unwrap().unwrap();
        assert_eq!((again.as_str(), changed), (id.as_str(), false), "nothing visible changed");
        let v = get(&db.lock(), &id).unwrap().unwrap().view();
        assert_eq!((v.role, v.route, v.state, v.core_id.as_deref(), v.display_name.as_str(), v.lease_enforced), (Role::HubContainer, Route::HubCore, MachineState::Online, Some(C1), "My Hub", true));
        // An image upgrade reset the container's core id: same machine, old id retired.
        let (moved, changed) = ensure_hub_container(&mut db.lock(), &facts(C2), "My Hub", 3_000).unwrap().unwrap();
        assert!(changed && moved == id);
        let retired: Option<i64> = db.lock().query_row("SELECT retired FROM machine_cores WHERE core_id = ?1", params![C1], |r| r.get(0)).unwrap();
        assert_eq!(retired, Some(3_000));
        assert_eq!(by_core(&db.lock(), C2).unwrap().unwrap().id, id);
        let _ = std::fs::remove_dir_all(dir);
    }

    #[test]
    fn hub_ssh_rows_are_keyed_by_core_id_never_by_alias() {
        let (dir, db) = open("mc-ssh");
        ensure_hub_container(&mut db.lock(), &facts(C1), "Hub", 1).unwrap();
        let SshUpsert::Row(nas, true) = upsert_hub_ssh(&mut db.lock(), &line("nas", C2, "connected"), 10).unwrap() else { panic!() };
        let v = get(&db.lock(), &nas).unwrap().unwrap().view();
        assert_eq!((v.route, v.role, v.state, v.lease_enforced, v.reviewed), (Route::HubSsh, Role::SshServer, MachineState::Online, false, true));
        assert_eq!(upsert_hub_ssh(&mut db.lock(), &line("nas", C2, "connected"), 20).unwrap(), SshUpsert::Row(nas.clone(), false));
        // A rename of the alias on the Hub core keeps the machine (same core id).
        assert_eq!(upsert_hub_ssh(&mut db.lock(), &line("storage", C2, "unreachable"), 30).unwrap(), SshUpsert::Row(nas.clone(), true));
        let row = get(&db.lock(), &nas).unwrap().unwrap();
        assert_eq!((row.hub_alias.as_deref(), row.state.as_str()), (Some("storage"), "unreachable"));
        // The alias answering with another core id is held, not re-bound.
        assert_eq!(upsert_hub_ssh(&mut db.lock(), &line("storage", C3, "connected"), 40).unwrap(), SshUpsert::Held(nas.clone(), true));
        assert_eq!(upsert_hub_ssh(&mut db.lock(), &line("storage", C3, "connected"), 41).unwrap(), SshUpsert::Held(nas.clone(), false), "and stays held");
        let row = get(&db.lock(), &nas).unwrap().unwrap();
        assert_eq!((row.state.as_str(), row.identity_note.as_deref(), row.core_id.as_deref()), ("identity_conflict", Some(format!("core_id_changed:{C3}").as_str()), Some(C2)));
        // The Hub core's own id seen as an SSH line (or a paired desktop's) is never taken over.
        assert!(matches!(upsert_hub_ssh(&mut db.lock(), &line("loop", C1, "connected"), 50).unwrap(), SshUpsert::OtherRoute(_)));
        let _ = std::fs::remove_dir_all(dir);
    }

    /// S13: the real core keeps a changed alias's old id and says which core answers now; the row
    /// is held (identity_conflict with that core in its note) and never bound, until its own core
    /// answers again or the owner rebinds.
    #[test]
    fn a_core_the_hub_core_refuses_holds_the_row() {
        let (dir, db) = open("mc-ssh-changed");
        let SshUpsert::Row(nas, _) = upsert_hub_ssh(&mut db.lock(), &line("nas", C2, "connected"), 10).unwrap() else { panic!() };
        let refused = SshLine { why: Some(format!("a different core answers there (\"{C3}\")")), ..line("nas", C2, "unreachable") };
        assert_eq!(changed_core(refused.why.as_deref().unwrap()).as_deref(), Some(C3));
        assert_eq!(changed_core("cannot reach ssh://x: Host key verification failed."), None);
        assert_eq!(changed_core("a different core answers there (\"zz\")"), None);
        assert_eq!(upsert_hub_ssh(&mut db.lock(), &refused, 20).unwrap(), SshUpsert::Held(nas.clone(), true));
        assert_eq!(upsert_hub_ssh(&mut db.lock(), &refused, 21).unwrap(), SshUpsert::Held(nas.clone(), false), "stays held");
        let row = get(&db.lock(), &nas).unwrap().unwrap();
        assert_eq!((row.state.as_str(), row.identity_note.as_deref(), row.core_id.as_deref()), ("identity_conflict", Some(format!("core_id_changed:{C3}").as_str()), Some(C2)));
        // Its own core answers again: the hold ends.
        assert_eq!(upsert_hub_ssh(&mut db.lock(), &line("nas", C2, "connected"), 30).unwrap(), SshUpsert::Row(nas.clone(), true));
        let row = get(&db.lock(), &nas).unwrap().unwrap();
        assert_eq!((row.state.as_str(), row.identity_note), ("online", None));
        let _ = std::fs::remove_dir_all(dir);
    }

    #[test]
    fn a_forgotten_core_comes_back_pending_review() {
        let (dir, db) = open("mc-forgot");
        let SshUpsert::Row(old, _) = upsert_hub_ssh(&mut db.lock(), &line("nas", C2, "connected"), 10).unwrap() else { panic!() };
        db.lock().execute("UPDATE machines SET deleted = 20 WHERE id = ?1", params![old]).unwrap();
        let SshUpsert::Held(new, true) = upsert_hub_ssh(&mut db.lock(), &line("nas", C2, "connected"), 30).unwrap() else { panic!() };
        assert_ne!(new, old);
        assert_eq!(upsert_hub_ssh(&mut db.lock(), &line("nas", C2, "connected"), 31).unwrap(), SshUpsert::Held(new.clone(), false), "held until the owner accepts it");
        let row = get(&db.lock(), &new).unwrap().unwrap();
        assert_eq!((row.state.as_str(), row.reviewed), ("pending_review", false));
        assert_eq!(list(&db.lock()).unwrap().len(), 1, "the tombstone is not listed");
        let _ = std::fs::remove_dir_all(dir);
    }

    #[test]
    fn patch_is_cas_on_rev_and_validates() {
        let (dir, db) = open("mc-patch");
        let (id, _) = ensure_hub_container(&mut db.lock(), &facts(C1), "Hub", 1).unwrap().unwrap();
        let rev = get(&db.lock(), &id).unwrap().unwrap().rev;
        let v = patch(&db, &id, Some("Home Hub"), None, rev, "127.0.0.1").unwrap();
        assert_eq!((v.display_name.as_str(), v.rev), ("Home Hub", rev + 1));
        assert!(matches!(patch(&db, &id, Some("x"), None, rev, ""), Err(PatchError::RevMismatch(m)) if m.rev == rev + 1));
        assert!(matches!(patch(&db, &id, Some("a\u{202E}b"), None, rev + 1, ""), Err(PatchError::Invalid(_))));
        assert!(matches!(patch(&db, &id, None, Some(Role::Desktop), rev + 1, ""), Err(PatchError::Invalid(_))));
        let SshUpsert::Row(nas, _) = upsert_hub_ssh(&mut db.lock(), &line("nas", C2, "connected"), 10).unwrap() else { panic!() };
        let r = get(&db.lock(), &nas).unwrap().unwrap().rev;
        assert!(matches!(patch(&db, &nas, None, Some(Role::HubContainer), r, ""), Err(PatchError::Invalid(_))));
        assert_eq!(patch(&db, &nas, None, Some(Role::NasHost), r, "").unwrap().role, Role::NasHost);
        assert!(matches!(patch(&db, "mc_0000000000000000000000000a", Some("x"), None, 1, ""), Err(PatchError::NotFound)));
        let _ = std::fs::remove_dir_all(dir);
    }

    fn device(db: &Connection, id: &str) {
        db.execute(
            "INSERT INTO devices (id, kind, name, os, arch, app_version, connector_version, pubkey, pubkey_fpr, key_store, created, approved, approved_by_session, expires)
             VALUES (?1, 'desktop', 'PC', 'linux', 'x86_64', '0.8.0', '0.8.0', ?2, 'fpr', 'file', 1, 1, 'sess', 99999999999999)",
            params![id, id.as_bytes()],
        )
        .unwrap();
    }

    /// S13: forget tombstones the row (not listed, 410 for writes) and keeps its core history, so
    /// a paired desktop connecting again brings it back as `pending_review` with the same id; a
    /// Hub-SSH line of a forgotten core comes back as a new `pending_review` row. The Hub's own
    /// core is never forgotten; sightings it reported go, sightings linked to it are new again.
    #[test]
    fn forgotten_machines_come_back_only_for_review() {
        let (dir, db) = open("mc-forget");
        let (hub, _) = ensure_hub_container(&mut db.lock(), &facts(C1), "Hub", 1).unwrap().unwrap();
        let dev = "dv_00000000000000000000000001";
        device(&db.lock(), dev);
        let desk = tests_support::insert_machine(&db.lock(), "desk", "desktop", "connector", Some(C2), Some("laptop"), None);
        db.lock().execute("UPDATE machines SET owner_device = ?1 WHERE id = ?2", params![dev, desk]).unwrap();
        db.lock().execute("INSERT INTO workspace_cache (machine_id, core_id, version, value, sha256, fetched) VALUES (?1, ?2, 1, '{}', 'x', 1)", params![desk, C2]).unwrap();
        db.lock().execute("INSERT INTO machine_sightings (id, seen_by, alias, last_seen) VALUES ('sg_a', ?1, 'nas', 1)", params![desk]).unwrap();
        db.lock().execute("INSERT INTO machine_sightings (id, seen_by, alias, last_seen, status, linked_machine) VALUES ('sg_b', ?1, 'pc', 1, 'linked', ?2)", params![hub, desk]).unwrap();
        assert!(matches!(forget(&mut db.lock(), &hub, "", 5), Err(RegistryError::Refused("not_allowed", _))));
        let before = forget(&mut db.lock(), &desk, "198.51.100.1", 10).unwrap();
        assert_eq!(before.route, "connector");
        assert!(matches!(forget(&mut db.lock(), &desk, "", 11), Err(RegistryError::Gone)), "forgotten once");
        assert!(list(&db.lock()).unwrap().iter().all(|m| m.id != desk));
        assert!(matches!(patch(&db, &desk, Some("x"), None, 1, ""), Err(PatchError::Gone)));
        let n = |sql: &str| -> i64 { db.lock().query_row(sql, [], |r| r.get(0)).unwrap() };
        assert_eq!(n("SELECT COUNT(*) FROM workspace_cache"), 0, "no copy of a forgotten layout");
        assert_eq!(n("SELECT COUNT(*) FROM machine_sightings WHERE id = 'sg_a'"), 0, "its sightings go");
        assert_eq!(n("SELECT COUNT(*) FROM machine_sightings WHERE id = 'sg_b' AND status = 'new' AND linked_machine IS NULL"), 1, "linked to it: new again");
        assert_eq!(n("SELECT COUNT(*) FROM audit WHERE event = 'machine_forgotten'"), 1);
        assert_eq!(holder_of_core(&db.lock(), C2).unwrap(), None, "a tombstone holds no core");
        // The paired device connects again: the same id, pending review, not reviewed.
        assert_eq!(revive_for_device(&mut db.lock(), dev, 20).unwrap().as_deref(), Some(desk.as_str()));
        let back = get(&db.lock(), &desk).unwrap().unwrap();
        assert_eq!((back.deleted, back.state.as_str(), back.reviewed, back.core_id.as_deref()), (None, "pending_review", false, Some(C2)));
        assert_eq!(revive_for_device(&mut db.lock(), dev, 21).unwrap(), None, "it has a live machine now");
        // Forgotten again; meanwhile another machine took its core: it comes back without one
        // (its hello is then 4409, the core being another machine's).
        forget(&mut db.lock(), &desk, "", 30).unwrap();
        let other = tests_support::insert_machine(&db.lock(), "other", "desktop", "connector", Some(C2), None, None);
        assert_eq!(revive_for_device(&mut db.lock(), dev, 40).unwrap().as_deref(), Some(desk.as_str()));
        assert_eq!(get(&db.lock(), &desk).unwrap().unwrap().core_id, None);
        assert_eq!(holder_of_core(&db.lock(), C2).unwrap().as_deref(), Some(other.as_str()));
        // A Hub-SSH machine forgotten: its line comes back as a new row held for review.
        let SshUpsert::Row(nas, _) = upsert_hub_ssh(&mut db.lock(), &line("nas", C3, "connected"), 50).unwrap() else { panic!() };
        forget(&mut db.lock(), &nas, "", 60).unwrap();
        let SshUpsert::Held(again, _) = upsert_hub_ssh(&mut db.lock(), &line("nas", C3, "connected"), 70).unwrap() else { panic!() };
        assert_ne!(again, nas);
        assert_eq!(get(&db.lock(), &again).unwrap().unwrap().state, "pending_review");
        let _ = std::fs::remove_dir_all(dir);
    }

    /// S13: a stale record is merged into the live machine (CAS on the stale record's rev): it is
    /// forgotten and its core history moves to the live one (retired), so its old core can never
    /// be claimed by another machine. Refused: into itself, the Hub's core as the stale record, a
    /// record that is routed now, a connector record whose device is still paired.
    #[test]
    fn a_stale_record_merges_into_the_live_one_only() {
        let (dir, db) = open("mc-merge");
        let (hub, _) = ensure_hub_container(&mut db.lock(), &facts(C1), "Hub", 1).unwrap().unwrap();
        let SshUpsert::Row(old, _) = upsert_hub_ssh(&mut db.lock(), &line("nas", C2, "unreachable"), 10).unwrap() else { panic!() };
        let SshUpsert::Row(new, _) = upsert_hub_ssh(&mut db.lock(), &line("nas2", C3, "connected"), 20).unwrap() else { panic!() };
        db.lock().execute("INSERT INTO machine_sightings (id, seen_by, alias, last_seen) VALUES ('sg_a', ?1, 'x', 1)", params![old]).unwrap();
        db.lock().execute("INSERT INTO machine_sightings (id, seen_by, alias, last_seen, status, linked_machine) VALUES ('sg_b', ?1, 'y', 1, 'linked', ?2)", params![hub, old]).unwrap();
        let refused = |id: &str, into: &str, live: bool| merge_plan(&db.lock(), id, into, live).unwrap().refused.map(|r| r.0);
        assert_eq!(refused(&old, &old, false), Some("invalid"));
        assert_eq!(refused(&hub, &new, false), Some("not_allowed"));
        assert_eq!(refused(&new, &old, false), Some("source_online"), "the live one is not the stale record");
        assert_eq!(refused(&old, &new, true), Some("source_online"), "a live connector link");
        let plan = merge_plan(&db.lock(), &old, &new, false).unwrap();
        assert_eq!((plan.refused, plan.alias.as_deref(), plan.cores.clone(), plan.sightings_dropped, plan.sightings_relinked), (None, Some("nas"), vec![C2.to_owned()], 1, 1));
        let rev = get(&db.lock(), &old).unwrap().unwrap().rev;
        assert!(matches!(merge(&mut db.lock(), &old, &new, rev + 7, false, "", 30), Err(RegistryError::RevMismatch(_))));
        let (_, after) = merge(&mut db.lock(), &old, &new, rev, false, "198.51.100.1", 30).unwrap();
        assert_eq!((after.id.as_str(), after.core_id.as_deref(), after.hub_alias.as_deref()), (new.as_str(), Some(C3), Some("nas2")), "the live record keeps its route and core");
        assert!(get(&db.lock(), &old).unwrap().unwrap().deleted.is_some());
        let (owner, retired): (String, Option<i64>) = db.lock().query_row("SELECT machine_id, retired FROM machine_cores WHERE core_id = ?1", params![C2], |r| Ok((r.get(0)?, r.get(1)?))).unwrap();
        assert_eq!((owner.as_str(), retired.is_some()), (new.as_str(), true));
        assert_eq!(holder_of_core(&db.lock(), C2).unwrap().as_deref(), Some(new.as_str()), "the old core belongs to the live machine now");
        let linked: String = db.lock().query_row("SELECT linked_machine FROM machine_sightings WHERE id = 'sg_b'", [], |r| r.get(0)).unwrap();
        assert_eq!(linked, new);
        assert_eq!(db.lock().query_row("SELECT COUNT(*) FROM machine_sightings WHERE id = 'sg_a'", [], |r| r.get::<_, i64>(0)).unwrap(), 0);
        assert!(matches!(merge_plan(&db.lock(), &old, &new, false), Err(RegistryError::Gone)));
        // A connector record whose device is still paired would come back: refused until revoked.
        let dev = "dv_00000000000000000000000002";
        device(&db.lock(), dev);
        let desk = tests_support::insert_machine(&db.lock(), "desk", "desktop", "connector", Some("aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"), None, None);
        db.lock().execute("UPDATE machines SET owner_device = ?1 WHERE id = ?2", params![dev, desk]).unwrap();
        assert_eq!(refused(&desk, &new, false), Some("device_active"));
        db.lock().execute("UPDATE devices SET revoked = 5 WHERE id = ?1", params![dev]).unwrap();
        assert_eq!(refused(&desk, &new, false), None);
        let audited: i64 = db.lock().query_row("SELECT COUNT(*) FROM audit WHERE event = 'machine_merged'", [], |r| r.get(0)).unwrap();
        assert_eq!(audited, 1);
        let _ = std::fs::remove_dir_all(dir);
    }

    /// S13 review (finding 6): a core a merge folded into a live Hub-SSH machine's history is not
    /// taken by a Hub-SSH line under another alias: the line makes a new row in `pending_review`
    /// (held, never bound) and the core stays in `into`'s history; only once the owner accepts the
    /// row does the core move to it. The same holds for an alias the Hub could not remove again
    /// (`upsert_line(.., held)`), whatever its core.
    #[test]
    fn a_core_in_another_machines_history_comes_back_only_for_review() {
        let (dir, db) = open("mc-history");
        let SshUpsert::Row(old, _) = upsert_hub_ssh(&mut db.lock(), &line("nas", C2, "unreachable"), 10).unwrap() else { panic!() };
        let SshUpsert::Row(into, _) = upsert_hub_ssh(&mut db.lock(), &line("nas2", C3, "connected"), 20).unwrap() else { panic!() };
        let rev = get(&db.lock(), &old).unwrap().unwrap().rev;
        merge(&mut db.lock(), &old, &into, rev, false, "", 30).unwrap();
        let binding = |c: &str| -> (String, Option<i64>) { db.lock().query_row("SELECT machine_id, retired FROM machine_cores WHERE core_id = ?1", params![c], |r| Ok((r.get(0)?, r.get(1)?))).unwrap() };
        assert_eq!(binding(C2).0, into);
        // The old core answers again behind a new alias (re-added outside the import, say).
        let SshUpsert::Held(back, true) = upsert_hub_ssh(&mut db.lock(), &line("nas-old", C2, "connected"), 40).unwrap() else { panic!("must be held") };
        assert!(back != into && back != old);
        let row = get(&db.lock(), &back).unwrap().unwrap();
        assert_eq!((row.state.as_str(), row.reviewed, row.core_id.as_deref()), ("pending_review", false, Some(C2)));
        let (owner, retired) = binding(C2);
        assert_eq!((owner.as_str(), retired.is_some()), (into.as_str(), true), "the core stays in into's history");
        assert_eq!(upsert_hub_ssh(&mut db.lock(), &line("nas-old", C2, "connected"), 41).unwrap(), SshUpsert::Held(back.clone(), false), "and stays held");
        assert_eq!(binding(C2).0, into, "a second poll does not move it either");
        // The review preview lists `into` as a same-core duplicate; the owner accepts: bound now.
        review(&mut db.lock(), &back, "", 50).unwrap();
        assert_eq!(upsert_hub_ssh(&mut db.lock(), &line("nas-old", C2, "connected"), 60).unwrap(), SshUpsert::Row(back.clone(), true));
        let (owner, retired) = binding(C2);
        assert_eq!((owner.as_str(), retired), (back.as_str(), None));
        // A held alias (the Hub could not remove it again): a new core comes in for review too.
        let c4 = "44444444444444444444444444444444";
        let SshUpsert::Held(left, true) = upsert_line(&mut db.lock(), &line("left", c4, "connected"), 70, true).unwrap() else { panic!() };
        assert_eq!(get(&db.lock(), &left).unwrap().unwrap().state, "pending_review");
        let audited: i64 = db.lock().query_row("SELECT COUNT(*) FROM audit WHERE event = 'machine_added' AND detail LIKE '%pending_review%'", [], |r| r.get(0)).unwrap();
        assert_eq!(audited, 2);
        let _ = std::fs::remove_dir_all(dir);
    }

    /// S13 review (findings 1 and 7): the rebind checks are read only and answer before anything
    /// changes; a forgotten machine is `Gone` (410), not `NotFound`.
    #[test]
    fn rebind_check_refuses_before_anything_changes() {
        let (dir, db) = open("mc-rebind-check");
        let SshUpsert::Row(a, _) = upsert_hub_ssh(&mut db.lock(), &line("a", C1, "connected"), 10).unwrap() else { panic!() };
        let SshUpsert::Row(b, _) = upsert_hub_ssh(&mut db.lock(), &line("b", C2, "connected"), 10).unwrap() else { panic!() };
        // a waits for C2, which b holds.
        let refused = SshLine { why: Some(format!("a different core answers there (\"{C2}\")")), ..line("a", C1, "unreachable") };
        assert!(matches!(upsert_hub_ssh(&mut db.lock(), &refused, 20).unwrap(), SshUpsert::Held(..)));
        let before = get(&db.lock(), &a).unwrap().unwrap();
        assert!(matches!(rebind_check(&db.lock(), &a, C2), Err(RebindError::Conflict(o)) if o == b));
        assert!(matches!(rebind(&mut db.lock(), &a, C2, "", 30), Err(RebindError::Conflict(_))));
        assert_eq!(get(&db.lock(), &a).unwrap().unwrap(), before, "nothing changed");
        assert!(matches!(rebind_check(&db.lock(), &a, C3), Err(RebindError::NotHeld)));
        assert!(matches!(rebind_check(&db.lock(), "mc_00000000000000000000000009", C2), Err(RebindError::NotFound)));
        forget(&mut db.lock(), &b, "", 40).unwrap();
        assert_eq!(rebind_check(&db.lock(), &a, C2).unwrap().id, a, "b is forgotten: its core is free");
        forget(&mut db.lock(), &a, "", 50).unwrap();
        assert!(matches!(rebind_check(&db.lock(), &a, C2), Err(RebindError::Gone)));
        assert!(matches!(rebind(&mut db.lock(), &a, C2, "", 60), Err(RebindError::Gone)));
        let _ = std::fs::remove_dir_all(dir);
    }

    /// S13: tombstones older than 30 days go with their history, except a connector record whose
    /// device is still paired.
    #[test]
    fn old_tombstones_are_pruned_unless_a_paired_device_names_them() {
        let (dir, db) = open("mc-prune");
        let SshUpsert::Row(nas, _) = upsert_hub_ssh(&mut db.lock(), &line("nas", C2, "connected"), 10).unwrap() else { panic!() };
        let dev = "dv_00000000000000000000000003";
        device(&db.lock(), dev);
        let desk = tests_support::insert_machine(&db.lock(), "desk", "desktop", "connector", Some(C3), None, None);
        db.lock().execute("UPDATE machines SET owner_device = ?1 WHERE id = ?2", params![dev, desk]).unwrap();
        forget(&mut db.lock(), &nas, "", 100).unwrap();
        forget(&mut db.lock(), &desk, "", 100).unwrap();
        assert_eq!(prune_tombstones(&mut db.lock(), 100 + limits::TOMBSTONE_MS - 1).unwrap(), 0, "kept 30 days");
        assert_eq!(prune_tombstones(&mut db.lock(), 101 + limits::TOMBSTONE_MS).unwrap(), 1);
        assert!(get(&db.lock(), &nas).unwrap().is_none());
        assert_eq!(db.lock().query_row("SELECT COUNT(*) FROM machine_cores WHERE core_id = ?1", params![C2], |r| r.get::<_, i64>(0)).unwrap(), 0);
        assert!(get(&db.lock(), &desk).unwrap().is_some(), "its paired device names it");
        db.lock().execute("UPDATE devices SET revoked = 5 WHERE id = ?1", params![dev]).unwrap();
        assert_eq!(prune_tombstones(&mut db.lock(), 101 + limits::TOMBSTONE_MS).unwrap(), 1);
        let _ = std::fs::remove_dir_all(dir);
    }

    #[test]
    fn machine_list_lines_need_an_alias_and_a_core_id() {
        let ok = json!({"name": "nas", "id": C2, "host": "nas\u{202E}box", "version": "0.1.22", "state": "connected", "target": "me@nas"});
        let l = SshLine::from_core(&ok).unwrap();
        assert_eq!((l.alias.as_str(), l.host.as_str()), ("nas", "nasbox"));
        assert!(SshLine::from_core(&json!({"name": "nas", "id": "", "state": "connecting"})).is_none(), "never connected: no id yet");
        assert!(SshLine::from_core(&json!({"name": "t3", "id": C2})).is_none(), "an id-shaped alias");
        assert_eq!(line_state("needs_login"), MachineState::NeedsLogin);
        assert_eq!(line_state("weird"), MachineState::Offline);
        assert!(lease_enforced(Route::Connector, Some("0.8.0")) && !lease_enforced(Route::Connector, Some("0.6.0")) && !lease_enforced(Route::HubSsh, None));
    }

    /// TM-31 (S19): a connector whose hello says its desktop does not take part in the lease is
    /// never reported as enforcing control, whatever its version (gateway/tests/m08-security.mjs
    /// found the Machines API saying "enforced" while the link's streams said not); its next
    /// supporting hello is enforced again.
    #[test]
    fn a_desktop_without_lease_support_is_never_reported_as_enforced() {
        let (dir, db) = open("mc-tm31");
        let m = tests_support::insert_machine(&db.lock(), "s19-tm31-no-desktop-lease", "desktop", "connector", Some(C3), Some("desk"), None);
        db.lock().execute("UPDATE machines SET app_version = '0.8.0' WHERE id = ?1", params![m]).unwrap();
        let enforced = || get(&db.lock(), &m).unwrap().unwrap().view().lease_enforced;
        assert!(enforced(), "0.8.0 and no hello yet: the version rule");
        note_desktop_lease(&m, false);
        assert!(!enforced(), "desktop_lease_support=false");
        note_desktop_lease(&m, true);
        assert!(enforced(), "a supporting hello");
        assert!(connector_lease_enforced(true, "0.8.0") && !connector_lease_enforced(false, "0.8.0") && !connector_lease_enforced(true, "0.7.9") && !connector_lease_enforced(false, "0.7.9"));
        let _ = std::fs::remove_dir_all(dir);
    }
}
