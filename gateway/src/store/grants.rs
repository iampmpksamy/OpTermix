//! Who may use a machine (M14-S2, #117): `infrastructure.machine_grants`. PostgreSQL only. The rules are in `crate::grants`.

/// A member of the organization.
#[derive(Clone, Debug, PartialEq, serde::Serialize)]
pub struct Person {
    pub member_id: String,
    pub name: String,
    pub role: String,
    pub you: bool,
    /// Not suspended.
    pub active: bool,
    /// The clients the person is limited to; `None` for the organization's own staff.
    pub clients: Option<Vec<String>>,
}

/// A live grant on a machine. The capabilities have the database's names here.
#[derive(Clone, Debug, PartialEq)]
pub struct GrantRow {
    pub id: String,
    pub member_id: String,
    pub capabilities: Vec<String>,
    pub issued: u64,
    pub expires: Option<u64>,
    pub reason: Option<String>,
    pub issued_by: Option<String>,
    /// Id and name of the machine group it was given on; `None` for the machine itself.
    pub group: Option<(String, String)>,
}

pub struct NewGrant {
    pub machine_id: String,
    /// For every machine of this group, of which the machine is one; `None` for the machine alone.
    pub group_id: Option<String>,
    pub member_id: String,
    pub capabilities: Vec<String>,
    pub expires: Option<u64>,
    pub reason: Option<String>,
    /// The person's live grants of the same kind on the machine, as the caller saw them. They end.
    pub replaces: Vec<String>,
}

#[derive(Debug, PartialEq)]
pub enum Given {
    Yes(String),
    NoMachine,
    /// No such group, or the machine is not in it.
    NoGroup,
    NoPerson,
    /// The person's role allows less than this.
    Role,
    /// `nas_admin` on something that is no NAS.
    NotNas,
    /// Somebody else changed the person's access meanwhile.
    Changed,
    /// OC-16: the machine is used by people of another client.
    OtherClient,
}

pub mod pg {
    use super::*;
    use crate::store::audit::pg::{Event, write};
    use crate::store::pg::{Pg, Scope};
    use crate::to_postgres::uuid_of;
    use anyhow::Result;
    use optermix_protocol::ids::IdKind;
    use serde_json::json;
    use sqlx::Row as _;
    use std::collections::BTreeSet;

    const LIVE: &str = "g.revoked_at IS NULL AND (g.expires_at IS NULL OR g.expires_at > clock_timestamp())";

    pub fn list(pg: &Pg, scope: &Scope, machine: &str) -> Result<(Vec<Person>, Vec<GrantRow>)> {
        let machine = uuid_of(IdKind::Machine, machine);
        pg.tx(scope, move |c| {
            Box::pin(async move {
                let people = sqlx::query(
                    "SELECT optermix.uuid_to_wire(m.id, 'mb_', NULL), coalesce(nullif(u.display_name, ''), u.username), m.role_code, m.user_id = optermix.setting_user(), m.status = 'active', m.limited_to_clients,
                            ARRAY(SELECT k.name FROM identity.membership_clients mc JOIN infrastructure.clients k ON k.id = mc.client_id WHERE mc.membership_id = m.id ORDER BY k.name)
                       FROM identity.memberships m JOIN identity.users u ON u.id = m.user_id
                      WHERE m.organization_id = optermix.member_org() AND m.revoked_at IS NULL ORDER BY 2, m.id",
                )
                .fetch_all(&mut *c)
                .await?;
                let grants = sqlx::query(sqlx::AssertSqlSafe(format!(
                    "SELECT optermix.uuid_to_wire(g.id, 'gr_', NULL), optermix.uuid_to_wire(m.id, 'mb_', NULL), g.capabilities, (extract(epoch FROM g.issued_at) * 1000)::bigint, (extract(epoch FROM g.expires_at) * 1000)::bigint, g.reason,
                            (SELECT coalesce(nullif(u.display_name, ''), u.username) FROM identity.users u WHERE u.id = g.issued_by), optermix.uuid_to_wire(mg.id, 'mg_', NULL), mg.name
                       FROM infrastructure.machine_grants g JOIN identity.memberships m ON m.user_id = g.grantee_user_id AND m.organization_id = g.organization_id AND m.revoked_at IS NULL
                       LEFT JOIN infrastructure.machine_groups mg ON mg.id = g.machine_group_id AND mg.deleted_at IS NULL
                      WHERE {LIVE} AND (g.machine_id = $1::uuid OR mg.id IN (SELECT x.group_id FROM infrastructure.machine_group_members x WHERE x.machine_id = $1::uuid)) ORDER BY g.issued_at, g.id"
                )))
                .bind(machine)
                .fetch_all(c)
                .await?;
                let ms = |v: Option<i64>| v.map(|v| v.max(0) as u64);
                Ok((
                    people.iter().map(|r| Ok(Person { member_id: r.try_get(0)?, name: r.try_get(1)?, role: r.try_get(2)?, you: r.try_get(3)?, active: r.try_get(4)?, clients: if r.try_get(5)? { Some(r.try_get(6)?) } else { None } })).collect::<Result<_>>()?,
                    grants
                        .iter()
                        .map(|r| {
                            Ok(GrantRow { id: r.try_get(0)?, member_id: r.try_get(1)?, capabilities: r.try_get(2)?, issued: ms(r.try_get(3)?).unwrap_or(0), expires: ms(r.try_get(4)?), reason: r.try_get(5)?, issued_by: r.try_get(6)?, group: r.try_get::<Option<String>, _>(7)?.zip(r.try_get(8)?) })
                        })
                        .collect::<Result<_>>()?,
                ))
            })
        })
    }

    /// Gives a person exactly these capabilities on the machine: what they had of the same kind (NAS management or the rest) ends in
    /// the same transaction.
    pub fn give(pg: &Pg, scope: &Scope, n: NewGrant, ip: &str) -> Result<Given> {
        let Some(machine) = uuid_of(IdKind::Machine, &n.machine_id) else { return Ok(Given::NoMachine) };
        let Some(member) = uuid_of(IdKind::Member, &n.member_id) else { return Ok(Given::NoPerson) };
        let group = match n.group_id.as_deref().map(|g| uuid_of(IdKind::Group, g)) {
            Some(None) => return Ok(Given::NoGroup),
            Some(g) => g,
            None => None,
        };
        let ip = ip.to_owned();
        let r = pg.tx(scope, move |c| {
            Box::pin(async move {
                let Some(kind) = sqlx::query("SELECT role FROM infrastructure.machines WHERE id = $1::uuid AND deleted_at IS NULL").bind(&machine).fetch_optional(&mut *c).await? else { return Ok(Given::NoMachine) };
                if let Some(g) = &group {
                    let inside: bool = sqlx::query("SELECT EXISTS (SELECT 1 FROM infrastructure.machine_groups mg JOIN infrastructure.machine_group_members x ON x.group_id = mg.id WHERE mg.id = $1::uuid AND mg.deleted_at IS NULL AND x.machine_id = $2::uuid)")
                        .bind(g)
                        .bind(&machine)
                        .fetch_one(&mut *c)
                        .await?
                        .try_get(0)?;
                    if !inside {
                        return Ok(Given::NoGroup);
                    }
                }
                let person = sqlx::query("SELECT user_id::text, role_code FROM identity.memberships WHERE id = $1::uuid AND organization_id = optermix.member_org() AND status = 'active' AND revoked_at IS NULL").bind(&member).fetch_optional(&mut *c).await?;
                let Some(person) = person else { return Ok(Given::NoPerson) };
                let (user, role): (String, String) = (person.try_get(0)?, person.try_get(1)?);
                let nas = n.capabilities.iter().any(|c| c == "nas_admin");
                if nas && (group.is_some() || kind.try_get::<String, _>(0)? != "nas-host") {
                    return Ok(Given::NotNas);
                }
                if !crate::grants::role_allows(&role, &n.capabilities) {
                    return Ok(Given::Role);
                }
                let live = sqlx::query(sqlx::AssertSqlSafe(format!(
                    "SELECT optermix.uuid_to_wire(g.id, 'gr_', NULL) FROM infrastructure.machine_grants g WHERE CASE WHEN $4::uuid IS NULL THEN g.machine_id = $1::uuid ELSE g.machine_group_id = $4::uuid END AND g.grantee_user_id = $2::uuid AND ('nas_admin' = ANY (g.capabilities)) = $3 AND {LIVE} FOR UPDATE"
                )))
                .bind(&machine)
                .bind(&user)
                .bind(nas)
                .bind(&group)
                .fetch_all(&mut *c)
                .await?;
                let live = live.iter().map(|r| Ok(r.try_get(0)?)).collect::<Result<BTreeSet<String>>>()?;
                if live != n.replaces.iter().cloned().collect() {
                    return Ok(Given::Changed);
                }
                for old in &live {
                    end(c, old, &n.machine_id, &ip, true).await?;
                }
                let id: String = sqlx::query(
                    "INSERT INTO infrastructure.machine_grants (id, organization_id, machine_id, machine_group_id, grantee_user_id, capabilities, issued_by, issued_at, expires_at, reason)
                     VALUES (uuidv7(), optermix.setting_org(), CASE WHEN $6::uuid IS NULL THEN $1::uuid END, $6::uuid, $2::uuid, $3, optermix.setting_user(), clock_timestamp(), to_timestamp($4::bigint / 1000.0), $5) RETURNING optermix.uuid_to_wire(id, 'gr_', NULL)",
                )
                .bind(&machine)
                .bind(&user)
                .bind(&n.capabilities)
                .bind(n.expires.map(|v| v as i64))
                .bind(&n.reason)
                .bind(&group)
                .fetch_one(&mut *c)
                .await?
                .try_get(0)?;
                let detail = json!({"grant_id": id, "grantee_kind": "user", "grantee_id": n.member_id, "machine_id": n.group_id.is_none().then_some(&n.machine_id), "machine_group_id": n.group_id, "capabilities": n.capabilities, "expires_at": n.expires, "reason": n.reason});
                write(c, Event { event: "grant_issued", actor: "owner", machine_id: Some(&n.machine_id), ip: &ip, detail }).await?;
                Ok(Given::Yes(id))
            })
        });
        match r {
            Err(e) if one_client(&e) => Ok(Given::OtherClient),
            r => r,
        }
    }

    /// The database refused people of two clients on one machine (0014).
    pub fn one_client(e: &anyhow::Error) -> bool {
        e.chain().filter_map(|c| c.downcast_ref::<sqlx::Error>()).any(|e| e.as_database_error().is_some_and(|d| d.message().starts_with("E_ONE_CLIENT")))
    }

    async fn end(c: &mut sqlx::postgres::PgConnection, grant: &str, machine: &str, ip: &str, replaced: bool) -> Result<bool> {
        let (Some(id), Some(m)) = (uuid_of(IdKind::Grant, grant), uuid_of(IdKind::Machine, machine)) else { return Ok(false) };
        let r = sqlx::query(
            "UPDATE infrastructure.machine_grants SET revoked_at = clock_timestamp(), rev = rev + 1 WHERE id = $1::uuid AND (machine_id = $2::uuid OR machine_group_id IN (SELECT x.group_id FROM infrastructure.machine_group_members x WHERE x.machine_id = $2::uuid)) AND grantee_user_id IS NOT NULL AND revoked_at IS NULL
             RETURNING capabilities, (SELECT optermix.uuid_to_wire(m.id, 'mb_', NULL) FROM identity.memberships m WHERE m.user_id = grantee_user_id AND m.organization_id = machine_grants.organization_id), optermix.uuid_to_wire(machine_group_id, 'mg_', NULL)",
        )
        .bind(id)
        .bind(m)
        .fetch_optional(&mut *c)
        .await?;
        let Some(r) = r else { return Ok(false) };
        let group: Option<String> = r.try_get(2)?;
        let detail = json!({"grant_id": grant, "grantee_kind": "user", "grantee_id": r.try_get::<Option<String>, _>(1)?, "machine_id": group.is_none().then_some(machine), "machine_group_id": group, "capabilities": r.try_get::<Vec<String>, _>(0)?, "replaced": replaced});
        write(c, Event { event: "grant_revoked", actor: "owner", machine_id: Some(machine), ip, detail }).await?;
        Ok(true)
    }

    /// Ends a grant on the machine itself or on a group it is in; `false` when there is no such live grant.
    pub fn revoke(pg: &Pg, scope: &Scope, machine: &str, grant: &str, ip: &str) -> Result<bool> {
        let (machine, grant, ip) = (machine.to_owned(), grant.to_owned(), ip.to_owned());
        pg.tx(scope, move |c| Box::pin(async move { end(c, &grant, &machine, &ip, false).await }))
    }
}
