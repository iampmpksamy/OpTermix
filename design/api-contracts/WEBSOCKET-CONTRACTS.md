# OpTermix real-time contracts: sockets and signed requests

**Status: sections 2 to 6 describe what exists (cited from code); sections 7 to 10 are a
PROPOSAL, NOT BUILT.** Written 2026-12-10, Milestone 11 stage D, for master prompt section 25.
No test was run for this file. **Corrected 2026-12-11:** section 13 adds the orchestrator topics and machine-link messages of the M11 final corrections ([../orchestration/ORCHESTRATOR-DESIGN.md](../orchestration/ORCHESTRATOR-DESIGN.md) section 20).

The single definition of every existing message is the `protocol/rea-protocol` crate
(`protocol/rea-protocol/src/lib.rs:11-12`); [../../docs/SYNC-PROTOCOL.md](../../docs/SYNC-PROTOCOL.md)
and [../../docs/DEVICE-PAIRING.md](../../docs/DEVICE-PAIRING.md) are the prose references the crate
must match. Where this file summarizes, the crate wins. Versioning rules shared with HTTP are in
[API-OVERVIEW.md](API-OVERVIEW.md) section 3; threats in
[../security/THREAT-MODEL.md](../security/THREAT-MODEL.md).

## 1. What this file decides, and what it leaves open

Decides (pending the owner): no wire name changes for branding (SD-5); new `rea-sync.v1` topics and
new `rea-connector.v1` messages are additive and sent only after the Hub announced them, the rule
also taken by [../architecture/SYNC-ENGINE.md](../architecture/SYNC-ENGINE.md) section 11 and
[../architecture/REMOTE-AGENT.md](../architecture/REMOTE-AGENT.md) section 6; `rea-connector.v2`
is reserved for a change an old peer would misread (for example channel-bound framing against
AR-1); enrollment is HTTP followed by the link; activity travels from machines as acknowledged
batches, never as a command path.

Leaves open: the event envelope fields
([../activity/ACTIVITY-INTELLIGENCE.md](../activity/ACTIVITY-INTELLIGENCE.md)); task states and
fencing semantics ([../orchestration/ORCHESTRATOR-DESIGN.md](../orchestration/ORCHESTRATOR-DESIGN.md)
section 9); whether channel-bound framing is built (decision in M16; otherwise AR-1 is
re-accepted).

## 2. The protocols today

| Name | Kind | Path | Peers | Authentication | Source |
|---|---|---|---|---|---|
| `rea-sync.v1` | WebSocket | `GET /api/v2/events` | web, Android → Hub | owner cookie and exact Origin, or a verified `Rea-Mobile` upgrade; re-checked every 30 s | `gateway/src/sync_ws.rs:92-111`; `wire_sync.rs` |
| `rea-terminal.v2` | WebSocket | `GET /api/v2/attach/{core_id}/{address}` | web, Android → Hub | the same | `gateway/src/attach_v2.rs:106`; `wire_terminal.rs` |
| `rea-terminal.v1` | WebSocket | `GET /api/v1/attach/{*address}` | M07 clients | owner cookie, Origin | `gateway/src/ws.rs:1-20,42` |
| `rea-connector.v1` | WebSocket | `GET /api/v2/connector` | connector → Hub (outbound WSS) | Ed25519 mutual authentication; any Origin or Cookie refused | `gateway/src/link.rs:871-918`; `wire_connector.rs` |
| `rea-mobile.v1` | **signed HTTP requests, not a socket** | any route in `mobile::ALLOWED`, including the two socket upgrades above | phone, tablet, watch → Hub | `Authorization: Rea-Mobile ...` | `wire_mobile.rs:1-15`; `gateway/src/mobile.rs:56-76` |

`rea-mobile.v1` is a request-signing scheme. A phone's sockets speak `rea-sync.v1` and
`rea-terminal.v2`; their upgrade request is signed like any other request (`mobile.rs:56-76`, the
lines `GET /events` and `GET /attach/{id}/{*address}`). The name is listed in `PROTOCOLS`
(`lib.rs:58-60`) so that `GET /api/v2/hub` can announce it.

## 3. `rea-sync.v1` (as built)

Purpose: the Hub's metadata state for clients, as a snapshot then ordered events
(`wire_sync.rs:1-6`). Schema number 1 (`wire_sync.rs:24`).

**Client → Hub** (`wire_sync.rs` `ClientMsg`; unknown fields refused):

| `type` | Fields |
|---|---|
| `subscribe` | `since: {epoch, seq} or null`, `topics: [machines, devices, workspaces, terminals, leases, inbox, prefs, pairing, sync]` |
| `ping` | — |

**Hub → client** (`HubMsg`; clients accept unknown fields):

| `type` | Fields |
|---|---|
| `snapshot` | `schema, epoch, seq, server_time_ms, hub:{hub_id, name, version, connectors_enabled}, machines[], devices[], workspaces{}, terminals[], leases[], inbox[], prefs:{values, revs}, pairing:{window, requests}, sync` |
| `event` | `epoch, seq, ts, topic, op: upsert or delete, key, rev?, value?` |
| `resync` | `reason: gap, epoch, overflow or schema` |
| `heartbeat` | `epoch, seq` |

Semantics: events totally ordered by `(epoch, seq)`; a client drops seq at or below the last
applied and resyncs on a gap or another epoch (`wire_sync.rs:3-5`); `epoch` is a per-process
random string, so a Hub restart forces a snapshot. A phone's socket never receives the `devices`
and `pairing` topics, and its snapshot lists only itself (`sync_ws.rs:204-236`).

Limits and closes: client messages 64 KiB (`sync_ws.rs:43`); messages burst 20 at 10 per second,
subscribes burst 5 at 0.5 per second (`sync_ws.rs:83`); 8 sockets per session, 64 overall
(`sync_ws.rs:45-46`); client socket backlog 1 MiB then resync (`limits.rs:196`); heartbeat 15 s
(`limits.rs:197`). Close codes: 4401 session ended, 4403 forbidden, 4413 too large, 4429 rate,
1001 Hub stopping (`wire_sync.rs:16-22`), 4400 bad message (`sync_ws.rs:287`). An unknown
message or topic closes the socket with 4400.

## 4. `rea-terminal.v2` (as built)

One terminal per socket. Query: `cols, rows` (required, 10-500 and 4-300), `mode=auto|observe|take`,
`fit=keep|reflow`, `resumed=0|1`, `client_id=cl_…` (required), `epoch` (with `resumed=1`); an
unknown or repeated key is refused (`wire_terminal.rs:51-125`).

| Direction | Frame | Content |
|---|---|---|
| Hub → client | text | `hello {protocol, terminal:{core_id, address, machine_id, cols, rows, state, pid, created_ms}, mode, lease, fit}`; `control {mode, lease, reason: taken, released, expired, granted, local_take}`; `size {cols, rows}`; `exit {code}`; `lost {reason: machine_offline, hub_restart, core_lost, program_lost, machine_revoked}`; `error {code, message}`; `pong` |
| Hub → client | binary | terminal output bytes |
| client → Hub | text | `resize {cols, rows}` (control with reflow only); `take`; `release`; `fit {mode}`; `ping` (unknown fields refused) |
| client → Hub | binary | input, 64 KiB or less, **only while in control mode** (`wire_terminal.rs` `input_allowed`) |

Closes: 4000 ended, 4001 (v1 only) demoted, 4401 auth, 4403 forbidden, 4404 no terminal, 4413 too
large, 4429 rate (`wire_terminal.rs:13-22`). Input is never buffered or replayed on any hop
(TM-23; `docs/ECOSYSTEM-SECURITY.md:63`).

`rea-terminal.v1` keeps M07's messages (`hello`, `exit`, `lost`, `control`, `pong`, `error`;
client `resize`, `ping`; binary input for the controller) on the same lease book
(`gateway/src/ws.rs:1-20`).

## 5. `rea-connector.v1` (as built)

Outbound WSS from the connector; text frames are one JSON object `{t: <type>, ...}`; binary frames
`[u32 LE stream_id][u8 kind][payload ≤ 64 KiB]`, kind 0 only; every message type refuses unknown
fields (`wire_connector.rs:1-16`).

| Phase | Hub → connector | Connector → Hub |
|---|---|---|
| Authentication (text ≤ 4 KiB, 10 s) | `auth.challenge {v, hub_id, hub_nonce, ts, hub_sig}`; `welcome {session_id, machine_id, hub_epoch, server_time_ms, heartbeat_ms, limits, hub_sig2}`; `revoked {sig?}` | `auth.proof {device_id, device_nonce, ts, sig}` |
| Capability | `hello.ack`; or close 4426 | `hello {protocol, connector_version, app_version, os, arch, hostname, device_name, desktop_lease_support, core, policy, agents, adapters, key_store}` |
| State | `hold {reason}`, `resume`, `registry {machines, devices}`, `prefs`, `prefs.result`, `rotate.ack` | `snapshot.begin`, `terminals`, `doc`, `doc.part`, `sightings`, `snapshot.end`, `ev`, `policy.changed`, `core.state`, `device.rotate`, `rotate.done`, `prefs.local`, `prefs.offer` |
| Streams | `stream.close`, `stream.resize`, `stream.credit`, binary input | `stream.size`, `stream.mode`, `stream.closed`, binary output |
| Requests | `req {id, op, op_id, issued_at, client:{client_id, session, device_id, label}, params}` | `res {id, ok, result or error:{code, message}}` |
| Liveness | `ping`, `pong` | `ping`, `pong`, `bye {reason}` |

Variant names: `wire_connector.rs:1509-1553` (connector) and `:1776-1810` (Hub). Ops on the
allow-list: `sync.snapshot`, `workspace.get`, `workspace.edit`, `terminal.start`, `terminal.find`,
`terminal.end`, `terminal.mark`, `terminal.read`, `stream.open`, `lease.take`, `lease.release`,
`agent.answer`, `agents.detect`, `registry.sightings`, the files and git ops
(`wire_connector.rs:2105-2108,2178-2260`). Each needs a capability from the machine's local
policy; after pairing only `view` and `layout_edit` are on (`wire_connector.rs:260-264`).
Interactive ops need `op_id`, `issued_at` within 15 s, and are de-duplicated (10,000 entries,
24 h) (`docs/SYNC-PROTOCOL.md:312-321`). Error codes: `wire_connector.rs:2132-2156`.

Closes: 1000, 1001, 1012 restart, 4400 bad message, 4401 auth, 4403 revoked, 4404 disabled, 4408
heartbeat, 4409 conflict or superseded, 4413 too large, 4426 upgrade required, 4429 rate
(`wire_connector.rs:27-44`). Heartbeat 15 s, link dead after 45 s (`limits.rs:50-51`).

## 6. `rea-mobile.v1` (as built)

`Authorization: Rea-Mobile v=1,device=<dv_ id>,ts=<Unix ms>,nonce=<b64u 32 bytes>,sig=<b64u 64 bytes>`
(`wire_mobile.rs:215-260`); the signature (ECDSA P-256) covers the Hub id, device id, method,
path and query, body SHA-256, time and nonce (`auth_mobile.rs:40`). The Hub checks ±120 s, the
signature, the device's state, the nonce once, then a budget of 20 per second, burst 60
(`mobile.rs:585-637`). Device routes for pairing, poll and self-revoke take no cookie, no Origin,
4 KiB bodies (`wire_mobile.rs:3-11`). `POST /api/v2/mobile/hello` returns the Hub's Ed25519
signature over the phone's fresh nonce, which the app checks against the key pinned at pairing
before opening any socket (TM-37). On a phone's open sockets a revocation is checked on every
message (`mobile.rs:754-757`).

## 7. Versioning and negotiation (proposed)

1. **Names never change for branding** (SD-5). `rea-` prefixes stay, also after the backend
   rename to OpTermix.
2. **Discovery first.** `GET /api/v2/hub` keeps `protocols` and gains `features` (see
   API-OVERVIEW section 3.1). A client sends a new topic, field or query parameter only when its
   feature name is listed, because today's Hub closes with 4400 on an unknown sync topic
   (`sync_ws.rs:287`) and refuses an unknown attach parameter (`wire_terminal.rs:105`).
3. **Within a version**, additions are new topics, new optional fields in Hub → client messages,
   and new Hub → client message types sent only to clients that asked for them.
4. **A new version is a new name**, offered by the client in `Sec-WebSocket-Protocol`, newest
   first; the Hub echoes the one it chose. Old names stay served for the window of API-OVERVIEW
   section 3.3.
5. **Compatibility matrix** for every new version: old client with new Hub, new client with old
   Hub, both new ([../branding/BRAND-MIGRATION-PLAN.md](../branding/BRAND-MIGRATION-PLAN.md) G9).

## 8. Proposed additions to `rea-sync.v1`

All topics are audience-filtered by the authorization chain (TO-BE section 9): a denied identity
gets no event, no key and no count. Today every signed-in client gets everything
([../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):48); the filter is M14 (moved, proposal).

The topic list and the sync features are owned by
[../architecture/SYNC-ENGINE.md](../architecture/SYNC-ENGINE.md) sections 3 and 11; this table
repeats them as wire contracts and adds three rows of its own (marked *). Feature names in
`GET /api/v2/hub` are per protocol (SYNC-ENGINE section 11): `org_scope`, `durable_epoch`,
`topic_resync`, `tombstone_meta`, `queued_metadata` (M14).

| Topic or change | `key` | `value` (summary only) | Audience | Milestone |
|---|---|---|---|---|
| `subscribe` gains `org` (feature `org_scope`) | — | — | members of that organization; one organization per socket. The organization switcher of every app (OD-4) closes the socket and subscribes again for the selected organization with that organization's cursor | M14 |
| stable `epoch` across restarts (feature `durable_epoch`) | — | `since` survives a Hub restart | — | M14 |
| `tenancy` | object id | organizations, clients, tenancy workspaces, projects, memberships | members; edits by Owner, Admin | M14 |
| `grants` | grant id | `{grant_id, machine_id, capabilities[], expires_at}` | the grantee; Owner, Admin | M14 |
| `enrollments` | request id | `{request_id, state, machine_name, os, key_fpr, requested_at, expires_at}`; never the token | Owner, Admin | M16 |
| `credentials` | credential id | `{credential_id, kind, fingerprint, state}`; the value type has no field that could hold key material | Owner, Admin | M15 |
| `tasks` | task id | `{task_id, workflow_id?, state, machine_id?, agent_id?, updated_at}`; states of ORCHESTRATOR-DESIGN section 4 (CREATED to UNKNOWN); fields added in section 13 (`end_reason`, `effective_step_class`, `source_commit_sha`) | Grant(tasks) on the task's machine; its creator | M22 |
| `approvals` | approval id | `{approval_id, task_id?, machine_id, action_kind, summary, expires_at, state}`; section 13 adds `binding_hash`, `repository`, `branch`, `commit_sha`, `workflow_version`, `actor_id` and the states `revoked`, `invalidated`, `consumed` | the people it is addressed to | M22 |
| `alerts` | alert id | machine and NAS alerts; acknowledge with `base_rev` | Grant(view) | M20 |
| * `activity` | `(source_id, source_seq)` | `{kind, machine_id, actor_ref, occurred_at, severity}`; no command text, no output | per role (TO-BE section 10, "Read activity") | M18; not in SYNC-ENGINE's list: to be agreed there |
| * `terminals` value gains `recording: {active, policy_ref}` and `history: {commands, prompts}` | — | the indicator of master prompt section 17: full output recording (off by default) and structured command and AI prompt history (on after the workspace setup authorization) shown separately (OD-1) | everyone who sees the terminal | M19 |
| * `machines` value gains `health: {state, checked_at}` | — | — | as `machines` | M14, M20 for NAS |

Detail bodies (a command's text, a recording, an approval's full context) are fetched over HTTP,
where reads are audited; the stream carries summaries only. No topic carries anything a client
could replay as input (rule 2 of the threat model).

## 9. Proposed additions to `rea-terminal.v2`

| Feature | Change | Why |
|---|---|---|
| `terminal.recording` | attach query gains `features=recording`; the Hub then sends `{type:'recording', active, reason}` on attach and on every change | the visible indicator (OD-1, section 17); old clients never receive an unknown type |
| `terminal.revoked_scope` | `lost.reason` gains `grant_revoked`, sent only to clients that listed the feature; others get `machine_revoked`, which they understand | 5 s revocation of a grant, 30 s at most (OD-10, confirming SC-7) |
| `terminal.private` | `{type:'private', active}` from the Hub when a session is in private mode (recording suppressed) | section 17 private mode |

Input rules stay: binary input only in control mode, never buffered.

## 10. Machine link additions and enrollment (proposed)

`rea-connector.v1` refuses unknown fields in both directions (`wire_connector.rs:5`), and the
Hub closes 4426 on any other `hello.protocol` (`gateway/src/link.rs:1187-1188`). So every
addition below is sent by the connector or agent only after it read the feature in
`GET /api/v2/hub` (it already reads that route before pairing: `docs/DEVICE-PAIRING.md` "2.
Probe"), and by the Hub only to a link whose `hello` carried the matching `features` entry. A
0.12.0 Hub announces none, and the link runs as today. This is the negotiation rule of
REMOTE-AGENT.md section 6; it keeps the wire name.

| Addition (feature) | Direction | Content | Milestone |
|---|---|---|---|
| `features` in `hello` (`link_features`) | C → H | the list of additions the machine speaks; sent only to a Hub that announced `link_features` | M16 |
| machine identity in `hello` (`machine_identity`) | C → H | `machine_kind: desktop or headless`, `machine_key_fpr` (SC-6) of at least 128 bits, shown as grouped hexadecimal (Q14, owner 2026-12-11); the Hub verifies the full public key it pinned at approval, never the short form alone (OD-10; Q14) | M16 |
| `activity` (`activity_batches`) | C → H | `{source_id, events: [envelope]}` from the machine's SQLite outbox, already redacted on the machine; envelope of ACTIVITY-INTELLIGENCE section 12 | M16 contract, M18 full |
| `activity.ack` (`activity_batches`) | H → C | `{source_id, up_to_seq, rejected: [{source_seq, code}]}`; unique `(source_id, source_seq)` at the Hub; the machine drops only acknowledged rows | M16 |
| `health` (`health`) | C → H | heartbeat payload: load, disk, service state; NAS collectors in M20 | M16, M20 |
| task fields on `req` (`task_fencing`) | H → C | `task: {task_id, attempt, epoch}` beside `op_id`; the machine keeps the highest `epoch` per task and refuses a lower one (ORCHESTRATOR-DESIGN section 9) | M22 |
| `task.start`, task heartbeat (`task_fencing`) | both | as ORCHESTRATOR-DESIGN section 9; a typed op on the allow-list, under the `start` capability and the machine's local policy; section 13 adds the pinned source, isolation profile, approval binding, source sync, artifacts and limits | M22 |
| `recording.policy` (`recording`) | H → C | the policy that applies (workspace, client, machine and session level, OD-1; output-only, OD-6); the machine's own refusal wins and is reported back in `policy.changed` | M19 |

**`rea-connector.v2`** is made only for a change an old peer would misread. The one candidate in
view is framing bound to the handshake (X25519 plus AEAD, the "future fix" of AR-1,
`docs/ECOSYSTEM-SECURITY.md:140`). If made, the connector offers
`rea-connector.v2, rea-connector.v1` and the Hub chooses; v1 stays served for the window of
API-OVERVIEW section 3.3.

**Enrollment (M16)** is HTTP, then the link:

```mermaid
sequenceDiagram
  participant AD as Admin web
  participant H as Hub
  participant M as Machine agent
  AD->>H: POST enrollment requests, step-up
  H-->>AD: token, shown once, single use, short expiry
  AD->>M: token copied by the Admin to the machine
  M->>H: POST enrollment claim with token and machine public key, signed by that key
  H-->>M: request id, state pending
  AD->>H: approve request, fingerprint checked, step-up
  M->>H: poll, signed
  H-->>M: approved, hub key and machine id, signed by the Hub key
  M->>H: WSS connector link rea-connector.v1 with the features above, mutual authentication
```

The steps and the bundle file (Hub address, Hub key fingerprint, token) are those of
[../architecture/REMOTE-AGENT.md](../architecture/REMOTE-AGENT.md) sections 4 and 5; this diagram
only fixes the transport: two HTTP device routes (claim and poll, as pairing today), then the
link. The token is stored hashed and is useless after one claim or after expiry. An approval creates
the machine record with no grants (default deny). Revocation closes the link with 4403 at once,
as today for devices (TM-07).

## 11. Acceptance criteria (for the milestones that build sections 8 to 10)

1. Fixtures in `protocol/rea-protocol/fixtures/` for every new message, decoded by the Hub, the
   web app, Android and the connector in CI.
2. The compatibility matrix of section 7 item 5 passes for each new feature and version.
3. An audience test per new topic: a member of another organization, and a member without the
   grant, receive no event for it, and no change in `seq` density reveals one (the Hub's global
   seq gaps are already allowed: `wire_sync.rs:496-500`).
4. A replay of an `activity` batch is acknowledged without a second insert; a fencing token below
   the last one is refused on the machine.
5. Enrollment: a used or expired token is refused; a revoked machine's link closes within 1 s.

## 12. Security considerations

Summaries only on streams; bodies over audited HTTP. The machine link stays outbound-only and
typed; the additions bring one new op (`task.start`), which starts an agent exactly as
`terminal.start` does today, under the same capability and local policy. Activity from a
machine is a claim about that machine (AR-11 proposed), stamped by the Hub with the link's own
machine and organization. The same sockets carry more tenants' data in the target, so the
audience filter is a release blocker for M14, not a later hardening.

## 13. Orchestrator additions of the M11 final corrections (2026-12-11)

**Status: PROPOSAL, NOT BUILT.** For
[../orchestration/ORCHESTRATOR-DESIGN.md](../orchestration/ORCHESTRATOR-DESIGN.md) section 20
("ORCH 20.x" below). The negotiation rules of sections 7 and 10 apply unchanged: a client or
machine sends an addition only after the Hub announced its feature, and the Hub sends one only to
a peer that listed it. No wire name changes. No test was run.

### 13.1 `rea-sync.v1` topics and fields

| Topic or change (feature) | `key` | `value` (summary only) | Audience | Milestone |
|---|---|---|---|---|
| `tasks` gains fields (`orch_corrections`) | task id | `end_reason`, `declared_step_class`, `effective_step_class`, `source_commit_sha`, `result_commit_sha`, `run_id` | as `tasks` | M22 |
| `approvals` gains fields (`orch_corrections`) | approval id | `binding_hash`, `repository` (display name), `branch`, `commit_sha` (full; clients may show 12 characters with the full value one tap away), `workflow` and `workflow_version`, `actor_id`, `use_by`, states `revoked`, `invalidated` (with `superseded_by`), `consumed` | as `approvals` | M22, M23 |
| `workflow_runs` (`orch_corrections`) | run id | `{run_id, workflow_id, version, state, outcome, trigger, schedule_id?, counts per state, updated_at}` | Grant(tasks) on the run's machines; its creator; the schedule's authority person | M22 |
| `schedules` (`schedules`) | schedule id | `{schedule_id, name, workflow_id, version, state, state_reason, next_fire_at, last_fire_outcome}` | Grant(tasks) on the targets; the authority person | M23 |

Approval bodies, run history and artifacts are fetched over audited HTTP; the stream carries
summaries only. A client must not offer "Approve" from a stream summary alone: it fetches the
approval and shows the bound repository, branch, commit SHA, machine and workflow version first.

### 13.2 `rea-connector.v1` additions (machine link)

| Addition (feature) | Direction | Content | Milestone |
|---|---|---|---|
| `task.start` gains `source` (`task_source`) | H → C | `{repository_id, remote_url_normalized, commit_sha, object_format, method: fetch or bundle, bundle_sha256?}`; the machine syncs the exact SHA (ORCH 20.3), creates the worktree (ORCH 20.4) and refuses to start if `HEAD` differs | M22 |
| `source.resolve` (`task_source`) | H → C, request | resolve a branch or tag of a registered repository to a commit SHA (a read; answer `{commit_sha, object_format}`) | M22 |
| `task.start` gains `isolation` (`task_isolation`) | H → C | the requested `IsolationProfile`; the machine answers in `started` with an `isolation_report` (R1 to R5, mechanism); a missing or partial report makes the attempt `effectful` (ORCH 20.2) | M22 |
| `approval.binding` on effectful ops (`approval_binding`) | H → C | `{approval_id, binding, binding_hash}` beside `task` and `op_id`; the machine recomputes the hash, compares the fields with what it is about to do (repository, branch, `HEAD`, remote SHA for a push, task, attempt, epoch, its own machine id) and refuses with `approval_binding_mismatch` on any difference | M23 |
| `approval.revoked` (`approval_binding`) | H → C | `{approval_id}`; an action not yet started is not started; sent within the OD-10 revocation target | M23 |
| `artifact.put`, `artifact.get` (`task_artifacts`) | C → H, H → C | streams on the existing binary framing with credit (section 5), opened only for `(task, attempt, epoch, sha256)` the Hub named; the receiver checks SHA-256 and size before use; size limits of ORCH 20.6 | M22 |
| `limits` in `hello` and `health` (`exec_limits`) | C → H | what the machine enforces (ORCH 20.9); `limit_exceeded` as a start refusal | M22 |
| `agents.detect` answer gains fields (`provider_detect`) | C → H | per provider: `version`, `method`, `checked_at`; per machine: verified `sandbox` capability items | M21 |
| `usage.counter` (`usage_counters`) | C → H | `{provider, provider_version, counter_name, value, unit?, limit_value?, resets_at?}` only when the provider's own output carried it; never computed on the machine | M21 |

Rules kept: no addition queues input, prompts, approvals, file writes or commits for replay
after a reconnection; a machine refuses any task operation with a stale epoch (section 10).

### 13.3 Acceptance criteria (added to section 11)

1. Fixtures for every message of 13.1 and 13.2, decoded by the Hub, web, Android and the
   connector in CI.
2. A machine given an `approval.binding` whose hash or fields differ from its own state refuses
   the operation and reports `approval_binding_mismatch`; nothing runs.
3. An `artifact.get` for a digest the Hub did not name for that task, attempt and epoch is
   refused; a received artifact with one changed byte is refused before use.
4. Audience test for `workflow_runs` and `schedules` as in section 11 item 3.
