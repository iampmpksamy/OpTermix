-- OpTermix central database, migration 0020 (M15-S1, #124): which key of the SSH vault is in use, and the organization keys wrapped by it.
-- Runs in one transaction as optermix_migrator. Never edit a migration that was released.
-- No key in the clear and no recovery kit is ever here: the vault process (gateway/src/vault) keeps the root key in a file of its own.
SET ROLE optermix_owner;
-- `id` is a hash of the root key. Waiting: made, and its recovery kit was not opened yet.
CREATE TABLE platform.vault_root_keys (id text PRIMARY KEY CHECK (id ~ '^[0-9a-f]{16}$'), made_at timestamptz NOT NULL, in_use_from timestamptz, retired_at timestamptz,
  CHECK (retired_at IS NULL OR retired_at >= in_use_from));
CREATE UNIQUE INDEX one_in_use ON platform.vault_root_keys ((true)) WHERE in_use_from IS NOT NULL AND retired_at IS NULL;
CREATE UNIQUE INDEX one_waiting ON platform.vault_root_keys ((true)) WHERE in_use_from IS NULL;
-- Nonce, 32 bytes, tag.
CREATE TABLE identity.organization_keys (organization_id uuid PRIMARY KEY REFERENCES identity.organizations, root_key_id text NOT NULL REFERENCES platform.vault_root_keys,
  wrapped bytea NOT NULL CHECK (octet_length(wrapped) = 60), created_at timestamptz NOT NULL, updated_at timestamptz NOT NULL);
DO $$ DECLARE t text; BEGIN
  FOREACH t IN ARRAY ARRAY['platform.vault_root_keys','identity.organization_keys'] LOOP
    EXECUTE format('ALTER TABLE %s ENABLE ROW LEVEL SECURITY', t); EXECUTE format('ALTER TABLE %s FORCE ROW LEVEL SECURITY', t);
    -- The Instance Administrator changes the root key and with it the wrapping of every organization's key; neither opens a credential.
    EXECUTE format('CREATE POLICY instance_admin ON %s FOR ALL TO optermix_app USING ((SELECT optermix.is_instance_admin())) WITH CHECK ((SELECT optermix.is_instance_admin()))', t);
    EXECUTE format('CREATE POLICY import ON %s FOR ALL TO optermix_migrator USING (true) WITH CHECK (true)', t);
    EXECUTE format('GRANT SELECT, INSERT, UPDATE, DELETE ON %s TO optermix_app', t);
    EXECUTE format('GRANT SELECT ON %s TO optermix_migrator', t);
  END LOOP; END $$;
-- Everybody signed in may know that there is a vault, and a member's Hub finds the key of the organization.
CREATE POLICY signed_in ON platform.vault_root_keys FOR SELECT TO optermix_app USING ((SELECT optermix.member_org()) IS NOT NULL);
CREATE POLICY own_organization ON identity.organization_keys FOR SELECT TO optermix_app USING (organization_id = (SELECT optermix.member_org()));
-- A person limited to some clients (0017) does not need the key of the whole organization.
CREATE POLICY client_limit_read ON identity.organization_keys AS RESTRICTIVE FOR SELECT TO optermix_app USING ((SELECT optermix.visible_clients()) IS NULL);
CREATE POLICY client_limit_update ON identity.organization_keys AS RESTRICTIVE FOR UPDATE TO optermix_app USING ((SELECT optermix.visible_clients()) IS NULL);
CREATE POLICY client_limit_delete ON identity.organization_keys AS RESTRICTIVE FOR DELETE TO optermix_app USING ((SELECT optermix.visible_clients()) IS NULL);
-- A change of the root key is a security change: after a rollback the retired one must not come back unseen.
CREATE FUNCTION platform.journal_vault_key_trg() RETURNS trigger LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE r platform.vault_root_keys; k text;
BEGIN
  IF TG_OP = 'DELETE' THEN r := OLD; ELSE r := NEW; END IF;
  k := CASE WHEN r.in_use_from IS NULL THEN NULL
            WHEN TG_OP = 'DELETE' THEN 'credential_vault_key_deleted'
            WHEN TG_OP = 'INSERT' OR OLD.in_use_from IS NULL THEN 'credential_vault_key_in_use'
            WHEN OLD.retired_at IS NULL AND NEW.retired_at IS NOT NULL THEN 'credential_vault_key_retired' END;
  IF k IS NULL THEN RETURN NULL; END IF;
  INSERT INTO platform.security_journal (kind, subject_table, subject_id, actor_user_id, detail)
  VALUES (k, 'platform.vault_root_keys', r.id, optermix.setting_user(), jsonb_build_object('op', TG_OP));
  RETURN NULL;
END $$;
CREATE TRIGGER security_journal AFTER INSERT OR UPDATE OR DELETE ON platform.vault_root_keys FOR EACH ROW EXECUTE FUNCTION platform.journal_vault_key_trg();
RESET ROLE;
