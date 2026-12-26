//! Groups and tags of machines (M14-S5, #120). PostgreSQL only. A group may carry access (`infrastructure.machine_grants`), so a machine
//! that enters one can become open to more people; a tag never does. The rules of the requests are in `crate::groups`.

#[derive(Clone, Debug, PartialEq)]
pub struct Group {
    pub id: String,
    pub name: String,
    pub rev: u64,
    pub machines: Vec<String>,
    /// How many people have access through it now.
    pub people: u64,
}

#[derive(Clone, Debug, Default, PartialEq)]
pub struct Labels {
    pub groups: Vec<Group>,
    /// Machine and its tags; machines without one are left out.
    pub tags: Vec<(String, Vec<String>)>,
}

/// `None`: as it was.
pub struct Change {
    pub name: Option<String>,
    pub machines: Option<Vec<String>>,
}

#[derive(Debug, PartialEq)]
pub enum Done {
    /// The id, and the machines whose labels are other now. Each has a new `rev`.
    Yes(String, Vec<String>),
    NoGroup,
    NoMachine,
    /// Another group has the name.
    Taken,
    /// Somebody else changed it meanwhile.
    Changed,
    /// People have access through this group: the change needs the password.
    StepUp,
    /// OC-16, as for a grant.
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
    use sqlx::postgres::PgConnection;

    const LIVE: &str = "g.revoked_at IS NULL AND (g.expires_at IS NULL OR g.expires_at > clock_timestamp())";

    pub fn labels(pg: &Pg, scope: &Scope) -> Result<Labels> {
        pg.tx(scope, move |c| {
            Box::pin(async move {
                let groups = sqlx::query(sqlx::AssertSqlSafe(format!(
                    "SELECT optermix.uuid_to_wire(mg.id, 'mg_', NULL), mg.name, mg.rev,
                            ARRAY(SELECT optermix.uuid_to_wire(m.id, 'mc_', m.legacy_id) FROM infrastructure.machine_group_members x JOIN infrastructure.machines m ON m.id = x.machine_id WHERE x.group_id = mg.id AND m.deleted_at IS NULL ORDER BY m.id),
                            (SELECT count(DISTINCT g.grantee_user_id) FROM infrastructure.machine_grants g WHERE g.machine_group_id = mg.id AND {LIVE})
                       FROM infrastructure.machine_groups mg WHERE mg.deleted_at IS NULL ORDER BY lower(mg.name), mg.id"
                )))
                .fetch_all(&mut *c)
                .await?;
                let tags = sqlx::query("SELECT optermix.uuid_to_wire(m.id, 'mc_', m.legacy_id), m.tags FROM infrastructure.machines m WHERE m.deleted_at IS NULL AND m.tags <> '{}' ORDER BY m.id").fetch_all(c).await?;
                Ok(Labels {
                    groups: groups.iter().map(|r| Ok(Group { id: r.try_get(0)?, name: r.try_get(1)?, rev: r.try_get::<i64, _>(2)?.max(0) as u64, machines: r.try_get(3)?, people: r.try_get::<i64, _>(4)?.max(0) as u64 })).collect::<Result<_>>()?,
                    tags: tags.iter().map(|r| Ok((r.try_get(0)?, r.try_get(1)?))).collect::<Result<_>>()?,
                })
            })
        })
    }

    async fn note(c: &mut PgConnection, event: &str, group: &str, ip: &str, more: serde_json::Value) -> Result<()> {
        let mut detail = json!({"machine_group_id": group});
        if let (Some(d), serde_json::Value::Object(m)) = (detail.as_object_mut(), more) {
            d.extend(m);
        }
        write(c, Event { event, actor: "owner", machine_id: None, ip, detail }).await
    }

    /// Whether every machine is a live one that the person may see.
    async fn known(c: &mut PgConnection, ids: &[String]) -> Result<bool> {
        let n: i64 = sqlx::query("SELECT count(*) FROM infrastructure.machines WHERE id = ANY ($1::text[]::uuid[]) AND deleted_at IS NULL").bind(ids).fetch_one(c).await?.try_get(0)?;
        Ok(n as usize == ids.len())
    }

    async fn taken(c: &mut PgConnection, name: &str, but: Option<&str>) -> Result<bool> {
        Ok(sqlx::query("SELECT EXISTS (SELECT 1 FROM infrastructure.machine_groups WHERE deleted_at IS NULL AND lower(name) = lower($1) AND id IS DISTINCT FROM $2::uuid)").bind(name).bind(but).fetch_one(c).await?.try_get(0)?)
    }

    async fn enter(c: &mut PgConnection, group: &str, machines: &[String]) -> Result<()> {
        sqlx::query("INSERT INTO infrastructure.machine_group_members (group_id, machine_id, organization_id) SELECT $1::uuid, m, optermix.setting_org() FROM unnest($2::text[]::uuid[]) m ON CONFLICT DO NOTHING").bind(group).bind(machines).execute(c).await?;
        Ok(())
    }

    /// The labels of a machine are part of its record: whoever edits it from an older one is told.
    async fn touched(c: &mut PgConnection, ids: &[String]) -> Result<Vec<String>> {
        sqlx::query("UPDATE infrastructure.machines SET rev = rev + 1 WHERE id = ANY ($1::text[]::uuid[]) AND deleted_at IS NULL RETURNING optermix.uuid_to_wire(id, 'mc_', legacy_id)").bind(ids).fetch_all(c).await?.iter().map(|r| Ok(r.try_get(0)?)).collect()
    }

    async fn members(c: &mut PgConnection, group: &str) -> Result<Vec<String>> {
        sqlx::query("SELECT machine_id::text FROM infrastructure.machine_group_members WHERE group_id = $1::uuid").bind(group).fetch_all(c).await?.iter().map(|r| Ok(r.try_get(0)?)).collect()
    }

    fn uuids(ids: &[String]) -> Option<Vec<String>> {
        let mut v = ids.iter().map(|m| uuid_of(IdKind::Machine, m)).collect::<Option<Vec<_>>>()?;
        v.sort();
        v.dedup();
        Some(v)
    }

    pub fn create(pg: &Pg, scope: &Scope, name: &str, machines: &[String], ip: &str) -> Result<Done> {
        let Some(ids) = uuids(machines) else { return Ok(Done::NoMachine) };
        let (name, ip) = (name.to_owned(), ip.to_owned());
        pg.tx(scope, move |c| {
            Box::pin(async move {
                if !known(c, &ids).await? {
                    return Ok(Done::NoMachine);
                }
                if taken(c, &name, None).await? {
                    return Ok(Done::Taken);
                }
                let r = sqlx::query("INSERT INTO infrastructure.machine_groups (id, organization_id, name, created_at) VALUES (uuidv7(), optermix.setting_org(), $1, clock_timestamp()) RETURNING id::text, optermix.uuid_to_wire(id, 'mg_', NULL)").bind(&name).fetch_one(&mut *c).await?;
                let (id, wire): (String, String) = (r.try_get(0)?, r.try_get(1)?);
                enter(c, &id, &ids).await?;
                note(c, "machine_group_created", &wire, &ip, json!({"name": name, "machines": ids.len()})).await?;
                let other = touched(c, &ids).await?;
                Ok(Done::Yes(wire, other))
            })
        })
    }

    pub fn change(pg: &Pg, scope: &Scope, group: &str, to: Change, base_rev: u64, stepped_up: bool, ip: &str) -> Result<Done> {
        let Some(id) = uuid_of(IdKind::Group, group) else { return Ok(Done::NoGroup) };
        let ids = match to.machines.as_deref().map(uuids) {
            Some(None) => return Ok(Done::NoMachine),
            Some(v) => v,
            None => None,
        };
        let (group, ip, name) = (group.to_owned(), ip.to_owned(), to.name);
        let r = pg.tx(scope, move |c| {
            Box::pin(async move {
                let Some(r) = sqlx::query("SELECT rev FROM infrastructure.machine_groups WHERE id = $1::uuid AND deleted_at IS NULL FOR UPDATE").bind(&id).fetch_optional(&mut *c).await? else { return Ok(Done::NoGroup) };
                if r.try_get::<i64, _>(0)? as u64 != base_rev {
                    return Ok(Done::Changed);
                }
                if let Some(n) = &name
                    && taken(c, n, Some(&id)).await?
                {
                    return Ok(Done::Taken);
                }
                let (mut added, mut removed) = (0, 0);
                let before = members(c, &id).await?;
                if let Some(ids) = &ids {
                    if !known(c, ids).await? {
                        return Ok(Done::NoMachine);
                    }
                    let open: bool = sqlx::query(sqlx::AssertSqlSafe(format!("SELECT EXISTS (SELECT 1 FROM infrastructure.machine_grants g WHERE g.machine_group_id = $1::uuid AND {LIVE})"))).bind(&id).fetch_one(&mut *c).await?.try_get(0)?;
                    let new: i64 = sqlx::query("SELECT count(*) FROM unnest($2::text[]::uuid[]) m WHERE NOT EXISTS (SELECT 1 FROM infrastructure.machine_group_members x WHERE x.group_id = $1::uuid AND x.machine_id = m)").bind(&id).bind(ids).fetch_one(&mut *c).await?.try_get(0)?;
                    if open && new > 0 && !stepped_up {
                        return Ok(Done::StepUp);
                    }
                    removed = sqlx::query("DELETE FROM infrastructure.machine_group_members WHERE group_id = $1::uuid AND machine_id <> ALL ($2::text[]::uuid[])").bind(&id).bind(ids).execute(&mut *c).await?.rows_affected();
                    enter(c, &id, ids).await?;
                    added = new;
                }
                sqlx::query("UPDATE infrastructure.machine_groups SET name = coalesce($2, name), rev = rev + 1 WHERE id = $1::uuid").bind(&id).bind(&name).execute(&mut *c).await?;
                note(c, "machine_group_changed", &group, &ip, json!({"name": name, "added": added, "removed": removed})).await?;
                let after = members(c, &id).await?;
                // A new name concerns every machine, a new list those that came or went.
                let other: Vec<String> = before.iter().chain(&after).filter(|m| name.is_some() || !(before.contains(m) && after.contains(m))).cloned().collect();
                let other = touched(c, &other).await?;
                Ok(Done::Yes(group, other))
            })
        });
        match r {
            Err(e) if crate::store::grants::pg::one_client(&e) => Ok(Done::OtherClient),
            r => r,
        }
    }

    /// The group and the access given through it end; the machines stay.
    pub fn delete(pg: &Pg, scope: &Scope, group: &str, ip: &str) -> Result<Done> {
        let Some(id) = uuid_of(IdKind::Group, group) else { return Ok(Done::NoGroup) };
        let (group, ip) = (group.to_owned(), ip.to_owned());
        pg.tx(scope, move |c| {
            Box::pin(async move {
                if sqlx::query("UPDATE infrastructure.machine_groups SET deleted_at = clock_timestamp(), rev = rev + 1 WHERE id = $1::uuid AND deleted_at IS NULL").bind(&id).execute(&mut *c).await?.rows_affected() == 0 {
                    return Ok(Done::NoGroup);
                }
                let ended = sqlx::query("UPDATE infrastructure.machine_grants SET revoked_at = clock_timestamp(), rev = rev + 1 WHERE machine_group_id = $1::uuid AND revoked_at IS NULL").bind(&id).execute(&mut *c).await?.rows_affected();
                let before = members(c, &id).await?;
                sqlx::query("DELETE FROM infrastructure.machine_group_members WHERE group_id = $1::uuid").bind(&id).execute(&mut *c).await?;
                note(c, "machine_group_deleted", &group, &ip, json!({"grants_ended": ended})).await?;
                let other = touched(c, &before).await?;
                Ok(Done::Yes(group, other))
            })
        })
    }

    /// `was`: the tags as the caller saw them.
    pub fn tag(pg: &Pg, scope: &Scope, machine: &str, tags: Vec<String>, was: Vec<String>, ip: &str) -> Result<Done> {
        let Some(id) = uuid_of(IdKind::Machine, machine) else { return Ok(Done::NoMachine) };
        let (machine, ip) = (machine.to_owned(), ip.to_owned());
        pg.tx(scope, move |c| {
            Box::pin(async move {
                let Some(r) = sqlx::query("SELECT tags FROM infrastructure.machines WHERE id = $1::uuid AND deleted_at IS NULL FOR UPDATE").bind(&id).fetch_optional(&mut *c).await? else { return Ok(Done::NoMachine) };
                if r.try_get::<Vec<String>, _>(0)? != was {
                    return Ok(Done::Changed);
                }
                sqlx::query("UPDATE infrastructure.machines SET tags = $2, rev = rev + 1 WHERE id = $1::uuid").bind(&id).bind(&tags).execute(&mut *c).await?;
                write(c, Event { event: "machine_tagged", actor: "owner", machine_id: Some(&machine), ip: &ip, detail: json!({"tags": tags}) }).await?;
                Ok(Done::Yes(machine.clone(), vec![machine]))
            })
        })
    }
}
