-- OpTermix central database, migration 0018 (M14-S2, #117): the permission to manage a NAS (Q13, owner 2026-12-11).
-- Runs in one transaction as optermix_migrator. Never edit a migration that was released.
-- It is a grant of its own, never part of another one, and it always ends. Nothing uses it before M20.
SET ROLE optermix_owner;
ALTER TABLE infrastructure.machine_grants DROP CONSTRAINT machine_grants_capabilities_check;
ALTER TABLE infrastructure.machine_grants ADD CONSTRAINT machine_grants_capabilities_check CHECK (capabilities <@ ARRAY['view','arrange','control','start','end','files','git',
    'commit','agent_answer','vault_use','files_write','tasks','approve','nas_admin']);
ALTER TABLE infrastructure.machine_grants ADD CONSTRAINT nas_admin_alone_and_ending CHECK (NOT ('nas_admin' = ANY (capabilities)) OR (capabilities = ARRAY['nas_admin'] AND expires_at IS NOT NULL));
RESET ROLE;
