-- OpTermix central database, migration 0005 (M13-S3, #108): the fixed roles, what a person may not change about
-- themselves, and emergency access with a second factor and an approval state (decision Q12).
-- Runs in one transaction as optermix_migrator (scripts/m13/pg-migrate.sh). Never edit a migration that was released.

-- The five organization roles (OD-9). An Instance Administrator is users.is_instance_admin, not a role.
INSERT INTO identity.roles (code, rank) VALUES ('owner', 50), ('admin', 40), ('operator', 30), ('viewer', 20), ('auditor', 10);

SET ROLE optermix_owner;
-- ---------- people and sessions ----------
ALTER TABLE identity.authentication_sessions
  ADD COLUMN revoked_by_user_id uuid REFERENCES identity.users,
  ADD COLUMN revoke_reason text,
  ADD CONSTRAINT assurance_level CHECK (assurance IN ('password', 'password+second_factor', 'passkey'));
-- The self_update policy lets a person change their own row; these columns decide what in it. Instance administration
-- and the account status are not among them.
REVOKE UPDATE ON identity.users FROM optermix_app, optermix_worker;
GRANT UPDATE (username, display_name, email, password_hash, password_changed_at, updated_at, rev) ON identity.users TO optermix_app;

-- ---------- organizations ----------
-- NULL = the default of Q12: an independent client organization needs its owner's approval, another does not.
ALTER TABLE identity.organizations ADD COLUMN emergency_needs_approval boolean;
-- The kind, the managing organization and the approval rule are not ordinary settings.
REVOKE UPDATE ON identity.organizations FROM optermix_app, optermix_worker;
GRANT UPDATE (name, slug, settings, updated_at, rev, deleted_at) ON identity.organizations TO optermix_app;

-- ---------- emergency access (Q12) ----------
-- A row is a request. It opens something only when approved, or when the organization needs no approval; the time
-- limit runs from that moment. audit_event_id is the event of the request.
ALTER TABLE identity.emergency_access
  ALTER COLUMN started_at DROP NOT NULL, ALTER COLUMN expires_at DROP NOT NULL,
  ADD COLUMN requested_at timestamptz NOT NULL,
  ADD COLUMN minutes int NOT NULL CHECK (minutes BETWEEN 1 AND 480),
  ADD COLUMN mfa_method text NOT NULL CHECK (mfa_method IN ('totp', 'recovery_code', 'passkey')),
  ADD COLUMN mfa_verified_at timestamptz NOT NULL,
  ADD COLUMN approval_state text NOT NULL CHECK (approval_state IN ('requested', 'approved', 'denied', 'not_required')),
  ADD COLUMN decided_by_user_id uuid REFERENCES identity.users,
  ADD COLUMN decided_at timestamptz,
  ADD COLUMN ended_by_user_id uuid REFERENCES identity.users,
  ADD CONSTRAINT mfa_fresh CHECK (mfa_verified_at <= requested_at AND mfa_verified_at > requested_at - interval '10 minutes'),
  ADD CONSTRAINT not_own_approval CHECK (decided_by_user_id <> user_id),
  ADD CONSTRAINT decision CHECK ((approval_state IN ('approved', 'denied')) = (decided_by_user_id IS NOT NULL) AND (decided_by_user_id IS NULL) = (decided_at IS NULL)),
  ADD CONSTRAINT open_only_when_allowed CHECK ((approval_state IN ('approved', 'not_required')) = (started_at IS NOT NULL) AND (started_at IS NULL) = (expires_at IS NULL));

-- The requester is not a member, so the organization's policy does not show them their own request.
CREATE POLICY own ON identity.emergency_access FOR SELECT TO optermix_app USING (user_id = optermix.setting_user());
-- What the functions below may do, as optermix_ctx. The request setting only narrows the rows; each function checks
-- the caller itself.
CREATE POLICY ctx_org ON identity.emergency_access FOR SELECT TO optermix_ctx USING (organization_id = optermix.setting_org());
CREATE POLICY ctx_insert ON identity.emergency_access FOR INSERT TO optermix_ctx WITH CHECK (user_id = optermix.setting_user());
CREATE POLICY ctx_update ON identity.emergency_access FOR UPDATE TO optermix_ctx
  USING (user_id = optermix.setting_user() OR organization_id = optermix.setting_org())
  WITH CHECK (user_id = optermix.setting_user() OR organization_id = optermix.setting_org());
GRANT INSERT ON identity.emergency_access TO optermix_ctx;
GRANT UPDATE (approval_state, decided_by_user_id, decided_at, started_at, expires_at, ended_at, ended_by_user_id) ON identity.emergency_access TO optermix_ctx;
CREATE POLICY ctx_rule ON identity.organizations FOR SELECT TO optermix_ctx USING (true);      -- these columns only:
GRANT SELECT (id, kind, emergency_needs_approval, deleted_at) ON identity.organizations TO optermix_ctx;
CREATE POLICY ctx_rule_set ON identity.organizations FOR UPDATE TO optermix_ctx USING (id = optermix.setting_org()) WITH CHECK (id = optermix.setting_org());
GRANT UPDATE (emergency_needs_approval) ON identity.organizations TO optermix_ctx;
CREATE POLICY ctx_chain ON activity.security_audit_events FOR SELECT TO optermix_ctx USING (true);   -- these columns only:
GRANT SELECT (organization_id, chain_seq, row_hash) ON activity.security_audit_events TO optermix_ctx;
CREATE POLICY ctx_insert ON activity.security_audit_events FOR INSERT TO optermix_ctx WITH CHECK (event_type LIKE 'emergency\_access.%');
GRANT INSERT ON activity.security_audit_events TO optermix_ctx;

GRANT CREATE ON SCHEMA optermix TO optermix_ctx;      -- only while these functions are made
RESET ROLE;
SET ROLE optermix_ctx;
CREATE OR REPLACE FUNCTION optermix.read_org(data_class text) RETURNS uuid LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
  SELECT coalesce(optermix.member_org(),
    (SELECT e.organization_id FROM identity.emergency_access e JOIN identity.users u ON u.id = e.user_id
      WHERE e.user_id = optermix.setting_user() AND e.organization_id = optermix.setting_org()
        AND u.is_instance_admin AND u.status = 'active' AND e.ended_at IS NULL
        AND e.approval_state IN ('approved', 'not_required')
        AND statement_timestamp() >= e.started_at AND statement_timestamp() < e.expires_at
        AND data_class = ANY (e.scope) LIMIT 1)) $$;

-- Is the caller an active owner of the organization in the request setting?
CREATE FUNCTION optermix.is_org_owner() RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
  SELECT EXISTS (SELECT 1 FROM identity.memberships m WHERE m.user_id = optermix.setting_user()
                    AND m.organization_id = optermix.member_org() AND m.role_code = 'owner') $$;

-- Adds one event to an organization's audit chain. Every writer of the chain takes this lock first. Internal.
CREATE FUNCTION optermix.audit_emergency(org uuid, what text, about jsonb, OUT id uuid, OUT at timestamptz) LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE me uuid := optermix.setting_user(); ph bytea; sq bigint; doc jsonb; BEGIN
  PERFORM pg_advisory_xact_lock(hashtextextended(org::text, 0));
  id := uuidv7(); at := clock_timestamp();
  SELECT a.row_hash, a.chain_seq INTO ph, sq FROM activity.security_audit_events a WHERE a.organization_id = org ORDER BY a.chain_seq DESC LIMIT 1;
  sq := coalesce(sq, 0) + 1;
  doc := jsonb_build_object('id', id, 'occurred_at_ms', (extract(epoch FROM at) * 1000)::bigint, 'organization_id', org,
           'event_type', what, 'outcome', 'success', 'actor_kind', 'user', 'actor_user_id', me, 'detail', about, 'chain_seq', sq);
  INSERT INTO activity.security_audit_events (id, received_at, occurred_at, organization_id, event_type, outcome, actor_kind, actor_user_id, detail, chain_seq, prev_hash, row_hash)
  VALUES (id, at, at, org, what, 'success', 'user', me, about, sq, ph, sha256(coalesce(ph, ''::bytea) || convert_to(doc::text, 'UTF8')));
END $$;

-- An active Instance Administrator asks. The Hub has checked the second factor and passes what it checked.
CREATE FUNCTION optermix.request_emergency_access(org uuid, reason text, minutes int, scope text[], mfa_method text, mfa_verified_at timestamptz) RETURNS uuid
  LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE me uuid := optermix.setting_user(); needs boolean; ev record; gid uuid := uuidv7(); BEGIN
  IF NOT EXISTS (SELECT 1 FROM identity.users u WHERE u.id = me AND u.is_instance_admin AND u.status = 'active') THEN
    RAISE EXCEPTION 'E_NOT_INSTANCE_ADMIN' USING ERRCODE = '42501'; END IF;
  IF mfa_method IS NULL OR mfa_verified_at IS NULL THEN RAISE EXCEPTION 'E_MFA_REQUIRED' USING ERRCODE = '42501'; END IF;
  SELECT coalesce(o.emergency_needs_approval, o.kind = 'client') INTO needs FROM identity.organizations o WHERE o.id = org AND o.deleted_at IS NULL;
  IF needs IS NULL THEN RAISE EXCEPTION 'E_NOT_FOUND' USING ERRCODE = 'P0002'; END IF;
  ev := optermix.audit_emergency(org, 'emergency_access.requested',
    jsonb_build_object('grant_id', gid, 'reason', reason, 'minutes', minutes, 'scope', scope, 'mfa_method', mfa_method, 'needs_approval', needs));
  INSERT INTO identity.emergency_access (id, organization_id, user_id, reason, scope, minutes, requested_at, mfa_method, mfa_verified_at,
    approval_state, started_at, expires_at, audit_event_id, audit_received_at)
  VALUES (gid, org, me, reason, scope, minutes, ev.at, mfa_method, mfa_verified_at, CASE WHEN needs THEN 'requested' ELSE 'not_required' END,
    CASE WHEN NOT needs THEN ev.at END, CASE WHEN NOT needs THEN ev.at + make_interval(mins => minutes) END, ev.id, ev.at);
  IF NOT needs THEN PERFORM optermix.audit_emergency(org, 'emergency_access.started', jsonb_build_object('grant_id', gid)); END IF;
  RETURN gid;
END $$;

-- An active owner of the organization, not the requester, decides within 24 hours. The time limit starts here.
CREATE FUNCTION optermix.decide_emergency_access(grant_id uuid, approve boolean) RETURNS void
  LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE me uuid := optermix.setting_user(); org uuid := optermix.member_org(); t timestamptz := clock_timestamp(); BEGIN
  IF approve IS NULL THEN RAISE EXCEPTION 'E_BAD_DECISION' USING ERRCODE = '22004'; END IF;
  IF NOT optermix.is_org_owner() THEN RAISE EXCEPTION 'E_NOT_ORG_OWNER' USING ERRCODE = '42501'; END IF;
  UPDATE identity.emergency_access e SET approval_state = CASE WHEN approve THEN 'approved' ELSE 'denied' END, decided_by_user_id = me, decided_at = t,
      started_at = CASE WHEN approve THEN t END, expires_at = CASE WHEN approve THEN t + make_interval(mins => e.minutes) END
   WHERE e.id = grant_id AND e.organization_id = org AND e.user_id <> me AND e.approval_state = 'requested' AND e.ended_at IS NULL
     AND e.requested_at > t - interval '24 hours';
  IF NOT FOUND THEN RAISE EXCEPTION 'E_NOT_FOUND' USING ERRCODE = 'P0002'; END IF;
  PERFORM optermix.audit_emergency(org, CASE WHEN approve THEN 'emergency_access.approved' ELSE 'emergency_access.denied' END, jsonb_build_object('grant_id', grant_id));
  IF approve THEN PERFORM optermix.audit_emergency(org, 'emergency_access.started', jsonb_build_object('grant_id', grant_id)); END IF;
END $$;

-- The requester or an owner of the organization ends it (or withdraws the request) at once.
CREATE FUNCTION optermix.end_emergency_access(grant_id uuid) RETURNS void LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE me uuid := optermix.setting_user(); org uuid; BEGIN
  UPDATE identity.emergency_access e SET ended_at = clock_timestamp(), ended_by_user_id = me
   WHERE e.id = grant_id AND e.ended_at IS NULL AND e.approval_state <> 'denied'
     AND (e.user_id = me OR (e.organization_id = optermix.member_org() AND optermix.is_org_owner()))
  RETURNING e.organization_id INTO org;
  IF org IS NULL THEN RAISE EXCEPTION 'E_NOT_FOUND' USING ERRCODE = 'P0002'; END IF;
  PERFORM optermix.audit_emergency(org, 'emergency_access.ended', jsonb_build_object('grant_id', grant_id));
END $$;

-- An owner sets whether their organization needs approval; NULL returns to the default.
CREATE FUNCTION optermix.set_emergency_approval(needs boolean) RETURNS void LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE org uuid := optermix.member_org(); BEGIN
  IF NOT optermix.is_org_owner() THEN RAISE EXCEPTION 'E_NOT_ORG_OWNER' USING ERRCODE = '42501'; END IF;
  UPDATE identity.organizations o SET emergency_needs_approval = needs WHERE o.id = org;
  PERFORM optermix.audit_emergency(org, 'emergency_access.rule_changed', jsonb_build_object('needs_approval', needs));
END $$;

REVOKE EXECUTE ON FUNCTION optermix.is_org_owner(), optermix.audit_emergency(uuid, text, jsonb),
  optermix.request_emergency_access(uuid, text, int, text[], text, timestamptz), optermix.decide_emergency_access(uuid, boolean),
  optermix.end_emergency_access(uuid), optermix.set_emergency_approval(boolean) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION optermix.is_org_owner(), optermix.request_emergency_access(uuid, text, int, text[], text, timestamptz),
  optermix.decide_emergency_access(uuid, boolean), optermix.end_emergency_access(uuid), optermix.set_emergency_approval(boolean) TO optermix_app;
RESET ROLE;
SET ROLE optermix_owner;
REVOKE CREATE ON SCHEMA optermix FROM optermix_ctx;
RESET ROLE;
