# Activity intelligence engine (target design)

**Status: PROPOSAL, NOT BUILT.** Milestone 11, stage D, 2026-12-10. Repository at v0.12.0
(commit `01311af7`). Nothing here exists in the product. No test, build or container was run
for this file. It answers master prompt section 16 and the activity parts of section 17.

Related stage D files (written in parallel; referred to by name only): the plane overviews in
`design/architecture/*-PLANE.md` (activity and data plane, knowledge plane), the components in
`design/architecture/` (MACHINE-REGISTRY, SYNC-ENGINE, REMOTE-AGENT), and the schema, event
schema and migration files in `design/database/`. `design/database/EVENT-SCHEMA.md` owns the
envelope contract and `design/architecture/DATA-PLANE.md` the ingestion, outbox, hash chain and
retention mechanics; this file owns what is captured, from where, and with which limits, and
follows those two where they overlap. Detail files of this design:
[COMMAND-AUDITING.md](COMMAND-AUDITING.md), [SESSION-RECORDING.md](SESSION-RECORDING.md),
[../knowledge/SECOND-BRAIN-INTEGRATION.md](../knowledge/SECOND-BRAIN-INTEGRATION.md).

Module ids (D1 to D7, E4, E7, E8, K1) are those of [../system-map/TO-BE.md](../system-map/TO-BE.md) section 2.

Owner decisions that govern this file (`design/ARCHITECTURE-DECISIONS.md`): **OD-1** security
audit metadata always on; structured command history and AI prompt and task history on after an
explicit workspace setup authorization; full terminal recording off by default; client machines
only under authorized client-specific policies; raw keystroke logging off; authentication input
never recorded; visible indicator; policies at workspace, client, machine and session level; a
personal workspace with long-term history across all authorized machines. **OD-6** captures, apart
from output recording, through shell integration, agent adapters and authorized collectors:
submitted shell commands, submitted AI prompts, AI responses, AI tool calls, command start and end,
exit codes, duration, source device, execution machine, user, working directory, project and
workspace, file operation metadata, task and workflow relationships. **OD-7** retention (section
11). **OD-8** milestones M18 (activity intelligence) and M19 (command auditing and recording).

## 1. What this file decides, and what it leaves open

| Decides | Leaves open |
|---|---|
| The questions the engine answers and the field that answers each one | Column types and indexes (event schema file in `design/database/`) |
| Three classes: security audit, operational activity, diagnostics; one class per event | The signing key of audit chain checkpoints (DATA-PLANE section 6; M13) |
| The event kinds and which capture source emits each | Retention of the kinds OD-7 does not name (DATA-PLANE section 7) |
| The coverage matrix and its stated limits | Whether auditd collection is offered at all (COMMAND-AUDITING section 6, owner decision) |
| Clock, sequence and ordering rules; attribution rules; correlation ids | Partition sizes (measured in M18) |
| Retention and deletion rules per class | |

## 2. What exists today

| Building block | Evidence | Status | Reuse |
|---|---|---|---|
| Hub audit table: `ts, event, detail, actor, machine_id, ip`; never passwords, codes, keys, tokens, input bytes, file contents, task text | `gateway/src/db.rs:224-241` | IMPLEMENTED AND VERIFIED (`design/audit/FEATURE-EVIDENCE-MATRIX.md:222`) | its "never" list becomes the redaction floor; rows migrate as opaque legacy events |
| Rows have no id, no session or device link; `detail` is free text | `design/audit/TECHNICAL-DEBT.md:96` | debt | replaced by the typed envelope |
| Audit never pruned; readable only as the last 20 rows | `design/audit/TECHNICAL-DEBT.md:113-114` | debt | retention (section 11) and Auditor queries |
| Connector `audit.jsonl`: typed fields only, 0600, rotation, flood budgets, the Hub cannot erase it | `connector/src/audit.rs:1-30` | IMPLEMENTED AND VERIFIED (`design/audit/FEATURE-EVIDENCE-MATRIX.md:224`) | kept as the machine's own record; its budget design is reused for the machine outbox |
| Op ids with stored answers; "outcome unknown" never resent | `gateway/src/workspace_ops.rs:105-122`; `gateway/src/agents.rs:353-354` | IMPLEMENTED AND VERIFIED | idempotent ingestion keys; unknown stays unknown |
| Sync events live in a memory ring with a new epoch at each start | `design/audit/TECHNICAL-DEBT.md:104` | by design | not an event store; D1 is new |
| Agent status over OSC 7501, sanitized to 200 characters | `protocol/rea-protocol/src/sanitize.rs:53`; EXISTING-AGENT-CAPABILITY-AUDIT section 3 | IMPLEMENTED AND VERIFIED | source of `agent.status.changed` events |
| herdr-core reports each terminal's foreground process `{pid, name, argv, cwd}`, "read about twice a second" | upstream `schema/README.md:142` (0.1.23 copy, M11 scratchpad `upstream-raw/core/schema-README-v0.1.23.md:142`) | upstream; presence in pinned 0.1.22 NOT CONFIRMED | a sampled hint only, never a command record (section 6) |

Activity event store, command auditing, recording, redaction, prompt history: NOT IMPLEMENTED
(`design/audit/FEATURE-EVIDENCE-MATRIX.md:295-300`).

## 3. The questions and the field that answers each

Rule for every row: if the source cannot say, the field is `null` and `attribution` says why. No
field is ever filled from a guess, a screen, or "the only person who was online".

| Question (master prompt section 16) | Field | Best source | When unknown |
|---|---|---|---|
| Who initiated it? | `actor_user_id`, `actor_service_id` | Hub session or service token at the API; signed device request | `null`, `attribution.actor = "unknown"` |
| From which device? | `source_device_id` | the device key that signed the request, or the session's bound device | `null` for local typing on a machine |
| On which machine? | `execution_machine_id` | the machine link that emitted the event (machine key) | never null for machine-emitted events; Hub-only events use `null` |
| For which organization, client, project? | `organization_id`, `client_id`, `workspace_id`, `project_id` | machine record and task record at ingestion | `client_id`/`project_id` null when the machine has none |
| When? | `occurred_at_utc`, `received_at_utc`, `clock_skew_ms` | emitter clock plus Hub receipt | marked `clock_suspect` (section 8) |
| What command or prompt was submitted? | `payload.command` / `payload.prompt_ref` | shell hook; provider adapter; orchestrator | absent when the source cannot see it |
| What actually executed? | `payload.argv` (agent and task launches), `payload.command` (shell-reported) | Hub registry argv; shell hook | the shell hook reports the line the shell accepted, not every child process |
| Outcome, duration | `status`, `payload.exit_code`, `payload.duration_ms` | `command.completed`, `task.*` | `status = "unknown"` when the end was not seen |
| Which files changed? | `payload.files[]` (paths, counts, never contents) | E6 file and Git operations; worktree diff after a task | changes by other programs: not captured (section 7) |
| Which agent? | `agent_session_id`, `payload.provider` | adapter and orchestrator | `null` for agents started outside OpTermix |
| Which approval? | `approval_id` | approval service O6 | `null`: no approval was involved |
| Related operations? | `trace_id`, `span_id`, `parent_span_id`, `workflow_run_id`, `task_id` | section 10 | new trace when no parent is known |

## 4. Three classes, kept apart

| | Security audit (D2) | Operational activity (D3) | Diagnostics |
|---|---|---|---|
| Purpose | prove who was allowed to do what and who changed access | answer "what happened in the work" | debug the software |
| Examples | sign-in, MFA, pairing, revocation, grants, vault use, approval decisions, policy changes, recording viewed or exported, deletions, retention runs | terminals, commands, prompts, tool calls, tasks, Git, files, Docker, NAS, backups, sync conflicts | traces, metrics, error logs of the Hub, links and workers |
| Store | PostgreSQL, own schema, append-only, hash chain (section 9) | PostgreSQL, partitioned by month and organization | process logs (stdout), optional OpenTelemetry export; never in PostgreSQL activity tables |
| Who reads | Owner, Admin, Auditor (TO-BE section 10) | by grant and audience (TO-BE section 9) | Instance Administrator (no client content, OD-9) |
| Changes | never updated; deleted only by its own retention policy | redaction updates create a new version and a security event | rotated |
| Content rule | no secrets; ids and typed fields | redacted payloads (D5) | no payload text, no command text, no prompt text |

An event belongs to exactly one class. Where both apply, the security event is the record and
the operational event points to it by id (for example `task.approval.granted` carries
`approval_id`; the decision itself is `approval.decided` in the security log).

## 5. Event kinds

Names are `area.object.verb`. `S` = security audit, `A` = operational activity. Source codes are
those of section 6.

| Area (master prompt section 16) | Event types | Class | Source |
|---|---|---|---|
| User authentication | `auth.signin.succeeded`, `auth.signin.failed`, `auth.mfa.challenged`, `auth.session.revoked`, `auth.stepup.granted` | S | H |
| SSH connectivity | `ssh.connect.opened`, `ssh.connect.failed`, `ssh.hostkey.confirmed`, `ssh.hostkey.changed`, `vault.credential.lent` | S | H, V |
| Device pairing and revocation | `device.pairing.requested`, `device.paired`, `device.revoked`, `device.key.rotated`; `machine.enrolled`, `machine.revoked` | S | H |
| Terminal lifecycle | `terminal.created`, `terminal.ended`, `terminal.attached`, `terminal.detached`, `terminal.control.taken`, `terminal.control.released` | A | C, L |
| Command execution, exit status | `command.started`, `command.completed` | A | K |
| AI prompts and responses | `ai.prompt.submitted`, `ai.response.completed` (text kept by reference, section 11) | A | P, O |
| AI tool calls | `ai.tool.requested`, `ai.tool.completed` | A | P |
| Workflow tasks | `workflow.run.*`, `task.state.changed` (the twelve states of [../orchestration/ORCHESTRATOR-DESIGN.md](../orchestration/ORCHESTRATOR-DESIGN.md)) | A | O |
| Approval decisions | `approval.requested` (A), `approval.decided`, `approval.expired` (S) | S/A | O |
| Git operations | `git.commit.created`, `git.branch.changed`, `git.push.completed`, `git.worktree.created` | A | F |
| File modifications | `file.written`, `file.deleted`, `file.uploaded` (path class and size, never contents) | A | F |
| Docker operations | `docker.container.started`, `.stopped`, `.removed`, `docker.image.pulled` | A | N, J |
| System administration | `sysadmin.package.changed`, `sysadmin.service.changed`, `sysadmin.reboot` | A | J, U |
| NAS access | `nas.share.accessed`, `nas.health.sampled`, `nas.alert.raised` | A | N |
| Backup operations | `backup.run.started`, `.completed`, `.failed`, `backup.restore.tested` | A (S for restores) | H, N |
| Security events | `policy.changed`, `grant.issued`, `grant.revoked`, `recording.viewed`, `recording.exported`, `export.created`, `deletion.executed`, `clock.skew.detected` | S | H |
| Synchronization conflicts | `sync.conflict.detected`, `sync.conflict.resolved` | A | H |
| Agent status | `agent.status.changed` (from OSC 7501) | A | C |
| Capture health | `ingest.gap`, `capture.dropped`, `capture.hook.installed`, `capture.hook.removed`, `recording.started`, `recording.paused`, `recording.stopped` | A (hooks and recording starts also S) | L, K |

## 6. Capture sources

| Code | Source | Runs on | Trust |
|---|---|---|---|
| H | Hub API and control plane: the action is performed by the Hub itself | Hub | high: the Hub decides and records in one transaction |
| V | Vault service (C7) | Hub | high |
| O | Orchestrator and approval service (O2 to O6) | Hub | high for what it ordered; the outcome comes from L or P |
| C | Core events: terminal lifecycle, OSC 7501 status, parent links, foreground samples | each machine's core, read by the machine link | medium: the core reports, it does not authenticate the program |
| L | Machine link (E4: `optermix-connector` or `optermix-agent`, or the Hub's run mode for its own core): stream opens, control changes, its own typed operations | machine | high for what it carries |
| K | Shell integration hook (`optermix-shell`, [COMMAND-AUDITING.md](COMMAND-AUDITING.md)) through a local side channel | machine | medium: same-OS-user code can forge or suppress it |
| P | Provider adapter (E7): structured events of an agent program, where the provider documents them | machine | medium: as good as the provider's output |
| F | Typed file and Git operations (E6) that OpTermix performs | machine | high for its own operations; none for others |
| N | NAS and Docker collectors (E9), read-only by default | NAS or agent | medium |
| J | systemd journal reader, opt-in | Linux machine | medium; see COMMAND-AUDITING section 7 |
| U | Linux auditd reader, opt-in, root-installed | Linux machine | high for exec facts; see COMMAND-AUDITING section 6 |

Screen text is **never** a source of structured events (master prompt section 17). The core's
foreground sample (C) may say "a program named X was in the foreground"; it is stored as
`terminal.foreground.sampled` at most once per change, labelled `capture_method: "sampled"`, and
never turned into a `command.*` event.

## 7. Coverage matrix

Reliability: **High** = every occurrence is captured while the component runs, with gaps
detected. **Medium** = captured in the normal case; a user or program can bypass it, and some
gaps are detected. **Low** = some occurrences, no gap detection. **None** = not captured.

| Activity | What can be captured | How | Reliability | Limits (shown in the UI next to the data) |
|---|---|---|---|---|
| OpTermix-managed terminal activity | terminal create/end, attach, control lease changes, who typed (remote input only), agent status, recordings where policy allows | C, L, Hub relay; recording per [SESSION-RECORDING.md](SESSION-RECORDING.md) | High for lifecycle and remote control; Medium for commands (needs K) | local typing in a desktop window reaches the core directly, so its device is unknown; same-user local processes (the `hc` CLI, mods, agents running `hc send`) can type past the lease (`docs/ARCHITECTURE-DECISIONS.md` ADR-16 "Limits") |
| Commands run in OpTermix shells | command line as the shell accepted it, cwd, start, end, exit code, duration | K over the local side channel | Medium | needs a supported shell with the hook installed and not removed; subshells, `exec`, scripts and commands inside full-screen programs are not separate events; a same-user program can forge events |
| Commands run by AI agents | the agent launch (argv, machine, actor, task) always; the agent's own tool calls where the provider emits structured events; shell lines only if the agent's shell sources the hook | H, O, P; K when applicable | High for launch; Medium or None for inner commands, per provider (ORCHESTRATOR-DESIGN section 3) | most agents run commands through their own process, not an interactive shell: the hook does not see them. No provider's tool events are verified by OpTermix today (EXISTING-AGENT-CAPABILITY-AUDIT section 5) |
| Commands run outside OpTermix (plain SSH, local console, other terminals) | nothing by default; with opt-in auditd: exec events with the login uid; with the hook installed system-wide: shell-level events | U (opt-in), K (system-wide profile, opt-in) | None by default; Medium with U | OpTermix cannot attribute them to a person or device it does not know; they are labelled `source_device_id: null`, `actor_user_id: null`, plus the OS user |
| Scheduled system tasks (cron, systemd timers) | unit start, stop, result from the journal; exec events from auditd | J, U (both opt-in) | Medium | no OpTermix actor; the content of the job is not captured; Windows and macOS schedulers: NOT CONFIRMED, not designed |
| File operations by external applications | none, except Git state observed when OpTermix runs a Git operation or ends a task (diff of the worktree) | F after the fact | Low | an editor, sync tool or other program changing files leaves no event; a file watcher is not proposed (cost and privacy); auditd file watches are possible but not offered by default |
| AI prompts typed by a person into an agent terminal | keystrokes are not prompts; nothing structured | none, unless the provider emits a prompt event (P) | None to Medium | prompts are never reconstructed from typed input or screen text |
| Unsupported sources | Windows command auditing outside PowerShell hooks, `cmd.exe`, fish and other shells, macOS endpoint events, containers without the agent, network appliances, programs that change their own process names | none | None | listed in the coverage view as "not captured"; a later collector needs its own design |

Every activity view shows the coverage state of each machine (hook installed, version, last
event, gap count) so a reader never takes an empty list for "nothing happened".

## 8. Clocks, sequence numbers, ordering

1. **UTC inside, the viewer's zone outside.** Every timestamp is stored as UTC with millisecond
   precision; clients convert to the person's chosen time zone.
2. **Two times per event.** `occurred_at_utc` from the emitter's clock; `received_at_utc` from
   the Hub at ingestion. Neither is overwritten.
3. **Skew measurement** (DATA-PLANE section 4). Each machine link sends its clock in every
   heartbeat (15 s); the Hub estimates the offset from the round trip and stores it per batch as
   `clock_skew_ms`. Above the proposed 120 s, events are marked `clock_suspect`, shown with both
   times, and a `clock.skew.detected` security event is written once per link and hour. Times
   are never silently corrected.
4. **Sequence numbers.** Each emitter stream (`source_stream` = one machine link outbox, with a
   random `source_epoch`) numbers its events without gaps (`source_seq`). The Hub keeps a
   high-water mark per (stream, epoch): a repeat is acknowledged and not inserted again. A gap
   is held for a short window, then recorded as `ingest.gap` naming the missing range. Shells
   number their own events too (`shell_seq`), so events a hook dropped before reaching the
   outbox show up as `capture.dropped` with a count.
5. **Ordering for display.** Within one stream: by `source_seq`. Across streams: by
   `occurred_at_utc`, then `received_at_utc`, then `event_id`; the measured skew is shown beside
   the order, never applied silently.
   Views say "order across machines is approximate within the measured skew".
6. **Out-of-order arrival** is normal (offline outboxes, section 12). Late events are inserted in
   their place; derived records (journals, summaries) built before them are marked stale and
   rebuilt (SECOND-BRAIN-INTEGRATION section 6).
7. **Hub sequence.** The Hub gives every accepted event a global `ingest_seq` (monotonic per
   organization) for cursors and exports; it says nothing about real-world order.

## 9. Tamper evidence

- Security audit events form a hash chain per organization plus one instance chain:
  `record_hash = SHA-256(prev_hash || canonical(record))`, with hourly signed checkpoints and a
  daily verification job (DATA-PLANE section 6; canonical form in `design/database/EVENT-SCHEMA.md`).
  Checkpoints can be exported for an outside witness.
- Operational activity uses per-partition digests computed when a partition is closed, recorded
  as a security event; open partitions are protected by database roles (application role has
  `INSERT` and `SELECT` only on event tables; deletion runs under a separate role).
- This detects change after the fact. It does not stop a person with database superuser rights
  from rewriting history before the next anchor; that is stated in the admin UI.

## 10. Correlation ids (OpenTelemetry compatible)

- `trace_id`: 16 bytes, 32 lowercase hex; `span_id`: 8 bytes, 16 hex. These are the sizes of W3C
  Trace Context (Recommendation of 23 November 2021, https://www.w3.org/TR/trace-context/, read
  2026-12-10), which OpenTelemetry uses for propagation.
- A trace starts at the first OpTermix action a person or service takes (an API request, a task
  submission, a shell command with no known parent). A workflow run is one trace; each task, each
  attempt and each adapter call is a span with `parent_span_id`.
- Propagation: HTTP `traceparent` header to and from the Hub; a `trace` field on
  `rea-connector` operations (new optional field, negotiated); the environment variable
  `TRACEPARENT` set for processes the orchestrator starts, so a cooperating program can join.
- Activity events carry these ids; diagnostics may be exported to an OpenTelemetry collector the
  administrator configures. Activity payloads are **not** exported as telemetry.
- Ids are generated randomly; they carry no tenant or user data.

## 11. Retention and deletion

| Class or object | Default (OD-7, configurable) | Who changes it | Deletion |
|---|---|---|---|
| Security audit | 3 years, an instance floor no organization can lower (DATA-PLANE section 7); floor configurable to a minimum of 1 year, stricter client and legal requirements win (Q8, owner decision 2026-12-11) | Instance Administrator sets the floor (never below 1 year); Owner may raise it | only by its retention job; each run writes `deletion.executed` with counts and the chain head before and after |
| Structured command history | 5 years | Owner, per organization, client or workspace | retention job by partition; authorized deletion of a scope (client, machine, project, date range) by Owner with step-up |
| AI prompt history (prompt and response text, tool calls) | 5 years, text stored as encrypted objects referenced by the event | per client policy; can be "metadata only" | same as activity; deleting the text keeps the event with `payload.prompt_ref: null, redacted: true` |
| AI task and workflow history | 5 years | Owner | as activity |
| NAS maintenance history | 5 years | Owner | as activity |
| Infrastructure metrics | 180 days | Owner | retention job |
| Other operational activity | 5 years by default (Q8, owner decision 2026-12-11; DATA-PLANE section 7) | Owner | as activity |
| Full terminal recordings | 90 days, only where a recording policy exists (SESSION-RECORDING section 5) | Owner, per policy | sealed key and objects deleted |
| Technical knowledge entries, daily journals | no automatic expiry | Owner | authorized deletion only |
| Diagnostics | 14 days by default (Q8, owner decision 2026-12-11; not activity) | Instance Administrator | rotation |

Personal history may be moved into a **Keep Forever** archive by an authorized person (OD-7);
client information is never kept indefinitely without the client's authorization (Q9, owner decision 2026-12-11: Keep Forever for client data requires explicit authorization from that client; task artifacts are kept for the project lifetime plus 90 days, Q8). The storage
lifecycle (hot, warm, cold archive, manual export, authorized deletion, retention enforcement,
backup lifecycle, quota monitoring, retention warnings) is DATA-PLANE section 7.

Rules: deletion and retention propagate to recordings, embeddings, search indexes, authorized derivative stores (Q8), generated
summaries, cached journals and authorized exports (OD-7) where OpTermix can reach them (SECOND-BRAIN-INTEGRATION section 7); a
legal hold flag on a scope stops deletion and is itself a security event; old audit rows from
`gateway/src/db.rs:235-241` migrate as `legacy.audit` events with their text as opaque detail.

## 12. Ingestion path

The machine keeps a durable local outbox (SQLite, TO-BE section 7) so an outage loses nothing.
The outbox holds **captured events only**; it is never a queue of input, prompts, approvals,
file writes or commits, and nothing in it is ever executed.

```mermaid
sequenceDiagram
  participant S as Shell hook / adapter / core
  participant L as Machine link (E8 outbox, SQLite)
  participant H as Hub ingestion (D1)
  participant DB as PostgreSQL (D2, D3)
  S->>L: event (shell_seq or adapter seq, occurred_at)
  L->>L: redact (D5 rules), append to outbox with source_seq
  L->>H: batch over the machine link (machine key)
  H->>H: check machine identity, tenant, schema, clock
  H->>DB: insert above the high-water mark of (stream, epoch)
  DB-->>H: ok or duplicate
  H-->>L: ack up to source_seq
  L->>L: drop acknowledged rows
```

The outbox has a size cap per machine (proposal: 256 MiB); when full it drops the oldest
operational events first, never security ones, and reports the count as a gap.

## 13. Security considerations

- The activity store is a target: it holds who did what on every client's machines. Tenant
  isolation is enforced by the audience model and by row-level security on `organization_id`
  (TO-BE section 9); a query without a tenant is refused, not unfiltered.
- Redaction (D5) runs on the machine before the outbox and again at the Hub before indexing or
  export. Its limits are stated in [SESSION-RECORDING.md](SESSION-RECORDING.md) section 8.
- A compromised machine can send false events about itself. Events are attributed to the machine
  key that sent them and cannot claim another machine or a person's session; a person is
  attributed only by the Hub.
- Forged shell events (same OS user) are possible; `capture_method` tells a reader how much to
  trust an event.
- The shipped product promises that typed text and terminal text are not stored
  (`defaults/frame/welcome/main.js:22`; `defaults/frame/settings/ecosystem.js:1262`;
  `android/app/src/main/kotlin/com/optermix/app/ui/Settings.kt:202-204`;
  `web/src/app/pages/settings.html:278`, `:302`). Those texts must change in the same release
  that first stores command lines (SD-2 in [../ARCHITECTURE-DECISIONS.md](../ARCHITECTURE-DECISIONS.md)).

## 14. Acceptance criteria (for the implementing milestones)

| # | Milestone | Test |
|---|---|---|
| AI-1 | M16 | An event sent twice with the same `(source_stream, source_epoch, source_seq)` is stored once; the second send is acknowledged |
| AI-2 | M18 | With the machine clock set 180 s ahead, events are stored with both times, marked `clock_suspect`, and one `clock.skew.detected` security event is written |
| AI-3 | M18 | Cutting the link for 10 minutes while 500 commands run loses none: all arrive after reconnection, in `source_seq` order, nothing is executed again (master prompt acceptance tests 20, 21) |
| AI-4 | M18 | Changing one byte of a stored security event makes the chain check fail and names the first bad event |
| AI-5 | M18 | A Viewer of client A queries activity of client B: zero rows, no count, HTTP 404 for a direct id (acceptance test 18) |
| AI-6 | M19 | A command typed in a terminal started from the web shows actor, source device, machine, cwd, exit code and duration (acceptance test 12) |
| AI-7 | M19 | A command typed into a desktop window shows `source_device_id: null` and attribution `local_input` |
| AI-8 | M19 | A machine without the hook shows "commands not captured" in its coverage view, not an empty list |
| AI-9 | M18 | Authorized deletion of a client's activity removes events, embeddings and cached journals within one indexing cycle, and leaves one `deletion.executed` security event (acceptance test 29) |
| AI-10 | M18 | No diagnostics log line contains a command, prompt or recorded byte (log scan in CI over the test run) |
| AI-11 | M19 | Before a workspace's setup authorization no command or AI prompt event of that workspace is stored; after it, both are, and a recording is still not made unless a recording policy allows it (OD-1) |
| AI-12 | M19 | No event, recording or outbox row contains keystrokes or input typed at an authentication prompt (OD-1, OD-6) |

## 15. Not confirmed

- Whether herdr-core 0.1.22 (pinned) reports `foreground` as 0.1.23's schema documents.
- Windows and macOS scheduler and endpoint event sources: not researched.
- The cost of capture at scale (events per second per machine): no measurement exists.
