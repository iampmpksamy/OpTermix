//! The keys of the SSH vault as the database knows them (M15-S1, #124): `platform.vault_root_keys` and `identity.organization_keys`.
//! Ids and wrapped keys only. PostgreSQL only. The rules are in `crate::vault_api`.

#[derive(Clone, Debug, PartialEq)]
pub struct RootRow {
    pub id: String,
    /// Unix milliseconds.
    pub made: u64,
}

#[derive(Clone, Debug, Default, PartialEq)]
pub struct Roots {
    pub in_use: Option<RootRow>,
    /// Its recovery kit was not opened yet.
    pub waiting: Option<RootRow>,
}

/// An organization (as a uuid) and its key, wrapped.
pub type OrgKey = (String, Vec<u8>);

pub mod pg {
    use super::*;
    use crate::store::audit::pg::{Event, write};
    use crate::store::pg::{Pg, Scope};
    use anyhow::Result;
    use serde_json::json;
    use sqlx::Row as _;

    pub fn roots(pg: &Pg, scope: &Scope) -> Result<Roots> {
        pg.tx(scope, move |c| {
            Box::pin(async move {
                let rows = sqlx::query("SELECT id, (extract(epoch FROM made_at) * 1000)::bigint, in_use_from IS NOT NULL FROM platform.vault_root_keys WHERE retired_at IS NULL").fetch_all(c).await?;
                let mut out = Roots::default();
                for r in rows {
                    let row = RootRow { id: r.try_get(0)?, made: r.try_get::<i64, _>(1)?.max(0) as u64 };
                    *(if r.try_get(2)? { &mut out.in_use } else { &mut out.waiting }) = Some(row);
                }
                Ok(out)
            })
        })
    }

    /// `id` waits for its kit to be opened, in place of whichever waited before.
    pub fn wait(pg: &Pg, scope: &Scope, id: &str, made: u64, ip: &str) -> Result<()> {
        let (id, ip) = (id.to_owned(), ip.to_owned());
        pg.tx(scope, move |c| {
            Box::pin(async move {
                sqlx::query("DELETE FROM platform.vault_root_keys WHERE in_use_from IS NULL").execute(&mut *c).await?;
                sqlx::query("INSERT INTO platform.vault_root_keys (id, made_at) VALUES ($1, to_timestamp($2::bigint / 1000.0))").bind(&id).bind(made as i64).execute(&mut *c).await?;
                write(c, Event { event: "vault_kit_made", actor: "owner", machine_id: None, ip: &ip, detail: json!({"vault_key_id": id}) }).await
            })
        })
    }

    /// The organization of the caller, and the keys of every organization that `root` wraps.
    pub fn org_keys(pg: &Pg, scope: &Scope, root: Option<&str>) -> Result<(String, Vec<OrgKey>)> {
        let root = root.map(str::to_owned);
        pg.tx(scope, move |c| {
            Box::pin(async move {
                let own = sqlx::query("SELECT optermix.member_org()::text").fetch_one(&mut *c).await?.try_get(0)?;
                let keys = sqlx::query("SELECT organization_id::text, wrapped FROM identity.organization_keys WHERE root_key_id = $1 ORDER BY 1").bind(root).fetch_all(c).await?;
                Ok((own, keys.iter().map(|r| Ok((r.try_get(0)?, r.try_get(1)?))).collect::<Result<_>>()?))
            })
        })
    }

    /// `to`, which waited, takes over from `from` with the same organization keys under it. False: the database moved on meanwhile, and
    /// nothing was changed.
    pub fn take_over(pg: &Pg, scope: &Scope, from: Option<&str>, to: &str, keys: Vec<OrgKey>, ip: &str) -> Result<bool> {
        let (from, to, ip) = (from.map(str::to_owned), to.to_owned(), ip.to_owned());
        pg.tx(scope, move |c| {
            Box::pin(async move {
                // Nobody adds an organization key while they change hands.
                sqlx::query("LOCK TABLE platform.vault_root_keys, identity.organization_keys IN SHARE ROW EXCLUSIVE MODE").execute(&mut *c).await?;
                let now = sqlx::query(
                    "SELECT (SELECT id FROM platform.vault_root_keys WHERE in_use_from IS NOT NULL AND retired_at IS NULL), (SELECT id FROM platform.vault_root_keys WHERE in_use_from IS NULL),
                            ARRAY(SELECT organization_id::text FROM identity.organization_keys ORDER BY 1)",
                )
                .fetch_one(&mut *c)
                .await?;
                let (in_use, waiting, orgs): (Option<String>, Option<String>, Vec<String>) = (now.try_get(0)?, now.try_get(1)?, now.try_get(2)?);
                let mut given: Vec<&String> = keys.iter().map(|k| &k.0).collect();
                given.sort();
                if in_use != from || waiting.as_deref() != Some(&to) || (from.is_some() && !given.into_iter().eq(orgs.iter())) {
                    return Ok(false);
                }
                sqlx::query("UPDATE platform.vault_root_keys SET retired_at = clock_timestamp() WHERE id = $1").bind(&from).execute(&mut *c).await?;
                sqlx::query("UPDATE platform.vault_root_keys SET in_use_from = clock_timestamp() WHERE id = $1").bind(&to).execute(&mut *c).await?;
                for (org, wrapped) in &keys {
                    sqlx::query(
                        "INSERT INTO identity.organization_keys (organization_id, root_key_id, wrapped, created_at, updated_at) VALUES ($1::uuid, $2, $3, clock_timestamp(), clock_timestamp())
                         ON CONFLICT (organization_id) DO UPDATE SET root_key_id = excluded.root_key_id, wrapped = excluded.wrapped, updated_at = excluded.updated_at",
                    )
                    .bind(org)
                    .bind(&to)
                    .bind(wrapped)
                    .execute(&mut *c)
                    .await?;
                }
                write(c, Event { event: "vault_key_changed", actor: "owner", machine_id: None, ip: &ip, detail: json!({"vault_key_id": to, "before": from}) }).await?;
                Ok(true)
            })
        })
    }

    /// The vault is empty and off again: the wrapped keys go, and with them whatever they protect.
    pub fn give_up(pg: &Pg, scope: &Scope, root: &str, ip: &str) -> Result<bool> {
        let (root, ip) = (root.to_owned(), ip.to_owned());
        pg.tx(scope, move |c| {
            Box::pin(async move {
                if sqlx::query("UPDATE platform.vault_root_keys SET retired_at = clock_timestamp() WHERE id = $1 AND in_use_from IS NOT NULL AND retired_at IS NULL").bind(&root).execute(&mut *c).await?.rows_affected() == 0 {
                    return Ok(false);
                }
                sqlx::query("DELETE FROM identity.organization_keys WHERE root_key_id = $1").bind(&root).execute(&mut *c).await?;
                write(c, Event { event: "vault_emptied", actor: "owner", machine_id: None, ip: &ip, detail: json!({"vault_key_id": root}) }).await?;
                Ok(true)
            })
        })
    }

    pub fn note(pg: &Pg, scope: &Scope, event: &'static str, root: &str, ip: &str) -> Result<()> {
        let (root, ip) = (root.to_owned(), ip.to_owned());
        pg.tx(scope, move |c| Box::pin(async move { write(c, Event { event, actor: "owner", machine_id: None, ip: &ip, detail: json!({"vault_key_id": root}) }).await }))
    }
}
