-- OpTermix central database, migration 0017 (M13 closing review, findings 6 and 7): what a person limited to some clients can see.
-- Runs in one transaction as optermix_migrator. Never edit a migration that was released.
-- 7. Being limited is a fact of its own. It was read from the rows of membership_clients, so taking the last client away from a
-- person showed them every client.
SET ROLE optermix_owner;
ALTER TABLE identity.memberships ADD COLUMN limited_to_clients boolean NOT NULL DEFAULT false;
GRANT CREATE ON SCHEMA optermix TO optermix_ctx;      -- only while the function is made
RESET ROLE;
UPDATE identity.memberships m SET limited_to_clients = true WHERE EXISTS (SELECT 1 FROM identity.membership_clients mc WHERE mc.membership_id = m.id);
SET ROLE optermix_ctx;
-- NULL: every client of the organization. An empty list: none.
CREATE OR REPLACE FUNCTION optermix.visible_clients() RETURNS uuid[] LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
  SELECT CASE WHEN bool_or(m.limited_to_clients OR mc.client_id IS NOT NULL) THEN coalesce(array_agg(mc.client_id) FILTER (WHERE mc.client_id IS NOT NULL), '{}') END
    FROM identity.memberships m LEFT JOIN identity.membership_clients mc ON mc.membership_id = m.id
   WHERE m.user_id = optermix.setting_user() AND m.organization_id = optermix.setting_org() AND m.status = 'active' AND m.revoked_at IS NULL $$;
RESET ROLE;
SET ROLE optermix_owner;
REVOKE CREATE ON SCHEMA optermix FROM optermix_ctx;
-- The first client limits the person. Only setting limited_to_clients to false again gives them everything back.
CREATE FUNCTION identity.limit_member_trg() RETURNS trigger LANGUAGE plpgsql SET search_path = pg_catalog AS $$
BEGIN
  UPDATE identity.memberships SET limited_to_clients = true WHERE id = NEW.membership_id AND NOT limited_to_clients;
  RETURN NULL;
END $$;
REVOKE EXECUTE ON FUNCTION identity.limit_member_trg() FROM PUBLIC;
CREATE TRIGGER limit_member AFTER INSERT OR UPDATE ON identity.membership_clients FOR EACH ROW EXECUTE FUNCTION identity.limit_member_trg();

-- 6. The policies of 0003 look at client_id where a table has one. Rows of the others were visible to a limited person whatever they
-- belonged to. Now they see such a row only through something they may see: a machine, a task, an entry, or themselves. What says
-- nothing of the kind is hidden. A test refuses a table of an organization that has neither client_id nor this policy.
DO $$ DECLARE r record; c text; BEGIN
  FOR r IN SELECT * FROM (VALUES
    ('activity.event_receipts',               'false'),
    ('activity.security_audit_events',        'actor_user_id = (SELECT optermix.setting_user())'),
    ('activity.session_recordings',           'EXISTS (SELECT 1 FROM activity.terminal_sessions x WHERE x.id = terminal_session_id)'),
    ('activity.source_streams',               'machine'),
    ('activity.terminal_sessions',            'machine'),
    ('identity.emergency_access',             'user_id = (SELECT optermix.setting_user())'),
    ('identity.memberships',                  'user_id = (SELECT optermix.setting_user())'),
    ('identity.service_identities',           'false'),
    ('infrastructure.clients',                'id = ANY (CAST((SELECT optermix.visible_clients()) AS uuid[]))'),
    ('infrastructure.machine_cores',          'machine'),
    ('infrastructure.machine_grants',         'grantee_user_id = (SELECT optermix.setting_user())'),
    ('infrastructure.machine_group_members',  'machine'),
    ('infrastructure.machine_links',          'machine'),
    ('infrastructure.machine_sightings',      'EXISTS (SELECT 1 FROM infrastructure.machines x WHERE x.id = linked_machine_id)'),
    ('infrastructure.projects',               'EXISTS (SELECT 1 FROM infrastructure.workspaces x WHERE x.id = workspace_id)'),
    ('infrastructure.space_layout_cache',     'machine'),
    ('infrastructure.ssh_connections',        'machine'),
    ('knowledge.knowledge_entry_sources',     'EXISTS (SELECT 1 FROM knowledge.knowledge_entries x WHERE x.id = entry_id)'),
    ('knowledge.knowledge_relationships',     'EXISTS (SELECT 1 FROM knowledge.knowledge_entries x WHERE x.id = from_entry_id) AND EXISTS (SELECT 1 FROM knowledge.knowledge_entries x WHERE x.id = to_entry_id)'),
    ('orchestration.approvals',               'addressed_to_user_id = (SELECT optermix.setting_user())'),
    ('orchestration.task_attempts',           'EXISTS (SELECT 1 FROM orchestration.tasks x WHERE x.id = task_id)'),
    ('orchestration.task_dependencies',       'EXISTS (SELECT 1 FROM orchestration.tasks x WHERE x.id = task_id) AND EXISTS (SELECT 1 FROM orchestration.tasks x WHERE x.id = depends_on)'),
    ('synchronization.event_outbox',          'false'),
    ('synchronization.operation_receipts',    'machine')) v(t, rule) LOOP
    c := CASE r.rule WHEN 'machine' THEN 'EXISTS (SELECT 1 FROM infrastructure.machines x WHERE x.id = machine_id)' ELSE r.rule END;
    c := format('(SELECT optermix.visible_clients()) IS NULL OR (%s)', c);
    -- Not for INSERT: what a limited person does is recorded like everybody's (0003 keeps it in the organization).
    EXECUTE format('CREATE POLICY client_limit_read ON %s AS RESTRICTIVE FOR SELECT TO optermix_app USING (%s)', r.t, c);
    EXECUTE format('CREATE POLICY client_limit_update ON %s AS RESTRICTIVE FOR UPDATE TO optermix_app USING (%s)', r.t, c);
    EXECUTE format('CREATE POLICY client_limit_delete ON %s AS RESTRICTIVE FOR DELETE TO optermix_app USING (%s)', r.t, c);
  END LOOP; END $$;
-- The start-up check knows the new trigger.
ALTER FUNCTION optermix.startup_problems() RENAME TO startup_problems_0016;
CREATE FUNCTION optermix.startup_problems() RETURNS SETOF text LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
  SELECT * FROM optermix.startup_problems_0016()
  UNION ALL SELECT 'the trigger limit_member on identity.membership_clients is missing or switched off'
   WHERE NOT EXISTS (SELECT 1 FROM pg_trigger g WHERE g.tgrelid = to_regclass('identity.membership_clients') AND g.tgname = 'limit_member' AND g.tgenabled IN ('O','A'))
$$;
REVOKE EXECUTE ON FUNCTION optermix.startup_problems() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION optermix.startup_problems() TO optermix_app, optermix_worker, optermix_migrator;
RESET ROLE;
