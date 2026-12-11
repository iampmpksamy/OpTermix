# Sync engine (target design)

**Status: PROPOSAL, NOT BUILT.** Written 2026-12-10 for Milestone 11, stage D. Module C8 of
[../system-map/TO-BE.md](../system-map/TO-BE.md) (section 2.1). Implementing milestone: M14
([../system-map/GAP-ANALYSIS.md](../system-map/GAP-ANALYSIS.md):41). Answers master prompt
section 11 (synchronization part). Related: [CONTROL-PLANE.md](CONTROL-PLANE.md),
[DATA-PLANE.md](DATA-PLANE.md) (activity events are not sync events),
[ORCHESTRATION-PLANE.md](ORCHESTRATION-PLANE.md) (tasks and approvals),
[MACHINE-REGISTRY.md](MACHINE-REGISTRY.md). Tables (`entity_versions`, `sync_events`,
`sync_cursors`, `deletion_tombstones`, `event_outbox`, master prompt section 14) are defined in
`design/database/`.

## 1. What this file decides

1. The wire name stays `rea-sync.v1`. New behaviour is added as optional fields, new topics and
   features that the Hub announces and the client opts into. A `rea-sync.v2` is made only for the
   reasons in section 11.
2. Every durable entity has one authoritative owner (section 3), a revision, and a tombstone.
3. The event ring becomes a durable, per-organization log in PostgreSQL. The cursor keeps its
   shape `(epoch, seq)`; the epoch stops changing at each Hub start.
4. Clients may queue **metadata edits only** while offline, from a closed allow-list. Section 8
   lists what is never queued or replayed.
5. Every event is filtered by the subscriber's authorization before it is sent.

## 2. What exists today

| Fact | Evidence | Status |
|---|---|---|
| `subscribe {since, topics}`; snapshot first, then events ordered by `(epoch, seq)` | `protocol/rea-protocol/src/wire_sync.rs:1-6`, `:60-70` | IMPLEMENTED AND VERIFIED ([../audit/FEATURE-EVIDENCE-MATRIX.md](../audit/FEATURE-EVIDENCE-MATRIX.md):204) |
| Nine topics | `protocol/rea-protocol/src/wire_sync.rs:28-38` | same |
| Event: `epoch, seq, ts, topic, op (upsert, delete), key, rev?, value?` | `protocol/rea-protocol/src/wire_sync.rs:427-439` | same |
| Resync reasons `gap`, `epoch`, `overflow`, `schema`; snapshot `schema: 1` | `protocol/rea-protocol/src/wire_sync.rs:24`, `:442-447` | same |
| Ring of 4096 events or 8 MiB in memory; random epoch per start | `gateway/src/bus.rs:1-12`; `protocol/rea-protocol/src/limits.rs:194-195` | same; durable cursors NOT IMPLEMENTED (FEM:292) |
| Subscribe and publish under one lock: no event lost or doubled between snapshot and live stream | `gateway/src/bus.rs:10-12` | same |
| A client drops `seq` at or below its last; a filtered subscriber accepts gaps | `protocol/rea-protocol/src/wire_sync.rs:484-510` | same |
| Phones never get `devices` or `pairing`; everyone else gets everything | `gateway/src/sync_ws.rs:203-210`, `:234-238`; [../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):48 | no audience model |
| `op_id` de-duplicated 24 h in `op_log`; `issued_at` within 15 s; lost start answers `202 unknown`, never retried | `gateway/src/workspace_ops.rs:13-17`, `:104-127` | IMPLEMENTED AND VERIFIED (FEM:205) |
| Compare-and-set on `rev` for machines and preferences | `gateway/src/machines.rs:955-974`; `gateway/src/prefs.rs:6-9` | IMPLEMENTED AND VERIFIED |
| Tombstones for machines only, 30 days | `gateway/src/machines.rs:915-919`; `protocol/rea-protocol/src/limits.rs:219-220` | PARTIALLY IMPLEMENTED (FEM:207) |
| Protocol names announced in `GET /api/v2/hub`; no range negotiation | `protocol/rea-protocol/src/lib.rs:52-60`; `gateway/src/api_v2.rs:266` | PARTIALLY IMPLEMENTED (FEM:208) |
| No client offline queue; the web keeps nothing across reloads | `docs/ARCHITECTURE-DECISIONS.md:291`; FEM:206 | NOT IMPLEMENTED |
| The desktop already keeps pending preference edits in `prefs-pending.json` | [../audit/FEATURE-EVIDENCE-MATRIX.md](../audit/FEATURE-EVIDENCE-MATRIX.md):215 | DISABLED BY CONFIGURATION |
| Never queued or replayed list | `docs/SYNC-CONFLICT-RESOLUTION.md:103-124` | enforced at three layers |

FEM = [../audit/FEATURE-EVIDENCE-MATRIX.md](../audit/FEATURE-EVIDENCE-MATRIX.md).

## 3. Authoritative owner per entity

Persistent topics are written to the durable log. Volatile topics are rebuilt from the machines
after a Hub restart and stay in memory, as today.

| Topic | Entity | Authority | Class | Client may write | Tombstone |
|---|---|---|---|---|---|
| `machines` | registry record | Hub (C5) | persistent | yes, `base_rev` ([MACHINE-REGISTRY.md](MACHINE-REGISTRY.md)) | yes |
| `machines` | live state, core facts | the machine, through its route | volatile part of the record | no | — |
| `devices` | user devices | Hub (C4) | persistent | rename only, `base_rev` (`gateway/src/api_v2.rs:586-587`) | yes |
| `workspaces` | a core's layout ("space", SC-4, decided by Q7a on 2026-12-11) | the owning core | persistent copy in `workspace_cache`; the core's version wins | edits with `base_version` (`protocol/rea-protocol/src/wire_sync.rs:549-554`) | yes |
| `terminals` | terminal facts | the owning core | volatile | no | — |
| `leases` | control leases | the owning core (ADR-16) | volatile | no (take and release are interactive) | — |
| `inbox` | "needs you" items | derived from terminal facts, never stored (`gateway/src/agents.rs:9-12`) | volatile | mark seen only, interactive | — |
| `prefs` | shared and per-person preferences | Hub (C8), per key | persistent | yes, per-key `base_rev` | yes |
| `pairing` | pairing window and requests | Hub (C4) | persistent, Admin audience | no | yes |
| `sync` | Hub information | Hub | volatile | no | — |
| `tenancy` (new) | organizations, clients, tenancy workspaces, projects, memberships | Hub (C2) | persistent | Admin, `base_rev` | yes |
| `grants` (new) | machine grants of the subscriber, or all for Admins | Hub (C3) | persistent | Admin, online only | yes |
| `enrollments` (new) | enrollment requests and their state | Hub (C6) | persistent, Admin audience | no | yes |
| `credentials` (new) | vault credential references: id, kind, fingerprint, state | Hub (C7) | persistent, Admin audience | no | yes |
| `tasks`, `approvals` (new) | metadata of tasks and pending approvals | Hub (O2, O6), see [ORCHESTRATION-PLANE.md](ORCHESTRATION-PLANE.md) | persistent | no; decisions are online API calls | yes |
| `alerts` (new) | machine and NAS alerts | Hub (D3) | persistent | acknowledge, `base_rev` | yes |

The topic `workspaces` keeps its name on the wire although it carries core layouts; tenancy
workspaces use the new topic `tenancy` so one word never means two things on the wire (SC-4; Q7a, owner 2026-12-11: keep workspace and space separate in APIs, schema and UI).
The `credentials` topic carries no key material in any field, by type: its value type has no
field that could hold one.

## 4. Versioned events and the durable log

- Each organization has its own log: `(organization, epoch, seq)`, also an independent client
  organization (OD-4). A subscriber reads one organization at a time. Sequence gaps then reveal
  nothing across tenants. The organization switcher of every app (OD-4) closes the current
  subscription and opens one for the newly selected organization with that organization's own
  cursor; cached rows of the previous organization are hidden at once and never merged.
- `epoch` becomes the id of that log. It changes only when the log is reset: a restore from a
  backup older than some events, or an Admin-requested reset. A Hub restart keeps it, so clients
  resume instead of resyncing (today a restart forces a full resync: `gateway/src/bus.rs:4-5`).
- `seq` is assigned in the same transaction that changes the entity, so an event exists if and
  only if the change was committed.
- New optional event fields (Hub-to-client types are lenient,
  `protocol/rea-protocol/src/wire_sync.rs:6`): `origin_op` (the `op_id` that caused it),
  `deleted_at` on deletes. `rev` is filled for every persistent entity.
- Volatile topics keep a memory ring per organization. Their events take seq numbers from the
  same counter but are not written to disk.
- Retention: the log keeps events for a period chosen in M14 from measurements (proposal: at least
  as long as the longest allowed offline queue, section 7). A cursor older than the log gets
  `resync` with reason `gap` and a snapshot, as today.

## 5. Durable cursors and snapshot recovery

- The client keeps its cursor: the web in IndexedDB, Android in its app storage, the connector and
  agent in their state folder. Cleared on sign-out and on revocation.
- `sync_cursors` on the Hub records the last cursor each device acknowledged, for diagnostics and
  for retention decisions. Correctness does not depend on it.
- Resume after a Hub restart: persistent events after the cursor come from the log. Volatile
  topics are sent again as a partial snapshot (new message `snapshot_part {topics, seq}`) for
  clients that announced the feature `topic_resync`. Older clients get today's full resync.
- A snapshot is built from PostgreSQL plus memory under the subscribe lock, stamped with the seq
  it reflects, exactly as `gateway/src/bus.rs:10-12` does now.

```mermaid
sequenceDiagram
  autonumber
  participant C as Client
  participant S as Sync engine
  participant L as Durable log
  participant M as Volatile state
  C->>S: subscribe since org1 E7 seq 120, topics, features topic_resync
  S->>L: events of org1 after 120 in epoch E7
  alt cursor still in the log
    L-->>S: events 121 to 140
    S->>S: drop events the subscriber may not see
    S-->>C: event 121 ... event 140
    S->>M: terminals, leases, inbox of org1
    S-->>C: snapshot_part terminals leases inbox at seq 140
  else epoch changed or cursor older than the log
    S-->>C: resync reason gap or epoch
    S-->>C: snapshot at seq 140
  end
  S-->>C: live events from 141
  Note over C,S: nothing typed, no prompt, approval, file write or commit is sent again
```

## 6. Conflicts, optimistic concurrency, idempotency, duplicates

**Concurrency.** Every client write names the revision it saw: `base_rev` for records,
`base_version` for layouts. A mismatch is refused with the current record (409, as
`gateway/src/machines.rs:974`), or, for preferences, `{ok:false, rev, current}` (as
`gateway/src/prefs.rs:6-9`). The person chooses. The Hub never merges two edits of one field.
Different keys of a preference set merge, because each key has its own revision.

**Identity conflicts are not edit conflicts.** A machine that answers with another identity is
held (`identity_conflict`, `gateway/src/machines.rs:13-15`) and never merged automatically.

**Idempotency.** Every write carries an `op_id` (`op_` plus 26 characters, or a UUID,
`gateway/src/workspace_ops.rs:105-106`). The op log moves to PostgreSQL, keyed by organization
and `op_id`, kept 24 h as today. The same id with another body answers 422. An outcome the Hub
cannot know answers `202 unknown` and is reconciled on the machine, never retried by the Hub.

**Duplicate prevention.** Events: the client drops `seq` at or below its last. Entities: natural
keys refuse a second record (core id, machine-key fingerprint, enrollment id, vault credential
fingerprint); a near match (same host, other identity) is shown as `possible`, never merged
(`docs/MACHINE-REGISTRY.md:170-176`).

```mermaid
sequenceDiagram
  autonumber
  participant A as Phone of person A
  participant B as Web of person B
  participant H as Hub API
  participant S as Sync engine
  A->>H: PATCH machine mc_x name Build-1, base_rev 4, op_id a1
  B->>H: PATCH machine mc_x name CI box, base_rev 4, op_id b1
  H->>H: a1 matches rev 4, write, rev 5
  H->>S: machines upsert mc_x rev 5 origin_op a1
  H-->>A: 200 rev 5
  H->>H: b1 has base_rev 4, current is 5
  H-->>B: 409 conflict with current record rev 5
  S-->>B: event machines mc_x rev 5
  B->>B: show both values, person chooses
  B->>H: PATCH name CI box, base_rev 5, op_id b2
  H-->>B: 200 rev 6
```

## 7. Offline metadata queues

Clients may keep a queue while the Hub is unreachable, of these operations only:

| Queueable | Why it is safe |
|---|---|
| rename or describe a machine or device; tags; group membership of a machine | metadata; conflicts surface through `base_rev` |
| person's favourites and preferences | per-key compare-and-set; already done by the desktop (`prefs-pending.json`) |
| acknowledge an alert; mark an inbox item seen | idempotent; harmless if stale |
| notes on a machine or task, if [ORCHESTRATION-PLANE.md](ORCHESTRATION-PLANE.md) defines them | text the person wrote, not an instruction |

Rules:

1. Each entry holds `op_id`, entity, `base_rev`, the change, and its creation time. Stores: SQLite
   on desktop and Android, IndexedDB in the browser (TO-BE section 7).
2. On reconnect the entries are sent one by one through the normal API, oldest first. A 409 stops
   that entry and shows the conflict; nothing is forced.
3. Queued metadata is exempt from the 15 s `issued_at` rule of interactive operations
   (`gateway/src/workspace_ops.rs:13-15`), and only because it is on this list. Its freshness is
   checked by `base_rev`.
4. An entry older than the queue limit (proposal 7 days, measured in M14) is dropped and shown.
5. Sign-out, device revocation or membership removal empties the queue without sending it.
6. The Hub refuses a queued-class request for any operation not on the list (server-side check,
   not only client restraint).

## 8. Never queued and never replayed

These are refused by clients, by the Hub and by the machine if they arrive late, twice, or from a
queue. Recorded history of them is evidence, never an executable queue (master prompt section 11;
`docs/SYNC-CONFLICT-RESOLUTION.md:103-124`).

| Never queued or replayed | Source of the rule |
|---|---|
| terminal input and resize | today |
| terminal start and end | today |
| agent prompts and answers | today |
| approval decisions | today; O6 |
| Git stage, unstage, commit | today |
| file writes, uploads, trash | today |
| space, tab and pane removal | today |
| lease take | today |
| destructive commands of any kind, including NAS administrative changes | master prompt sections 11, 20 |
| task submission, workflow start, retry, cancel | master prompt section 19; O2 has its own server-side queue, never filled from a client's offline queue |
| vault actions: generate, import, install key, rotate, revoke, retire | this design; [SSH-VAULT.md](SSH-VAULT.md) |
| enrollment approval, grant issue or revoke, membership or role change | this design |
| machine create or delete; connection method change | this design |
| anything rebuilt from activity records, recordings or the knowledge index | master prompt sections 11, 17 |

## 9. Authorization-aware filtering

- Each event carries an audience computed at publish time: organization, client, machine,
  required grant capability, required role (TO-BE section 9, steps 1 to 5).
- At send time the sync engine checks the subscriber against it. A denied subscriber gets no
  event, no count and no hint. Per-organization logs keep gaps inside one tenant.
- When the audience shrinks (grant revoked, client changed, membership removed), the subscriber
  gets `delete` events for what left its view and open terminal streams close, within the 5 s
  target, 30 s at most under healthy connectivity (OD-10, confirming SC-7). A subscriber whose membership ends is closed with 4403.
- Snapshots are filtered the same way. Today's phone filter (`gateway/src/sync_ws.rs:206-210`)
  becomes one case of this rule (device capability, step 5).

## 10. Deletion tombstones

- Every persistent entity gets a tombstone on delete: id, topic, `rev`, deletion time, actor. No
  name or content.
- Tombstones stay at least as long as the log retention, so any client that may still resume
  learns the delete. Today's 30 days for machines is the floor.
- A deleted machine whose identity comes back is a new record in `pending_review`, as today
  (`gateway/src/machines.rs:16-17`).
- Authorized deletion of activity data and its propagation to indexes belongs to D6
  ([DATA-PLANE.md](DATA-PLANE.md)).

## 11. Capability negotiation and versions

- `GET /api/v2/hub` already lists protocol names (`gateway/src/api_v2.rs:266`). It gains, per
  protocol, a `features` list and a `topics` list.
- `Subscribe` refuses unknown fields (`protocol/rea-protocol/src/wire_sync.rs:65-70`) and unknown
  topics (test at `:1025`). So a client sends a new field (`org`, `features`) or a new topic only
  when the Hub announced it. Old clients keep working unchanged.
- Features proposed for M14: `org_scope`, `durable_epoch`, `topic_resync`, `tombstone_meta`,
  `queued_metadata`.
- `rea-sync.v2` is made only if the ordering guarantee or the cursor meaning must change in a way
  an old client would misread, not for new data. If made, the Hub serves v1 and v2 side by side
  for a deprecation period stated in the release notes, and `resync` reason `schema` tells a v1
  client its snapshot schema changed.

## 12. Local mode and later migration into the Hub

- **Local mode** exists on the desktop: no `device.json` or `remote_access: false` means no
  connector and nothing leaves the computer (`docs/ECOSYSTEM-ARCHITECTURE.md:173-180`). It stays.
  Android and the web have no local mode (FEM:110); they show cached, read-only data when the Hub
  is unreachable and say so.
- **Selective migration** after pairing: the desktop lists what it can bring, each item chosen by
  the person and authorized by the Hub:

| Item | Becomes | Authorization |
|---|---|---|
| SSH machines of the desktop's core | registry records through import ([MACHINE-REGISTRY.md](MACHINE-REGISTRY.md) section 7) | Owner or Admin, step-up, host-key confirmation |
| an SSH private key on the desktop | a vault credential, only by the separate import action, the key selected explicitly by the person, never a sweep of the desktop's keys (OD-2, M15) | Owner or Admin, separately authorized |
| the desktop's SSH configuration | proposed registry records and jump chains, reviewed before creation ([SSH-VAULT.md](SSH-VAULT.md) section 3.1; OD-2) | Owner or Admin, step-up |
| preferences | shared or per-person preferences | the person, per group, as today |
| layouts | stay on the desktop's core; the Hub caches them | none: the core stays authoritative |

  Never migrated: shell history, scrollback, `rea-programs.json`, the local `audit.jsonl`, OS
  keystore items. Each item has its own `op_id`, so a cut migration resumes without duplicates.

## 13. Left open

- Log retention period and queue age limit (measure in M14).
- Whether `grants` is visible to non-Admins beyond their own grants.
- Whether the web's cursor store in IndexedDB must be encrypted at rest.

## 14. Acceptance criteria (M14)

1. A client subscribed with a cursor before a Hub restart receives exactly the persistent events
   it missed and a partial snapshot of volatile topics; no full resync (test with a restart).
2. A cursor older than retention gets `resync` and a snapshot; no event is applied twice
   (seq check in the test client).
3. Two organizations on one Hub: a subscriber of one sees no event, count or seq of the other.
4. Revoking a grant removes the machine from the subscriber's view and closes its terminal
   streams within 5 s.
5. An offline queue entry of each queueable kind applies after reconnect; an entry with a stale
   `base_rev` shows a conflict; a forged queued request for a never-queued operation is refused
   by the Hub (test per row of section 8).
6. Typed input, a prompt and a commit sent while disconnected are never executed after the
   reconnect (existing replay test `web/e2e/m08-replay.spec.ts:15` extended to every client).
7. An unmodified v0.12.0 web client still works against the new Hub.

## 15. Security considerations

- The durable log is a new store of metadata: it inherits tenant isolation (row-level security in
  `design/database/`) and the retention of D6.
- Sync events carry no terminal bytes, no input, no key material, no file content, as today. The
  value types are allow-listed; a new topic adds a typed value, never a free JSON passthrough.
- An offline queue is a replay surface. It is limited by the server-side allow-list in section 7,
  not only by client code.
- A stolen cursor gives nothing: subscribing still needs a valid session or device signature.
