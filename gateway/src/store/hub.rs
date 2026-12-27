//! What the Hub calls: one name per operation, on whichever database it was started with. The two versions of an operation are in
//! the module of its area; the registry's rules (machines, sightings) run through [`Store::rules`] instead.

use crate::store::machines::{Lite, Registry};
use crate::store::pg::Pg;
use anyhow::Result;
use rusqlite::Connection;
use serde_json::Value;

/// The Hub's database.
pub enum Store {
    Lite(Connection),
    #[allow(dead_code)] // until the setting that chooses it (S4c)
    Pg(Pg),
}

impl Store {
    /// The daily work of a PostgreSQL database, to run without holding this handle.
    pub fn upkeep(&self) -> Option<impl FnOnce() -> Result<Vec<String>> + Send + 'static> {
        match self {
            Store::Lite(_) => None,
            Store::Pg(p) => Some(p.upkeep()),
        }
    }

    /// For what only a Hub on PostgreSQL has.
    pub fn postgres(&self) -> Option<&Pg> {
        match self {
            Store::Lite(_) => None,
            Store::Pg(p) => Some(p),
        }
    }

    /// A second factor needs PostgreSQL (M13-S8).
    pub fn has_second_factors(&self) -> bool {
        matches!(self, Store::Pg(_))
    }

    /// What the Hub's person may do on a machine; `None` on SQLite, whose one owner may do everything.
    pub fn rights(&self, of: Option<crate::store::rights::Of<'_>>) -> Result<Option<crate::store::rights::Rights>> {
        match self {
            Store::Lite(_) => Ok(None),
            Store::Pg(p) => crate::store::rights::pg::rights(p, &p.scope, of).map(Some),
        }
    }

    /// Everything the Hub's person may see; `None` on SQLite, as in [`Store::rights`].
    pub fn seen(&self) -> Result<Option<crate::store::rights::Seen>> {
        match self {
            Store::Lite(_) => Ok(None),
            Store::Pg(p) => crate::store::rights::pg::seen(p, &p.scope).map(Some),
        }
    }

    /// The people of the organization and the live grants on a machine; `None` on SQLite, as for the two below.
    pub fn grants(&self, machine: &str) -> Result<Option<(Vec<crate::store::grants::Person>, Vec<crate::store::grants::GrantRow>)>> {
        match self {
            Store::Lite(_) => Ok(None),
            Store::Pg(p) => crate::store::grants::pg::list(p, &p.scope, machine).map(Some),
        }
    }

    pub fn give(&self, n: crate::store::grants::NewGrant, ip: &str) -> Result<Option<crate::store::grants::Given>> {
        match self {
            Store::Lite(_) => Ok(None),
            Store::Pg(p) => crate::store::grants::pg::give(p, &p.scope, n, ip).map(Some),
        }
    }

    pub fn end_grant(&self, machine: &str, grant: &str, ip: &str) -> Result<Option<bool>> {
        match self {
            Store::Lite(_) => Ok(None),
            Store::Pg(p) => crate::store::grants::pg::revoke(p, &p.scope, machine, grant, ip).map(Some),
        }
    }

    /// Groups and tags; `None` on SQLite.
    pub fn labels(&self) -> Result<Option<crate::store::groups::Labels>> {
        match self {
            Store::Lite(_) => Ok(None),
            Store::Pg(p) => crate::store::groups::pg::labels(p, &p.scope).map(Some),
        }
    }

    pub fn group_create(&self, name: &str, machines: &[String], ip: &str) -> Result<Option<crate::store::groups::Done>> {
        match self {
            Store::Lite(_) => Ok(None),
            Store::Pg(p) => crate::store::groups::pg::create(p, &p.scope, name, machines, ip).map(Some),
        }
    }

    pub fn group_change(&self, group: &str, to: crate::store::groups::Change, base_rev: u64, stepped_up: bool, ip: &str) -> Result<Option<crate::store::groups::Done>> {
        match self {
            Store::Lite(_) => Ok(None),
            Store::Pg(p) => crate::store::groups::pg::change(p, &p.scope, group, to, base_rev, stepped_up, ip).map(Some),
        }
    }

    pub fn group_delete(&self, group: &str, ip: &str) -> Result<Option<crate::store::groups::Done>> {
        match self {
            Store::Lite(_) => Ok(None),
            Store::Pg(p) => crate::store::groups::pg::delete(p, &p.scope, group, ip).map(Some),
        }
    }

    pub fn tag(&self, machine: &str, tags: Vec<String>, was: Vec<String>, ip: &str) -> Result<Option<crate::store::groups::Done>> {
        match self {
            Store::Lite(_) => Ok(None),
            Store::Pg(p) => crate::store::groups::pg::tag(p, &p.scope, machine, tags, was, ip).map(Some),
        }
    }

    /// Runs `f` as one transaction. A refusal or an error changes nothing. `f` owns what it needs: on PostgreSQL it runs on the
    /// session's thread.
    pub fn rules<T, E>(&self, f: impl FnOnce(&mut dyn Registry) -> Result<T, E> + Send + 'static) -> Result<T, E>
    where
        T: Send + 'static,
        E: From<anyhow::Error> + Send + 'static,
    {
        match self {
            // `unchecked`: a transaction inside another one is an error of SQLite at run time, not at compile time. No rule opens one.
            Store::Lite(db) => {
                let tx = db.unchecked_transaction().map_err(anyhow::Error::from)?;
                let v = f(&mut Lite(&tx))?;
                tx.commit().map_err(anyhow::Error::from)?;
                Ok(v)
            }
            Store::Pg(p) => p.steps(&p.scope, move |t| f(t))?,
        }
    }
}

/// Unit tests set up and look at a SQLite database directly.
#[cfg(test)]
impl std::ops::Deref for Store {
    type Target = Connection;
    fn deref(&self) -> &Connection {
        match self {
            Store::Lite(db) => db,
            Store::Pg(_) => panic!("not SQLite"),
        }
    }
}

#[cfg(test)]
impl std::ops::DerefMut for Store {
    fn deref_mut(&mut self) -> &mut Connection {
        match self {
            Store::Lite(db) => db,
            Store::Pg(_) => panic!("not SQLite"),
        }
    }
}

/// `fn name(db: …, …) -> …;` calls `name` of the area on SQLite and `pg::name` on PostgreSQL.
macro_rules! both {
    ($area:ident: $(fn $name:ident(db: $db:ty $(, $arg:ident: $t:ty)*) -> $r:ty;)*) => {
        pub mod $area {
            use super::*;
            #[allow(unused_imports)] // `audit` has no types
            pub use crate::store::$area::*;
            $(pub fn $name(db: $db $(, $arg: $t)*) -> $r {
                match db {
                    Store::Lite(c) => crate::store::$area::$name(c $(, $arg)*),
                    Store::Pg(p) => crate::store::$area::pg::$name(p, &p.scope $(, $arg)*),
                }
            })*
        }
    };
}

both! { audit:
    fn identity_conflicts(db: &Store, machine_id: &str, since: u64) -> Result<u64>;
    fn tail(db: &Store, n: usize) -> Result<Vec<(u64, String, String)>>;
    fn record(db: &Store, a: &crate::db::Audit<'_>) -> Result<()>;
}

both! { auth:
    fn owner(db: &Store) -> Result<Option<Owner>>;
    fn create_owner(db: &mut Store, username: &str, hash: &str, now: u64) -> Result<bool>;
    fn sign_in(db: &mut Store, s: NewSession<'_>, verified: impl Into<crate::store::auth::Checked>) -> Result<bool>;
    fn failed(db: &Store, what: Failed, ip: &str) -> Result<()>;
    fn session(db: &Store, id: &str) -> Result<Option<SessionRow>>;
    fn touch(db: &Store, id: &str, now: u64) -> Result<()>;
    fn step_up(db: &mut Store, id: &str, until: u64, verified: impl Into<crate::store::auth::Checked>, ip: &str) -> Result<bool>;
    fn revoke(db: &mut Store, id: &str) -> Result<bool>;
    fn revoke_others(db: &Store, keep: &str) -> Result<usize>;
    fn sessions(db: &Store, now: u64) -> Result<Vec<Listed>>;
    fn change_password(db: &mut Store, keep: &str, verified: impl Into<crate::store::auth::Checked>, new: &str, ip: &str) -> Result<bool>;
    fn set(db: &mut Store, s: Setting<'_>, ip: &str) -> Result<()>;
    fn factor(db: &Store) -> Result<Option<Factor>>;
    fn offered_factor(db: &Store) -> Result<Option<Factor>>;
    fn offer_factor(db: &Store, f: &Factor) -> Result<bool>;
    fn confirm_factor(db: &Store, id: &str, step: u64, codes: &[[u8; 32]], session: &str, ip: &str) -> Result<bool>;
    fn remove_factor(db: &Store, ip: &str) -> Result<bool>;
    fn new_recovery_codes(db: &Store, codes: &[[u8; 32]], ip: &str) -> Result<bool>;
    fn recovery_codes_left(db: &Store) -> Result<u64>;
}

both! { devices:
    fn get(db: &Store, id: &str) -> Result<Option<DeviceRow>>;
    fn list(db: &Store) -> Result<Vec<DeviceRow>>;
    fn machine_of(db: &Store, device_id: &str) -> Result<Option<String>>;
    fn rename(db: &mut Store, id: &str, name: &str, base_rev: u64, ip: &str) -> Result<bool>;
    fn revoke(db: &mut Store, id: &str, reason: &str, actor: &str, ip: &str, now: u64) -> Result<Revoked>;
    fn rotate(db: &mut Store, id: &str, r: Rotation<'_>) -> Result<Rotated>;
    fn end_previous_key(db: &Store, id: &str) -> Result<bool>;
    fn connected(db: &mut Store, c: Connected<'_>) -> Result<()>;
    fn last_seen(db: &Store, id: &str, now: u64) -> Result<()>;
    fn set_capabilities(db: &Store, id: &str, capabilities: &str) -> Result<()>;
}

both! { ops:
    fn begin(db: &mut Store, op: NewOp<'_>, fresh: bool, c: Clock) -> Result<Begin>;
    fn finish(db: &Store, op_id: &str, status: u16, result: &Value) -> Result<()>;
    fn known(db: &Store, op_id: &str) -> Result<bool>;
    fn forget(db: &Store, op_id: &str) -> Result<()>;
}

both! { pairing:
    fn current_window(db: &Store, now: u64) -> Result<Option<WindowRow>>;
    fn request(db: &Store, id: &str) -> Result<Option<RequestRow>>;
    fn pending(db: &Store, now: u64) -> Result<Option<(WindowRow, bool, Vec<RequestRow>)>>;
    fn open_window(db: &mut Store, w: NewWindow<'_>, ip: &str) -> Result<()>;
    fn close_window(db: &mut Store, why: &str, ip: &str, now: u64) -> Result<bool>;
    fn submit(db: &mut Store, n: NewRequest<'_>) -> Result<Submitted>;
    fn expire(db: &Store, now: u64) -> Result<usize>;
    fn collect(db: &mut Store, id: &str, now: u64) -> Result<Option<(RequestRow, bool)>>;
    fn poll_replayed(db: &Store, id: &str, ip: &str) -> Result<()>;
    fn deny(db: &mut Store, id: &str, ip: &str, now: u64) -> Result<Decision>;
    fn approve(db: &mut Store, a: Approval<'_>) -> Result<Decision>;
}

both! { phones:
    fn get(db: &Store, id: &str) -> Result<Option<MobileRow>>;
    fn list(db: &Store) -> Result<Vec<MobileRow>>;
    fn rename(db: &mut Store, id: &str, name: &str, base_rev: u64, ip: &str) -> Result<bool>;
    fn revoke(db: &mut Store, id: &str, reason: &str, actor: &str, ip: &str, now: u64) -> Result<Revoked>;
    fn step_up(db: &mut Store, id: &str, until: u64, verified: impl Into<crate::store::auth::Checked>, ip: &str) -> Result<bool>;
    fn step_up_failed(db: &Store, id: &str, ip: &str) -> Result<()>;
    fn nonce_seen(db: &Store, device: &str, nonce: &str) -> Result<bool>;
    fn accept(db: &mut Store, r: Request<'_>) -> Result<Accepted>;
}

both! { prefs:
    fn all(db: &Store) -> Result<Vec<(String, Value, u64)>>;
    fn current(db: &Store, key: &str) -> Result<(Value, u64)>;
    fn apply(db: &mut Store, changes: &[optermix_protocol::wire_connector::PrefChange], actor: crate::prefs::Actor<'_>, now: u64) -> Result<(Vec<optermix_protocol::wire_connector::PrefResult>, Vec<crate::prefs::Changed>)>;
}
