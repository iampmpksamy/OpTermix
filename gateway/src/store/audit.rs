//! Security audit events: SQLite `audit`, PostgreSQL `activity.security_audit_events`. The Hub names an event as it does
//! today (`login`, `device_revoked`); PostgreSQL stores the names of design/database/EVENT-SCHEMA.md, and reading gives
//! today's names back, so what a client sees does not change.

use anyhow::Result;
use rusqlite::{Connection, params};

/// Today's name and the stored one. A name that is not here is stored as `hub.event.<name>`; the storage areas add theirs
/// as they move.
const NAMES: [(&str, &str); 66] = [
    ("setup", "hub.setup"),
    ("hub_renamed", "hub.renamed"),
    ("connectors_enabled", "hub.connectors.changed"),
    ("mobile_enabled", "hub.mobile.changed"),
    ("login", "auth.signin.succeeded"),
    ("login_failed", "auth.signin.failed"),
    ("reauth", "auth.stepup.granted"),
    ("reauth_failed", "auth.stepup.failed"),
    ("password_changed", "auth.password.changed"),
    ("password_change_failed", "auth.password.change_failed"),
    ("revoke", "auth.session.revoked"),
    ("prefs_changed", "preferences.changed"),
    ("device_connected", "device.connected"),
    ("device_renamed", "device.renamed"),
    ("device_revoked", "device.revoked"),
    ("device_rotated", "device.key.rotated"),
    ("pairing_window_opened", "device.pairing.window_opened"),
    ("pairing_window_closed", "device.pairing.window_closed"),
    ("pairing_requested", "device.pairing.requested"),
    ("pairing_approved", "device.paired"),
    ("pairing_denied", "device.pairing.denied"),
    ("pairing_bad_code", "device.pairing.bad_code"),
    ("pairing_replay", "device.pairing.replayed"),
    ("machine_added", "machine.added"),
    ("machine_updated", "machine.updated"),
    ("machine_reviewed", "machine.reviewed"),
    ("machine_rebound", "machine.rebound"),
    ("machine_merged", "machine.merged"),
    ("machine_forgotten", "machine.forgotten"),
    ("machine_identity_conflict", "machine.identity_conflict"),
    ("identity_conflict", "machine.link_conflict"),
    ("machine_imported", "machine.imported"),
    ("connector_limit", "machine.link_limited"),
    ("host_key_trusted", "ssh.hostkey.trusted"),
    ("host_key_untrusted", "ssh.hostkey.untrusted"),
    ("lease_taken", "terminal.control.taken"),
    ("lease_released", "terminal.control.released"),
    ("lease_expired", "terminal.control.expired"),
    ("input_refused", "terminal.input.refused"),
    ("terminal_started", "terminal.created"),
    ("terminal_ended", "terminal.ended"),
    ("terminal_start_refused", "terminal.start_refused"),
    ("workspace_op", "workspace.changed"),
    ("answer_sent", "agent.answer.sent"),
    ("file_changed", "file.changed"),
    ("git_changed", "git.changed"),
    ("mobile_bad_signature", "device.mobile.bad_signature"),
    ("mobile_unknown_device", "device.mobile.unknown_device"),
    ("db_migrated", "hub.database.migrated"),
    ("login_code_missing", "auth.signin.code_missing"),
    ("second_factor_added", "auth.factor.added"),
    ("second_factor_removed", "auth.factor.removed"),
    ("second_factor_reset", "auth.factor.reset"),
    ("recovery_code_used", "auth.recovery_code.used"),
    ("recovery_codes_renewed", "auth.recovery_code.renewed"),
    ("grant_issued", "grant.issued"),
    ("grant_revoked", "grant.revoked"),
    ("machine_tagged", "machine.tagged"),
    ("machine_group_created", "machine.group.created"),
    ("machine_group_changed", "machine.group.changed"),
    ("machine_group_deleted", "machine.group.deleted"),
    ("vault_kit_made", "vault.kit.made"),
    ("vault_kit_checked", "vault.kit.checked"),
    ("vault_key_changed", "vault.key.changed"),
    ("vault_opened", "vault.opened"),
    ("vault_emptied", "vault.emptied"),
];
const OTHER: &str = "hub.event.";

#[allow(dead_code)] // until the cutover (S4c)
pub fn stored_name(event: &str) -> String {
    NAMES.iter().find(|n| n.0 == event).map_or_else(|| format!("{OTHER}{event}"), |n| n.1.to_owned())
}

#[allow(dead_code)]
pub fn todays_name(stored: &str) -> String {
    NAMES.iter().find(|n| n.1 == stored).map_or_else(|| stored.strip_prefix(OTHER).unwrap_or(stored).to_owned(), |n| n.0.to_owned())
}

/// One event on its own.
pub fn record(db: &Connection, a: &crate::db::Audit<'_>) -> Result<()> {
    crate::db::audit(db, a)
}

/// How often a machine's core answered with another id since `since` (Unix seconds).
pub fn identity_conflicts(db: &Connection, machine_id: &str, since: u64) -> Result<u64> {
    let n: i64 = db.query_row("SELECT COUNT(*) FROM audit WHERE machine_id = ?1 AND ts > ?2 AND event IN ('identity_conflict', 'machine_identity_conflict')", params![machine_id, since as i64], |r| r.get(0))?;
    Ok(n as u64)
}

/// The newest `n` events: time (Unix seconds), name, detail.
pub fn tail(db: &Connection, n: usize) -> Result<Vec<(u64, String, String)>> {
    let mut q = db.prepare("SELECT ts, event, detail FROM audit ORDER BY rowid DESC LIMIT ?1")?;
    let rows = q.query_map(params![n as i64], |r| Ok((r.get::<_, i64>(0)? as u64, r.get(1)?, r.get(2)?)))?;
    Ok(rows.filter_map(Result::ok).collect())
}

#[allow(dead_code)] // until the cutover (S4c)
pub mod pg {
    use super::*;
    use crate::store::pg::{Pg, Scope};
    use crate::to_postgres::uuid_of;
    use anyhow::anyhow;
    use optermix_protocol::ids::IdKind;
    use serde_json::Value;
    use sqlx::Row as _;
    use sqlx::postgres::PgConnection;
    use std::str::FromStr;

    /// One event, named as today. The database sets its time and its place in the chain.
    pub struct Event<'a> {
        pub event: &'a str,
        /// `owner` (the scope's person), `device:<dv_>` or `system`.
        pub actor: &'a str,
        pub machine_id: Option<&'a str>,
        pub ip: &'a str,
        /// `{"text": …}` holds today's detail text where an event has no fields of its own.
        pub detail: Value,
    }

    /// Whether the event belongs to the Hub and not to an organization: its settings, and a sign-in that failed, because
    /// nobody has proved who they are.
    pub fn of_the_hub(event: &str) -> bool {
        matches!(event, "setup" | "db_migrated" | "hub_renamed" | "connectors_enabled" | "mobile_enabled" | "login_failed" | "login_code_missing")
    }

    fn outcome(event: &str) -> &'static str {
        match event {
            "pairing_bad_code" => "failure",
            "pairing_denied" | "pairing_replay" => "denied",
            e if e.ends_with("_failed") => "failure",
            "login_code_missing" | "input_refused" | "terminal_start_refused" | "mobile_bad_signature" | "mobile_unknown_device" => "denied",
            _ => "success",
        }
    }

    pub async fn write(c: &mut PgConnection, e: Event<'_>) -> Result<()> {
        let device = e.actor.strip_prefix("device:").map(|d| uuid_of(IdKind::Device, d).ok_or_else(|| anyhow!("not a device id"))).transpose()?;
        let machine = e.machine_id.map(|m| uuid_of(IdKind::Machine, m).ok_or_else(|| anyhow!("not a machine id"))).transpose()?;
        let actor = match e.actor {
            _ if device.is_some() => "device",
            "system" => "system",
            _ if matches!(e.event, "login_failed" | "login_code_missing") => "unknown",
            _ => "user",
        };
        sqlx::query(
            "INSERT INTO activity.security_audit_events (id, received_at, occurred_at, organization_id, event_type, outcome, actor_kind, actor_user_id, actor_device_id, machine_id, source_ip, detail)
             VALUES (uuidv7(), clock_timestamp(), clock_timestamp(), CASE WHEN $8 THEN NULL ELSE optermix.setting_org() END, $1, $2, $3, CASE WHEN $3 = 'user' THEN optermix.setting_user() END,
               $4::uuid, $5::uuid, $6::inet, $7::jsonb)",
        )
        .bind(stored_name(e.event))
        .bind(outcome(e.event))
        .bind(actor)
        .bind(device)
        .bind(machine)
        .bind(std::net::IpAddr::from_str(e.ip).ok().map(|i| i.to_string()))
        .bind(e.detail.to_string())
        .bind(of_the_hub(e.event))
        .execute(c)
        .await?;
        Ok(())
    }

    /// One event on its own, with today's detail text.
    pub fn record(pg: &Pg, scope: &Scope, a: &crate::db::Audit<'_>) -> Result<()> {
        let (event, actor, machine, ip, text) = (a.event.to_owned(), a.actor.to_owned(), a.machine_id.map(str::to_owned), a.ip.to_owned(), a.detail.to_owned());
        pg.tx(scope, move |c| {
            Box::pin(async move { write(c, Event { event: &event, actor: &actor, machine_id: machine.as_deref(), ip: &ip, detail: serde_json::json!({"text": text}) }).await })
        })
    }

    pub fn identity_conflicts(pg: &Pg, scope: &Scope, machine_id: &str, since: u64) -> Result<u64> {
        let Some(u) = uuid_of(IdKind::Machine, machine_id) else { return Ok(0) };
        pg.tx(scope, move |c| {
            Box::pin(async move {
                let r = sqlx::query(
                    "SELECT count(*) FROM activity.security_audit_events WHERE machine_id = $1::uuid AND received_at > to_timestamp($2)
                        AND coalesce(detail->>'legacy_event', event_type) IN ('identity_conflict', 'machine_identity_conflict', 'machine.link_conflict', 'machine.identity_conflict')",
                )
                .bind(u)
                .bind(since as i64)
                .fetch_one(c)
                .await?;
                Ok(r.try_get::<i64, _>(0)?.max(0) as u64)
            })
        })
    }

    pub fn tail(pg: &Pg, scope: &Scope, n: usize) -> Result<Vec<(u64, String, String)>> {
        pg.tx(scope, move |c| {
            Box::pin(async move {
                let rows = sqlx::query(
                    "SELECT extract(epoch FROM received_at)::bigint, coalesce(detail->>'legacy_event', event_type), coalesce(legacy_detail, detail->>'text', detail::text)
                       FROM activity.security_audit_events ORDER BY received_at DESC, id DESC LIMIT $1",
                )
                .bind(n as i64)
                .fetch_all(c)
                .await?;
                rows.iter().map(|r| Ok((r.try_get::<i64, _>(0)?.max(0) as u64, todays_name(&r.try_get::<String, _>(1)?), r.try_get(2)?))).collect()
            })
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn names_are_one_to_one() {
        let (a, b): (std::collections::BTreeSet<_>, std::collections::BTreeSet<_>) = NAMES.iter().copied().unzip();
        assert_eq!((a.len(), b.len()), (NAMES.len(), NAMES.len()));
    }

    #[test]
    fn every_event_on_postgres() {
        let Some(p) = crate::store::tests::postgres() else { return };
        let scope = p.scope.clone();
        for (event, _) in NAMES {
            pg::record(&p, &scope, &crate::db::Audit { event, detail: "every event", actor: "owner", machine_id: None, ip: "192.0.2.40" }).unwrap();
        }
        // The Hub's own events are not an organization's; the others come back with today's names.
        let got: Vec<String> = pg::tail(&p, &scope, NAMES.len()).unwrap().into_iter().filter(|e| e.2 == "every event").map(|e| e.1).collect();
        for (event, _) in NAMES.iter().filter(|(e, _)| !pg::of_the_hub(e)) {
            assert!(got.iter().any(|g| g == event), "{event}");
        }
    }
}
