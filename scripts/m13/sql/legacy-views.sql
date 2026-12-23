-- Tests only (scripts/m13/pg-suites.sh): the tables the Hub suites look into, in the shape SQLite has. Read by the superuser of a
-- throwaway server; never part of a migration. legacy.names is filled from gateway/src/store/audit.rs.
CREATE SCHEMA legacy;
CREATE FUNCTION legacy.ms(t timestamptz) RETURNS bigint LANGUAGE sql IMMUTABLE AS $$ SELECT (extract(epoch FROM t) * 1000)::bigint $$;
CREATE TABLE legacy.names (event text, stored text PRIMARY KEY);
CREATE VIEW legacy.audit AS
  SELECT extract(epoch FROM a.received_at)::bigint AS ts, coalesce(n.event, a.detail->>'legacy_event', a.event_type) AS event, coalesce(a.detail->>'text', a.detail->>'keys', '') AS detail,
         CASE a.actor_kind WHEN 'device' THEN 'device:' || (SELECT optermix.uuid_to_wire(d.id, 'dv_', d.legacy_id) FROM identity.devices d WHERE d.id = a.actor_device_id) WHEN 'user' THEN 'owner' ELSE a.actor_kind END AS actor,
         (SELECT optermix.uuid_to_wire(m.id, 'mc_', m.legacy_id) FROM infrastructure.machines m WHERE m.id = a.machine_id) AS machine_id, host(a.source_ip) AS ip
    FROM activity.security_audit_events a LEFT JOIN legacy.names n ON n.stored = a.event_type;
CREATE VIEW legacy.sessions AS SELECT token_hash AS id, (revoked_at IS NOT NULL)::int AS revoked FROM identity.authentication_sessions;
CREATE VIEW legacy.devices AS SELECT id AS uuid, optermix.uuid_to_wire(id, 'dv_', legacy_id) AS id, legacy.ms(expires_at) AS expires FROM identity.devices WHERE kind <> 'mobile';
CREATE VIEW legacy.mobile_devices AS
  SELECT optermix.uuid_to_wire(id, 'dv_', legacy_id) AS id, form, key_alg AS alg, public_key AS pubkey, key_store, to_json(scopes)::text AS scopes, revoked_reason, legacy.ms(created_at) AS created FROM identity.devices WHERE kind = 'mobile';
CREATE VIEW legacy.pairing_windows AS SELECT id AS uuid, optermix.uuid_to_wire(id, 'pw_', legacy_id) AS id, legacy.ms(expires_at) AS expires FROM identity.pairing_windows;
CREATE VIEW legacy.pairing_requests AS SELECT id AS uuid, optermix.uuid_to_wire(id, 'pr_', legacy_id) AS id, state, legacy.ms(expires_at) AS expires FROM identity.pairing_requests;
CREATE VIEW legacy.machines AS SELECT optermix.uuid_to_wire(id, 'mc_', legacy_id) AS id, owner_device_id AS owner_device FROM infrastructure.machines;
-- The suites move expiry times, and nothing else.
CREATE FUNCTION legacy.move() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN EXECUTE format('UPDATE identity.%I SET expires_at = to_timestamp($1 / 1000.0) WHERE id = $2', TG_TABLE_NAME) USING NEW.expires, OLD.uuid; RETURN NEW; END $$;
CREATE TRIGGER move INSTEAD OF UPDATE ON legacy.devices FOR EACH ROW EXECUTE FUNCTION legacy.move();
CREATE TRIGGER move INSTEAD OF UPDATE ON legacy.pairing_windows FOR EACH ROW EXECUTE FUNCTION legacy.move();
CREATE TRIGGER move INSTEAD OF UPDATE ON legacy.pairing_requests FOR EACH ROW EXECUTE FUNCTION legacy.move();
