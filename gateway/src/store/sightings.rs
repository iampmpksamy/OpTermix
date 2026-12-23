//! Sightings: machines that some core lists in its `machine.list`. SQLite `machine_sightings`, PostgreSQL
//! `infrastructure.machine_sightings`. The rules are written once, on the steps of [`Registry`] (see `store/machines.rs`).

use crate::store::machines::{By, Layout, MachineRow, Registry};
use anyhow::Result;
use optermix_protocol::wire_connector::Sighting;
use optermix_protocol::{ids, limits};
use std::collections::BTreeSet;

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct SightingRow {
    pub id: String,
    pub seen_by: String,
    pub alias: String,
    pub core_id: Option<String>,
    pub host: String,
    pub target: String,
    pub version: String,
    pub state: String,
    pub last_seen: u64,
    /// `new`, `linked`, `imported` or `ignored`.
    pub status: String,
    pub linked_machine: Option<String>,
}

type Reg<'a> = &'a mut dyn Registry;

/// Replaces what `seen_by`'s core lists: rows are added or brought up to date (a row whose core id changed is `new` again:
/// another machine answers on that alias now), and rows of aliases it no longer lists go. At most
/// [`limits::REGISTRY_MAX_ENTRIES`]; an alias listed twice counts once. True when anything changed.
pub fn record(t: Reg<'_>, seen_by: &str, list: &[Sighting], now: u64) -> Result<bool> {
    let old = t.sightings_of(seen_by)?;
    let mut seen: BTreeSet<&str> = BTreeSet::new();
    let mut changed = false;
    for s in list.iter().take(limits::REGISTRY_MAX_ENTRIES) {
        if s.alias.is_empty() || !seen.insert(s.alias.as_str()) {
            continue;
        }
        let core_id = s.core_id.clone().filter(|c| ids::is_core_id(c));
        let before = old.iter().find(|o| o.alias == s.alias);
        let (id, status, linked_machine) = match before {
            Some(o) if o.core_id == core_id => (o.id.clone(), o.status.clone(), o.linked_machine.clone()),
            Some(o) => (o.id.clone(), "new".to_owned(), None),
            None => (ids::new_id(ids::IdKind::Sighting), "new".to_owned(), None),
        };
        let row = SightingRow {
            id, seen_by: seen_by.to_owned(), alias: s.alias.clone(), core_id, host: s.host.clone(), target: s.target.clone(), version: s.version.clone(), state: s.state.clone(), last_seen: now, status, linked_machine,
        };
        changed |= before.is_none_or(|o| SightingRow { last_seen: now, ..o.clone() } != row);
        t.put_sighting(&row)?;
    }
    for o in old.iter().filter(|o| !seen.contains(o.alias.as_str())) {
        t.delete_sighting(&o.id)?;
        changed = true;
    }
    Ok(changed)
}

/// One sighting (any status) of a machine that is not forgotten.
pub fn one(t: Reg<'_>, id: &str) -> Result<Option<SightingRow>> {
    let Some(s) = t.sighting(id)? else { return Ok(None) };
    Ok(t.get(&s.seen_by)?.is_some_and(|m| m.deleted.is_none()).then_some(s))
}

/// Every sighting of a machine that is not forgotten, newest first.
pub fn all(t: Reg<'_>) -> Result<Vec<SightingRow>> {
    let mut out = Vec::new();
    for m in t.find(By::Live)? {
        out.extend(t.sightings_of(&m.id)?);
    }
    out.sort_by(|a, b| b.last_seen.cmp(&a.last_seen).then_with(|| a.id.cmp(&b.id)));
    Ok(out)
}

/// What the owner decided: `linked` or `imported` with the machine, or `ignored`.
pub fn mark(t: Reg<'_>, id: &str, status: &str, machine: Option<&str>) -> Result<()> {
    let Some(s) = t.sighting(id)? else { return Ok(()) };
    t.put_sighting(&SightingRow { status: status.to_owned(), linked_machine: machine.map(str::to_owned), ..s })
}

/// Another live machine with this machine's core, now or in its history.
pub fn same_core(t: Reg<'_>, m: &MachineRow) -> Result<Option<String>> {
    let Some(core) = &m.core_id else { return Ok(None) };
    let Some((id, _)) = t.core(core)?.filter(|(id, _)| *id != m.id) else { return Ok(None) };
    Ok(t.get(&id)?.filter(|x| x.deleted.is_none()).map(|x| x.id))
}

/// The layouts kept of the live machines except `but`.
pub fn other_layouts(t: Reg<'_>, but: &str) -> Result<Vec<(String, Layout)>> {
    let mut out = Vec::new();
    for m in t.find(By::Live)?.into_iter().filter(|m| m.id != but) {
        if let Some(l) = t.layout(&m.id)? {
            out.push((m.id, l));
        }
    }
    Ok(out)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::machines::{SshLine, SshUpsert};
    use crate::store::machines::{Lite, rules};
    use crate::store::pg::PgTx;

    const T: u64 = 1_960_000_000_123;

    fn core(n: u8) -> String {
        format!("c{n}").repeat(16)
    }

    fn sight(alias: &str, core_id: Option<String>, state: &str) -> Sighting {
        Sighting { alias: alias.into(), core_id, host: "h".into(), target: "u@h".into(), version: "0.1.22".into(), state: state.into(), since_ms: None, why: None }
    }

    /// One transaction from start to end; it leaves nothing behind.
    fn story(t: Reg<'_>) -> Result<()> {
        let mut machine = |alias: &str, n: u8| -> Result<String> {
            let l = SshLine { alias: alias.into(), core_id: core(n), host: alias.into(), version: "1".into(), state: "connected".into(), ..Default::default() };
            let SshUpsert::Row(id, true) = rules::upsert_line(t, &l, T, false)? else { panic!("a new row") };
            Ok(id)
        };
        let (a, b) = (machine("seer", 1)?, machine("other", 2)?);
        // Listed: an alias counts once, a core id that is none is not kept.
        let list = [sight("x", Some(core(3)), "connected"), sight("x", None, "twice"), sight("y", Some("no core".into()), "offline"), sight("", None, "")];
        assert!(record(t, &a, &list, T)?);
        assert!(!record(t, &a, &list, T + 1)?, "only seen again");
        let rows = t.sightings_of(&a)?;
        let (x, y) = (rows.iter().find(|r| r.alias == "x").unwrap().clone(), rows.iter().find(|r| r.alias == "y").unwrap().clone());
        assert_eq!((rows.len(), x.core_id.clone(), x.state.as_str(), x.status.as_str(), x.last_seen, y.core_id.clone()), (2, Some(core(3)), "connected", "new", T + 1, None));
        assert_eq!(one(t, &x.id)?, Some(x.clone()));
        // The owner's decision stays while the alias answers with the same core.
        mark(t, &x.id, "linked", Some(&b))?;
        mark(t, &y.id, "ignored", None)?;
        assert!(record(t, &a, &[sight("x", Some(core(3)), "offline"), list[2].clone()], T + 2)?, "its state changed");
        let got = one(t, &x.id)?.unwrap();
        assert_eq!((got.status.as_str(), got.linked_machine.as_deref(), got.state.as_str()), ("linked", Some(b.as_str()), "offline"));
        assert_eq!(t.count_sightings(&b)?, (0, 1));
        assert!(record(t, &a, &[sight("x", Some(core(4)), "offline")], T + 3)?);
        let got = one(t, &x.id)?.unwrap();
        assert_eq!((got.status.as_str(), got.linked_machine, one(t, &y.id)?), ("new", None, None), "another core answers; an alias not listed goes");
        assert_eq!(all(t)?.into_iter().filter(|s| s.seen_by == a).map(|s| s.id).collect::<Vec<_>>(), vec![x.id.clone()]);
        // The confirmed host key: a held row keeps the one it has.
        t.set_host_key(&b, "SHA256:one", true)?;
        t.set_host_key(&b, "SHA256:two", true)?;
        assert_eq!(t.host_key(&b)?.as_deref(), Some("SHA256:one"));
        t.set_host_key(&b, "SHA256:two", false)?;
        assert_eq!((t.host_key(&b)?.as_deref(), t.host_key(&a)?), (Some("SHA256:two"), None));
        // A core in another machine's history, and the layouts of the others.
        t.move_core(&core(1), &b, T)?;
        let row = t.get(&a)?.unwrap();
        assert_eq!(same_core(t, &row)?, Some(b.clone()));
        let row = t.get(&b)?.unwrap();
        assert_eq!(same_core(t, &row)?, None);
        let l = Layout { core_id: core(2), version: 1, value: "{}".into(), sha256: "x".into(), fetched: T };
        t.put_layout(&b, &l)?;
        assert!(other_layouts(t, &a)?.contains(&(b.clone(), l)));
        assert!(!other_layouts(t, &b)?.iter().any(|(id, _)| *id == b));
        // What a forgotten machine saw is gone.
        rules::forget(t, &a, "", T).map_err(|_| anyhow::anyhow!("forget"))?;
        assert_eq!(one(t, &x.id)?, None);
        t.delete(&a)?;
        t.delete(&b)
    }

    #[test]
    fn sightings_on_sqlite() {
        let dir = crate::db::tests::temp("store-sightings");
        let opened = crate::db::open(&dir, None).unwrap();
        story(&mut Lite(&opened.db.lock())).unwrap();
        let _ = std::fs::remove_dir_all(dir);
    }

    #[test]
    fn sightings_on_postgres() {
        let Some(p) = crate::store::tests::postgres() else { return };
        p.steps(&p.scope.clone(), |t: &mut PgTx<'_>| story(t)).unwrap().unwrap();
    }
}
