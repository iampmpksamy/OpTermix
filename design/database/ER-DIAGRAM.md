# OpTermix central database: entity-relationship diagrams

**Status: built in M13 as far as section 13 says; the rest is a proposal.** Milestone 11, stage D, written 2026-12-10 against release
v0.12.0; compared with the database of release 0.16.0 on 2026-12-26 (section 13). These diagrams draw the tables of [POSTGRESQL-SCHEMA.md](POSTGRESQL-SCHEMA.md) and the
two vector tables of [VECTOR-SEARCH.md](VECTOR-SEARCH.md). Where a diagram and those files
disagree, the schema file wins and the diagram is a defect.

**What this file decides:** nothing new; it is a view. **Conventions:**

- An entity drawn **without** an attribute block has `uuid id PK`, an `organization_id` (unless
  POSTGRESQL-SCHEMA.md says otherwise) and the foreign keys its relationship lines show.
  Attribute blocks are drawn only for composite keys, unique columns and columns the design
  depends on. All columns are in the schema file.
- A table from another schema is named `schema_table` (Mermaid entity names take no dot) and is
  drawn without attributes. The overview draws relationships only.
- Dashed lines (`..`) are **logical references** with no database foreign key: references into
  partitioned event tables, which retention may drop (POSTGRESQL-SCHEMA.md section 8).
- Array types are written `uuid_array`, `text_array` (Mermaid attribute types).
- Every tenant table also relates to `identity_organizations` through `organization_id`. Those
  lines are drawn only in the overview, to keep the schema diagrams readable.
- **Composite tenant keys (F1, corrected 2026-12-11).** A relationship line between two tenant
  tables is a foreign key on `(x_id, organization_id)` to the target's `UNIQUE (id, organization_id)`,
  not on `x_id` alone ([POSTGRESQL-SCHEMA.md](POSTGRESQL-SCHEMA.md) section 5; stage F results,
  [../../docs/milestones/M11/evidence/stageF-postgres/POSTGRES-PROTOTYPE-RESULTS.md](../../docs/milestones/M11/evidence/stageF-postgres/POSTGRES-PROTOTYPE-RESULTS.md)
  check 4). Where an attribute block is drawn, `organization_id` of such a table is marked `FK`
  with the comment "composite"; the target's `id` carries the comment "unique with organization_id".
- **Final validation (2026-12-10, executed; [../../docs/milestones/M11/evidence/final-postgres/RESULTS.md](../../docs/milestones/M11/evidence/final-postgres/RESULTS.md)).**
  The composite keys were run (43 tests, all PASS). Two more rules came out of it: every unique key
  of a tenant table contains `organization_id` (otherwise 23505 tells one tenant that another's key
  exists; [POSTGRESQL-SCHEMA.md](POSTGRESQL-SCHEMA.md) section 5), and the receipt and event keys
  lead with `organization_id` (F3, drawn in section 5 below). Ids above 128 bits keep their wire id
  in a `legacy_id` column on the six id-carrying tables (F4; not drawn).

## 1. Cross-schema overview

```mermaid
erDiagram
  identity_organizations ||--o{ identity_memberships : "has"
  identity_organizations |o--o{ identity_organizations : "manages, display only"
  identity_users ||--o{ identity_memberships : "holds"
  identity_users ||--o{ identity_devices : "owns"
  identity_users ||--o{ identity_authentication_sessions : "signs in"
  identity_organizations ||--o{ infrastructure_clients : "groups"
  identity_organizations ||--o{ infrastructure_machines : "owns"
  infrastructure_clients |o--o{ infrastructure_machines : "optionally holds"
  infrastructure_machines ||--o{ infrastructure_machine_grants : "is granted"
  identity_users |o--o{ infrastructure_machine_grants : "grantee"
  identity_devices |o--o{ infrastructure_machine_links : "desktop link key"
  infrastructure_machines ||--o{ infrastructure_machine_links : "reached by"
  identity_organizations ||--o{ synchronization_sync_events : "scopes"
  identity_organizations ||--o{ activity_activity_events : "scopes"
  infrastructure_machines |o..o{ activity_activity_events : "executed on"
  identity_devices |o..o{ activity_activity_events : "initiated from"
  identity_organizations |o--o{ activity_security_audit_events : "scopes, null for instance events"
  infrastructure_machines ||--o{ activity_terminal_sessions : "runs"
  activity_terminal_sessions ||--o| activity_session_recordings : "may be recorded"
  platform_recording_policies ||--o{ activity_session_recordings : "authorizes"
  identity_organizations ||--o{ orchestration_tasks : "scopes"
  infrastructure_machines |o--o{ orchestration_tasks : "assigned"
  orchestration_tasks |o--o{ orchestration_approvals : "asks"
  orchestration_tasks |o..o{ activity_activity_events : "correlates"
  identity_organizations ||--o{ knowledge_knowledge_chunks : "scopes"
  activity_activity_events |o..o{ knowledge_knowledge_chunks : "source event"
  knowledge_knowledge_chunks ||--o{ knowledge_knowledge_embeddings : "embedded as"
  identity_organizations |o--o{ platform_retention_policies : "overrides default"
  identity_organizations ||--o{ platform_storage_quotas : "limits"
  identity_organizations ||--o{ identity_emergency_access : "audits"

```

OD-4: a client is either an `infrastructure_clients` group or an independent organization of
`kind = client`; the self-reference "manages" serves the organization switcher and grants no
access across the boundary.

## 2. `identity`

```mermaid
erDiagram
  organizations ||--o{ memberships : "has"
  users ||--o{ memberships : "holds"
  roles ||--o{ memberships : "role of"
  roles ||--o{ role_permissions : "allows"
  memberships ||--o{ membership_clients : "narrowed to"
  infrastructure_clients ||--o{ membership_clients : "client"
  organizations ||--o{ invitations : "issues"
  roles ||--o{ invitations : "offers"
  organizations ||--o{ emergency_access : "audits"
  users ||--o{ emergency_access : "requests"
  organizations {
    uuid id PK
    text slug UK
    text kind
    uuid managing_organization_id FK
  }
  emergency_access {
    uuid id PK
    uuid organization_id FK
    uuid user_id FK
    text reason
    timestamptz expires_at
  }
  organizations ||--o{ service_identities : "owns"
  users ||--o{ devices : "owns"
  users ||--o{ authentication_sessions : "has"
  devices |o--o{ authentication_sessions : "bound to"
  users |o--o{ pairing_windows : "opened by"
  pairing_windows ||--o{ pairing_requests : "receives"
  devices |o--o{ pairing_requests : "created by approval"
  devices ||--o{ device_request_nonces : "used"
  users ||--o{ user_preferences : "sets"
  users ||--o{ second_factors : "proves with"
  users ||--o{ recovery_codes : "may use once"
  organizations ||--o| organization_keys : "is encrypted with"
  platform_vault_root_keys ||--o{ organization_keys : "wraps"
  users |o--o{ service_identities : "made"
  infrastructure_machines |o--o{ pairing_requests : "created by approval"
  activity_security_audit_events ||--o{ emergency_access : "records"

  users {
    uuid id PK
    text username UK
    text password_hash
    boolean is_instance_admin
  }
  role_permissions {
    text role_code PK
    text permission PK
  }
  membership_clients {
    uuid membership_id PK
    uuid client_id PK
    uuid organization_id
  }
  devices {
    uuid id PK
    uuid user_id FK
    text key_alg
    bytea public_key UK
    text public_key_fpr
  }
  authentication_sessions {
    text token_hash PK
    uuid user_id FK
    uuid device_id FK
  }
  device_request_nonces {
    uuid device_id PK
    text nonce PK
  }
  user_preferences {
    uuid user_id PK
    text key PK
    bigint rev
  }
```

## 3. `infrastructure`

```mermaid
erDiagram
  identity_organizations ||--o{ workspaces : "owns"
  identity_organizations ||--o{ projects : "owns"
  clients |o--o{ machine_groups : "optionally holds"
  clients |o--o{ credential_references : "optionally holds"
  identity_users ||--o{ credential_references : "created"
  clients |o--o{ workspaces : "optionally groups"
  workspaces ||--o{ projects : "contains"
  clients |o--o{ machines : "optionally holds"
  identity_devices |o--o{ machines : "owner device"
  identity_users |o--o{ machines : "private owner"
  identity_users |o--o{ workspaces : "personal workspace owner"
  machines ||--o{ machine_cores : "core history"
  machines ||--o{ machine_sightings : "sees"
  machines |o--o{ machine_sightings : "linked to"
  machines ||--o| space_layout_cache : "last layout"
  machine_groups ||--o{ machine_group_members : "has"
  machines ||--o{ machine_group_members : "member of"
  machines |o--o{ machine_grants : "granted directly"
  machine_groups |o--o{ machine_grants : "granted by group"
  identity_users |o--o{ machine_grants : "grantee"
  identity_service_identities |o--o{ machine_grants : "grantee"
  machines ||--o{ machine_links : "reached by"
  identity_devices |o--o{ machine_links : "connector key"
  machines |o--o{ enrollment_requests : "enrolled by"
  machines ||--o{ ssh_connections : "reached by SSH"
  ssh_connections |o--o{ ssh_connections : "jump host"
  credential_references |o--o{ ssh_connections : "lends key"
  machine_links |o--o{ ssh_connections : "relays Mode B"
  machines ||--o{ nas_connections : "collected from"
  credential_references |o--o{ nas_connections : "lends key"

  machines {
    uuid id PK "unique with organization_id"
    uuid organization_id FK "composite with client_id"
    uuid client_id FK
    uuid owner_user_id FK
    uuid owner_device_id FK
    text core_id UK
    text route
  }
  machine_cores {
    text core_id PK
    uuid machine_id FK
  }
  space_layout_cache {
    uuid machine_id PK
    jsonb value
  }
  machine_group_members {
    uuid group_id PK
    uuid machine_id PK
  }
  machine_grants {
    uuid id PK
    uuid organization_id FK "composite with machine_id and machine_group_id"
    uuid machine_id FK
    uuid machine_group_id FK
    uuid grantee_user_id FK
    uuid grantee_service_identity_id FK
    text_array capabilities
  }
  credential_references {
    uuid id PK
    uuid organization_id FK
    uuid vault_item_id
    text fingerprint
  }
```

`credential_references.vault_item_id` points into the vault's own store; there is no foreign
key across that boundary on purpose (the application role cannot read the vault store).

## 4. `synchronization`

```mermaid
erDiagram
  identity_organizations ||--o{ sync_events : "scopes"
  identity_organizations ||--o{ sync_cursors : "scopes"
  sync_events ||..o{ sync_cursors : "read up to seq"
  identity_organizations ||--o{ deletion_tombstones : "scopes"
  identity_organizations ||--o{ event_outbox : "scopes"
  identity_organizations |o--o{ operation_receipts : "scopes"

  sync_events {
    uuid id PK
    timestamptz created_at PK
    uuid organization_id FK
    bigint seq
    xid8 txid
    text entity_type
    uuid entity_id
    bigint rev
  }
  sync_cursors {
    uuid id PK
    uuid organization_id FK
    text subscriber_id UK
    bigint last_seq
  }
  deletion_tombstones {
    text entity_type PK
    uuid entity_id PK
    uuid organization_id FK
  }
  operation_receipts {
    text op_id PK
    uuid organization_id FK
    text payload_sha256
  }
```

## 5. `activity`

```mermaid
erDiagram
  infrastructure_machines ||--o{ source_streams : "sends"
  identity_users |o--o{ terminal_sessions : "started"
  event_batches ||--o{ activity_events : "seals"
  event_batches ||--o{ event_receipts : "received in"
  source_streams ||--o{ event_batches : "sends"
  event_receipts ||..|| activity_events : "deduplicates"
  infrastructure_machines ||--o{ terminal_sessions : "runs"
  terminal_sessions ||--o{ command_executions : "contains"
  activity_events ||..o{ command_executions : "started or completed by"
  terminal_sessions ||--o| session_recordings : "may be recorded"
  platform_recording_policies ||--o{ session_recordings : "authorizes"
  infrastructure_machines |o..o{ activity_events : "executed on"
  identity_users |o..o{ activity_events : "actor, null when unknown"
  identity_devices |o..o{ activity_events : "source device, null when unknown"
  identity_users |o..o{ security_audit_events : "actor"

  event_batches {
    uuid id PK
    uuid organization_id FK
    bytea merkle_root
    bytea prev_batch_hash
  }
  source_streams {
    uuid organization_id PK
    text source_stream PK "bound to the authenticated emitter"
    text source_epoch PK
    bigint high_water_seq
  }
  event_receipts {
    uuid organization_id PK "with event_id; also unique with the source triple"
    uuid event_id PK
    uuid batch_id FK
    text source_stream UK
    text source_epoch UK
    bigint source_seq UK
  }
  activity_events {
    uuid organization_id PK "first key column, final validation F3"
    uuid event_id PK
    timestamptz received_at PK
    uuid batch_id FK
    uuid execution_machine_id
    uuid actor_user_id
    uuid source_device_id
    text source_stream
    bigint source_seq
  }
  security_audit_events {
    uuid id PK
    timestamptz received_at PK
    uuid organization_id FK
    bigint chain_seq UK
    bytea prev_hash
    bytea row_hash
  }
  audit_chain_heads {
    uuid chain_id PK "the organization, or the instance"
    bigint last_seq
    bytea last_hash
  }
  command_executions {
    uuid id PK
    timestamptz started_at PK
    uuid terminal_session_id FK
    uuid started_event_id
    uuid completed_event_id
  }
```

## 6. `orchestration` (additions of the M11 final corrections, 2026-12-11: section 12)

```mermaid
erDiagram
  infrastructure_clients |o--o{ tasks : "optionally holds"
  infrastructure_projects |o--o{ tasks : "optionally holds"
  identity_service_identities |o--o{ tasks : "asked by"
  infrastructure_machines |o--o{ task_attempts : "ran on"
  infrastructure_machines |o--o{ approvals : "acts on"
  identity_users |o--o{ approvals : "decided by"
  agent_providers ||--o{ agent_instances : "installed as"
  infrastructure_machines ||--o{ agent_instances : "hosts"
  agent_instances ||--o{ agent_sessions : "runs"
  workflows ||--o{ workflow_runs : "instantiated as"
  workflow_runs |o--o{ tasks : "contains"
  tasks |o--o{ tasks : "parent of"
  tasks ||--o{ task_dependencies : "waits on"
  tasks ||--o{ task_attempts : "tried as"
  agent_sessions |o--o{ task_attempts : "ran"
  tasks |o--o{ approvals : "asks"
  agent_sessions |o--o{ approvals : "asks"
  agent_sessions ||--o{ ai_messages : "exchanged"
  agent_sessions |o--o{ ai_usage : "reports"
  tasks ||--o{ task_artifacts : "produced"
  approval_policies ||..o{ approvals : "governs"

  agent_providers {
    uuid id PK
    text code UK
    text version UK
  }
  tasks {
    uuid id PK
    uuid organization_id FK
    uuid workflow_run_id FK
    uuid parent_task_id FK
    text idempotency_key UK
    bigint fencing_token
    text state
  }
  task_dependencies {
    uuid task_id PK
    uuid depends_on PK
  }
  task_attempts {
    uuid id PK
    uuid task_id FK
    int attempt_no UK
    bigint fencing_token
  }
  ai_messages {
    uuid id PK
    timestamptz created_at PK
    uuid agent_session_id FK
    text kind
  }
```

## 7. `knowledge`

```mermaid
erDiagram
  infrastructure_clients |o--o{ knowledge_entries : "optionally holds"
  infrastructure_projects |o--o{ knowledge_entries : "optionally holds"
  infrastructure_projects |o--o{ knowledge_chunks : "optionally holds"
  infrastructure_machines |o--o{ knowledge_entries : "about"
  knowledge_entries ||--o{ knowledge_entry_sources : "cites"
  activity_activity_events ||..o{ knowledge_entry_sources : "source event"
  knowledge_entries ||--o{ knowledge_relationships : "from"
  knowledge_entries ||--o{ knowledge_relationships : "to"
  knowledge_entries |o--o{ knowledge_chunks : "split into"
  activity_activity_events |o..o{ knowledge_chunks : "split into"
  knowledge_chunks ||--o{ knowledge_embeddings : "embedded as"
  embedding_models ||--o{ knowledge_embeddings : "made by"
  identity_service_identities ||--o{ second_brain_sync : "exports as"

  knowledge_entry_sources {
    uuid entry_id PK
    uuid event_id PK
    timestamptz event_received_at
  }
  knowledge_relationships {
    uuid from_entry_id PK
    uuid to_entry_id PK
    text relation PK
  }
  knowledge_chunks {
    uuid id PK "unique with organization_id"
    uuid organization_id FK
    uuid client_id FK
    uuid entry_id FK
    uuid source_event_id
    tsvector search_tsv
  }
  embedding_models {
    uuid id PK
    text name UK
    text version UK
    int dimension
  }
  knowledge_embeddings {
    uuid id PK
    uuid chunk_id FK
    uuid model_id FK
    uuid organization_id FK "composite with chunk_id"
  }
```

## 8. `platform`

```mermaid
erDiagram
  identity_organizations |o--o{ retention_policies : "overrides default"
  identity_organizations ||--o{ recording_policies : "sets"
  identity_organizations ||--o{ storage_quotas : "limits"
  identity_organizations |o--o{ jobs : "scopes, null for instance jobs"

  hub_instance {
    smallint id PK
    uuid hub_id
    bytea public_key
  }
  retention_policies {
    uuid id PK
    uuid organization_id FK
    text data_class
    int keep_days
    boolean keep_forever
    int version
  }
  recording_policies {
    uuid id PK
    uuid organization_id FK
    text data_class
    text mode
    boolean enabled
  }
  storage_quotas {
    uuid organization_id PK
    text store PK
    bigint limit_bytes
  }
  backup_records {
    uuid id PK
    text kind
    text sha256
  }
  security_journal {
    bigint seq PK
    text kind
    text subject_id
    uuid user_id
    jsonb detail
  }
  schema_migrations {
    text version PK
    text source_sha256
  }
  dependency_versions {
    text component PK
  }
  jobs {
    uuid id PK
    uuid organization_id FK
    text state
  }
```

`hub_instance`, `backup_records`, `schema_migrations` and `dependency_versions` are instance
tables with no tenant: only the Instance Administrator (OD-9) reads them through the API. They
hold no client content.

## 9. Left open

Nothing. All diagrams of the design, these included, rendered without an error on 2026-12-11 with the pinned Mermaid 12.4.1 of
[../system-map/build/README.md](../system-map/build/README.md); after the changes of 2026-12-26 this file was rendered again.

## 10. Acceptance criteria (M13)

1. A test generates the list of tables and foreign keys from the catalog of the M13 database and
   compares it with the entity and relationship lists parsed from this file; every difference is
   either fixed or written into this file as a deliberate logical reference.
2. Each diagram renders without error in the Mermaid version the repository's documentation
   tooling uses (to be named in M13).

## 11. Security considerations

The diagrams show no secret column because the schema has none. They make the tenant boundary
visible: any new table without an `organization_id` (or an explicit person-level or instance
reason, POSTGRESQL-SCHEMA.md section 6.1 and this section 8) is a review finding.

## 12. Orchestration additions of the M11 final corrections (2026-12-11)

**Status: PROPOSAL, NOT BUILT.** Entities and relationships added by
[POSTGRESQL-SCHEMA.md](POSTGRESQL-SCHEMA.md) section 16 for
[../orchestration/ORCHESTRATOR-DESIGN.md](../orchestration/ORCHESTRATOR-DESIGN.md) section 20.
They are given as tables, not as a new Mermaid block, so the count of diagrams to render in M11
does not change; the section 6 diagram gains them when it is next redrawn (M22). Every
relationship between tenant tables is a composite key `(x_id, organization_id)` (F1).

| Entity (schema) | Key | Tenant | Relationships (cardinality) |
|---|---|---|---|
| `repositories` (infrastructure) | `id`; unique `(id, organization_id)` | yes | project 1 to many repositories; repository 1 to many run sources, worktrees, tasks, approvals |
| `agent_templates` (orchestration) | `id`; unique `(organization_id, name, version)` | yes | project 0..1 to many; agent template version 1 to many tasks; many to many workflows through `workflow_agent_refs` |
| `workflow_agent_refs` | `(workflow_id, node_key)` | yes | workflow version 1 to many refs; each ref names exactly one agent template version |
| `run_sources` | `(run_id, repository_id)` | yes | run 1 to many pinned sources; each names one repository and one commit SHA |
| `task_worktrees` | `id`; unique `(task_id, attempt_no)` | yes | task attempt 1 to 0..1 worktree; machine 1 to many; repository 1 to many |
| `artifact_blobs` | `(organization_id, sha256)` | yes, in the key | blob 1 to many `task_artifacts`; blob 1 to many `artifact_transfers` |
| `artifact_transfers` | `id`; unique `(to_task_id, to_attempt_no, input_name)` | yes | run 1 to many; producing task 1 to many; consuming task 1 to many |
| `workflow_schedules` | `id`; unique `(id, organization_id)` | yes | workflow version 1 to many schedules; user (authority) 1 to many; schedule 1 to many fires; schedule 0..1 to many runs |
| `schedule_fires` | `(schedule_id, scheduled_for)` | yes | schedule 1 to many; fire 0..1 to one run |
| `machine_execution_limits` | `machine_id` | yes | machine 1 to 0..1 |
| `capability_verifications` | `id`; unique `(subject_kind, subject, version, item)` | **no** (reference data) | logical link to `agent_providers` by code and version |
| `machine_capability_overrides` | `(machine_id, provider_code, item)` | yes | machine 1 to many |
| `usage_counters` | `id` | yes | machine 1 to many; task 0..1 to many |
| `task_knowledge_refs` | `(task_id, rank)` | yes | task 1 to many; logical reference to activity events, knowledge records or chunks (no key, as `knowledge_entry_sources`) |

New columns on existing entities: `workflows` (status, definition digest, input contract,
production, project, publish and retire fields), `workflow_runs` (definition digest, inputs and
their digest, outputs, outcome, trigger, schedule, authority user, initiating device,
`rerun_of_run_id`), `tasks` (declared class, step kind, node key, agent template, repository,
source and result commit SHAs, end reason, outputs), `task_attempts` (effective class, isolation
report), `task_dependencies` (condition set, resolution, input bindings), `task_artifacts`
(output name, attempt, link to the blob), `agent_instances` (detected version, method,
declaration, effective capabilities), `approvals` (binding, binding hash, bound repository,
branch, commit SHA, expected remote SHA, attempt, fencing token, run, workflow and digest, actor,
life-cycle state, use-by, consumed, revoked, invalidated, superseded-by).

## 13. Compared with the database of M13

`scripts/m13/er-check.py` reads the tables and foreign keys out of a migrated database and compares them with every diagram of this
file. CI runs it with `scripts/m13/pg-schema-test.sh`. It fails on a difference that is not in this list, and on a line of the list
that no longer differs, so a migration that adds a table has to draw it here.

<!-- er-check: begin -->
| Difference | What | Why |
|---|---|---|
| drawn, not built | `agent_instances` | made by the milestone that first writes it |
| drawn, not built | `agent_providers` | made by the milestone that first writes it |
| drawn, not built | `agent_sessions` | made by the milestone that first writes it |
| drawn, not built | `ai_messages` | made by the milestone that first writes it |
| drawn, not built | `ai_usage` | made by the milestone that first writes it |
| drawn, not built | `approval_policies` | made by the milestone that first writes it |
| drawn, not built | `command_executions` | made by the milestone that first writes it |
| drawn, not built | `deletion_tombstones` | made by the milestone that first writes it |
| drawn, not built | `dependency_versions` | made by the milestone that first writes it |
| drawn, not built | `enrollment_requests` | made by the milestone that first writes it |
| drawn, not built | `event_batches` | made by the milestone that first writes it |
| drawn, not built | `invitations` | made by the milestone that first writes it |
| drawn, not built | `jobs` | made by the milestone that first writes it |
| drawn, not built | `nas_connections` | made by the milestone that first writes it |
| drawn, not built | `recording_policies` | made by the milestone that first writes it |
| drawn, not built | `second_brain_sync` | made by the milestone that first writes it |
| drawn, not built | `storage_quotas` | made by the milestone that first writes it |
| drawn, not built | `sync_cursors` | made by the milestone that first writes it |
| drawn, not built | `sync_events` | made by the milestone that first writes it |
| drawn, not built | `task_artifacts` | made by the milestone that first writes it |
| drawn, not built | `workflow_runs` | made by the milestone that first writes it |
| drawn, not built | `workflows` | made by the milestone that first writes it |
| line without key | `activity.activity_events - identity.organizations` | row security ties `organization_id` to the person's membership; no foreign key |
| line without key | `activity.security_audit_events - identity.organizations` | row security ties `organization_id` to the person's membership; no foreign key |
| line without key | `identity.organizations - orchestration.tasks` | row security ties `organization_id` to the person's membership; no foreign key |
| line without key | `identity.organizations - platform.retention_policies` | row security ties `organization_id` to the person's membership; no foreign key |
| line without key | `identity.organizations - synchronization.event_outbox` | row security ties `organization_id` to the person's membership; no foreign key |
| line without key | `identity.organizations - synchronization.operation_receipts` | row security ties `organization_id` to the person's membership; no foreign key |
<!-- er-check: end -->
