-- OpTermix central database, migration 0014 (M13-S10, #115): OC-16. People who work on a machine that the Hub itself runs or reaches
-- (route hub-core or hub-ssh) share one operating-system account there, so one can read what another does. Until people have
-- separate accounts (M17), such a machine is granted to people of ONE client only. People who are not limited to a client (the
-- organization's own staff) do not count. Runs in one transaction as optermix_migrator. Never edit a migration that was released.
SET ROLE optermix_owner;
-- The rule has to see every grant and membership, also those the person who changes something cannot see. Only the functions
-- below run as optermix_owner; nobody can sign in as it.
DO $$ DECLARE t text; BEGIN
  FOREACH t IN ARRAY ARRAY['infrastructure.machines','infrastructure.machine_grants','infrastructure.machine_group_members','identity.memberships','identity.membership_clients'] LOOP
    EXECUTE format('CREATE POLICY one_client_rule ON %s FOR SELECT TO optermix_owner USING (true)', t);
  END LOOP; END $$;
CREATE FUNCTION infrastructure.check_one_client(machine uuid) RETURNS void LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE n int;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM infrastructure.machines m WHERE m.id = machine AND m.route IN ('hub-core','hub-ssh') AND m.deleted_at IS NULL) THEN RETURN; END IF;
  -- Two grants at the same moment would not see each other.
  PERFORM pg_advisory_xact_lock(hashtextextended(machine::text, 7310914));
  SELECT count(DISTINCT c) INTO n FROM (
    SELECT mc.client_id AS c
      FROM infrastructure.machine_grants g
      JOIN identity.memberships p ON p.user_id = g.grantee_user_id AND p.organization_id = g.organization_id AND p.revoked_at IS NULL
      JOIN identity.membership_clients mc ON mc.membership_id = p.id
     WHERE g.revoked_at IS NULL AND (g.expires_at IS NULL OR g.expires_at > now())
       AND (g.machine_id = machine OR g.machine_group_id IN (SELECT x.group_id FROM infrastructure.machine_group_members x WHERE x.machine_id = machine))
    UNION ALL
    -- A machine that belongs to a client counts as that client, once a limited person may use it.
    SELECT m.client_id FROM infrastructure.machines m WHERE m.id = machine AND m.client_id IS NOT NULL) all_clients;
  IF n > 1 THEN
    RAISE EXCEPTION 'E_ONE_CLIENT: people of one client only may use a machine that the Hub runs or reaches itself' USING ERRCODE = '23514';
  END IF;
END $$;
REVOKE EXECUTE ON FUNCTION infrastructure.check_one_client(uuid) FROM PUBLIC;
-- Every change that can add a client to a machine: a grant, a group's member, a person's client, the machine's own client or route.
CREATE FUNCTION infrastructure.one_client_trg() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE m uuid;
BEGIN
  IF TG_TABLE_NAME = 'machines' THEN
    PERFORM infrastructure.check_one_client(NEW.id);
  ELSIF TG_TABLE_NAME = 'machine_group_members' THEN
    PERFORM infrastructure.check_one_client(NEW.machine_id);
  ELSIF TG_TABLE_NAME = 'machine_grants' THEN
    FOR m IN SELECT NEW.machine_id WHERE NEW.machine_id IS NOT NULL UNION SELECT x.machine_id FROM infrastructure.machine_group_members x WHERE x.group_id = NEW.machine_group_id ORDER BY 1 LOOP
      PERFORM infrastructure.check_one_client(m);
    END LOOP;
  ELSE                                         -- memberships, membership_clients: everything that person may use
    FOR m IN SELECT DISTINCT coalesce(g.machine_id, x.machine_id) FROM identity.memberships p
               JOIN infrastructure.machine_grants g ON g.grantee_user_id = p.user_id AND g.organization_id = p.organization_id AND g.revoked_at IS NULL
               LEFT JOIN infrastructure.machine_group_members x ON x.group_id = g.machine_group_id
              WHERE p.id = CASE WHEN TG_TABLE_NAME = 'memberships' THEN (to_jsonb(NEW)->>'id')::uuid ELSE (to_jsonb(NEW)->>'membership_id')::uuid END AND coalesce(g.machine_id, x.machine_id) IS NOT NULL ORDER BY 1 LOOP
      PERFORM infrastructure.check_one_client(m);
    END LOOP;
  END IF;
  RETURN NULL;
END $$;
REVOKE EXECUTE ON FUNCTION infrastructure.one_client_trg() FROM PUBLIC;
CREATE TRIGGER one_client AFTER INSERT OR UPDATE ON infrastructure.machine_grants FOR EACH ROW EXECUTE FUNCTION infrastructure.one_client_trg();
CREATE TRIGGER one_client AFTER INSERT OR UPDATE ON infrastructure.machine_group_members FOR EACH ROW EXECUTE FUNCTION infrastructure.one_client_trg();
CREATE TRIGGER one_client AFTER INSERT OR UPDATE ON identity.membership_clients FOR EACH ROW EXECUTE FUNCTION infrastructure.one_client_trg();
CREATE TRIGGER one_client AFTER UPDATE OF revoked_at ON identity.memberships FOR EACH ROW EXECUTE FUNCTION infrastructure.one_client_trg();
CREATE TRIGGER one_client AFTER UPDATE OF client_id, route, deleted_at ON infrastructure.machines FOR EACH ROW WHEN (OLD.client_id IS DISTINCT FROM NEW.client_id OR OLD.route <> NEW.route OR OLD.deleted_at IS DISTINCT FROM NEW.deleted_at)
  EXECUTE FUNCTION infrastructure.one_client_trg();
RESET ROLE;
