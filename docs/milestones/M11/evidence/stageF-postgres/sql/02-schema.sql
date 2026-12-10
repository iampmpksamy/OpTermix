-- M11 stage F prototype: a representative subset of design/database/POSTGRESQL-SCHEMA.md
-- (sections 6.1 to 6.7) and VECTOR-SEARCH.md section 3, made runnable.
-- Differences from the design sketch are marked "PROTO:" and listed in POSTGRES-PROTOTYPE-RESULTS.md.
SET ROLE optermix_owner;

-- ---------- identity (6.1) ----------
CREATE TABLE identity.organizations (id uuid PRIMARY KEY, name text NOT NULL, slug text NOT NULL UNIQUE,
  kind text NOT NULL DEFAULT 'standard' CHECK (kind IN ('standard','client')),          -- OD-4
  managing_organization_id uuid REFERENCES identity.organizations,                       -- grouping only; grants no access
  settings jsonb NOT NULL DEFAULT '{}', created_at timestamptz NOT NULL, updated_at timestamptz NOT NULL,
  rev bigint NOT NULL DEFAULT 1, deleted_at timestamptz,
  CHECK (managing_organization_id IS NULL OR kind = 'client'),                           -- PROTO: only a client org is managed
  CHECK (managing_organization_id IS DISTINCT FROM id));
CREATE TABLE identity.users (id uuid PRIMARY KEY, username text NOT NULL, display_name text, email text,
  password_hash text, password_changed_at timestamptz, is_instance_admin boolean NOT NULL DEFAULT false,
  status text NOT NULL CHECK (status IN ('active','suspended','removed')),
  created_at timestamptz NOT NULL, updated_at timestamptz NOT NULL, rev bigint NOT NULL DEFAULT 1);
CREATE UNIQUE INDEX users_username ON identity.users (lower(username));
CREATE TABLE identity.service_identities (id uuid PRIMARY KEY, organization_id uuid NOT NULL REFERENCES identity.organizations,
  name text NOT NULL, token_hash text NOT NULL UNIQUE, scopes text[] NOT NULL, created_by uuid REFERENCES identity.users,
  created_at timestamptz NOT NULL, expires_at timestamptz NOT NULL, revoked_at timestamptz);
CREATE TABLE identity.roles (code text PRIMARY KEY CHECK (code IN ('owner','admin','operator','viewer','auditor')), rank int NOT NULL);
CREATE TABLE identity.role_permissions (role_code text REFERENCES identity.roles, permission text NOT NULL, PRIMARY KEY (role_code, permission));
CREATE TABLE identity.memberships (id uuid PRIMARY KEY, organization_id uuid NOT NULL REFERENCES identity.organizations,
  user_id uuid NOT NULL REFERENCES identity.users, role_code text NOT NULL REFERENCES identity.roles,
  status text NOT NULL CHECK (status IN ('active','suspended')), invited_by uuid REFERENCES identity.users,
  created_at timestamptz NOT NULL, revoked_at timestamptz, rev bigint NOT NULL DEFAULT 1, UNIQUE (organization_id, user_id));

-- ---------- infrastructure (6.2), clients first: membership_clients refers to them ----------
CREATE TABLE infrastructure.clients (id uuid PRIMARY KEY, organization_id uuid NOT NULL REFERENCES identity.organizations,
  name text NOT NULL, settings jsonb NOT NULL DEFAULT '{}', created_at timestamptz NOT NULL, rev bigint NOT NULL DEFAULT 1, deleted_at timestamptz,
  UNIQUE (id, organization_id));                                                         -- PROTO: target of composite keys
CREATE TABLE identity.membership_clients (membership_id uuid REFERENCES identity.memberships, client_id uuid
  REFERENCES infrastructure.clients, organization_id uuid NOT NULL, PRIMARY KEY (membership_id, client_id));
CREATE TABLE identity.devices (id uuid PRIMARY KEY, user_id uuid NOT NULL REFERENCES identity.users,
  kind text NOT NULL CHECK (kind IN ('desktop','server','mobile')), form text CHECK (form IN ('phone','tablet','watch')),
  capability_class text NOT NULL CHECK (capability_class IN ('full','handheld','glance')),
  name text NOT NULL, os text NOT NULL, os_version text, model text, arch text, app_version text NOT NULL, connector_version text,
  key_alg text NOT NULL CHECK (key_alg IN ('ed25519','p256')), public_key bytea NOT NULL UNIQUE, public_key_fpr text NOT NULL,
  CHECK ((key_alg = 'ed25519' AND octet_length(public_key) = 32) OR (key_alg = 'p256' AND octet_length(public_key) = 65)),
  prev_public_key bytea, prev_valid_until timestamptz, key_store text NOT NULL, scopes text[] NOT NULL,
  capabilities jsonb NOT NULL DEFAULT '{}', approved_at timestamptz NOT NULL, approved_by_user_id uuid REFERENCES identity.users,
  approved_by_session_hash text, key_rotated_at timestamptz, expires_at timestamptz NOT NULL, last_seen_at timestamptz,
  last_ip inet, reauth_until timestamptz, revoked_at timestamptz, revoked_reason text, created_at timestamptz NOT NULL, rev bigint NOT NULL DEFAULT 1);
CREATE TABLE identity.authentication_sessions (token_hash text PRIMARY KEY, user_id uuid NOT NULL REFERENCES identity.users,
  device_id uuid REFERENCES identity.devices, assurance text NOT NULL DEFAULT 'password', csrf text NOT NULL, created_at timestamptz NOT NULL,
  last_seen_at timestamptz NOT NULL, expires_at timestamptz NOT NULL, reauth_until timestamptz, user_agent text NOT NULL, address inet, revoked_at timestamptz);
CREATE INDEX sessions_user ON identity.authentication_sessions (user_id) WHERE revoked_at IS NULL;
CREATE TABLE identity.pairing_windows (id uuid PRIMARY KEY, opened_by_user_id uuid REFERENCES identity.users,
  opened_by_session_hash text NOT NULL, code_hash text NOT NULL, created_at timestamptz NOT NULL,
  expires_at timestamptz NOT NULL, failures int NOT NULL DEFAULT 0, closed_at timestamptz);
CREATE TABLE identity.device_request_nonces (device_id uuid REFERENCES identity.devices, nonce text, expires_at timestamptz NOT NULL, PRIMARY KEY (device_id, nonce));
CREATE INDEX device_nonces_expiry ON identity.device_request_nonces (expires_at);
CREATE TABLE identity.user_preferences (user_id uuid REFERENCES identity.users, key text, value jsonb NOT NULL, rev bigint NOT NULL,
  updated_at timestamptz NOT NULL, updated_by text NOT NULL, PRIMARY KEY (user_id, key));

-- PROTO: the design's line for workspaces puts "created_at ..., rev ..., deleted_at ...);" inside a
-- "--" comment, so the statement as printed does not parse. Columns restored here.
CREATE TABLE infrastructure.workspaces (id uuid PRIMARY KEY, organization_id uuid NOT NULL REFERENCES identity.organizations,
  client_id uuid REFERENCES infrastructure.clients, name text NOT NULL,
  kind text NOT NULL DEFAULT 'shared' CHECK (kind IN ('shared','personal')), owner_user_id uuid REFERENCES identity.users,
  history_authorized_by uuid, history_authorized_at timestamptz,
  created_at timestamptz NOT NULL, rev bigint NOT NULL DEFAULT 1, deleted_at timestamptz);
CREATE TABLE infrastructure.machines (id uuid PRIMARY KEY, organization_id uuid NOT NULL REFERENCES identity.organizations,
  client_id uuid REFERENCES infrastructure.clients,
  owner_user_id uuid REFERENCES identity.users, owner_device_id uuid REFERENCES identity.devices, display_name text NOT NULL,
  role text NOT NULL CHECK (role IN ('hub-container','desktop','server','nas-host','ssh-server')),
  route text NOT NULL CHECK (route IN ('hub-core','hub-ssh','connector','agent','none')),
  core_id text CHECK (core_id ~ '^[0-9a-f]{32}$'), core_name text, core_version text, os text, arch text, hostname text,
  app_version text, capabilities jsonb NOT NULL DEFAULT '{}', roots jsonb NOT NULL DEFAULT '[]',
  state text NOT NULL DEFAULT 'offline', state_since timestamptz, why text, identity_note text,
  reviewed boolean NOT NULL DEFAULT false, created_at timestamptz NOT NULL, last_seen_at timestamptz, rev bigint NOT NULL DEFAULT 1, deleted_at timestamptz,
  UNIQUE (id, organization_id));                                                         -- PROTO: target of composite keys
CREATE UNIQUE INDEX machines_core ON infrastructure.machines (core_id) WHERE deleted_at IS NULL AND core_id IS NOT NULL;
CREATE TABLE identity.pairing_requests (id uuid PRIMARY KEY, window_id uuid NOT NULL REFERENCES identity.pairing_windows,
  public_key bytea NOT NULL, public_key_fpr text NOT NULL, nonce text NOT NULL UNIQUE, name text NOT NULL, kind text NOT NULL,
  os text NOT NULL, arch text NOT NULL, app_version text NOT NULL, connector_version text NOT NULL, key_store text NOT NULL,
  core_id text NOT NULL, core_name text NOT NULL, core_version text NOT NULL, mobile jsonb, source_ip inet,
  created_at timestamptz NOT NULL, expires_at timestamptz NOT NULL,
  state text NOT NULL CHECK (state IN ('pending','approved','denied','expired','claimed')), deny_reason text,
  device_id uuid REFERENCES identity.devices, machine_id uuid REFERENCES infrastructure.machines);
CREATE TABLE infrastructure.machine_cores (core_id text PRIMARY KEY, organization_id uuid NOT NULL,
  machine_id uuid NOT NULL REFERENCES infrastructure.machines, first_seen_at timestamptz NOT NULL, last_seen_at timestamptz NOT NULL, retired_at timestamptz);
CREATE TABLE infrastructure.machine_sightings (id uuid PRIMARY KEY, organization_id uuid NOT NULL,
  seen_by uuid NOT NULL REFERENCES infrastructure.machines, alias text NOT NULL, core_id text, host text, target text,
  version text, state text, last_seen_at timestamptz NOT NULL, status text NOT NULL CHECK (status IN ('new','linked','ignored','imported')),
  linked_machine_id uuid REFERENCES infrastructure.machines, UNIQUE (seen_by, alias));
CREATE TABLE infrastructure.space_layout_cache (machine_id uuid PRIMARY KEY REFERENCES infrastructure.machines,
  organization_id uuid NOT NULL, core_id text NOT NULL, version bigint NOT NULL, value jsonb NOT NULL,
  sha256 text NOT NULL, fetched_at timestamptz NOT NULL);
CREATE TABLE infrastructure.machine_groups (id uuid PRIMARY KEY, organization_id uuid NOT NULL, client_id uuid,
  name text NOT NULL, created_at timestamptz NOT NULL, rev bigint NOT NULL DEFAULT 1, deleted_at timestamptz);
-- machine_grants exactly as the design (plain foreign keys): check 4 shows what that allows.
CREATE TABLE infrastructure.machine_grants (id uuid PRIMARY KEY, organization_id uuid NOT NULL,
  machine_id uuid REFERENCES infrastructure.machines, machine_group_id uuid REFERENCES infrastructure.machine_groups,
  grantee_user_id uuid REFERENCES identity.users, grantee_service_identity_id uuid REFERENCES identity.service_identities,
  capabilities text[] NOT NULL CHECK (capabilities <@ ARRAY['view','arrange','control','start','end','files','git',
    'commit','agent_answer','vault_use','files_write','tasks','approve']),
  issued_by uuid NOT NULL REFERENCES identity.users, issued_at timestamptz NOT NULL, expires_at timestamptz,
  revoked_at timestamptz, reason text, rev bigint NOT NULL DEFAULT 1, CHECK (num_nonnulls(machine_id, machine_group_id) = 1),
  CHECK (num_nonnulls(grantee_user_id, grantee_service_identity_id) = 1));
CREATE INDEX grants_lookup ON infrastructure.machine_grants (organization_id, grantee_user_id, machine_id) WHERE revoked_at IS NULL;
CREATE TABLE infrastructure.machine_links (id uuid PRIMARY KEY, organization_id uuid NOT NULL, machine_id uuid NOT NULL REFERENCES infrastructure.machines,
  link_kind text NOT NULL CHECK (link_kind IN ('hub-core','hub-ssh','connector','agent')),
  device_id uuid REFERENCES identity.devices, machine_public_key bytea, machine_key_fpr text, agent_version text,
  last_heartbeat_at timestamptz, created_at timestamptz NOT NULL, revoked_at timestamptz);
CREATE TABLE infrastructure.ssh_connections (id uuid PRIMARY KEY, organization_id uuid NOT NULL,
  machine_id uuid NOT NULL REFERENCES infrastructure.machines, mode text NOT NULL CHECK (mode IN ('A','B')),
  hub_alias text, host text, port int, username text, jump_connection_id uuid REFERENCES infrastructure.ssh_connections,
  host_key_fpr text, host_key_confirmed_at timestamptz,
  credential_reference_id uuid,                     -- PROTO: credential_references not built, so no foreign key
  relay_link_id uuid REFERENCES infrastructure.machine_links, rev bigint NOT NULL DEFAULT 1);

-- ---------- synchronization (6.3) ----------
CREATE TABLE synchronization.event_outbox (id uuid PRIMARY KEY, organization_id uuid NOT NULL,
  destination text NOT NULL CHECK (destination IN ('webhook','push','second_brain','export')), destination_id uuid,
  idempotency_key text NOT NULL UNIQUE, payload jsonb NOT NULL, created_at timestamptz NOT NULL,
  available_at timestamptz NOT NULL, attempts int NOT NULL DEFAULT 0, locked_until timestamptz, delivered_at timestamptz, last_error text);
CREATE INDEX outbox_ready ON synchronization.event_outbox (available_at) WHERE delivered_at IS NULL;
CREATE TABLE synchronization.operation_receipts (op_id text PRIMARY KEY, organization_id uuid, actor text NOT NULL,
  machine_id uuid, kind text NOT NULL, created_at timestamptz NOT NULL, status text NOT NULL, result jsonb, payload_sha256 text NOT NULL);

-- ---------- activity (6.4) ----------
CREATE TABLE activity.activity_events (event_id uuid NOT NULL, received_at timestamptz NOT NULL,
  occurred_at timestamptz NOT NULL, clock_quality text NOT NULL CHECK (clock_quality IN ('ok','skewed','unknown')),
  clock_skew_ms int, schema_version smallint NOT NULL, event_type text NOT NULL, organization_id uuid NOT NULL, client_id uuid, workspace_id uuid, project_id uuid,
  actor_user_id uuid, actor_service_id uuid, source_device_id uuid, execution_machine_id uuid, attribution jsonb NOT NULL,
  terminal_session_id uuid, agent_session_id uuid, workflow_run_id uuid, task_id uuid, approval_id uuid,
  trace_id text, span_id text, parent_span_id text, source_stream text NOT NULL, source_epoch text NOT NULL, source_seq bigint NOT NULL,
  capture_method text NOT NULL, status text NOT NULL, redaction_applied boolean NOT NULL,
  payload jsonb NOT NULL, search_text text,
  search_tsv tsvector GENERATED ALWAYS AS (to_tsvector('simple', coalesce(search_text, ''))) STORED,
  batch_id uuid NOT NULL, ingest_seq bigint,
  PRIMARY KEY (event_id, received_at)) PARTITION BY RANGE (received_at);
CREATE INDEX ae_org_time ON activity.activity_events (organization_id, occurred_at DESC);
CREATE INDEX ae_machine ON activity.activity_events (organization_id, execution_machine_id, occurred_at DESC);
CREATE INDEX ae_type ON activity.activity_events (organization_id, event_type, occurred_at DESC);
CREATE INDEX ae_source ON activity.activity_events (source_stream, source_epoch, source_seq);
CREATE INDEX ae_fts ON activity.activity_events USING gin (search_tsv);
CREATE INDEX ae_git_repo ON activity.activity_events ((payload->>'repository')) WHERE event_type LIKE 'git.%';
CREATE INDEX ae_payload ON activity.activity_events USING gin (payload jsonb_path_ops);   -- PROTO: check 6
-- Monthly partitions on receive time; the Hub job would create them two months ahead (section 8).
DO $$ DECLARE m date; BEGIN
  FOR m IN SELECT generate_series(date '2026-10-01', date '2027-02-01', interval '1 month')::date LOOP
    EXECUTE format('CREATE TABLE activity.%I PARTITION OF activity.activity_events FOR VALUES FROM (%L) TO (%L)',
      'activity_events_' || to_char(m, 'YYYYMM'), m, (m + interval '1 month')::date);
  END LOOP; END $$;
-- PROTO: the design's receipt table keys only event_id. A UNIQUE (source_stream, source_epoch, source_seq)
-- cannot sit on the partitioned table (PostgreSQL requires the partition key in it; check 7), so the
-- triple is unique here, in the unpartitioned receipt table.
CREATE TABLE activity.event_receipts (event_id uuid PRIMARY KEY, organization_id uuid NOT NULL, received_at timestamptz NOT NULL, batch_id uuid NOT NULL,
  source_stream text NOT NULL, source_epoch text NOT NULL, source_seq bigint NOT NULL,
  UNIQUE (source_stream, source_epoch, source_seq));
CREATE TABLE activity.source_streams (source_stream text, source_epoch text, organization_id uuid NOT NULL, machine_id uuid,
  high_water_seq bigint NOT NULL, last_seen_at timestamptz NOT NULL, PRIMARY KEY (source_stream, source_epoch));
CREATE TABLE activity.security_audit_events (id uuid NOT NULL, received_at timestamptz NOT NULL,
  occurred_at timestamptz NOT NULL, organization_id uuid,
  event_type text NOT NULL, outcome text NOT NULL CHECK (outcome IN ('success','failure','denied')),
  actor_kind text NOT NULL CHECK (actor_kind IN ('user','device','service','system','unknown')),
  actor_user_id uuid, actor_device_id uuid, actor_service_id uuid, session_ref text,
  machine_id uuid, source_ip inet, detail jsonb NOT NULL, legacy_detail text,
  chain_seq bigint NOT NULL, prev_hash bytea, row_hash bytea NOT NULL, PRIMARY KEY (id, received_at)) PARTITION BY RANGE (received_at);
CREATE UNIQUE INDEX sae_chain ON activity.security_audit_events (organization_id, chain_seq, received_at);
-- (partitions of security_audit_events are created by whoever loads rows: the migrator makes one
--  per month of the source audit history, see 13-migrate-map.sql)

-- ---------- orchestration (6.5, the queue part) ----------
CREATE TABLE orchestration.tasks (id uuid PRIMARY KEY, organization_id uuid NOT NULL, client_id uuid, project_id uuid,
  workflow_run_id uuid,                              -- PROTO: workflow_runs not built, so no foreign key
  parent_task_id uuid REFERENCES orchestration.tasks,
  created_by_user_id uuid, created_by_service_identity_id uuid, provider_id uuid, requested_machine_id uuid,
  assigned_machine_id uuid, step_class text NOT NULL, priority int NOT NULL DEFAULT 0,
  state text NOT NULL CHECK (state IN ('CREATED','QUEUED','ASSIGNED','RUNNING','WAITING_APPROVAL','WAITING_DEPENDENCY',
    'RETRY_SCHEDULED','SUCCEEDED','FAILED','CANCELLED','TIMED_OUT','UNKNOWN')),
  available_at timestamptz NOT NULL, lease_owner text, lease_expires_at timestamptz, fencing_token bigint NOT NULL DEFAULT 0,
  idempotency_key text NOT NULL, attempt_count int NOT NULL DEFAULT 0, max_attempts int NOT NULL, timeout_s int,
  result_summary text, created_at timestamptz NOT NULL, updated_at timestamptz NOT NULL, rev bigint NOT NULL DEFAULT 1, UNIQUE (organization_id, idempotency_key));
CREATE INDEX tasks_ready ON orchestration.tasks (priority DESC, available_at) WHERE state = 'QUEUED';
CREATE TABLE orchestration.task_attempts (id uuid PRIMARY KEY, organization_id uuid NOT NULL,
  task_id uuid NOT NULL REFERENCES orchestration.tasks, attempt_no int NOT NULL, fencing_token bigint NOT NULL,
  machine_id uuid, agent_session_id uuid, started_at timestamptz, ended_at timestamptz,
  outcome text CHECK (outcome IN ('succeeded','failed','timed_out','cancelled','unknown')), reconcile_note text, UNIQUE (task_id, attempt_no));

-- ---------- knowledge (6.6 and VECTOR-SEARCH.md section 3) ----------
CREATE TABLE knowledge.knowledge_entries (id uuid PRIMARY KEY, organization_id uuid NOT NULL, client_id uuid,
  project_id uuid, machine_id uuid, kind text NOT NULL CHECK (kind IN ('journal','troubleshooting','summary','note','command_recipe')),
  title text NOT NULL, body_md text NOT NULL, generated boolean NOT NULL, generated_by_model text, journal_date date,
  visibility text NOT NULL, created_at timestamptz NOT NULL, updated_at timestamptz NOT NULL, deleted_at timestamptz, rev bigint NOT NULL DEFAULT 1);
CREATE TABLE knowledge.embedding_models (id uuid PRIMARY KEY, name text NOT NULL, version text NOT NULL,
  dimension int NOT NULL CHECK (dimension BETWEEN 1 AND 2000),
  distance text NOT NULL CHECK (distance IN ('cosine','l2','inner_product')),
  runtime text NOT NULL CHECK (runtime IN ('local','remote')),
  status text NOT NULL CHECK (status IN ('building','active','retired')),
  created_at timestamptz NOT NULL, activated_at timestamptz, retired_at timestamptz, UNIQUE (name, version));
CREATE UNIQUE INDEX one_active_model ON knowledge.embedding_models ((true)) WHERE status = 'active';
CREATE TABLE knowledge.knowledge_chunks (id uuid PRIMARY KEY, organization_id uuid NOT NULL REFERENCES identity.organizations,
  client_id uuid, workspace_id uuid, project_id uuid, machine_id uuid, actor_user_id uuid,
  kind text NOT NULL CHECK (kind IN ('evidence','generated')),
  source_kind text NOT NULL CHECK (source_kind IN ('command','ai_message','event','recording_marker','entry')),
  source_id uuid NOT NULL, source_event_id uuid, source_received_at timestamptz,
  entry_id uuid REFERENCES knowledge.knowledge_entries ON DELETE CASCADE, source_artifact_ref text,
  occurred_at timestamptz NOT NULL, sensitivity text NOT NULL CHECK (sensitivity IN ('normal','sensitive')),
  redaction_ruleset text NOT NULL, chunk_no int NOT NULL, chunk_hash bytea NOT NULL, content text NOT NULL,
  search_tsv tsvector GENERATED ALWAYS AS (to_tsvector('simple', content)) STORED,
  created_at timestamptz NOT NULL, UNIQUE (organization_id, source_kind, source_id, chunk_no),
  UNIQUE (id, organization_id));                                                         -- PROTO: composite key target (VECTOR-SEARCH 8.2)
CREATE INDEX chunks_fts ON knowledge.knowledge_chunks USING gin (search_tsv);
CREATE INDEX chunks_scope ON knowledge.knowledge_chunks (organization_id, client_id, occurred_at DESC);
CREATE TABLE knowledge.knowledge_embeddings (id uuid PRIMARY KEY, organization_id uuid NOT NULL, client_id uuid,
  chunk_id uuid NOT NULL, model_id uuid NOT NULL REFERENCES knowledge.embedding_models,
  model_version text NOT NULL, dimension int NOT NULL, embedding vector NOT NULL, created_at timestamptz NOT NULL,
  UNIQUE (chunk_id, model_id), CHECK (vector_dims(embedding) = dimension),
  -- PROTO: the composite foreign key alternative of VECTOR-SEARCH.md 8.2: an embedding's tenant must be its chunk's
  FOREIGN KEY (chunk_id, organization_id) REFERENCES knowledge.knowledge_chunks (id, organization_id) ON DELETE CASCADE);
CREATE INDEX emb_scope ON knowledge.knowledge_embeddings (organization_id, client_id, model_id);
-- (the per-model HNSW partial expression index is created when a model row exists: 10-fixtures-tenants.sql)

-- ---------- platform (6.7, subset) ----------
CREATE TABLE platform.hub_instance (id smallint PRIMARY KEY CHECK (id = 1), hub_id uuid NOT NULL, name text NOT NULL,
  public_key bytea NOT NULL CHECK (octet_length(public_key) = 32),
  connectors_enabled boolean NOT NULL, mobile_enabled boolean NOT NULL, created_at timestamptz NOT NULL, rev bigint NOT NULL);
CREATE TABLE platform.retention_policies (id uuid PRIMARY KEY, organization_id uuid, client_id uuid, workspace_id uuid, data_class text NOT NULL,
  keep_days int, floor_days int NOT NULL, hot_days int, warm_days int, keep_forever boolean NOT NULL DEFAULT false,
  version int NOT NULL, created_by uuid, created_at timestamptz NOT NULL,
  superseded_at timestamptz, CHECK (keep_days IS NULL OR keep_days >= floor_days));
CREATE TABLE platform.schema_migrations (version text PRIMARY KEY, kind text NOT NULL CHECK (kind IN ('ddl','sqlite_import')),
  applied_at timestamptz NOT NULL, checksum text NOT NULL, source_sha256 text, row_counts jsonb, validated_at timestamptz);

RESET ROLE;
