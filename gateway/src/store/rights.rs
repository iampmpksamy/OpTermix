//! What the person may do (M14-S1, #116): their role in the organization and their live grants on one machine. PostgreSQL only; a Hub on
//! SQLite has one owner with every right. The rules are in `crate::authz`.

/// How a route names the machine.
#[derive(Clone, Copy, Debug)]
pub enum Of<'a> {
    Machine(&'a str),
    Core(&'a str),
}

#[derive(Clone, Debug, Default, PartialEq)]
pub struct Rights {
    /// `identity.roles.code`; `None` without an active membership.
    pub role: Option<String>,
    pub instance_admin: bool,
    /// A live machine of the organization that the person's clients allow.
    pub found: bool,
    /// The capabilities of all live grants, of the machine and of its groups; `None` without one.
    pub grant: Option<Vec<String>>,
}

/// Everything the person may see (M14-S3, #118).
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Seen {
    pub role: Option<String>,
    pub machines: Vec<SeenMachine>,
}

/// A live machine that the person's clients allow.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct SeenMachine {
    pub id: String,
    /// Its cores, also the retired ones: an event may still name one.
    pub cores: Vec<String>,
    /// `None` without a live grant.
    pub grant: Option<Vec<String>>,
}

pub mod pg {
    use super::*;
    use crate::store::pg::{Pg, Scope};
    use crate::to_postgres::uuid_of;
    use anyhow::Result;
    use optermix_protocol::ids::IdKind;
    use sqlx::Row as _;

    pub fn seen(pg: &Pg, scope: &Scope) -> Result<Seen> {
        pg.tx(scope, move |c| {
            Box::pin(async move {
                let role = sqlx::query("SELECT ms.role_code FROM identity.memberships ms WHERE ms.user_id = optermix.setting_user() AND ms.organization_id = optermix.member_org() AND ms.status = 'active' AND ms.revoked_at IS NULL")
                    .fetch_optional(&mut *c)
                    .await?
                    .map(|r| r.try_get(0))
                    .transpose()?;
                let rows = sqlx::query(
                    "WITH grants AS (SELECT coalesce(g.machine_id, gm.machine_id) AS machine, g.capabilities FROM infrastructure.machine_grants g
                                       LEFT JOIN infrastructure.machine_groups mg ON mg.id = g.machine_group_id AND mg.deleted_at IS NULL
                                       LEFT JOIN infrastructure.machine_group_members gm ON gm.group_id = mg.id
                                      WHERE g.grantee_user_id = optermix.setting_user() AND g.revoked_at IS NULL AND (g.expires_at IS NULL OR g.expires_at > clock_timestamp()))
                     SELECT optermix.uuid_to_wire(m.id, 'mc_', m.legacy_id),
                            ARRAY(SELECT k.core_id FROM infrastructure.machine_cores k WHERE k.machine_id = m.id UNION SELECT m.core_id WHERE m.core_id IS NOT NULL ORDER BY 1),
                            EXISTS (SELECT 1 FROM grants g WHERE g.machine = m.id),
                            ARRAY(SELECT DISTINCT x FROM grants g, unnest(g.capabilities) x WHERE g.machine = m.id ORDER BY 1)
                       FROM infrastructure.machines m WHERE m.deleted_at IS NULL ORDER BY m.id",
                )
                .fetch_all(c)
                .await?;
                let machines = rows.iter().map(|r| Ok(SeenMachine { id: r.try_get(0)?, cores: r.try_get(1)?, grant: if r.try_get(2)? { Some(r.try_get(3)?) } else { None } })).collect::<Result<_>>()?;
                Ok(Seen { role, machines })
            })
        })
    }

    pub fn rights(pg: &Pg, scope: &Scope, of: Option<Of<'_>>) -> Result<Rights> {
        let (machine, core) = match of {
            Some(Of::Machine(id)) => (uuid_of(IdKind::Machine, id), None),
            Some(Of::Core(id)) => (None, Some(id.to_owned())),
            None => (None, None),
        };
        pg.tx(scope, move |c| {
            Box::pin(async move {
                let r = sqlx::query(
                    "WITH machine AS (SELECT m.id FROM infrastructure.machines m WHERE m.deleted_at IS NULL
                                         AND (m.id = $1::uuid OR m.core_id = $2 OR m.id IN (SELECT k.machine_id FROM infrastructure.machine_cores k WHERE k.core_id = $2 AND k.retired_at IS NULL))),
                          grants AS (SELECT g.capabilities FROM infrastructure.machine_grants g
                                      WHERE g.grantee_user_id = optermix.setting_user() AND g.revoked_at IS NULL AND (g.expires_at IS NULL OR g.expires_at > clock_timestamp())
                                        AND (g.machine_id IN (SELECT id FROM machine)
                                             OR g.machine_group_id IN (SELECT gm.group_id FROM infrastructure.machine_group_members gm JOIN infrastructure.machine_groups mg ON mg.id = gm.group_id
                                                                        WHERE gm.machine_id IN (SELECT id FROM machine) AND mg.deleted_at IS NULL)))
                     SELECT (SELECT ms.role_code FROM identity.memberships ms WHERE ms.user_id = optermix.setting_user() AND ms.organization_id = optermix.member_org() AND ms.status = 'active' AND ms.revoked_at IS NULL),
                            coalesce((SELECT u.is_instance_admin AND u.status = 'active' FROM identity.users u WHERE u.id = optermix.setting_user()), false),
                            EXISTS (SELECT 1 FROM machine),
                            (SELECT array_agg(DISTINCT x) FROM grants g, unnest(g.capabilities) x),
                            EXISTS (SELECT 1 FROM grants)",
                )
                .bind(&machine)
                .bind(&core)
                .fetch_one(c)
                .await?;
                let caps: Option<Vec<String>> = r.try_get(3)?;
                Ok(Rights { role: r.try_get(0)?, instance_admin: r.try_get(1)?, found: r.try_get(2)?, grant: r.try_get::<bool, _>(4)?.then(|| caps.unwrap_or_default()) })
            })
        })
    }
}
