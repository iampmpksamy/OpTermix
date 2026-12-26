//! The machine registry: SQLite `machines`, `machine_cores`, `workspace_cache`, `machine_sightings`; PostgreSQL the tables of
//! `infrastructure`.
//!
//! The rules of the registry (docs/MACHINE-REGISTRY.md) have many cases, so they are written ONCE, in [`rules`], against
//! [`Registry`]: small steps that both databases offer inside one transaction. A row is read, changed and saved as a whole;
//! nobody else writes meanwhile (the Hub's one connection, and on PostgreSQL the row is held too).

use crate::db::{self, Audit};
use crate::store::sightings::SightingRow;
use anyhow::Result;
use rusqlite::{Connection, OptionalExtension, Row, params};

/// One registry row as stored.
#[derive(Clone, Debug, PartialEq)]
pub struct MachineRow {
    pub id: String,
    pub display_name: String,
    pub role: String,
    pub route: String,
    pub owner_device: Option<String>,
    pub hub_alias: Option<String>,
    pub core_id: Option<String>,
    pub core_name: Option<String>,
    pub core_version: Option<String>,
    pub os: Option<String>,
    pub arch: Option<String>,
    pub hostname: Option<String>,
    pub app_version: Option<String>,
    /// JSON object.
    pub capabilities: String,
    /// JSON list.
    pub roots: String,
    pub state: String,
    pub state_since: Option<u64>,
    pub why: Option<String>,
    pub reviewed: bool,
    pub last_seen: Option<u64>,
    pub rev: u64,
    pub deleted: Option<u64>,
    pub identity_note: Option<String>,
}

/// Which machines to find; the order is the oldest first unless said otherwise.
#[derive(Clone, Copy, Debug)]
pub enum By<'a> {
    /// Not forgotten.
    Live,
    /// The live machine that has this core now.
    Core(&'a str),
    /// The live Hub-SSH machine with this alias.
    Alias(&'a str),
    /// The live row of the Hub's own core.
    HubCore,
    /// A device's live machine.
    Device(&'a str),
    /// A device's forgotten machines, the last forgotten first.
    ForgottenDevice(&'a str),
    ForgottenBefore(u64),
}

/// The last layout a machine showed, for when it is offline.
#[derive(Clone, Debug, PartialEq)]
pub struct Layout {
    pub core_id: String,
    pub version: u64,
    /// JSON.
    pub value: String,
    pub sha256: String,
    pub fetched: u64,
}

/// The steps the rules are made of. All steps of one use are one transaction.
pub trait Registry {
    fn get(&mut self, id: &str) -> Result<Option<MachineRow>>;
    fn find(&mut self, by: By<'_>) -> Result<Vec<MachineRow>>;
    fn insert(&mut self, m: &MachineRow, created: u64) -> Result<()>;
    /// Writes every field of a row that exists.
    fn save(&mut self, m: &MachineRow) -> Result<()>;
    /// Removes a machine with everything that belongs to it.
    fn delete(&mut self, id: &str) -> Result<()>;
    /// The machine a core is bound to, live or forgotten, and whether the core is retired there.
    fn core(&mut self, core_id: &str) -> Result<Option<(String, bool)>>;
    /// Every core of a machine, the first seen first.
    fn cores_of(&mut self, id: &str) -> Result<Vec<String>>;
    fn bind_core(&mut self, core_id: &str, id: &str, now: u64) -> Result<()>;
    fn retire_core(&mut self, core_id: &str, now: u64) -> Result<()>;
    /// Makes a core part of another machine's history: retired there.
    fn move_core(&mut self, core_id: &str, to: &str, now: u64) -> Result<()>;
    fn touch_core(&mut self, core_id: &str, id: &str, now: u64) -> Result<()>;
    fn layout(&mut self, id: &str) -> Result<Option<Layout>>;
    fn put_layout(&mut self, id: &str, l: &Layout) -> Result<()>;
    fn drop_layout(&mut self, id: &str) -> Result<bool>;
    /// Sightings a machine's core reported, and sightings linked to the machine.
    fn count_sightings(&mut self, id: &str) -> Result<(u32, u32)>;
    fn drop_sightings(&mut self, seen_by: &str) -> Result<()>;
    /// Links the sightings of `from` to another machine, or makes them new again.
    fn relink_sightings(&mut self, from: &str, to: Option<&str>) -> Result<()>;
    fn sighting(&mut self, id: &str) -> Result<Option<SightingRow>>;
    fn sightings_of(&mut self, seen_by: &str) -> Result<Vec<SightingRow>>;
    /// Adds a sighting or writes every field of it.
    fn put_sighting(&mut self, s: &SightingRow) -> Result<()>;
    fn delete_sighting(&mut self, id: &str) -> Result<()>;
    /// The SSH host key the owner confirmed for a machine.
    #[allow(dead_code)] // read by the tests; the Hub core checks the key itself
    fn host_key(&mut self, id: &str) -> Result<Option<String>>;
    /// `keep`: only when it has none.
    fn set_host_key(&mut self, id: &str, fingerprint: &str, keep: bool) -> Result<()>;
    /// `None`: no such device.
    fn device_revoked(&mut self, device: &str) -> Result<Option<bool>>;
    fn audit(&mut self, event: &str, detail: &str, actor: &str, machine: &str, ip: &str) -> Result<()>;
}

const COLUMNS: &str = "id, display_name, role, route, owner_device, hub_alias, core_id, core_name, core_version, os, arch, hostname, app_version, capabilities, roots, state, state_since, why, reviewed, last_seen, rev, deleted, identity_note";

fn from_row(r: &Row<'_>) -> rusqlite::Result<MachineRow> {
    let o = |i: usize| r.get::<_, Option<i64>>(i).map(|v| v.map(|v| v.max(0) as u64));
    Ok(MachineRow {
        id: r.get(0)?,
        display_name: r.get(1)?,
        role: r.get(2)?,
        route: r.get(3)?,
        owner_device: r.get(4)?,
        hub_alias: r.get(5)?,
        core_id: r.get(6)?,
        core_name: r.get(7)?,
        core_version: r.get(8)?,
        os: r.get(9)?,
        arch: r.get(10)?,
        hostname: r.get(11)?,
        app_version: r.get(12)?,
        capabilities: r.get(13)?,
        roots: r.get(14)?,
        state: r.get(15)?,
        state_since: o(16)?,
        why: r.get(17)?,
        reviewed: r.get::<_, i64>(18)? != 0,
        last_seen: o(19)?,
        rev: r.get::<_, i64>(20)?.max(0) as u64,
        deleted: o(21)?,
        identity_note: r.get(22)?,
    })
}

const SIGHTING: &str = "id, seen_by, alias, core_id, COALESCE(host, ''), COALESCE(target, ''), COALESCE(version, ''), COALESCE(state, ''), last_seen, status, linked_machine";

fn sighting_row(r: &Row<'_>) -> rusqlite::Result<SightingRow> {
    Ok(SightingRow {
        id: r.get(0)?,
        seen_by: r.get(1)?,
        alias: r.get(2)?,
        core_id: r.get(3)?,
        host: r.get(4)?,
        target: r.get(5)?,
        version: r.get(6)?,
        state: r.get(7)?,
        last_seen: r.get::<_, i64>(8)?.max(0) as u64,
        status: r.get(9)?,
        linked_machine: r.get(10)?,
    })
}

/// SQLite: a transaction, or a connection for a single step.
pub struct Lite<'a>(pub &'a Connection);

impl Registry for Lite<'_> {
    fn get(&mut self, id: &str) -> Result<Option<MachineRow>> {
        Ok(self.0.query_row(&format!("SELECT {COLUMNS} FROM machines WHERE id = ?1"), params![id], from_row).optional()?)
    }

    fn find(&mut self, by: By<'_>) -> Result<Vec<MachineRow>> {
        let (sql, arg): (&str, rusqlite::types::Value) = match by {
            By::Live => ("deleted IS NULL AND ?1 IS NULL ORDER BY created, id", rusqlite::types::Value::Null),
            By::Core(c) => ("core_id = ?1 AND deleted IS NULL", c.to_owned().into()),
            By::Alias(a) => ("route = 'hub-ssh' AND hub_alias = ?1 AND deleted IS NULL ORDER BY created, id", a.to_owned().into()),
            By::HubCore => ("route = 'hub-core' AND deleted IS NULL AND ?1 IS NULL ORDER BY created, id", rusqlite::types::Value::Null),
            By::Device(d) => ("owner_device = ?1 AND deleted IS NULL ORDER BY created, id", d.to_owned().into()),
            By::ForgottenDevice(d) => ("owner_device = ?1 AND deleted IS NOT NULL ORDER BY deleted DESC", d.to_owned().into()),
            By::ForgottenBefore(t) => ("deleted IS NOT NULL AND deleted < ?1 ORDER BY created, id", (t as i64).into()),
        };
        Ok(self.0.prepare(&format!("SELECT {COLUMNS} FROM machines WHERE {sql}"))?.query_map(params![arg], from_row)?.collect::<rusqlite::Result<_>>()?)
    }

    fn insert(&mut self, m: &MachineRow, created: u64) -> Result<()> {
        self.0.execute("INSERT INTO machines (id, display_name, role, route, created) VALUES (?1, ?2, ?3, ?4, ?5)", params![m.id, m.display_name, m.role, m.route, created as i64])?;
        self.save(m)
    }

    fn save(&mut self, m: &MachineRow) -> Result<()> {
        let o = |v: Option<u64>| v.map(|v| v as i64);
        let n = self.0.execute(
            "UPDATE machines SET display_name = ?2, role = ?3, route = ?4, owner_device = ?5, hub_alias = ?6, core_id = ?7, core_name = ?8, core_version = ?9, os = ?10, arch = ?11, hostname = ?12, app_version = ?13,
                    capabilities = ?14, roots = ?15, state = ?16, state_since = ?17, why = ?18, reviewed = ?19, last_seen = ?20, rev = ?21, deleted = ?22, identity_note = ?23 WHERE id = ?1",
            params![
                m.id, m.display_name, m.role, m.route, m.owner_device, m.hub_alias, m.core_id, m.core_name, m.core_version, m.os, m.arch, m.hostname, m.app_version, m.capabilities, m.roots, m.state, o(m.state_since), m.why,
                m.reviewed as i64, o(m.last_seen), m.rev as i64, o(m.deleted), m.identity_note
            ],
        )?;
        anyhow::ensure!(n == 1, "machine {} was not stored", m.id);
        Ok(())
    }

    fn delete(&mut self, id: &str) -> Result<()> {
        self.0.execute("DELETE FROM machine_cores WHERE machine_id = ?1", params![id])?;
        self.drop_sightings(id)?;
        self.relink_sightings(id, None)?;
        self.drop_layout(id)?;
        self.0.execute("DELETE FROM machines WHERE id = ?1", params![id])?;
        Ok(())
    }

    fn core(&mut self, core_id: &str) -> Result<Option<(String, bool)>> {
        Ok(self.0.query_row("SELECT machine_id, retired IS NOT NULL FROM machine_cores WHERE core_id = ?1", params![core_id], |r| Ok((r.get(0)?, r.get(1)?))).optional()?)
    }

    fn cores_of(&mut self, id: &str) -> Result<Vec<String>> {
        Ok(self.0.prepare("SELECT core_id FROM machine_cores WHERE machine_id = ?1 ORDER BY first_seen, core_id")?.query_map(params![id], |r| r.get(0))?.collect::<rusqlite::Result<_>>()?)
    }

    fn bind_core(&mut self, core_id: &str, id: &str, now: u64) -> Result<()> {
        self.0.execute(
            "INSERT INTO machine_cores (core_id, machine_id, first_seen, last_seen, retired) VALUES (?1, ?2, ?3, ?3, NULL)
             ON CONFLICT(core_id) DO UPDATE SET machine_id = excluded.machine_id, last_seen = excluded.last_seen, retired = NULL",
            params![core_id, id, now as i64],
        )?;
        Ok(())
    }

    fn retire_core(&mut self, core_id: &str, now: u64) -> Result<()> {
        self.0.execute("UPDATE machine_cores SET retired = ?1 WHERE core_id = ?2 AND retired IS NULL", params![now as i64, core_id])?;
        Ok(())
    }

    fn move_core(&mut self, core_id: &str, to: &str, now: u64) -> Result<()> {
        self.0.execute(
            "INSERT INTO machine_cores (core_id, machine_id, first_seen, last_seen, retired) VALUES (?1, ?2, ?3, ?3, ?3)
             ON CONFLICT(core_id) DO UPDATE SET machine_id = excluded.machine_id, retired = COALESCE(machine_cores.retired, excluded.retired)",
            params![core_id, to, now as i64],
        )?;
        Ok(())
    }

    fn touch_core(&mut self, core_id: &str, id: &str, now: u64) -> Result<()> {
        self.0.execute("UPDATE machine_cores SET last_seen = ?1 WHERE core_id = ?2 AND machine_id = ?3", params![now as i64, core_id, id])?;
        Ok(())
    }

    fn layout(&mut self, id: &str) -> Result<Option<Layout>> {
        let n = |r: &Row<'_>, i: usize| r.get::<_, i64>(i).map(|v| v.max(0) as u64);
        Ok(self
            .0
            .query_row("SELECT core_id, version, value, sha256, fetched FROM workspace_cache WHERE machine_id = ?1", params![id], |r| Ok(Layout { core_id: r.get(0)?, version: n(r, 1)?, value: r.get(2)?, sha256: r.get(3)?, fetched: n(r, 4)? }))
            .optional()?)
    }

    fn put_layout(&mut self, id: &str, l: &Layout) -> Result<()> {
        self.0.execute(
            "INSERT INTO workspace_cache (machine_id, core_id, version, value, sha256, fetched) VALUES (?1, ?2, ?3, ?4, ?5, ?6)
             ON CONFLICT(machine_id) DO UPDATE SET core_id = excluded.core_id, version = excluded.version, value = excluded.value, sha256 = excluded.sha256, fetched = excluded.fetched",
            params![id, l.core_id, l.version as i64, l.value, l.sha256, l.fetched as i64],
        )?;
        Ok(())
    }

    fn drop_layout(&mut self, id: &str) -> Result<bool> {
        Ok(self.0.execute("DELETE FROM workspace_cache WHERE machine_id = ?1", params![id])? > 0)
    }

    fn count_sightings(&mut self, id: &str) -> Result<(u32, u32)> {
        Ok(self.0.query_row("SELECT (SELECT COUNT(*) FROM machine_sightings WHERE seen_by = ?1), (SELECT COUNT(*) FROM machine_sightings WHERE linked_machine = ?1)", params![id], |r| Ok((r.get(0)?, r.get(1)?)))?)
    }

    fn drop_sightings(&mut self, seen_by: &str) -> Result<()> {
        self.0.execute("DELETE FROM machine_sightings WHERE seen_by = ?1", params![seen_by])?;
        Ok(())
    }

    fn relink_sightings(&mut self, from: &str, to: Option<&str>) -> Result<()> {
        self.0.execute("UPDATE machine_sightings SET linked_machine = ?2, status = CASE WHEN ?2 IS NULL THEN 'new' ELSE status END WHERE linked_machine = ?1", params![from, to])?;
        Ok(())
    }

    fn sighting(&mut self, id: &str) -> Result<Option<SightingRow>> {
        Ok(self.0.query_row(&format!("SELECT {SIGHTING} FROM machine_sightings WHERE id = ?1"), params![id], sighting_row).optional()?)
    }

    fn sightings_of(&mut self, seen_by: &str) -> Result<Vec<SightingRow>> {
        Ok(self.0.prepare(&format!("SELECT {SIGHTING} FROM machine_sightings WHERE seen_by = ?1 ORDER BY id"))?.query_map(params![seen_by], sighting_row)?.collect::<rusqlite::Result<_>>()?)
    }

    fn put_sighting(&mut self, s: &SightingRow) -> Result<()> {
        self.0.execute(
            "INSERT INTO machine_sightings (id, seen_by, alias, core_id, host, target, version, state, last_seen, status, linked_machine) VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11)
             ON CONFLICT(id) DO UPDATE SET core_id = excluded.core_id, host = excluded.host, target = excluded.target, version = excluded.version, state = excluded.state, last_seen = excluded.last_seen,
                status = excluded.status, linked_machine = excluded.linked_machine",
            params![s.id, s.seen_by, s.alias, s.core_id, s.host, s.target, s.version, s.state, s.last_seen as i64, s.status, s.linked_machine],
        )?;
        Ok(())
    }

    fn delete_sighting(&mut self, id: &str) -> Result<()> {
        self.0.execute("DELETE FROM machine_sightings WHERE id = ?1", params![id])?;
        Ok(())
    }

    fn host_key(&mut self, id: &str) -> Result<Option<String>> {
        Ok(self.0.query_row("SELECT host_key_fpr FROM machines WHERE id = ?1", params![id], |r| r.get(0)).optional()?.flatten())
    }

    fn set_host_key(&mut self, id: &str, fingerprint: &str, keep: bool) -> Result<()> {
        self.0.execute("UPDATE machines SET host_key_fpr = ?2 WHERE id = ?1 AND (NOT ?3 OR host_key_fpr IS NULL)", params![id, fingerprint, keep])?;
        Ok(())
    }

    fn device_revoked(&mut self, device: &str) -> Result<Option<bool>> {
        crate::store::devices::is_revoked(self.0, device)
    }

    fn audit(&mut self, event: &str, detail: &str, actor: &str, machine: &str, ip: &str) -> Result<()> {
        db::audit(self.0, &Audit { event, detail, actor, machine_id: Some(machine), ip })
    }
}

/// The rules, for either database. What a client gets for a refusal is in `crate::machines`.
pub mod rules {
    use super::*;
    use crate::machines::{HubCoreFacts, MergePlan, PatchError, RebindError, RegistryError, SshLine, SshUpsert, changed_core, line_state, role_str, state_str};
    use optermix_protocol::ids::{self, IdKind};
    use optermix_protocol::wire_sync::{MachineState, Role};
    use optermix_protocol::{limits, sanitize};

    type Reg<'a> = &'a mut dyn Registry;

    /// A row that waits for its owner, or never comes back: a line or a link does not change its state.
    fn held(state: &str) -> bool {
        matches!(state, "identity_conflict" | "pending_review" | "revoked")
    }

    fn first(t: Reg<'_>, by: By<'_>) -> Result<Option<MachineRow>> {
        Ok(t.find(by)?.into_iter().next())
    }

    fn save_next(t: Reg<'_>, mut m: MachineRow) -> Result<MachineRow> {
        m.rev += 1;
        t.save(&m)?;
        Ok(m)
    }

    /// The machine `core_id` is bound to (live or forgotten), and whether that core is retired there.
    fn bound(t: Reg<'_>, core_id: &str) -> Result<Option<(MachineRow, bool)>> {
        let Some((id, retired)) = t.core(core_id)? else { return Ok(None) };
        Ok(t.get(&id)?.map(|m| (m, retired)))
    }

    /// The live machine that has `core_id` now, else the live machine whose history names it.
    pub fn holder_of_core(t: Reg<'_>, core_id: &str) -> Result<Option<String>> {
        if let Some(m) = first(t, By::Core(core_id))? {
            return Ok(Some(m.id));
        }
        Ok(bound(t, core_id)?.filter(|(m, _)| m.deleted.is_none()).map(|(m, _)| m.id))
    }

    fn new_row(id: &str, name: &str, role: &str, route: &str, now: u64) -> MachineRow {
        MachineRow {
            id: id.into(), display_name: name.into(), role: role.into(), route: route.into(), owner_device: None, hub_alias: None, core_id: None, core_name: None, core_version: None, os: None, arch: None, hostname: None,
            app_version: None, capabilities: "{}".into(), roots: "[]".into(), state: "offline".into(), state_since: Some(now), why: None, reviewed: false, last_seen: None, rev: 1, deleted: None, identity_note: None,
        }
    }

    /// The row of the Hub's own core, made or brought up to date and online: its id and whether its view changed. `None`: another
    /// machine has this core; it is left alone.
    pub fn ensure_hub_container(t: Reg<'_>, f: &HubCoreFacts, hub_name: &str, now: u64) -> Result<Option<(String, bool)>> {
        anyhow::ensure!(ids::is_core_id(&f.core_id), "the Hub core reported no valid core id");
        let mine = match bound(t, &f.core_id)? {
            Some((m, _)) if m.deleted.is_none() && m.route == "hub-core" => Some(m),
            Some((m, _)) if m.deleted.is_none() => {
                tracing::warn!("the Hub core's id belongs to machine {} (route {}): no Hub container row", m.id, m.route);
                return Ok(None);
            }
            _ => first(t, By::HubCore)?,
        };
        let facts = |m: MachineRow| MachineRow { core_id: Some(f.core_id.clone()), core_name: Some(f.core_name.clone()), core_version: Some(f.core_version.clone()), hostname: Some(f.hostname.clone()), last_seen: Some(now), ..m };
        let (id, changed) = match mine {
            Some(m) => {
                if m.core_id.as_deref() != Some(f.core_id.as_str()) {
                    if first(t, By::Core(&f.core_id))?.is_some() {
                        tracing::warn!("the Hub core's new id belongs to another machine: the Hub container row keeps its old core id");
                        return Ok(None);
                    }
                    if let Some(old) = &m.core_id {
                        t.retire_core(old, now)?;
                    }
                    tracing::warn!("the Hub container core id changed; machine {} now follows the new id", m.id);
                }
                let after = facts(m.clone());
                let same = m.state == "online" && MachineRow { last_seen: m.last_seen, ..after.clone() } == m;
                if same {
                    t.save(&after)?;
                } else {
                    let since = if m.state == "online" { m.state_since } else { Some(now) };
                    save_next(t, MachineRow { state: "online".into(), state_since: since, why: None, ..after })?;
                }
                (m.id, !same)
            }
            None => {
                let id = ids::new_id(IdKind::Machine);
                let name = sanitize::display(hub_name, limits::DEVICE_NAME_MAX_CHARS);
                let name = if name.trim().is_empty() { "Hub" } else { name.trim() };
                let m = facts(new_row(&id, name, "hub-container", "hub-core", now));
                t.insert(&MachineRow { os: Some("linux".into()), arch: Some(std::env::consts::ARCH.into()), state: "online".into(), reviewed: true, ..m }, now)?;
                t.audit("machine_added", &format!("{id} hub-container"), "system", &id, "")?;
                (id, true)
            }
        };
        t.bind_core(&f.core_id, &id, now)?;
        Ok(Some((id, changed)))
    }

    /// Creates or updates the Hub-SSH row of one line of the Hub core. `hold`: a row this line makes waits for the owner's
    /// review whatever its core.
    pub fn upsert_line(t: Reg<'_>, line: &SshLine, now: u64, hold: bool) -> Result<SshUpsert> {
        let state = line_state(&line.state);
        let conflict = |t: Reg<'_>, m: MachineRow, why: Option<String>, core: &str| -> Result<bool> {
            let note = format!("core_id_changed:{core}");
            if m.state == "identity_conflict" && m.identity_note.as_deref() == Some(note.as_str()) {
                return Ok(false);
            }
            let id = m.id.clone();
            save_next(t, MachineRow { state: "identity_conflict".into(), state_since: Some(now), why, identity_note: Some(note), ..m })?;
            t.audit("machine_identity_conflict", &id, "system", &id, "")?;
            Ok(true)
        };
        let (id, changed) = match bound(t, &line.core_id)? {
            Some((m, _)) if m.deleted.is_none() && m.route != "hub-ssh" => return Ok(SshUpsert::OtherRoute(m.id)),
            Some((m, false)) if m.deleted.is_none() => {
                let id = m.id.clone();
                // herdr-core refuses a line whose core changed itself: the list keeps the old id, `unreachable`, and says which
                // core answers now. The same hold as an alias that answers with another id.
                match line.why.as_deref().and_then(changed_core).filter(|c| *c != line.core_id) {
                    Some(core) if matches!(m.state.as_str(), "pending_review" | "revoked") => {
                        let note = Some(format!("core_id_changed:{core}"));
                        let changed = m.identity_note != note;
                        if changed {
                            save_next(t, MachineRow { identity_note: note, ..m })?;
                        }
                        (id, changed)
                    }
                    Some(core) => (id, conflict(t, m, line.why.clone(), &core)?),
                    None => {
                        // Its own core answers again: a hold left by another core ends.
                        let m = if m.state == "identity_conflict" && state == MachineState::Online { save_next(t, MachineRow { state: "offline".into(), identity_note: None, why: None, ..m })? } else { m };
                        (id, update_line(t, m, line, state, now)?)
                    }
                }
            }
            before => {
                // Not bound to a live row (new, retired or forgotten). A core retired at a live machine is that machine's
                // history: it is never taken from there without the owner's review.
                let history_of = before.as_ref().filter(|(b, retired)| *retired && b.deleted.is_none()).map(|(b, _)| b.id.clone());
                match first(t, By::Alias(&line.alias))? {
                    // The alias answers with a different core now: never bound again silently.
                    Some(m) if m.core_id.as_deref() != Some(line.core_id.as_str()) => (m.id.clone(), conflict(t, m, Some("core_id_changed".into()), &line.core_id)?),
                    // The same alias and core, its binding retired: bound again when that is this row's own history, or once
                    // the owner accepted the row.
                    Some(m) => {
                        let (id, reviewed) = (m.id.clone(), m.reviewed);
                        let changed = update_line(t, m, line, state, now)?;
                        if history_of.as_deref().is_none_or(|h| h == id) || reviewed {
                            t.bind_core(&line.core_id, &id, now)?;
                            (id, true)
                        } else {
                            (id, changed)
                        }
                    }
                    None => {
                        let review = if before.as_ref().is_some_and(|(b, _)| b.deleted.is_some()) {
                            Some(" pending_review".to_owned())
                        } else if let Some(h) = &history_of {
                            Some(format!(" pending_review (a core in the history of {h})"))
                        } else if hold {
                            Some(" pending_review (an alias the Hub could not remove)".to_owned())
                        } else {
                            None
                        };
                        let id = ids::new_id(IdKind::Machine);
                        let row = MachineRow {
                            hub_alias: Some(line.alias.clone()),
                            core_id: Some(line.core_id.clone()),
                            core_name: Some(line.host.clone()),
                            core_version: Some(line.version.clone()),
                            hostname: Some(line.host.clone()),
                            state: if review.is_some() { "pending_review" } else { state_str(state) }.into(),
                            why: line.why.clone(),
                            reviewed: review.is_none(),
                            last_seen: (state == MachineState::Online).then_some(now),
                            ..new_row(&id, &line.alias, "ssh-server", "hub-ssh", now)
                        };
                        t.insert(&row, now)?;
                        // Another machine's history keeps its binding until the owner accepts this row.
                        if history_of.is_none() {
                            t.bind_core(&line.core_id, &id, now)?;
                        }
                        t.audit("machine_added", &format!("{id} hub-ssh{}", review.unwrap_or_default()), "system", &id, "")?;
                        (id, true)
                    }
                }
            }
        };
        // A row the owner has not accepted, or whose alias answers with another core, is held.
        Ok(match t.get(&id)? {
            Some(m) if m.core_id.as_deref() != Some(line.core_id.as_str()) || held(&m.state) || !m.reviewed => SshUpsert::Held(id, changed),
            _ => SshUpsert::Row(id, changed),
        })
    }

    fn update_line(t: Reg<'_>, m: MachineRow, line: &SshLine, state: MachineState, now: u64) -> Result<bool> {
        // A held row keeps its hold until the owner acts.
        let state = if held(&m.state) { m.state.clone() } else { state_str(state).to_owned() };
        let seen = if state == "online" { Some(now) } else { m.last_seen };
        let since = if m.state == state { m.state_since } else { Some(now) };
        let after = MachineRow {
            hub_alias: Some(line.alias.clone()),
            hostname: Some(line.host.clone()),
            core_name: Some(line.host.clone()),
            core_version: Some(line.version.clone()),
            why: line.why.clone(),
            state,
            state_since: since,
            last_seen: seen,
            ..m.clone()
        };
        if (MachineRow { last_seen: m.last_seen, ..after.clone() }) == m {
            if after != m {
                t.save(&after)?;
            }
            return Ok(false);
        }
        save_next(t, after)?;
        Ok(true)
    }

    /// Sets a machine's state and why; `true` when it changed. A held row keeps its state.
    pub fn set_state(t: Reg<'_>, id: &str, state: MachineState, why: Option<&str>, now: u64) -> Result<bool> {
        let Some(m) = t.get(id)? else { return Ok(false) };
        let s = state_str(state);
        if held(&m.state) || (m.state == s && m.why.as_deref() == why) {
            return Ok(false);
        }
        let seen = if s == "online" { Some(now) } else { m.last_seen };
        save_next(t, MachineRow { state: s.into(), why: why.map(str::to_owned), state_since: Some(now), last_seen: seen, ..m })?;
        Ok(true)
    }

    /// At start no desktop has a link yet: those the last process left online are offline. How many changed.
    pub fn connectors_offline_at_start(t: Reg<'_>, now: u64) -> Result<usize> {
        let online: Vec<MachineRow> = t.find(By::Live)?.into_iter().filter(|m| m.route == "connector" && m.state == "online").collect();
        for m in &online {
            save_next(t, MachineRow { state: "offline".into(), why: Some("the Hub restarted".into()), state_since: Some(now), ..m.clone() })?;
        }
        Ok(online.len())
    }

    /// A desktop reported a core the Hub does not know: held until the owner decides. `true` when it changed.
    pub fn hold_identity(t: Reg<'_>, id: &str, note: &str, now: u64) -> Result<bool> {
        let Some(m) = t.get(id)?.filter(|m| m.deleted.is_none() && m.state != "revoked") else { return Ok(false) };
        if m.identity_note.as_deref() == Some(note) && held(&m.state) {
            return Ok(false);
        }
        let m = MachineRow { identity_note: Some(note.to_owned()), ..m };
        save_next(t, if m.state == "pending_review" { m } else { MachineRow { state: "identity_conflict".into(), state_since: Some(now), why: Some("the core reported a new core id".into()), ..m } })?;
        Ok(true)
    }

    /// The machine's own core is back on its link: the hold ends. `true` when it changed.
    pub fn clear_identity_hold(t: Reg<'_>, id: &str, now: u64) -> Result<bool> {
        let Some(m) = t.get(id)?.filter(|m| m.route == "connector" && m.state == "identity_conflict") else { return Ok(false) };
        save_next(t, MachineRow { state: "offline".into(), identity_note: None, why: None, state_since: Some(now), ..m })?;
        Ok(true)
    }

    /// Never routed again: its row is revoked, or its device is.
    pub fn is_revoked(t: Reg<'_>, m: &MachineRow) -> Result<bool> {
        if m.state == "revoked" {
            return Ok(true);
        }
        let Some(owner) = &m.owner_device else { return Ok(false) };
        Ok(t.device_revoked(owner)? == Some(true))
    }

    /// Whether the machine's device is still paired: it brings the machine back when it connects.
    pub fn device_paired(t: Reg<'_>, m: &MachineRow) -> Result<bool> {
        let Some(dev) = &m.owner_device else { return Ok(false) };
        Ok(t.device_revoked(dev)? == Some(false))
    }

    /// What a desktop's hello says about its machine. Its core's name and version only when the core is the machine's.
    #[derive(Clone, Debug)]
    pub struct Hello {
        pub core: Option<(String, String)>,
        pub os: String,
        pub arch: String,
        pub hostname: String,
        pub app_version: String,
        pub capabilities: String,
        pub roots: String,
    }

    pub fn hello(t: Reg<'_>, id: &str, h: Hello, now: u64) -> Result<()> {
        let Some(m) = t.get(id)? else { return Ok(()) };
        let (core_name, core_version) = h.core.map_or((m.core_name.clone(), m.core_version.clone()), |(n, v)| (Some(n), Some(v)));
        let m = MachineRow { core_name, core_version, os: Some(h.os), arch: Some(h.arch), hostname: Some(h.hostname), app_version: Some(h.app_version), capabilities: h.capabilities, roots: h.roots, last_seen: Some(now), ..m };
        save_next(t, m).map(|_| ())
    }

    /// What its owner allows on the machine now.
    pub fn set_policy(t: Reg<'_>, id: &str, capabilities: &str, roots: &str) -> Result<()> {
        let Some(m) = t.get(id)? else { return Ok(()) };
        save_next(t, MachineRow { capabilities: capabilities.to_owned(), roots: roots.to_owned(), ..m }).map(|_| ())
    }

    /// Keeps a layout for when the machine is offline; never for a forgotten one.
    pub fn keep_layout(t: Reg<'_>, id: &str, l: &Layout) -> Result<bool> {
        if t.get(id)?.is_none_or(|m| m.deleted.is_some()) {
            return Ok(false);
        }
        t.put_layout(id, l)?;
        Ok(true)
    }

    /// Whether a rebind may run. Changes nothing.
    pub fn rebind_check(t: Reg<'_>, id: &str, core_id: &str) -> Result<MachineRow, RebindError> {
        let m = match t.get(id)? {
            None => return Err(RebindError::NotFound),
            Some(m) if m.deleted.is_some() => return Err(RebindError::Gone),
            Some(m) => m,
        };
        if !ids::is_core_id(core_id) {
            return Err(RebindError::NotHeld);
        }
        if is_revoked(t, &m)? {
            return Err(RebindError::Revoked);
        }
        if m.identity_note.as_deref() != Some(&format!("core_id_changed:{core_id}")) {
            return Err(RebindError::NotHeld);
        }
        match holder_of_core(t, core_id)?.filter(|o| *o != m.id) {
            Some(other) => Err(RebindError::Conflict(other)),
            None => Ok(m),
        }
    }

    /// The owner says that a held machine's new core is the same machine.
    pub fn rebind(t: Reg<'_>, id: &str, core_id: &str, ip: &str, now: u64) -> Result<MachineRow, RebindError> {
        let m = rebind_check(t, id, core_id)?;
        if let Some(old) = &m.core_id {
            t.retire_core(old, now)?;
        }
        t.bind_core(core_id, &m.id, now)?;
        let detail = format!("{} -> {core_id}", m.core_id.as_deref().unwrap_or("-"));
        let m = save_next(t, MachineRow { core_id: Some(core_id.to_owned()), identity_note: None, why: None, state: "offline".into(), state_since: Some(now), ..m })?;
        t.audit("machine_rebound", &detail, "owner", id, ip)?;
        Ok(m)
    }

    /// The owner accepts a machine. `None`: no such machine.
    pub fn review(t: Reg<'_>, id: &str, ip: &str, now: u64) -> Result<Option<MachineRow>> {
        let Some(m) = t.get(id)?.filter(|m| m.deleted.is_none()) else { return Ok(None) };
        let m = if m.state == "pending_review" { MachineRow { state: "offline".into(), state_since: Some(now), ..m } } else { m };
        let m = save_next(t, MachineRow { reviewed: true, ..m })?;
        t.audit("machine_reviewed", "", "owner", id, ip)?;
        Ok(Some(m))
    }

    fn live(t: Reg<'_>, id: &str) -> Result<MachineRow, RegistryError> {
        match t.get(id)? {
            None => Err(RegistryError::NotFound),
            Some(m) if m.deleted.is_some() => Err(RegistryError::Gone),
            Some(m) => Ok(m),
        }
    }

    fn tombstone(t: Reg<'_>, m: &MachineRow, now: u64) -> Result<()> {
        save_next(t, MachineRow { deleted: Some(now), state: "offline".into(), state_since: Some(now), why: None, identity_note: None, ..m.clone() })?;
        t.drop_layout(&m.id)?;
        t.drop_sightings(&m.id)
    }

    /// Forgets a machine; its core history stays, so that core comes back only for review. Returns the row as it was.
    pub fn forget(t: Reg<'_>, id: &str, ip: &str, now: u64) -> Result<MachineRow, RegistryError> {
        let m = live(t, id)?;
        if m.route == "hub-core" {
            return Err(RegistryError::Refused("not_allowed", "The Hub's own core is never forgotten".into()));
        }
        tombstone(t, &m, now)?;
        t.relink_sightings(id, None)?;
        t.audit("machine_forgotten", format!("{} {}", m.route, m.hub_alias.as_deref().unwrap_or("")).trim(), "owner", id, ip)?;
        Ok(m)
    }

    /// A paired device whose machine was forgotten connects again: the machine comes back for review. `None`: it has none.
    pub fn revive_for_device(t: Reg<'_>, device_id: &str, now: u64) -> Result<Option<String>> {
        if first(t, By::Device(device_id))?.is_some() {
            return Ok(None);
        }
        let Some(m) = first(t, By::ForgottenDevice(device_id))? else { return Ok(None) };
        // Its core, unless another live machine has it now.
        let core = match &m.core_id {
            Some(c) if holder_of_core(t, c)?.is_none_or(|o| o == m.id) => Some(c.clone()),
            _ => None,
        };
        let id = m.id.clone();
        save_next(t, MachineRow { deleted: None, reviewed: false, state: "pending_review".into(), state_since: Some(now), why: Some("it connected again after it was forgotten".into()), identity_note: None, core_id: core.clone(), ..m })?;
        if let Some(c) = &core {
            t.bind_core(c, &id, now)?;
        }
        t.audit("machine_added", &format!("{id} connector pending_review (forgotten, connected again)"), &format!("device:{device_id}"), &id, "")?;
        Ok(Some(id))
    }

    /// What a merge of the stale record `id` into the live one does, and whether it may. Changes nothing.
    pub fn merge_plan(t: Reg<'_>, id: &str, into: &str, live_link: bool) -> Result<MergePlan, RegistryError> {
        let source = live(t, id)?;
        let target = live(t, into)?;
        let refused = if source.id == target.id {
            Some(("invalid", "A machine cannot be merged into itself".to_owned()))
        } else if source.route == "hub-core" {
            Some(("not_allowed", "The Hub's own core is never merged into another machine".to_owned()))
        } else if live_link || (source.route == "hub-ssh" && matches!(source.state.as_str(), "online" | "connecting")) {
            Some(("source_online", "This record is reachable now: merge the stale record into the live one instead".to_owned()))
        } else if source.route == "connector" && device_paired(t, &source)? {
            Some(("device_active", "Its desktop is still paired and would bring this record back for review: revoke its device first".to_owned()))
        } else {
            None
        };
        let mut cores = t.cores_of(&source.id)?;
        if let Some(c) = source.core_id.clone().filter(|c| !cores.contains(c)) {
            cores.push(c);
        }
        let (sightings_dropped, sightings_relinked) = t.count_sightings(&source.id)?;
        let alias = if source.route == "hub-ssh" { source.hub_alias.clone() } else { None };
        Ok(MergePlan { source, into: target, refused, cores, alias, sightings_dropped, sightings_relinked })
    }

    /// Applies [`merge_plan`] to a stale record that is still at `base_rev`. The live record keeps everything of its own.
    pub fn merge(t: Reg<'_>, id: &str, into: &str, base_rev: u64, live_link: bool, ip: &str, now: u64) -> Result<(MergePlan, MachineRow), RegistryError> {
        let plan = merge_plan(t, id, into, live_link)?;
        if let Some((code, msg)) = &plan.refused {
            return Err(RegistryError::Refused(code, msg.clone()));
        }
        if plan.source.rev != base_rev {
            return Err(RegistryError::RevMismatch(Box::new(plan.source.view())));
        }
        tombstone(t, &plan.source, now)?;
        for c in &plan.cores {
            t.move_core(c, &plan.into.id, now)?;
        }
        t.relink_sightings(&plan.source.id, Some(&plan.into.id))?;
        let after = save_next(t, plan.into.clone())?;
        t.audit("machine_merged", &format!("{} into {}", plan.source.id, plan.into.id), "owner", &plan.into.id, ip)?;
        Ok((plan, after))
    }

    /// Removes machines forgotten long ago, but not one whose device is still paired. How many went.
    pub fn prune_tombstones(t: Reg<'_>, now: u64) -> Result<usize> {
        let mut n = 0;
        for m in t.find(By::ForgottenBefore(now.saturating_sub(limits::TOMBSTONE_MS)))? {
            if !device_paired(t, &m)? {
                t.delete(&m.id)?;
                n += 1;
            }
        }
        Ok(n)
    }

    /// The owner's change of a machine's name or role, on the row they saw.
    pub fn patch(t: Reg<'_>, id: &str, name: Option<&str>, role: Option<Role>, base_rev: u64, ip: &str) -> Result<MachineRow, PatchError> {
        let m = t.get(id).map_err(PatchError::Internal)?.ok_or(PatchError::NotFound)?;
        if m.deleted.is_some() {
            return Err(PatchError::Gone);
        }
        if role.is_some_and(|r| (r == Role::HubContainer) != (m.route == "hub-core")) {
            return Err(PatchError::Invalid("only the Hub's own core is the hub-container, and it stays one".into()));
        }
        if m.rev != base_rev {
            return Err(PatchError::RevMismatch(Box::new(m.view())));
        }
        let after = MachineRow { display_name: name.unwrap_or(&m.display_name).to_owned(), role: role.map(role_str).map_or_else(|| m.role.clone(), str::to_owned), ..m.clone() };
        if after == m {
            return Ok(m);
        }
        let m = save_next(t, after).map_err(PatchError::Internal)?;
        t.audit("machine_updated", id, "owner", id, ip).map_err(PatchError::Internal)?;
        Ok(m)
    }
}

/// The steps on PostgreSQL. A machine there also has a link (how it is reached), its owner's grant and, when it is reached
/// through SSH, a connection row; they follow the machine's row here, so the rules need not know of them.
#[allow(dead_code)] // until the cutover (S4c)
pub mod pg {
    use super::*;
    use crate::store::audit::pg::{Event, write};
    use crate::store::pg::PgTx;
    use crate::to_postgres::uuid_of;
    use anyhow::Context;
    use optermix_protocol::ids::IdKind;
    use serde_json::json;
    use sqlx::postgres::PgRow;
    use sqlx::{AssertSqlSafe, Row as _};

    const SELECT: &str = "SELECT optermix.uuid_to_wire(m.id, 'mc_', m.legacy_id), m.display_name, m.role, m.route, (SELECT optermix.uuid_to_wire(d.id, 'dv_', d.legacy_id) FROM identity.devices d WHERE d.id = m.owner_device_id),
        (SELECT s.hub_alias FROM infrastructure.ssh_connections s WHERE s.machine_id = m.id LIMIT 1), m.core_id, m.core_name, m.core_version, m.os, m.arch, m.hostname, m.app_version, m.capabilities::text, m.roots::text, m.state,
        (extract(epoch FROM m.state_since) * 1000)::bigint, m.why, m.reviewed, (extract(epoch FROM m.last_seen_at) * 1000)::bigint, m.rev, (extract(epoch FROM m.deleted_at) * 1000)::bigint, m.identity_note
        FROM infrastructure.machines m WHERE";

    fn from_row(r: &PgRow) -> Result<MachineRow> {
        let o = |i: usize| r.try_get::<Option<i64>, _>(i).map(|v| v.map(|v| v.max(0) as u64));
        Ok(MachineRow {
            id: r.try_get(0)?,
            display_name: r.try_get(1)?,
            role: r.try_get(2)?,
            route: r.try_get(3)?,
            owner_device: r.try_get(4)?,
            hub_alias: r.try_get(5)?,
            core_id: r.try_get(6)?,
            core_name: r.try_get(7)?,
            core_version: r.try_get(8)?,
            os: r.try_get(9)?,
            arch: r.try_get(10)?,
            hostname: r.try_get(11)?,
            app_version: r.try_get(12)?,
            capabilities: r.try_get(13)?,
            roots: r.try_get(14)?,
            state: r.try_get(15)?,
            state_since: o(16)?,
            why: r.try_get(17)?,
            reviewed: r.try_get(18)?,
            last_seen: o(19)?,
            rev: r.try_get::<i64, _>(20)?.max(0) as u64,
            deleted: o(21)?,
            identity_note: r.try_get(22)?,
        })
    }

    const SIGHTING: &str = "SELECT optermix.uuid_to_wire(g.id, 'sg_', g.legacy_id), (SELECT optermix.uuid_to_wire(m.id, 'mc_', m.legacy_id) FROM infrastructure.machines m WHERE m.id = g.seen_by), g.alias, g.core_id,
        coalesce(g.host, ''), coalesce(g.target, ''), coalesce(g.version, ''), coalesce(g.state, ''), (extract(epoch FROM g.last_seen_at) * 1000)::bigint, g.status,
        (SELECT optermix.uuid_to_wire(m.id, 'mc_', m.legacy_id) FROM infrastructure.machines m WHERE m.id = g.linked_machine_id) FROM infrastructure.machine_sightings g WHERE";

    fn sighting_row(r: &PgRow) -> Result<SightingRow> {
        Ok(SightingRow {
            id: r.try_get(0)?,
            seen_by: r.try_get(1)?,
            alias: r.try_get(2)?,
            core_id: r.try_get(3)?,
            host: r.try_get(4)?,
            target: r.try_get(5)?,
            version: r.try_get(6)?,
            state: r.try_get(7)?,
            last_seen: r.try_get::<i64, _>(8)?.max(0) as u64,
            status: r.try_get(9)?,
            linked_machine: r.try_get(10)?,
        })
    }

    /// An id with more than 128 bits keeps its text.
    pub fn legacy(id: &str) -> Option<String> {
        id.as_bytes().get(3).is_some_and(|b| *b > b'7').then(|| id.to_owned())
    }

    fn mc(id: &str) -> Result<String> {
        uuid_of(IdKind::Machine, id).context("not a machine id")
    }

    /// Everything that hangs on a machine's row follows it: the alias, the present link, and for one that is `new` (made or come back) the
    /// owner's grant. A grant that was taken away from a machine in use stays away.
    fn follow(t: &mut PgTx<'_>, u: &str, m: &MachineRow, new: bool) -> Result<()> {
        let device = m.owner_device.as_deref().and_then(|d| uuid_of(IdKind::Device, d));
        let (route, alias, gone) = (m.route.clone(), m.hub_alias.clone(), m.deleted.is_some());
        t.run(async |c| {
            if let Some(alias) = &alias {
                let n = sqlx::query("UPDATE infrastructure.ssh_connections SET hub_alias = $2, rev = rev + 1 WHERE machine_id = $1::uuid AND hub_alias IS DISTINCT FROM $2").bind(u).bind(alias).execute(&mut *c).await?.rows_affected();
                if n == 0 {
                    sqlx::query("INSERT INTO infrastructure.ssh_connections (id, organization_id, machine_id, mode, hub_alias) SELECT uuidv7(), optermix.setting_org(), $1::uuid, 'A', $2 WHERE NOT EXISTS (SELECT 1 FROM infrastructure.ssh_connections WHERE machine_id = $1::uuid)")
                        .bind(u)
                        .bind(alias)
                        .execute(&mut *c)
                        .await?;
                }
            }
            let device = if route == "connector" { device } else { None };
            sqlx::query("UPDATE infrastructure.machine_links SET revoked_at = clock_timestamp() WHERE machine_id = $1::uuid AND revoked_at IS NULL AND ($2 OR link_kind <> $3 OR device_id IS DISTINCT FROM $4::uuid)")
                .bind(u)
                .bind(gone)
                .bind(&route)
                .bind(&device)
                .execute(&mut *c)
                .await?;
            if gone {
                sqlx::query("UPDATE infrastructure.machine_grants SET revoked_at = clock_timestamp() WHERE machine_id = $1::uuid AND revoked_at IS NULL").bind(u).execute(&mut *c).await?;
                // One that comes back must not be open again to the people of its old groups.
                sqlx::query("DELETE FROM infrastructure.machine_group_members WHERE machine_id = $1::uuid").bind(u).execute(&mut *c).await?;
                return Ok(());
            }
            if route != "none" {
                sqlx::query("INSERT INTO infrastructure.machine_links (id, organization_id, machine_id, link_kind, device_id, created_at) SELECT uuidv7(), optermix.setting_org(), $1::uuid, $2, $3::uuid, clock_timestamp()
                              WHERE NOT EXISTS (SELECT 1 FROM infrastructure.machine_links WHERE machine_id = $1::uuid AND revoked_at IS NULL)")
                    .bind(u)
                    .bind(&route)
                    .bind(&device)
                    .execute(&mut *c)
                    .await?;
            }
            if new { crate::store::pairing::pg::grant_owner(c, u, "registry").await } else { Ok(()) }
        })
    }

    impl Registry for PgTx<'_> {
        fn get(&mut self, id: &str) -> Result<Option<MachineRow>> {
            let Some(u) = uuid_of(IdKind::Machine, id) else { return Ok(None) };
            self.run(async |c| sqlx::query(AssertSqlSafe(format!("{SELECT} m.id = $1::uuid FOR UPDATE OF m"))).bind(u).fetch_optional(c).await?.as_ref().map(from_row).transpose())
        }

        fn find(&mut self, by: By<'_>) -> Result<Vec<MachineRow>> {
            let dv = |d: &str| uuid_of(IdKind::Device, d).unwrap_or_else(|| "00000000-0000-0000-0000-000000000000".into());
            let (sql, arg) = match by {
                By::Live => ("$1::text IS NULL AND m.deleted_at IS NULL ORDER BY m.created_at, m.id", None),
                By::Core(c) => ("m.core_id = $1 AND m.deleted_at IS NULL", Some(c.to_owned())),
                By::Alias(a) => ("m.route = 'hub-ssh' AND m.deleted_at IS NULL AND EXISTS (SELECT 1 FROM infrastructure.ssh_connections s WHERE s.machine_id = m.id AND s.hub_alias = $1) ORDER BY m.created_at, m.id", Some(a.to_owned())),
                By::HubCore => ("$1::text IS NULL AND m.route = 'hub-core' AND m.deleted_at IS NULL ORDER BY m.created_at, m.id", None),
                By::Device(d) => ("m.owner_device_id = $1::uuid AND m.deleted_at IS NULL ORDER BY m.created_at, m.id", Some(dv(d))),
                By::ForgottenDevice(d) => ("m.owner_device_id = $1::uuid AND m.deleted_at IS NOT NULL ORDER BY m.deleted_at DESC", Some(dv(d))),
                By::ForgottenBefore(t) => ("m.deleted_at < to_timestamp($1::bigint / 1000.0) ORDER BY m.created_at, m.id", Some(t.to_string())),
            };
            self.run(async |c| sqlx::query(AssertSqlSafe(format!("{SELECT} {sql} FOR UPDATE OF m"))).bind(arg).fetch_all(c).await?.iter().map(from_row).collect())
        }

        fn insert(&mut self, m: &MachineRow, created: u64) -> Result<()> {
            let u = mc(&m.id)?;
            let legacy = legacy(&m.id);
            self.run(async |c| {
                sqlx::query(
                    "INSERT INTO infrastructure.machines (id, legacy_id, organization_id, owner_user_id, display_name, role, route, created_at)
                     VALUES ($1::uuid, $2, optermix.setting_org(), CASE WHEN $5 = 'connector' THEN optermix.setting_user() END, $3, $4, $5, to_timestamp($6 / 1000.0))",
                )
                .bind(&u)
                .bind(&legacy)
                .bind(&m.display_name)
                .bind(&m.role)
                .bind(&m.route)
                .bind(created as i64)
                .execute(c)
                .await?;
                Ok(())
            })?;
            self.save(m)?;
            if m.deleted.is_some() { Ok(()) } else { follow(self, &u, m, true) }
        }

        fn save(&mut self, m: &MachineRow) -> Result<()> {
            let u = mc(&m.id)?;
            let o = |v: Option<u64>| v.map(|v| v as i64);
            let device = m.owner_device.as_deref().map(|d| uuid_of(IdKind::Device, d).context("not a device id")).transpose()?;
            let n = self.run(async |c| {
                Ok(sqlx::query(
                    "UPDATE infrastructure.machines SET display_name = $2, role = $3, route = $4, owner_device_id = $5::uuid, core_id = $6, core_name = $7, core_version = $8, os = $9, arch = $10, hostname = $11, app_version = $12,
                            capabilities = $13::jsonb, roots = $14::jsonb, state = $15, state_since = to_timestamp($16 / 1000.0), why = $17, reviewed = $18, last_seen_at = to_timestamp($19 / 1000.0), rev = $20,
                            deleted_at = to_timestamp($21 / 1000.0), identity_note = $22 WHERE id = $1::uuid RETURNING old.deleted_at IS NOT NULL",
                )
                .bind(&u)
                .bind(&m.display_name)
                .bind(&m.role)
                .bind(&m.route)
                .bind(&device)
                .bind(&m.core_id)
                .bind(&m.core_name)
                .bind(&m.core_version)
                .bind(&m.os)
                .bind(&m.arch)
                .bind(&m.hostname)
                .bind(&m.app_version)
                .bind(&m.capabilities)
                .bind(&m.roots)
                .bind(&m.state)
                .bind(o(m.state_since))
                .bind(&m.why)
                .bind(m.reviewed)
                .bind(o(m.last_seen))
                .bind(m.rev as i64)
                .bind(o(m.deleted))
                .bind(&m.identity_note)
                .fetch_optional(c)
                .await?
                .map(|r| r.try_get::<bool, _>(0))
                .transpose()?)
            })?;
            let Some(was_forgotten) = n else { anyhow::bail!("machine {} was not stored", m.id) };
            follow(self, &u, m, was_forgotten && m.deleted.is_none())
        }

        fn delete(&mut self, id: &str) -> Result<()> {
            self.drop_sightings(id)?;
            self.relink_sightings(id, None)?;
            self.drop_layout(id)?;
            let u = mc(id)?;
            self.run(async |c| {
                sqlx::query("UPDATE identity.pairing_requests SET machine_id = NULL WHERE machine_id = $1::uuid").bind(&u).execute(&mut *c).await?;
                for sql in [
                    "DELETE FROM infrastructure.machine_cores WHERE machine_id = $1::uuid",
                    "DELETE FROM infrastructure.ssh_connections WHERE machine_id = $1::uuid",
                    "DELETE FROM infrastructure.machine_links WHERE machine_id = $1::uuid",
                    "DELETE FROM infrastructure.machine_grants WHERE machine_id = $1::uuid",
                    "DELETE FROM infrastructure.machine_group_members WHERE machine_id = $1::uuid",
                    "DELETE FROM infrastructure.machines WHERE id = $1::uuid",
                ] {
                    sqlx::query(sql).bind(&u).execute(&mut *c).await?;
                }
                Ok(())
            })
        }

        fn core(&mut self, core_id: &str) -> Result<Option<(String, bool)>> {
            self.run(async |c| {
                let r = sqlx::query("SELECT optermix.uuid_to_wire(m.id, 'mc_', m.legacy_id), k.retired_at IS NOT NULL FROM infrastructure.machine_cores k JOIN infrastructure.machines m ON m.id = k.machine_id WHERE k.core_id = $1").bind(core_id).fetch_optional(c).await?;
                r.map(|r| Ok((r.try_get(0)?, r.try_get(1)?))).transpose()
            })
        }

        fn cores_of(&mut self, id: &str) -> Result<Vec<String>> {
            let u = mc(id)?;
            self.run(async |c| sqlx::query("SELECT core_id FROM infrastructure.machine_cores WHERE machine_id = $1::uuid ORDER BY first_seen_at, core_id").bind(u).fetch_all(c).await?.iter().map(|r| Ok(r.try_get(0)?)).collect())
        }

        fn bind_core(&mut self, core_id: &str, id: &str, now: u64) -> Result<()> {
            let u = mc(id)?;
            self.run(async |c| {
                sqlx::query(
                    "INSERT INTO infrastructure.machine_cores (core_id, organization_id, machine_id, first_seen_at, last_seen_at) VALUES ($1, optermix.setting_org(), $2::uuid, to_timestamp($3 / 1000.0), to_timestamp($3 / 1000.0))
                     ON CONFLICT (core_id) DO UPDATE SET machine_id = excluded.machine_id, last_seen_at = excluded.last_seen_at, retired_at = NULL",
                )
                .bind(core_id)
                .bind(u)
                .bind(now as i64)
                .execute(c)
                .await?;
                Ok(())
            })
        }

        fn retire_core(&mut self, core_id: &str, now: u64) -> Result<()> {
            self.run(async |c| {
                sqlx::query("UPDATE infrastructure.machine_cores SET retired_at = to_timestamp($2 / 1000.0) WHERE core_id = $1 AND retired_at IS NULL").bind(core_id).bind(now as i64).execute(c).await?;
                Ok(())
            })
        }

        fn move_core(&mut self, core_id: &str, to: &str, now: u64) -> Result<()> {
            let u = mc(to)?;
            self.run(async |c| {
                sqlx::query(
                    "INSERT INTO infrastructure.machine_cores AS k (core_id, organization_id, machine_id, first_seen_at, last_seen_at, retired_at)
                     VALUES ($1, optermix.setting_org(), $2::uuid, to_timestamp($3 / 1000.0), to_timestamp($3 / 1000.0), to_timestamp($3 / 1000.0))
                     ON CONFLICT (core_id) DO UPDATE SET machine_id = excluded.machine_id, retired_at = coalesce(k.retired_at, excluded.retired_at)",
                )
                .bind(core_id)
                .bind(u)
                .bind(now as i64)
                .execute(c)
                .await?;
                Ok(())
            })
        }

        fn touch_core(&mut self, core_id: &str, id: &str, now: u64) -> Result<()> {
            let u = mc(id)?;
            self.run(async |c| {
                sqlx::query("UPDATE infrastructure.machine_cores SET last_seen_at = to_timestamp($3 / 1000.0) WHERE core_id = $1 AND machine_id = $2::uuid").bind(core_id).bind(u).bind(now as i64).execute(c).await?;
                Ok(())
            })
        }

        fn layout(&mut self, id: &str) -> Result<Option<Layout>> {
            let Some(u) = uuid_of(IdKind::Machine, id) else { return Ok(None) };
            self.run(async |c| {
                let r = sqlx::query("SELECT core_id, version, value::text, sha256, (extract(epoch FROM fetched_at) * 1000)::bigint FROM infrastructure.space_layout_cache WHERE machine_id = $1::uuid").bind(u).fetch_optional(c).await?;
                r.map(|r| Ok(Layout { core_id: r.try_get(0)?, version: r.try_get::<i64, _>(1)?.max(0) as u64, value: r.try_get(2)?, sha256: r.try_get(3)?, fetched: r.try_get::<i64, _>(4)?.max(0) as u64 })).transpose()
            })
        }

        fn put_layout(&mut self, id: &str, l: &Layout) -> Result<()> {
            let u = mc(id)?;
            self.run(async |c| {
                sqlx::query(
                    "INSERT INTO infrastructure.space_layout_cache (machine_id, organization_id, core_id, version, value, sha256, fetched_at) VALUES ($1::uuid, optermix.setting_org(), $2, $3, $4::jsonb, $5, to_timestamp($6 / 1000.0))
                     ON CONFLICT (organization_id, machine_id) DO UPDATE SET core_id = excluded.core_id, version = excluded.version, value = excluded.value, sha256 = excluded.sha256, fetched_at = excluded.fetched_at",
                )
                .bind(u)
                .bind(&l.core_id)
                .bind(l.version as i64)
                .bind(&l.value)
                .bind(&l.sha256)
                .bind(l.fetched as i64)
                .execute(c)
                .await?;
                Ok(())
            })
        }

        fn drop_layout(&mut self, id: &str) -> Result<bool> {
            let Some(u) = uuid_of(IdKind::Machine, id) else { return Ok(false) };
            self.run(async |c| Ok(sqlx::query("DELETE FROM infrastructure.space_layout_cache WHERE machine_id = $1::uuid").bind(u).execute(c).await?.rows_affected() > 0))
        }

        fn count_sightings(&mut self, id: &str) -> Result<(u32, u32)> {
            let u = mc(id)?;
            self.run(async |c| {
                let r = sqlx::query("SELECT count(*) FILTER (WHERE seen_by = $1::uuid), count(*) FILTER (WHERE linked_machine_id = $1::uuid) FROM infrastructure.machine_sightings").bind(u).fetch_one(c).await?;
                Ok((r.try_get::<i64, _>(0)? as u32, r.try_get::<i64, _>(1)? as u32))
            })
        }

        fn drop_sightings(&mut self, seen_by: &str) -> Result<()> {
            let u = mc(seen_by)?;
            self.run(async |c| {
                sqlx::query("DELETE FROM infrastructure.machine_sightings WHERE seen_by = $1::uuid").bind(u).execute(c).await?;
                Ok(())
            })
        }

        fn relink_sightings(&mut self, from: &str, to: Option<&str>) -> Result<()> {
            let (from, to) = (mc(from)?, to.map(mc).transpose()?);
            self.run(async |c| {
                sqlx::query("UPDATE infrastructure.machine_sightings SET linked_machine_id = $2::uuid, status = CASE WHEN $2::uuid IS NULL THEN 'new' ELSE status END WHERE linked_machine_id = $1::uuid").bind(from).bind(to).execute(c).await?;
                Ok(())
            })
        }

        fn sighting(&mut self, id: &str) -> Result<Option<SightingRow>> {
            let Some(u) = uuid_of(IdKind::Sighting, id) else { return Ok(None) };
            self.run(async |c| sqlx::query(AssertSqlSafe(format!("{SIGHTING} g.id = $1::uuid"))).bind(u).fetch_optional(c).await?.as_ref().map(sighting_row).transpose())
        }

        fn sightings_of(&mut self, seen_by: &str) -> Result<Vec<SightingRow>> {
            let Some(u) = uuid_of(IdKind::Machine, seen_by) else { return Ok(Vec::new()) };
            self.run(async |c| sqlx::query(AssertSqlSafe(format!("{SIGHTING} g.seen_by = $1::uuid ORDER BY g.id"))).bind(u).fetch_all(c).await?.iter().map(sighting_row).collect())
        }

        fn put_sighting(&mut self, s: &SightingRow) -> Result<()> {
            let id = uuid_of(IdKind::Sighting, &s.id).context("not a sighting id")?;
            let (seen_by, linked) = (mc(&s.seen_by)?, s.linked_machine.as_deref().map(mc).transpose()?);
            self.run(async |c| {
                sqlx::query(
                    "INSERT INTO infrastructure.machine_sightings (id, legacy_id, organization_id, seen_by, alias, core_id, host, target, version, state, last_seen_at, status, linked_machine_id)
                     VALUES ($1::uuid, $2, optermix.setting_org(), $3::uuid, $4, $5, $6, $7, $8, $9, to_timestamp($10 / 1000.0), $11, $12::uuid)
                     ON CONFLICT (id) DO UPDATE SET core_id = excluded.core_id, host = excluded.host, target = excluded.target, version = excluded.version, state = excluded.state, last_seen_at = excluded.last_seen_at,
                        status = excluded.status, linked_machine_id = excluded.linked_machine_id",
                )
                .bind(id)
                .bind(legacy(&s.id))
                .bind(seen_by)
                .bind(&s.alias)
                .bind(&s.core_id)
                .bind(&s.host)
                .bind(&s.target)
                .bind(&s.version)
                .bind(&s.state)
                .bind(s.last_seen as i64)
                .bind(&s.status)
                .bind(linked)
                .execute(c)
                .await?;
                Ok(())
            })
        }

        fn delete_sighting(&mut self, id: &str) -> Result<()> {
            let u = uuid_of(IdKind::Sighting, id).context("not a sighting id")?;
            self.run(async |c| {
                sqlx::query("DELETE FROM infrastructure.machine_sightings WHERE id = $1::uuid").bind(u).execute(c).await?;
                Ok(())
            })
        }

        fn host_key(&mut self, id: &str) -> Result<Option<String>> {
            let u = mc(id)?;
            self.run(async |c| Ok(sqlx::query("SELECT host_key_fpr FROM infrastructure.ssh_connections WHERE machine_id = $1::uuid").bind(u).fetch_optional(c).await?.map(|r| r.try_get(0)).transpose()?.flatten()))
        }

        fn set_host_key(&mut self, id: &str, fingerprint: &str, keep: bool) -> Result<()> {
            let u = mc(id)?;
            self.run(async |c| {
                sqlx::query("UPDATE infrastructure.ssh_connections SET host_key_fpr = $2, host_key_confirmed_at = clock_timestamp(), rev = rev + 1 WHERE machine_id = $1::uuid AND (NOT $3 OR host_key_fpr IS NULL)")
                    .bind(u)
                    .bind(fingerprint)
                    .bind(keep)
                    .execute(c)
                    .await?;
                Ok(())
            })
        }

        fn device_revoked(&mut self, device: &str) -> Result<Option<bool>> {
            let Some(u) = uuid_of(IdKind::Device, device) else { return Ok(None) };
            self.run(async |c| Ok(sqlx::query("SELECT revoked_at IS NOT NULL FROM identity.devices WHERE id = $1::uuid").bind(u).fetch_optional(c).await?.map(|r| r.try_get(0)).transpose()?))
        }

        fn audit(&mut self, event: &str, detail: &str, actor: &str, machine: &str, ip: &str) -> Result<()> {
            self.run(async |c| write(c, Event { event, actor, machine_id: Some(machine), ip, detail: json!({"text": detail}) }).await)
        }
    }
}

#[cfg(test)]
mod tests {
    use super::rules::*;
    use super::*;
    use crate::machines::{HubCoreFacts, PatchError, RebindError, RegistryError, SshLine, SshUpsert};
    use crate::store::audit;
    use crate::store::pg::{Pg, Scope};
    use optermix_protocol::ids::{IdKind, encode_id};
    use optermix_protocol::limits;
    use optermix_protocol::wire_sync::{MachineState, Role};

    enum Any {
        Lite(Connection),
        Pg(Pg, Scope),
    }

    impl Any {
        /// One transaction on whichever database this is.
        fn run<T: Send + 'static, E: Send + 'static>(&mut self, f: impl FnOnce(&mut dyn Registry) -> Result<T, E> + Send + 'static) -> Result<T, E> {
            match self {
                Any::Lite(db) => {
                    let tx = db.transaction().unwrap();
                    let r = f(&mut Lite(&tx));
                    if r.is_ok() {
                        tx.commit().unwrap();
                    }
                    r
                }
                Any::Pg(p, s) => p.steps(s, move |t| f(t)).unwrap(),
            }
        }
        fn get(&mut self, id: &str) -> MachineRow {
            let id = id.to_owned();
            self.run(move |t| t.get(&id)).unwrap().unwrap()
        }
        fn line(&mut self, alias: &str, core: &str, state: &str, why: Option<&str>, now: u64) -> SshUpsert {
            let l = SshLine { alias: alias.into(), core_id: core.into(), host: "nas.local".into(), target: String::new(), version: "0.1.22".into(), state: state.into(), why: why.map(str::to_owned) };
            self.run(move |t| upsert_line(t, &l, now, false)).unwrap()
        }
    }

    const T: u64 = 1_960_000_000_123;
    const IP: &str = "192.0.2.30";

    /// A paired desktop; scripts/m13/store-test.sh makes the same row on PostgreSQL.
    fn desk() -> String {
        encode_id(IdKind::Device, [0x31; 16])
    }

    fn core(n: u8) -> String {
        format!("b{n}").repeat(16)
    }

    fn story(db: &mut Any) {
        // The Hub's own core: made once, then only seen; a new core id follows it.
        let facts = |c: String| HubCoreFacts { core_id: c, core_name: "hub".into(), core_version: "0.1.22".into(), hostname: "box".into() };
        let f = facts(core(1));
        let g = f.clone();
        let (hub, new) = db.run(move |t| ensure_hub_container(t, &f, "My Hub", T)).unwrap().unwrap();
        assert_eq!((new, db.run(move |t| ensure_hub_container(t, &g, "My Hub", T + 5)).unwrap()), (true, Some((hub.clone(), false))));
        let h = db.get(&hub);
        assert_eq!((h.role.as_str(), h.state.as_str(), h.state_since, h.last_seen, h.rev, h.reviewed), ("hub-container", "online", Some(T), Some(T + 5), 1, true));
        let g = facts(core(2));
        assert_eq!(db.run(move |t| ensure_hub_container(t, &g, "My Hub", T + 6)).unwrap(), Some((hub.clone(), true)));
        assert_eq!(db.run(|t| Ok::<_, anyhow::Error>((t.core(&core(1))?, holder_of_core(t, &core(2))?))).unwrap(), (Some((hub.clone(), true)), Some(hub.clone())));
        let id = hub.clone();
        assert!(matches!(db.run(move |t| forget(t, &id, IP, T)), Err(RegistryError::Refused("not_allowed", _))));
        // A Hub-SSH line: made, seen, changed; its alias answering with another core is held until the owner says so.
        let SshUpsert::Row(nas, true) = db.line("nas", &core(3), "connected", None, T + 10) else { panic!("a new row") };
        assert_eq!(db.line("nas", &core(3), "connected", None, T + 11), SshUpsert::Row(nas.clone(), false));
        assert_eq!(db.line("nas", &core(3), "unreachable", Some("timeout"), T + 12), SshUpsert::Row(nas.clone(), true));
        assert_eq!(db.line("nas", &core(4), "connected", None, T + 13), SshUpsert::Held(nas.clone(), true));
        assert_eq!(db.line("nas", &core(4), "connected", None, T + 14), SshUpsert::Held(nas.clone(), false), "held once");
        let m = db.get(&nas);
        assert_eq!((m.state.as_str(), m.identity_note, m.core_id, m.hub_alias.as_deref(), m.last_seen, m.rev), ("identity_conflict", Some(format!("core_id_changed:{}", core(4))), Some(core(3)), Some("nas"), Some(T + 11), 3));
        let id = nas.clone();
        assert_eq!(db.run(move |t| set_state(t, &id, MachineState::Online, None, T + 14)).unwrap(), false, "a held row keeps its state");
        let id = nas.clone();
        assert!(matches!(db.run(move |t| rebind(t, &id, &core(5), IP, T)), Err(RebindError::NotHeld)));
        let id = nas.clone();
        let m = db.run(move |t| rebind(t, &id, &core(4), IP, T + 15)).map_err(|_| "rebind").unwrap();
        assert_eq!((m.core_id, m.state.as_str(), m.identity_note, m.rev), (Some(core(4)), "offline", None, 4));
        assert_eq!(db.run(|t| Ok::<_, anyhow::Error>((t.core(&core(3))?, t.core(&core(4))?))).unwrap(), (Some((nas.clone(), true)), Some((nas.clone(), false))));
        // The core left behind is this machine's history: another alias with it waits for review.
        let SshUpsert::Held(other, true) = db.line("copy", &core(3), "connected", None, T + 16) else { panic!("held") };
        assert_eq!(db.get(&other).state, "pending_review");
        // The owner's change is on the row they saw.
        let (a, b) = (nas.clone(), nas.clone());
        assert!(matches!(db.run(move |t| patch(t, &a, Some("NAS ✓"), None, 3, IP)), Err(PatchError::RevMismatch(m)) if m.rev == 4));
        let m = db.run(move |t| patch(t, &b, Some("NAS ✓"), Some(Role::NasHost), 4, IP)).map_err(|_| "patch").unwrap();
        assert_eq!((m.display_name.as_str(), m.role.as_str(), m.rev), ("NAS ✓", "nas-host", 5));
        // A desktop: what it says, its layout, a core it should not have, forgotten and back for review.
        let pc = encode_id(IdKind::Machine, [0x32; 16]);
        let row = MachineRow {
            id: pc.clone(), display_name: "PC".into(), role: "desktop".into(), route: "connector".into(), owner_device: Some(desk()), hub_alias: None, core_id: Some(core(6)), core_name: None, core_version: None, os: None,
            arch: None, hostname: None, app_version: None, capabilities: "{}".into(), roots: "[]".into(), state: "online".into(), state_since: Some(T), why: None, reviewed: true, last_seen: None, rev: 1, deleted: None,
            identity_note: None,
        };
        let said = Hello { core: None, os: "linux".into(), arch: "x86_64".into(), hostname: "pc".into(), app_version: "0.16.0".into(), capabilities: r#"{"view": true}"#.into(), roots: r#"[{"id": "r1", "label": "Home"}]"#.into() };
        let layout = Layout { core_id: core(6), version: 7, value: r#"{"spaces": []}"#.into(), sha256: "x".into(), fetched: T + 21 };
        let (r, id, l) = (row.clone(), pc.clone(), layout.clone());
        db.run(move |t| -> Result<()> {
            t.insert(&r, T)?;
            t.bind_core(&core(6), &id, T)?;
            hello(t, &id, said, T + 20)?;
            assert!(keep_layout(t, &id, &l)?);
            Ok(())
        })
        .unwrap();
        let said = MachineRow { os: Some("linux".into()), arch: Some("x86_64".into()), hostname: Some("pc".into()), app_version: Some("0.16.0".into()), last_seen: Some(T + 20), rev: 2, ..row };
        let m = db.get(&pc);
        assert_eq!(MachineRow { capabilities: "{}".into(), roots: "[]".into(), ..m.clone() }, said);
        assert_eq!((m.view().roots[0].label.clone(), m.view().capabilities["view"].clone()), ("Home".to_owned(), serde_json::json!(true)));
        let id = pc.clone();
        let steps = move |t: &mut dyn Registry| -> Result<_> {
            Ok((hold_identity(t, &id, "core_id_changed:x", T + 22)?, hold_identity(t, &id, "core_id_changed:x", T + 23)?, clear_identity_hold(t, &id, T + 24)?, clear_identity_hold(t, &id, T + 24)?, set_state(t, &id, MachineState::Online, None, T + 25)?))
        };
        assert_eq!(db.run(steps).unwrap(), (true, false, true, false, true));
        assert_eq!((db.run(|t| connectors_offline_at_start(t, T + 26)).unwrap(), db.get(&pc).why.as_deref()), (1, Some("the Hub restarted")));
        let id = pc.clone();
        assert_eq!(db.run(move |t| t.layout(&id)).unwrap(), Some(layout.clone()));
        let id = pc.clone();
        db.run(move |t| forget(t, &id, IP, T + 30)).map_err(|_| "forget").unwrap();
        let (id, l) = (pc.clone(), layout);
        assert_eq!(db.run(move |t| Ok::<_, anyhow::Error>((t.layout(&id)?, keep_layout(t, &id, &l)?, t.find(By::Live)?.iter().any(|m| m.id == id)))).unwrap(), (None, false, false));
        assert_eq!(db.run(|t| Ok::<_, anyhow::Error>((revive_for_device(t, &desk(), T + 31)?, revive_for_device(t, &desk(), T + 32)?))).unwrap(), (Some(pc.clone()), None));
        let id = pc.clone();
        let m = db.run(move |t| review(t, &id, IP, T + 33)).unwrap().unwrap();
        assert_eq!((m.state.as_str(), m.reviewed, m.core_id, m.deleted), ("offline", true, Some(core(6)), None));
        // A merge folds a stale record into the live one.
        let (a, b) = (pc.clone(), nas.clone());
        assert!(matches!(db.run(move |t| merge(t, &a, &b, 99, false, IP, T)), Err(RegistryError::Refused("device_active", _))));
        let SshUpsert::Row(old, true) = db.line("old", &core(7), "offline", None, T + 40) else { panic!("a new row") };
        let (a, b) = (old.clone(), nas.clone());
        assert!(matches!(db.run(move |t| merge(t, &a, &b, 9, false, IP, T)), Err(RegistryError::RevMismatch(_))));
        let (a, b) = (old.clone(), nas.clone());
        let (plan, after) = db.run(move |t| merge(t, &a, &b, 1, false, IP, T + 41)).map_err(|_| "merge").unwrap();
        assert_eq!((plan.cores, plan.alias.as_deref(), after.rev, after.core_id), (vec![core(7)], Some("old"), 6, Some(core(4))));
        assert_eq!(db.run(|t| t.core(&core(7))).unwrap(), Some((nas.clone(), true)));
        // Tombstones go after their time, but not the machine of a paired desktop.
        let id = pc.clone();
        db.run(move |t| forget(t, &id, IP, T + 50)).map_err(|_| "forget").unwrap();
        assert_eq!(db.run(|t| prune_tombstones(t, T + 51)).unwrap(), 0);
        assert_eq!(db.run(|t| prune_tombstones(t, T + limits::TOMBSTONE_MS + 60)).unwrap(), 1);
        let (a, b) = (old.clone(), pc.clone());
        assert_eq!(db.run(move |t| Ok::<_, anyhow::Error>((t.get(&a)?.is_some(), t.get(&b)?.is_some()))).unwrap(), (false, true));
        let tail: Vec<String> = match db {
            Any::Lite(db) => audit::tail(db, 15),
            Any::Pg(p, s) => audit::pg::tail(p, s, 15),
        }
        .unwrap()
        .into_iter()
        .map(|(_, e, d)| format!("{e} {d}").replace(&hub, "HUB").replace(&nas, "NAS").replace(&other, "COPY").replace(&pc, "PC").replace(&old, "OLD"))
        .collect();
        let want = [
            "machine_forgotten connector", "machine_merged OLD into NAS", "machine_added OLD hub-ssh", "machine_reviewed ", "machine_added PC connector pending_review (forgotten, connected again)", "machine_forgotten connector",
            "machine_updated NAS", "machine_added COPY hub-ssh pending_review (a core in the history of NAS)", "machine_rebound b3b3b3b3b3b3b3b3b3b3b3b3b3b3b3b3 -> b4b4b4b4b4b4b4b4b4b4b4b4b4b4b4b4", "machine_identity_conflict NAS",
            "machine_added NAS hub-ssh", "machine_added HUB hub-container",
        ];
        assert_eq!(tail[..want.len()], want);
    }

    #[test]
    fn machines_on_sqlite() {
        let dir = crate::db::tests::temp("store-machines");
        let opened = crate::db::open(&dir, None).unwrap();
        let db = opened.db.take();
        db.execute(
            "INSERT INTO devices (id, kind, name, os, arch, app_version, connector_version, pubkey, pubkey_fpr, key_store, created, approved, approved_by_session, expires) VALUES (?1, 'desktop', 'Desk', 'linux', 'x86_64', '1', '1', ?2, 'f', 'file', 1, 1, 's', 1)",
            params![desk(), vec![0x31u8; 32]],
        )
        .unwrap();
        story(&mut Any::Lite(db));
        let _ = std::fs::remove_dir_all(dir);
    }

    #[test]
    fn machines_on_postgres() {
        let Some(p) = crate::store::tests::postgres() else { return };
        let scope = p.scope.clone();
        let mut db = Any::Pg(p, scope.clone());
        story(&mut db);
        // Someone outside the organization sees no machine and makes none; what fails half-way leaves nothing.
        let Any::Pg(p, _) = &db else { unreachable!() };
        let other = Scope { user: crate::store::tests::OTHER.into(), org: scope.org.clone() };
        assert_eq!(p.steps(&other, |t| t.find(By::Live)).unwrap().unwrap(), vec![]);
        let l = SshLine { alias: "theirs".into(), core_id: core(8), state: "connected".into(), ..Default::default() };
        let l2 = l.clone();
        assert!(p.steps(&other, move |t| upsert_line(t, &l, T, false)).unwrap().is_err());
        let half = p.steps(&scope, move |t| -> Result<()> {
            upsert_line(t, &l2, T, false)?;
            anyhow::bail!("stopped")
        });
        assert!(half.unwrap().is_err());
        assert!(p.steps(&scope, |_| -> Result<()> { panic!("a panic of the test, on purpose") }).is_err());
        assert_eq!(p.steps(&scope, |t| t.core(&core(8))).unwrap().unwrap(), None);
    }
}
