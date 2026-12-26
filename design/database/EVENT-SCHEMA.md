# OpTermix activity event envelope and catalogue

**Status: PROPOSAL, NOT BUILT.** Milestone 11, stage D, written 2026-12-10 against release
v0.12.0. Today the Hub writes free-text audit rows `(ts, event, detail, actor, machine_id, ip)`
(`gateway/src/db.rs:224-241`) and no activity events at all
([../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):96, C3). This file is the **contract**
that [../architecture/DATA-PLANE.md](../architecture/DATA-PLANE.md) section 4 and
[../activity/ACTIVITY-INTELLIGENCE.md](../activity/ACTIVITY-INTELLIGENCE.md) point to. The event
type **names** are those of ACTIVITY-INTELLIGENCE section 5; this file adds the envelope, the
JSON Schema, the payload fields, the canonical form and the evolution rules. Requirement: master
prompt section 16 (its example envelope is treated as a concept, as the prompt itself says).

## 1. What this file decides, and what it leaves open

Decides: envelope v1 fields and who sets each; the JSON Schema; idempotency keys; ordering and
clock fields; attribution values; `capture_method` values; redaction markers; the fields that
never carry a secret; payload fields per event type; the canonical form used for hashing;
schema evolution.

Leaves open: the size caps per payload field (proposed below, measured in M16 to M18); the skew
thresholds (section 13); the hash function for chains beyond SHA-256 if the vault design picks
another; the signing key of chain checkpoints (DATA-PLANE section 6).

## 2. Three record kinds

Security audit (D2), operational activity (D3) and diagnostics are kept apart (ACTIVITY-INTELLIGENCE
section 4). Both stored kinds use this envelope; they differ in table, retention and readers
([POSTGRESQL-SCHEMA.md](POSTGRESQL-SCHEMA.md) section 6.4). Diagnostics never use it and never
contain payload text.

## 3. Envelope v1

"Set by": **E** = the emitter (machine link, shell hook, adapter, Hub module that observed the
action); **H** = the Hub at ingestion, overriding anything the emitter sent.

| Field | Type | Req. | Set by | Rule |
|---|---|---|---|---|
| `event_id` | UUID text | yes | E | UUID v7 made at capture; the same on every retry (section 5) |
| `schema_version` | integer | yes | E | `1` for this file |
| `event_type` | string `area.object.verb` | yes | E | from section 10; unknown types: section 11 |
| `occurred_at_utc` | RFC 3339, `Z`, milliseconds | yes | E | emitter clock at the moment of the fact |
| `sent_at_utc` | RFC 3339 | yes | E | emitter clock when the batch left; used for skew (section 6) |
| `received_at_utc` | RFC 3339 | yes | H | Hub clock at insert; an emitter value is discarded |
| `clock` | object `{skew_ms, quality}` | yes | H | `quality`: `ok`, `skewed`, `unknown` |
| `organization_id` | UUID | yes | H | from the authenticated emitter's machine or session, **never from the event** |
| `client_id`, `workspace_id`, `project_id` | UUID or null | yes | H | from the machine, task or session record; null when there is none |
| `actor_user_id` | UUID or null | yes | H | only from an authenticated session, signed device request or a task's creator |
| `actor_service_id` | UUID or null | yes | H | a service identity's token |
| `source_device_id` | UUID or null | yes | H | the device that signed the request or is bound to the session |
| `execution_machine_id` | UUID or null | yes | H | the machine whose link sent it; null for Hub-only events (sign-in) |
| `attribution` | object `{actor, device}` | yes | H | section 8 |
| `terminal_session_id`, `agent_session_id`, `workflow_run_id`, `task_id`, `approval_id` | UUID or null | yes | E, checked by H | must exist in the same organization, else set null and `attribution.note = "unverified_ref"` |
| `trace_id` | 32 lowercase hex | yes | E or H | W3C Trace Context size (ACTIVITY-INTELLIGENCE section 10); H starts a trace when none is given |
| `span_id`, `parent_span_id` | 16 lowercase hex or null | no | E | |
| `source` | object `{stream, epoch, seq}` | yes | E, `stream` checked by H | section 7; H refuses a `stream` not bound to the authenticated emitter (F3) |
| `capture_method` | enum, section 9 | yes | E, checked by H | H refuses a method the emitter kind cannot have (a phone cannot send `auditd`) |
| `status` | enum | yes | E | `ok`, `error`, `denied`, `cancelled`, `timed_out`, `unknown`, `in_progress` |
| `redaction` | object `{applied, ruleset, fields}` | yes | E, then H | section 12; replaces the example's single boolean |
| `payload` | object | yes | E | per type, section 10; no field outside the type's list |

Changes from the master prompt example: ids that may be unknown are nullable (the example made
`execution_machine_id` required, but sign-in happens on no machine); `sent_at_utc`, `clock`,
`attribution`, `source`, `span_id` added; `sequence` became `source.seq` within a stream and
epoch; `redaction_applied` became an object. Ids are canonical UUID text in the envelope; the
`dv_`/`mc_` wire spellings convert losslessly (POSTGRESQL-SCHEMA.md section 2; ids whose first
body character is `8`-`z` map to a UUID v8 and keep their wire id in `legacy_id`, F4 as changed by
the final validation).

## 4. JSON Schema (draft 2020-12)

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://optermix.invalid/schemas/activity-event/1",
  "title": "OpTermix activity event envelope v1",
  "type": "object",
  "additionalProperties": false,
  "required": ["event_id", "schema_version", "event_type", "occurred_at_utc", "sent_at_utc",
    "organization_id", "client_id", "workspace_id", "project_id", "actor_user_id", "actor_service_id",
    "source_device_id", "execution_machine_id", "terminal_session_id", "agent_session_id",
    "workflow_run_id", "task_id", "approval_id", "trace_id", "source", "capture_method",
    "status", "redaction", "payload"],
  "properties": {
    "event_id": { "$ref": "#/$defs/uuid" },
    "schema_version": { "const": 1 },
    "event_type": { "type": "string", "pattern": "^[a-z][a-z0-9_]*(\\.[a-z][a-z0-9_]*){1,3}$", "maxLength": 96 },
    "occurred_at_utc": { "$ref": "#/$defs/time" },
    "sent_at_utc": { "$ref": "#/$defs/time" },
    "received_at_utc": { "$ref": "#/$defs/time" },
    "clock": { "type": "object", "additionalProperties": false, "required": ["quality"],
      "properties": { "skew_ms": { "type": ["integer", "null"] },
                      "quality": { "enum": ["ok", "skewed", "unknown"] } } },
    "organization_id": { "$ref": "#/$defs/uuid" },
    "client_id": { "$ref": "#/$defs/uuidOrNull" },
    "workspace_id": { "$ref": "#/$defs/uuidOrNull" },
    "project_id": { "$ref": "#/$defs/uuidOrNull" },
    "actor_user_id": { "$ref": "#/$defs/uuidOrNull" },
    "actor_service_id": { "$ref": "#/$defs/uuidOrNull" },
    "source_device_id": { "$ref": "#/$defs/uuidOrNull" },
    "execution_machine_id": { "$ref": "#/$defs/uuidOrNull" },
    "attribution": { "type": "object", "additionalProperties": false, "required": ["actor", "device"],
      "properties": {
        "actor": { "enum": ["session", "signed_device", "service_token", "task_creator", "os_user_only", "local_input", "unknown"] },
        "device": { "enum": ["signed", "session_bound", "local_console", "unknown"] },
        "os_user": { "type": "string", "maxLength": 64 },
        "note": { "enum": ["unverified_ref", "legacy_import"] } } },
    "terminal_session_id": { "$ref": "#/$defs/uuidOrNull" },
    "agent_session_id": { "$ref": "#/$defs/uuidOrNull" },
    "workflow_run_id": { "$ref": "#/$defs/uuidOrNull" },
    "task_id": { "$ref": "#/$defs/uuidOrNull" },
    "approval_id": { "$ref": "#/$defs/uuidOrNull" },
    "trace_id": { "type": "string", "pattern": "^[0-9a-f]{32}$" },
    "span_id": { "type": ["string", "null"], "pattern": "^[0-9a-f]{16}$" },
    "parent_span_id": { "type": ["string", "null"], "pattern": "^[0-9a-f]{16}$" },
    "source": { "type": "object", "additionalProperties": false, "required": ["stream", "epoch", "seq"],
      "properties": { "stream": { "type": "string", "maxLength": 64 },
                      "epoch": { "type": "string", "pattern": "^[0-9a-f]{16}$" },
                      "seq": { "type": "integer", "minimum": 1 } } },
    "capture_method": { "enum": ["hub_api", "vault", "orchestrator", "core_event", "machine_link",
      "shell_hook", "provider_adapter", "typed_operation", "collector", "journal", "auditd",
      "sampled", "legacy_import"] },
    "status": { "enum": ["ok", "error", "denied", "cancelled", "timed_out", "unknown", "in_progress"] },
    "redaction": { "type": "object", "additionalProperties": false, "required": ["applied", "ruleset"],
      "properties": { "applied": { "type": "boolean" },
                      "ruleset": { "type": "string", "maxLength": 32 },
                      "fields": { "type": "array", "items": { "type": "string", "maxLength": 128 }, "maxItems": 64 } } },
    "payload": { "type": "object", "maxProperties": 32 }
  },
  "$defs": {
    "uuid": { "type": "string", "pattern": "^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$" },
    "uuidOrNull": { "oneOf": [ { "$ref": "#/$defs/uuid" }, { "type": "null" } ] },
    "time": { "type": "string", "format": "date-time", "pattern": "Z$", "maxLength": 30 }
  }
}
```

The `uuid` pattern accepts every 128-bit value (migrated ids are not version 4 or 7). The
`$id` uses the reserved `.invalid` domain on purpose: nothing is published. Each event type's
payload has its own schema under `.../activity-event/1/payload/<event_type>`, generated from
section 10 in M16; the envelope is validated before the payload.

## 5. Idempotent receipt

Two keys make a retry harmless, both in the **unpartitioned** table `activity.event_receipts`
(kept 30 days, longer than the outbox may hold an event): `event_id`, and
`(organization_id, source.stream, source.epoch, source.seq)`. Either match: acknowledge, do not
insert. `organization_id` comes from the authenticated emitter (section 3), never from the event.
The stream's high-water mark (`activity.source_streams`, keyed by organization too) serves gap
detection: a seq above the mark plus one is a gap (section 7). This is the "skip seen event ids,
advance high-water mark" step of DATA-PLANE section 4.

Corrected 2026-12-11 (F3), from the stage F prototype (recorded 2026-12-10,
[../../docs/milestones/M11/evidence/stageF-postgres/POSTGRES-PROTOTYPE-RESULTS.md](../../docs/milestones/M11/evidence/stageF-postgres/POSTGRES-PROTOTYPE-RESULTS.md)
check 7): the triple cannot be `UNIQUE` on the partitioned `activity_events` (PostgreSQL refuses a
unique key without the partition column, 0A000; adding `received_at` is useless because a retry
has a new receive time), so it lives in the receipt table, where it was exact under concurrency
(two sessions, 2,000 events, stored once). Without `organization_id` in the key, organization B's
events on a stream name organization A had used were dropped as duplicates of rows B cannot see
(5 of 5). The organization in the key and the stream binding of section 7 are the fix; that fix
was not run in stage F. Table: [POSTGRESQL-SCHEMA.md](POSTGRESQL-SCHEMA.md) section 6.4.

**Final validation (2026-12-10, executed; [../../docs/milestones/M11/evidence/final-postgres/RESULTS.md](../../docs/milestones/M11/evidence/final-postgres/RESULTS.md)
section 4).** Both keys carry the organization: the receipt's primary key is
`(organization_id, event_id)` (the emitter chooses event ids, so a bare `event_id` key would let
one tenant's ids suppress another's) and the triple key is
`(organization_id, stream, epoch, seq)`. Results: the same 100 event ids with the same stream
name, epoch and seqs land in organization A and in organization B (100 + 100); an exact retry in
either organization is suppressed (0 inserted, 100 duplicates); re-sent seqs with new event ids
are suppressed by the triple (50 inserted, 50 duplicates). Concurrency: 8 sessions at once, 4 per
organization, each sending the same 2,000 events: each organization stored 2,000, the sessions of
one organization together reported 2,000 inserted and 6,000 duplicates. A second round with
overlapping windows in ascending, descending and random order **deadlocked** in its first run
(40P01: one session held a receipt and waited for the stream row, another held the stream row and
waited for that receipt); the ingestion now binds and locks every stream of a batch first, in
sorted order, then writes receipts in (stream, epoch, seq) order, and the rerun stored 3,000 per
organization with no failed session. The Hub still retries a batch on 40P01.

## 6. Time and clocks

- Both times are kept and never overwritten. Displays use `occurred_at_utc` in the viewer's zone
  and show `received_at_utc` on request.
- Skew: the machine link's heartbeats (15 s, `protocol/rea-protocol/src/limits.rs:50`) carry its
  clock; the Hub keeps an offset per link. `clock.skew_ms` is that offset at receipt;
  `sent_at_utc` gives a second estimate per batch. Times are never corrected silently.
- `quality = unknown` until the first heartbeat of a link; `skewed` above the threshold
  (section 13).
- The stored `clock_skew_ms` is `bigint` (F5): a 32-bit integer overflows past 24.8 days, and a
  machine whose real-time clock was reset can be years off (stage F results check 8: a six-year
  offset raised `integer out of range`). The skew is stored exactly, never clamped.

## 7. Sequence and ordering

- **Stream.** One emitter instance: a machine link run, one shell session's hook, one adapter run,
  one Hub module. `source.epoch` is 16 random hex characters chosen when the stream's outbox is
  created (as the bus epoch today, `gateway/src/bus.rs:104`); `source.seq` counts from 1 with no
  gaps within the epoch.
- **Stream bound to the emitter (F3).** The emitter does not choose its stream name freely. The
  Hub accepts a `source.stream` only if it is derived from the authenticated emitter (for example
  it starts with the machine id of the link or the id of the Hub module) and refuses any other
  with a typed error; the exact naming rule is fixed in M16. Together with `organization_id` in
  the receipt key (section 5), this stops one emitter from making another's events look like
  duplicates. **Final validation:** the prototype binds a stream to the machine that first used it
  (`activity.source_streams.machine_id`, composite key to the organization's machines): another
  machine of the same organization on that stream is refused (`E_STREAM_NOT_BOUND`), a machine of
  another organization fails the foreign key, a caller without membership cannot ingest at all.
  The naming rule above (derived from the emitter) stays the M16 design; the binding is the
  database's second line.
- **Gaps.** Held briefly for late arrivals, then recorded as `capture.gap.detected` naming the
  missing range. Nothing is fabricated to fill a gap.
- **Order.** Within a stream: `source.seq`. Across streams: `occurred_at_utc` adjusted by the
  stream's measured offset, then `received_at_utc`, then `event_id`. Views say that order across
  machines is approximate within the measured skew.
- **Hub order.** `ingest_seq`, per organization, given by the publisher in commit order
  (POSTGRESQL-SCHEMA.md section 6.3); cursors for indexing and exports only.

## 8. Attribution: unknown stays null

1. Actor and device fields are filled **only by the Hub** from what it authenticated:
   `session` (a person's session at an API route), `signed_device` (a phone's signed request),
   `service_token`, `task_creator` (an orchestrated action inherits the person or service that
   created the task, and `approval_id` when one was needed).
2. An emitter may report an OS account name; it goes to `attribution.os_user`, with
   `actor = "os_user_only"`. It is never mapped to a person unless an Admin linked that account
   to a person in advance (COMMAND-AUDITING section 6), and then `actor` still says `os_user_only`.
3. Typing into a desktop window reaches the core directly: `actor_user_id` null, `source_device_id`
   null, `attribution = {actor: "local_input", device: "local_console"}`.
4. Never filled from screen text, from "the only person online", from the last person who held a
   lease, or from a guess. Migrated audit rows: section 10.12.
5. An event that names an id of another organization has that id set to null and
   `attribution.note = "unverified_ref"`; the event is kept.

## 9. `capture_method` values

| Value | Source (ACTIVITY-INTELLIGENCE section 6 code) | What a reader may conclude |
|---|---|---|
| `hub_api` | H: the Hub performed the action | it happened as recorded |
| `vault` | V | a credential was lent as recorded |
| `orchestrator` | O | it was ordered; the outcome comes from another event |
| `core_event` | C: the machine's core reported it | the core saw it; the program is not authenticated |
| `machine_link` | L: connector or agent typed operation, stream, control change | high for what it carries |
| `shell_hook` | K | the shell accepted this line; same-user code can forge or suppress |
| `provider_adapter` | P | as good as the provider's own output |
| `typed_operation` | F: OpTermix's own file or Git operation | high for its own operations; nothing about others |
| `collector` | N: NAS or Docker collector | sampled state, read-only |
| `journal` | J: systemd journal, opt-in | as the journal records it |
| `auditd` | U: Linux audit, opt-in | exec facts with a login uid, no person |
| `sampled` | C: foreground program sample | "a program named X was in front", never a command |
| `legacy_import` | the SQLite migration of old audit rows | opaque old text, actor as recorded then |

## 10. Event type catalogue and payload fields

Classes: **S** security audit, **A** activity (ACTIVITY-INTELLIGENCE section 5). Payload fields
are the only ones allowed for that type. Common caps: strings 256 characters unless stated;
lists 64 items. `*_ref` fields point to a row or object the reader must be authorized to open.

### 10.1 Authentication (S, `hub_api`)

| Type | Payload |
|---|---|
| `auth.signin.succeeded` | `method` (`password`, `passkey`), `assurance`, `session_ref` (8 hex: the session tag, `protocol/rea-protocol/src/ids.rs:227`), `client_kind` (`web`, `desktop`, `cli`, `mobile`) |
| `auth.signin.failed` | `reason` (`bad_credentials`, `locked`, `second_factor`), `username_known` (boolean). **Never the typed username**: people type passwords into that field |
| `auth.mfa.challenged` | `factor`, `result` |
| `auth.session.revoked` | `session_ref`, `reason` (`sign_out`, `admin`, `password_changed`, `expired`) |
| `auth.stepup.granted` | `session_ref`, `valid_until` |
| `auth.factor.added`, `auth.factor.removed`, `auth.factor.reset` (by the recovery file), `auth.recovery_code.used`, `auth.recovery_code.renewed` | `text`; never a code; added 2026-12-24 (M13-S8) |
| `auth.stepup.failed`, `auth.password.changed`, `auth.password.change_failed` | none of their own; added 2026-12-23 (M13-S4b) |

### 10.2 SSH and vault (S, `hub_api` or `vault`)

| Type | Payload |
|---|---|
| `ssh.connect.opened` | `connection_id`, `mode` (`A`, `B`), `target_alias`, `port`, `host_key_fpr`, `credential_ref_id`, `relay_link_id` |
| `ssh.connect.failed` | as above plus `reason` (`auth`, `hostkey_mismatch`, `unreachable`, `timeout`, `refused_by_policy`) |
| `ssh.hostkey.confirmed`, `ssh.hostkey.changed` | `connection_id`, `host`, `old_fpr`, `new_fpr` |
| `vault.credential.lent` | `credential_ref_id`, `fingerprint`, `connection_id`, `lease_s` |

### 10.3 Pairing, devices, machines (S)

| Type | Payload |
|---|---|
| `device.pairing.requested` | `pairing_request_id`, `window_id`, `device_kind`, `form`, `key_alg`, `public_key_fpr`, `device_name` (sanitized display text, `rea_protocol::sanitize::display`) |
| `device.paired` | `device_id`, `pairing_request_id`, `fingerprint_confirmed`, `machine_id` (desktop that is also a machine) |
| `device.revoked` | `device_id`, `reason`, `links_closed` (count) |
| `device.key.rotated` | `device_id`, `old_fpr`, `new_fpr`, `grace_until` |
| `machine.added`, `.updated`, `.reviewed`, `.rebound`, `.merged`, `.forgotten`, `.identity_conflict`, `.link_conflict` | `text`; added 2026-12-23 (M13-S4b) |
| `device.pairing.window_opened`, `.window_closed`, `.denied`, `.bad_code`, `.replayed` | `text`; added 2026-12-23 (M13-S4b) |
| `device.connected` (at most once an hour per device), `device.renamed` | `text`; added 2026-12-23 (M13-S4b) |
| `machine.enrolled`, `machine.revoked` | `machine_id`, `enrollment_request_id`, `machine_key_fpr`, `link_kind` |

### 10.4 Terminal lifecycle (A, `core_event` or `machine_link`)

| Type | Payload |
|---|---|
| `terminal.created` | `terminal_ref` (`<core_id>/tN`), `program` (first argv word only), `start_kind` (`shell`, `agent`, `command`), `space`, `requested_via` (`web`, `desktop`, `mobile`, `api`, `orchestrator`) |
| `terminal.ended` | `terminal_ref`, `end_reason` (`exited`, `killed`, `core_restart`, `unknown`), `exit_status`, `duration_ms` |
| `terminal.attached`, `terminal.detached` | `terminal_ref`, `stream_id`, `mode` (`view`, `control`) |
| `terminal.control.taken`, `terminal.control.released` | `terminal_ref`, `lease_epoch`, `previous_holder_kind` |
| `terminal.foreground.sampled` (`sampled`) | `terminal_ref`, `process_name` |
| `agent.status.changed` | `terminal_ref`, `app`, `kind` (OSC 7501 fields; message capped at 200 characters, `protocol/rea-protocol/src/limits.rs:28`) |

### 10.5 Commands (A, `shell_hook`, or `auditd` for exec facts)

| Type | Payload |
|---|---|
| `command.started` | `shell` (`bash`, `zsh`, `pwsh`), `shell_id`, `command_seq`, `command` (redacted, 8 KiB cap, truncation marker), `cwd` |
| `command.completed` | `shell_id`, `command_seq`, `exit_code`, `signal`, `duration_ms` |

The pair forms one `activity.command_executions` row. Never: environment variables, here-doc
bodies, typed input to programs.

### 10.6 AI prompts, responses, tool calls (A, `provider_adapter` or `orchestrator`)

| Type | Payload |
|---|---|
| `ai.prompt.submitted` | `message_ref` (`orchestration.ai_messages` id), `provider`, `model` (if the provider reports it), `chars` |
| `ai.response.completed` | `message_ref`, `finish_reason` (if reported), `usage_ref` |
| `ai.tool.requested` | `message_ref`, `tool_name`, `args_ref`, `requires_approval` |
| `ai.tool.completed` | `message_ref`, `tool_name`, `duration_ms` |

The text itself is in `ai_messages` (redacted) or an object, never in the payload, so deleting
text leaves the event with `message_ref: null` and `redaction.fields: ["message_ref"]`.

### 10.7 Workflows, tasks, approvals (additions of 2026-12-11: section 16)

| Type | Class | Payload |
|---|---|---|
| `workflow.run.started`, `.completed`, `.failed` | A | `workflow_id`, `workflow_version`, `outcome` |
| `task.state.changed` | A | `from_state`, `to_state` (twelve states, POSTGRESQL-SCHEMA.md 6.5), `attempt_no`, `fencing_token`, `reason` |
| `approval.requested` | A | `action_kind`, `action_summary` (redacted, 512 characters), `expires_at`, `addressed_to_user_id` |
| `approval.decided` | S | `decision`, `scope_digest` (SHA-256 of the canonical scope) |
| `approval.expired` | S | `requested_at` |

### 10.8 Git, files, Docker (A, `typed_operation` or `collector`)

| Type | Payload |
|---|---|
| `git.commit.created` | `repository` (root-relative path, or remote URL with any user-info removed), `branch`, `commit`, `files_changed`, `insertions`, `deletions`, `files` (relative paths), `subject` (first line, redacted, 200 characters) |
| `git.branch.changed` | `repository`, `from`, `to` |
| `git.push.completed` | `repository`, `remote_name`, `ref`, `result` |
| `git.worktree.created` | `repository`, `worktree_path` |
| `file.written`, `file.deleted`, `file.uploaded` | `root_id`, `path` (relative), `path_class`, `size_bytes`, `op_id` |
| `docker.container.started`, `.stopped`, `.removed` | `container_id` (12 hex), `name`, `image` (name, tag, digest), `exit_code` |
| `docker.image.pulled` | `image`, `digest` |

### 10.9 System administration, NAS, backup

| Type | Class | Payload |
|---|---|---|
| `sysadmin.package.changed` | A | `manager`, `package`, `from_version`, `to_version`, `action` |
| `sysadmin.service.changed` | A | `unit`, `action`, `result` |
| `sysadmin.reboot` | A | `kind` (`requested`, `observed`), `boot_id` |
| `nas.share.accessed` | A | `share`, `protocol`, `access` (`read`, `write`) |
| `nas.health.sampled` | A | `volume`, `used_pct`, `smart_status`, `raid_state` |
| `nas.alert.raised` | A | `severity`, `code`, `message` (redacted) |
| `backup.run.started`, `.completed`, `.failed` | A | `backup_id`, `kind`, `target_class`, `size_bytes`, `duration_ms`, `sha256`, `encryption_key_fpr` |
| `backup.restore.tested` | S | `backup_id`, `outcome`, `pitr_target_utc` |

### 10.10 Security and policy (S, `hub_api`)

| Type | Payload |
|---|---|
| `policy.changed` | `policy_kind`, `policy_id`, `from_version`, `to_version` |
| `machine.group.created`, `machine.group.changed`, `machine.group.deleted` | `machine_group_id`; created: `name`, `machines` (how many); changed: `name`, `added`, `removed`; deleted: `grants_ended` |
| `machine.tagged` | `tags` |
| `grant.issued`, `grant.revoked` | `grant_id`, `grantee_kind`, `grantee_id`, `machine_id` or `machine_group_id`, `capabilities`; issued: `expires_at`, `reason`; revoked: `replaced` (a new one took its place) |
| `recording.viewed`, `recording.exported` | `recording_id`, `range_ms` |
| `export.created` | `export_id`, `scope`, `format`, `destination_kind` |
| `deletion.executed` | `scope`, `data_class`, `counts`, `chain_head_before`, `chain_head_after` |
| `retention.purged` | `data_class`, `partition`, `rows`, `last_row_hash` |
| `history.authorized`, `history.withdrawn` | `workspace_id`, `data_classes` (`command_history`, `ai_prompt_history`), `policy_version`: the explicit workspace setup authorization that turns structured history on (OD-1) |
| `emergency_access.started`, `.ended` | `emergency_access_id`, `user_id`, `reason_code`, `scope`, `expires_at`: Instance Administrator emergency access, visible to the organization (OD-9); Q12 (owner, 2026-12-11) needs `emergency_access.requested`, `.approved`, `.denied` as well (design note, POSTGRESQL-SCHEMA.md section 17.1) |
| `retention.warning` | `data_class`, `scope`, `expires_at` or `quota_used_pct` (OD-7 retention and quota warnings) |
| `archive.keep_forever.set`, `.cleared` | `scope`, `data_class`: authorized personal history kept without expiry (OD-7) |
| `clock.skew.detected` | `source_stream`, `offset_ms` |
| `hub.setup`, `hub.renamed`, `hub.connectors.changed`, `hub.mobile.changed` | `text` (`on`, `off`); the Hub's own chain; added 2026-12-23 (M13-S4b) |
| `preferences.changed` | `keys` (never the values); added 2026-12-23 (M13-S4b), today `prefs_changed` |

### 10.11 Synchronization and capture health (A)

| Type | Payload |
|---|---|
| `sync.conflict.detected` | `entity_type`, `entity_id`, `base_rev`, `current_rev`, `fields` (names only) |
| `sync.conflict.resolved` | `entity_type`, `entity_id`, `resolution` (`mine`, `server`), `resulting_rev` |
| `capture.gap.detected` | `source_stream`, `source_epoch`, `from_seq`, `to_seq` |
| `capture.hook.installed`, `.removed`; `recording.started`, `.paused`, `.stopped` | `shell` or `recording_id`, `policy_version`; a recording is output-only in its first release, never keystrokes (OD-6) |

### 10.12 `legacy.audit` (S, `legacy_import`)

One per migrated SQLite `audit` row: payload `{legacy_event, legacy_actor}`; the old `detail`
text goes to the table's `legacy_detail` column, opaque. Attribution follows
[MIGRATION-PLAN.md](MIGRATION-PLAN.md) section 3.3; `attribution.note = "legacy_import"`.

**Names during M13-S4b.** `gateway/src/store/audit.rs` maps the Hub's names of today to the names above, and back when a client
reads them. A name without an entry is stored as `hub.event.<name>` with today's text in `text`. Every event of today has an entry since 2026-12-23.
The last ones carry `text` only: `machine.imported`, `machine.link_limited`, `ssh.hostkey.trusted`, `ssh.hostkey.untrusted`,
`terminal.control.taken`, `terminal.control.released`, `terminal.control.expired`, `terminal.input.refused`, `terminal.created`, `terminal.ended`,
`terminal.start_refused`, `workspace.changed`, `agent.answer.sent`, `file.changed`, `git.changed`, `device.mobile.bad_signature`,
`device.mobile.unknown_device`, `hub.database.migrated`.

## 11. Schema evolution

1. Within `schema_version` 1, changes are **additive only**: a new optional payload field, a new
   event type, a new enum value of `capture_method` or `status`. Readers ignore unknown payload
   fields of a known type only after the Hub accepted them, so the Hub's payload schema is updated
   first.
2. Anything else (a renamed or removed field, a changed meaning, a new required field) is
   `schema_version` 2. The Hub accepts the current and the previous version for at least one
   minor release of the emitters; older emitters get a typed refusal, never silent loss (their
   outbox keeps the events).
3. An event type the Hub does not know (a newer emitter): the envelope is validated and stored
   with `payload` opaque, not indexed, and reported once per type and day. It is never dropped.
4. Stored events are never rewritten to a new version; readers know every version they may meet.
5. Event type names are never reused for another meaning; a retired type stays reserved.
6. Every change is a pull request that updates this file and the generated payload schemas.

## 12. Redaction and secrets

**Markers** (ASCII, inside a redacted string): `[[REDACTED:<class>]]` with class `password`,
`token`, `private_key`, `secret`, `credential_url`, `custom`; `[[SUPPRESSED:no-echo]]` for input
typed while the terminal does not echo; `[[TRUNCATED:<bytes>]]`. `redaction.fields` lists the
JSON paths changed (for example `payload.command`), `redaction.ruleset` the rule version. Rules
and their limits: [../activity/SESSION-RECORDING.md](../activity/SESSION-RECORDING.md).
Redaction runs on the machine before the outbox and again at the Hub before indexing or export;
an event with `redaction.applied = false` is never indexed
([../architecture/KNOWLEDGE-PLANE.md](../architecture/KNOWLEDGE-PLANE.md):43).

**Fields that must never carry a secret**, checked by the Hub before insert (a hit is redacted
and counted, never stored): every envelope field; and in payloads `command`, `cwd`, `subject`,
`action_summary`, `message`, `path`, `files`, `repository`, `image`, `name`, `device_name`,
`target_alias`, `host`. Never stored anywhere in an event: passwords, passphrases, private keys,
API tokens, session cookies or full session hashes (only the 8-hex tag), pairing codes,
enrollment tokens, vault material, file contents, terminal output, environment variables, typed
usernames of failed sign-ins. Recordings are separate encrypted objects under their own policy.

### Canonical form (for hashing)

`canonical(event)` = the envelope as stored, including `received_at_utc`, serialized with the
JSON Canonicalization Scheme of RFC 8785, **excluding** `source_ip` and `user_agent` (kept beside
the chain so they can expire sooner, DATA-PLANE section 6) and the chain fields themselves.
`row_hash = SHA-256(prev_hash || canonical(event))`. The migrated `legacy_detail` text is inside
the hash.

**Built 2026-12-23 (M13-S6)** for the security audit in `gateway/migrations/0006_audit_chain_and_retention.sql`: the
stored columns with a form version `v`, times in microseconds, whole numbers and ASCII keys only.

## 13. Points where sibling stage D files differed (settled by the stage lead, 2026-12-10)

Settled as proposed below: partitions by receive time; batch roots while open and a partition
digest at close; the nested stream fields stored as `source_stream`, `source_epoch`,
`source_seq`. The skew point was a misreading: ACTIVITY-INTELLIGENCE.md and DATA-PLANE.md both
use 120 s for `clock_suspect`; no file uses 2 s. DATA-PLANE.md was updated to match.

| Point | This file and POSTGRESQL-SCHEMA.md | Sibling | Proposal |
|---|---|---|---|
| Partition key of activity events | Hub receive time | DATA-PLANE section 4: occurrence time, with a late-arrivals partition | receive time: an emitter's clock cannot place rows in archived partitions; queries filter on `occurred_at` through an index |
| Skew threshold | not fixed here | ACTIVITY-INTELLIGENCE section 8: 2 s; DATA-PLANE section 4: 120 s | `skewed` from 2 s for display; 120 s for refusing signed requests (unchanged, `limits.rs:121`) |
| Activity tamper evidence | Merkle root per ingestion batch, chained | ACTIVITY-INTELLIGENCE section 9: digest per closed partition | both: batch roots while open, a partition digest at close |
| Stream field names | `source.stream/epoch/seq` | DATA-PLANE: `source_stream`, `source_epoch`, `source_seq`; ACTIVITY: `source_id`, `source_seq` | the nested form here, stored as the DATA-PLANE column names |

## 14. Acceptance criteria (M16 for the envelope and ingestion, M18 for the catalogue)

1. The JSON Schema validates 100 generated valid events of every type and rejects each of: a
   missing required field, an unknown envelope field, an uppercase trace id, an emitter-supplied
   `received_at_utc` that differs (overwritten, not trusted).
2. An event naming `organization_id` B sent over a machine link of organization A is stored under
   A with the field overwritten, and a security event records the mismatch.
3. Retrying a batch of 1,000 events stores 1,000 rows; a seq gap of 5 yields one
   `capture.gap.detected` with the right range.
4. A sign-in with a username field holding a password produces no event containing that text
   (seeded-string scan of the database and logs).
5. Hash verification over 10,000 security events passes; changing one byte of any hashed field
   fails at that row; nulling `source_ip` does not.
6. An emitter on schema 2 against a schema-1 Hub gets a typed refusal and keeps its outbox.
7. Organization B sending a stream, epoch and seq already used by organization A stores all of
   B's events; a `source.stream` not derived from the sending emitter is refused (F3).
8. An event from an emitter whose clock is six years off is stored with its exact
   `clock_skew_ms` and `quality = skewed` (F5).

## 15. Security considerations

- The Hub, not the emitter, decides tenant, actor and device; a compromised machine can lie only
  about its own events, and `capture_method` tells the reader how far to trust them.
- Redaction is incomplete by nature (master prompt section 17); the coverage view and the
  `redaction` object show what was done, never claim completeness.
- `trace_id` and `span_id` are random and carry no tenant or user data; activity payloads are
  never exported as telemetry (ACTIVITY-INTELLIGENCE section 10).
- History is never a queue: no consumer of these events re-runs a command, prompt, approval,
  file write or commit (SD-2).

## 16. Orchestrator events added by the M11 final corrections (2026-12-11)

**Status: PROPOSAL, NOT BUILT.** For
[../orchestration/ORCHESTRATOR-DESIGN.md](../orchestration/ORCHESTRATOR-DESIGN.md) section 20.
All additions are additive within `schema_version` 1 (section 11 rule 1): new types and new
optional payload fields. Class A is operational activity, S is security audit (section 2).
Payloads carry ids, digests and short redacted summaries only, never prompt, command or file
text.

| Type | Class | Payload |
|---|---|---|
| `task.state.changed` (new optional field) | A | `end_reason` (ORCHESTRATOR-DESIGN 20.1), `effective_step_class` |
| `workflow.run.started` (new optional fields) | A | `workflow_definition_sha256`, `inputs_sha256`, `trigger` (`manual`, `schedule`, `api`), `schedule_id`, `rerun_of_run_id` |
| `workflow.edge.resolved` | A | `run_id`, `from_task_id`, `to_task_id`, `conditions`, `resolution` (`taken`, `not_taken`), `end_reason` of the source |
| `source.pinned` | A | `run_id`, `repository_id`, `requested_ref` (redacted, 200 characters), `commit_sha`, `resolved_on_machine_id` |
| `source.synced` | A | `task_id`, `attempt_no`, `machine_id`, `commit_sha`, `method` (`fetch`, `bundle`), `bundle_sha256`, `verified` |
| `task.isolation.reported` | A | `task_id`, `attempt_no`, `declared_step_class`, `effective_step_class`, `checks` (`R1` to `R5`, each `held`, `not_held` or `not_enforced`), `mechanism`, `downgrade_reason` |
| `task.worktree.changed` | A | `task_id`, `attempt_no`, `machine_id`, `repository_id`, `mode`, `state`, `base_commit_sha` |
| `artifact.stored` | A | `task_id`, `output_name`, `sha256`, `size_bytes`, `media_type` |
| `artifact.transferred` | A | `run_id`, `from_task_id`, `to_task_id`, `input_name`, `sha256`, `size_bytes`, `state` (`verified`, `refused`), `refused_reason` |
| `schedule.changed` | S | `schedule_id`, `change` (`created`, `edited`, `paused`, `resumed`, `authority_taken_over`, `ended`), `workflow_id`, `workflow_version` |
| `schedule.suspended` | S | `schedule_id`, `reason` (`authority_revoked`, `template_retired`, `contract_invalid`) |
| `schedule.fired` | A | `schedule_id`, `scheduled_for`, `outcome` (the values of `schedule_fires.outcome`), `run_id` |
| `template.version.changed` | S | `kind` (`workflow`, `agent`), `template_id`, `version`, `definition_sha256`, `status` (`published`, `retired`) |
| `machine.limits.changed` | S | `machine_id`, changed limit names, `source` (`hub_admin`, `machine_policy`) |
| `provider.detected` | A | `machine_id`, `provider`, `version`, `declaration_covered` (boolean), `effective_items` (names) |
| `ai.usage.counter.reported` | A | `machine_id`, `provider`, `provider_version`, `counter_name`, `value`, `unit`, `limit_value` (if reported), `resets_at` (if reported) |
| `approval.requested` (new optional fields) | A | `binding_hash`, `commit_sha`, `branch`, `repository_id`, `workflow_version`, `actor_user_id`, `use_by` |
| `approval.decided` (new optional field) | S | `binding_hash` (equals `scope_digest` for new records; `scope_digest` stays for old readers) |
| `approval.invalidated` | S | `approval_id`, `binding_hash`, `changed_fields`, `superseded_by` |
| `approval.revoked` | S | `approval_id`, `binding_hash`, `revoked_by`, `revoked_via_device_id` |
| `approval.consumed` | S | `approval_id`, `binding_hash`, `task_id`, `attempt_no`, `fencing_token` |
| `knowledge.retrieved` | A | `task_id` or null, `actor_user_id`, filters (client, project, machine, time range, kinds), `hit_count`, `source_ids` (at most 20) |
| `workflow.history.viewed` | S | `run_id`, `viewer_user_id`, `view` (`summary`, `replay`, `recording`); a read record, starts nothing |

Rule kept from section 15: no consumer of these events re-runs a command, prompt, approval,
file write or commit. `workflow.history.viewed` and replay reads are records of reading only.
