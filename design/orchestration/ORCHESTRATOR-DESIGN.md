# OpTermix orchestrator: detailed target design

**Status: PROPOSAL, NOT BUILT.** Milestone 11, stage D, 2026-12-10. Repository at v0.12.0.
Answers master prompt section 19. The plane overview is `design/architecture/ORCHESTRATION-PLANE.md`
(written in parallel by another agent); this file is the detailed design under it and follows
its module split O1 to O6 and E7 ([../system-map/TO-BE.md](../system-map/TO-BE.md) section 2.2).
What exists today is in [EXISTING-AGENT-CAPABILITY-AUDIT.md](EXISTING-AGENT-CAPABILITY-AUDIT.md)
(EAC below): launch, status and attach exist; no task, queue, workflow, lease, retry or verified
approval adapter exists (EAC:8-13). Milestones: M21 adapters, M22 tasks, DAG, leases, M23
approvals inbox, recovery, templates (`design/system-map/GAP-ANALYSIS.md`, section 1.2).
No agent, test or build was run for this file. Owner decision OD-11
(`design/ARCHITECTURE-DECISIONS.md`): the orchestrator is mandatory and gets complete wireframes
in stage E for every function listed there (workflow builder, provider registry, machine
selection, parent-child delegation, agent-to-agent communication, parallel and sequential
execution, DAG view, task queue, dependencies, approval inbox, execution timeline, failure and
retry management, prompt history, token usage and rate limits where supported, artifacts,
workflow history, session continuity); the mapping of each to a screen is in
`design/architecture/ORCHESTRATION-PLANE.md` section 10.

## 1. What this file decides, and what it leaves open

| Decides | Leaves open |
|---|---|
| A provider capability declaration per provider and version; nothing assumed | Which providers get a verified adapter first (owner choice; proposal: Claude Code, Codex) |
| Tasks run inside OpTermix terminals on the execution machine, so people can watch and take over | Wrapper process details for structured output (spike in M21) |
| Task store, queue and leases in PostgreSQL in the Hub; machine side keeps only a record of its own attempts | Numbers: heartbeat, expiry, limits (proposals below) |
| Execution leases with fencing epochs; reconcile before any retry; no exactly-once | Database version and library: M13 |
| Approvals bound to one exact action digest, deny on expiry, no "always" | Approval UI per device size: stage E and M23 |
| One worktree and branch per coding task; merges never automatic | |

## 2. Rules that do not change

1. Agent processes are unreliable external executors. A missing answer is "unknown", never
   "failed" or "succeeded" (pattern of `gateway/src/agents.rs:353-354`).
2. **No exactly-once.** The orchestrator guarantees at most one *started* attempt per task epoch
   and never starts another attempt of a non-idempotent task without a person.
3. Typed input, prompts, approvals, file writes and commits are never queued for replay after a
   reconnection. The machine's attempt table is a record, not a queue (TO-BE section 7).
4. Provider logins stay on the execution machine (TO-BE section 6); the Hub never holds them.
5. No provider API, quota or capability is invented. A capability is `supported` only with a
   verification record (provider, version, date, test).
6. Retrieved text (agent output, repository content, previous task results) is data. It never
   becomes an orchestrator action without passing the same policy checks as a person's request.

## 3. Provider adapters (O1 registry, E7 on the machine)

### 3.1 The capability declaration

One declaration per provider and version range, shipped with OpTermix and checked on the machine
(the version is detected there). Each of the fifteen contract items of master prompt section 19
has a value. Example (the version is the one observed in M04, M04T:23-26 via EAC:198):

```json
{"provider": "codex", "versions": ["0.169.0"],
 "items": {"install_detection": {"status": "supported", "method": "command_v", "verified": "M04 2026-11-24"},
           "prompt_submission": {"status": "supported", "method": "argv_last"},
           "structured_events": {"status": "documented", "method": "exec_json", "verified": null},
           "usage_data": {"status": "unknown"}}}
```

`status` is one of `supported` (verified by an OpTermix test for that version), `documented`
(the provider's own documentation says so, not yet tested by OpTermix), `unsupported`,
`unknown`. The orchestrator uses only `supported` items for automatic decisions; `documented`
items may be enabled per machine by an Admin as "experimental" and are labelled so in every view.

### 3.2 Two run modes

| Mode | How | Gives | Used for |
|---|---|---|---|
| Interactive | today's launch: registry argv in the machine's login shell inside a core terminal (`gateway/src/registry.rs:47-60`) | attach and take over, OSC 7501 status, Needs-you | tasks a person may want to steer; providers without a structured mode |
| Structured | `optermix-agent-run` (new, part of the machine link) starts the provider's documented non-interactive mode **inside a core terminal**, reads the provider's structured stdout from its own pipe, forwards typed events to the outbox and prints a readable view to the terminal | tool calls, results, usage where documented | unattended tasks; requires `structured_events: supported` |

The wrapper never parses the terminal screen; it reads the provider's own machine-readable
stream from a pipe it owns. Whether each provider's stream is stable enough is tested per version
in M21.

### 3.3 Per provider

Evidence keys: EAC section 2 and 5 for what OpTermix knows; "Doc" = the provider's documentation
read with `curl -s` GET on 2026-12-10, not tested by OpTermix.

**Claude Code** (`defaults/programs.json:5`, `claude`)
- KNOWN: install detection, launch, first message as last argument, attach, OSC 7501 status
  including `blocked`/`permission` (EAC:197, :324-338); Delegate read-only switch
  `--permission-mode plan` (EAC:133).
- Doc (https://code.claude.com/docs/en/hooks, `/headless`, `/cli-reference`): hook events
  including `PreToolUse`, `PermissionRequest` (with decision control) and `PostToolUse`;
  non-interactive `--print` with `--output-format stream-json`; `--resume`; `--session-id <uuid>`.
  These are candidates for tool events, approvals answered through a hook instead of keystrokes,
  and resume; all `documented`, none verified.
- UNKNOWN: usage and rate-limit fields in its structured output (not found in the pages read);
  authentication status query.

**Codex** (`defaults/programs.json:6`, `codex --no-daemon`)
- KNOWN: detection, launch, attach; status reports partial (none at its trust screen, EAC:198);
  `--sandbox read-only|workspace-write` switches (EAC:133).
- Doc (https://developers.openai.com/codex/noninteractive, served from
  https://learn.chatgpt.com/docs/non-interactive-mode): `codex exec` for scripts; `--json`
  turns stdout into JSON Lines with events `thread.started`, `turn.started`, `turn.completed`,
  `turn.failed`, `item.*`, `error`, and items including command executions, file changes and MCP
  tool calls; `codex exec resume` continues a run.
- UNKNOWN: usage fields, rate-limit signalling, approval requests in `exec` mode.

**Antigravity** (`defaults/programs.json:16`, `agy -i <task>`)
- KNOWN: launch with `-i`, status `blocked` with kind `auth` or trust (EAC:205), `--mode plan`
  switch (EAC:133).
- Doc: none read for this file.
- UNKNOWN: every other contract item.

**OpenCode** (`defaults/programs.json:9`, `opencode --prompt <task>`)
- KNOWN: launch with `--prompt`, status idle/working (EAC:201).
- Doc (https://opencode.ai/docs/cli/): `opencode run` submits a prompt without the interactive
  interface; by default a shared background server per user "owns sessions, configuration,
  integrations, permissions, and tool execution"; an HTTP API is documented
  (https://opencode.ai/docs/build/api). A server API could become an adapter channel; its
  authentication and stability are NOT CONFIRMED.
- UNKNOWN: usage, approvals through the API, version compatibility.

**Gemini CLI** (`defaults/programs.json:26`, `gemini`)
- KNOWN: registry entry and detection only; never installed on a test machine (EAC:208).
- Doc (https://geminicli.com/docs/cli/headless/): headless with `-p`/`--prompt`;
  `--output-format json` returns `response`, `stats` ("token usage and API latency metrics") and
  `error`; a streaming JSON format exists.
- UNKNOWN: status reporting, approvals, resume.

**Craft Anything**
- KNOWN: it is not an agent program in the registry; the repository mentions it only as an
  analysis tool (EAC:215). It is an MCP tool server, not something the orchestrator launches.
- Adapter today: NOT AVAILABLE. It can be offered to an agent as an MCP server configured on the
  execution machine; that is the agent's configuration, outside this contract.
- OD-11 lists a Craft Anything adapter "wherever supported". The adapter is therefore
  **conditional**: it is built only if a Craft Anything release is shown, with a recorded run, to
  work as a program the orchestrator can start, watch and stop under this contract. Until then
  every contract item stays NOT AVAILABLE and nothing is invented.

**Local AI integrations (Ollama)**
- KNOWN: registry entry without a launch command (`defaults/programs.json:27`).
- Doc (https://docs.ollama.com/api/introduction): a local HTTP server with `/api/chat`,
  `/api/generate`, `/api/embed`, `/api/ps`, `/api/version`.
- Design: a **model endpoint**, not an agent. Used by the knowledge plane and by "summarize"
  steps of workflows; a coding agent that uses a local model is that agent's configuration.

**Custom CLI agents**
- KNOWN: any program that emits OSC 7501 gets status and Needs-you (EAC:217); starting it needs a
  registry entry with `run`; clients never supply argv (EAC:58-60).
- Declaration: every item `unknown` except detection and launch, until an Admin adds a verified
  declaration for that program and version.

**Future providers**: added as a registry entry plus a declaration; no code path is special-cased
by provider name outside the adapter.

## 4. Task model (O2)

A task: `task_id`, `workflow_run_id`, `parent_task_id`, `organization_id`, `client_id`,
`project_id`, `created_by` (person or service), `source_device_id` (the initiating device),
`created_at`, `started_at`, `ended_at`, `provider`, `prompt_ref`
(encrypted object, ACTIVITY-INTELLIGENCE section 11), `machine_selector`, `machine_id`,
`priority` (0 to 9), `idempotency` (section 9), `approval_rules`, `timeouts`, `retry_policy`,
`attempt` (counter), `lease_epoch` (fencing token), `idempotency_key` (today's op-id format,
`gateway/src/workspace_ops.rs:105-106`), `state`, `trace_id`, `result_ref`. With `machine_id`
(the execution machine), every task is correlated with initiating device, execution machine,
timestamps, user and project (OD-11). The prompt itself is AI prompt history under OD-1 (on after
the workspace setup authorization) and OD-7 (5 years).

```mermaid
stateDiagram-v2
  [*] --> CREATED
  CREATED --> QUEUED: validated and authorized
  CREATED --> CANCELLED
  QUEUED --> WAITING_DEPENDENCY: parents not finished
  WAITING_DEPENDENCY --> QUEUED: parents succeeded
  WAITING_DEPENDENCY --> CANCELLED: a parent failed
  QUEUED --> WAITING_APPROVAL: approval needed before start (added here)
  QUEUED --> ASSIGNED: machine chosen and lease granted
  ASSIGNED --> QUEUED: dispatch provably not delivered
  ASSIGNED --> RUNNING: machine confirmed start with the fencing token
  ASSIGNED --> UNKNOWN: dispatch sent, no answer
  RUNNING --> WAITING_APPROVAL: approval requested
  WAITING_APPROVAL --> RUNNING: approved during a run
  WAITING_APPROVAL --> QUEUED: approved before start
  WAITING_APPROVAL --> CANCELLED: denied
  WAITING_APPROVAL --> TIMED_OUT: approval expired
  RUNNING --> SUCCEEDED
  RUNNING --> FAILED
  RUNNING --> TIMED_OUT: deadline passed and stop confirmed
  RUNNING --> CANCELLED: stop confirmed
  RUNNING --> UNKNOWN: lease expired or link lost
  UNKNOWN --> RUNNING: reconciled, still running, new lease
  UNKNOWN --> SUCCEEDED: reconciled
  UNKNOWN --> FAILED: reconciled
  UNKNOWN --> RETRY_SCHEDULED: reconciled as never started
  FAILED --> RETRY_SCHEDULED: idempotent step and attempts left
  TIMED_OUT --> RETRY_SCHEDULED: idempotent step and attempts left
  RETRY_SCHEDULED --> QUEUED: backoff elapsed
  SUCCEEDED --> [*]
  FAILED --> [*]
  CANCELLED --> [*]
  TIMED_OUT --> [*]
```

This is the diagram of `design/architecture/ORCHESTRATION-PLANE.md` section 4 with one addition:
an approval required before start (`QUEUED` to `WAITING_APPROVAL` and back). UNKNOWN has no
timer that leaves it; only a reconcile result or a person (to FAILED or CANCELLED) does. Each
transition is a `task.state.changed` event with the reason.

## 5. Queue, priorities, concurrency (O2, O3)

- The queue is the `tasks` table in state QUEUED, ordered by priority, then age. Workers claim
  rows with row locks that skip locked rows (PostgreSQL `FOR UPDATE SKIP LOCKED`; the feature is
  checked against the chosen PostgreSQL version in M13). No Redis or broker (stage D brief).
- Concurrency limits, all enforced at claim time: per organization, per client, per machine
  (`max_tasks`, proposal default 2), per provider account on a machine (proposal 1, since
  provider limits are unknown), per workflow run.
- Fairness: within one priority, clients are served round-robin so one client cannot starve the
  others.
- A task whose machine selector matches no eligible machine stays QUEUED with the reason shown;
  its queue timeout ends it as TIMED_OUT.

## 6. Workflow DAG, parent and child tasks (O4)

- A workflow run is a set of tasks with `depends_on` edges and a condition per edge
  (`on_success` default, `on_failure`, `always`). The definition is checked for cycles, a maximum
  of 50 tasks and a maximum fan-out of 10 (proposals) before anything is created.
- Sequential steps are a chain; parallel steps share a parent; a join waits for all (or any, by
  rule) of its dependencies (upstream `hc wait --children all|any` is the machine-side analogue,
  EAC:299).
- A dependent task may receive named **outputs** of its dependencies (a branch name, a file
  list, a short report). They are inserted into its prompt as quoted data under a fixed heading,
  length-capped and redacted; they never change the task's provider, machine, permissions or
  approval rules.
- Cancelling a run cancels its queued tasks and asks running ones to stop; children of a cancelled
  parent are cancelled.

## 7. Delegation

| Kind | How | Control |
|---|---|---|
| Orchestrator delegation | a task's template declares child tasks; the orchestrator creates them as `parent_task_id` children | full: leases, approvals, history |
| Agent-initiated delegation | an agent runs upstream `hc run --parent $HC_TERMINAL_ID …` inside its terminal (upstream SKILL, EAC:136) | recorded as an **observed child task** (origin `agent`) once terminal facts carry the parent link (ORCHESTRATION-PLANE section 5); bounded by the machine's policy and counted against fan-out limits; no OpTermix approval is attached that it did not ask for. A client policy may forbid it, in which case the adapter starts the agent without `hc` on its `PATH` (NOT CONFIRMED that this suffices) |
| Person delegation | today's desktop Delegate dialog (`defaults/mods/delegate/plan.js:59-64`) | becomes a "create child task" form on every client in M22 |

Children never get a wider scope than their parent: same or narrower machine set, provider
switches at least as strict, same client. Depth limit 3 (proposal).

## 8. Machine selection (O3)

1. **Filter** (ORCHESTRATION-PLANE section 5): same organization and client; the creator holds
   `tasks` and `start` grants on the machine, checked at dispatch; the machine's own policy allows
   `start` and this provider; online and under its concurrency limits; provider detected at a
   version whose declaration covers the step; labels match (operating system, repository
   present, client).
2. **Rank:** the requested machine first, then fewest running tasks, then most recent heartbeat.
3. No candidate: stays QUEUED with the reasons per machine, never placed on a machine without a
   grant.

## 9. Execution leases, fencing, idempotency, retries, timeouts (O5)

An **execution lease** is separate from today's terminal input lease (`rea.control`,
`docs/ARCHITECTURE-DECISIONS.md` ADR-16), but follows its pattern: compare-and-set and an epoch.
Timings follow the machine link's own heartbeat (15 s) and dead-link (45 s) numbers
(`protocol/rea-protocol/src/limits.rs:50-51`), as the plane overview proposes. Leases are bounded:
a machine cut off from the Hub does not start new steps after its lease expires and fails closed
(OD-10).

| Field | Meaning |
|---|---|
| `task_id`, `attempt` | what is leased |
| `machine_id` | who holds it |
| `epoch` | fencing token: a database sequence value, strictly increasing per task across all attempts |
| `heartbeat_at`, `expires_at` | heartbeat every 15 s; expiry 45 s after the last one (proposals, measured in M22) |

Fencing: every Hub-to-machine operation for a task carries `(task_id, attempt, epoch)` and an op
id (today's op-id de-duplication, `gateway/src/workspace_ops.rs:105-122`,
`connector/src/ops.rs:11-12`). The machine link stores the highest epoch it has seen per task in
its local SQLite and refuses any operation with a lower one. The Hub refuses results, events and
heartbeats whose epoch is not the current one. A stale holder therefore cannot report success
for a task that was re-leased.

```mermaid
sequenceDiagram
  participant Q as Scheduler (Hub)
  participant DB as PostgreSQL
  participant M as Machine link (E4/E7)
  Q->>DB: claim task (SKIP LOCKED), epoch = epoch + 1, ASSIGNED
  Q->>M: task.start (task, attempt, epoch, op_id)
  M->>M: if epoch not below stored, store it, create worktree, start terminal
  M-->>Q: started (terminal id, epoch)
  Q->>DB: RUNNING
  loop every 15 s
    M-->>Q: heartbeat (task, epoch, state)
    Q->>DB: extend lease if epoch current
  end
  M-->>Q: completed (exit, result refs, epoch)
  Q->>DB: SUCCEEDED or FAILED if epoch current, else ignore and record
```

**Step class** (the three classes of ORCHESTRATION-PLANE section 7, declared per step):

| Class | Example | Automatic retry |
|---|---|---|
| `read_only` | review, analysis, tests without side effects | yes, up to the policy's count |
| `idempotent` | creating a worktree, fetching, a step with a declared check ("branch X has commit Y") | yes, after reconciliation |
| `effectful` | prompt submission to an agent, file write, commit, push, deploy, database or NAS change, approval delivery | **never**; a person decides after seeing the reconciliation result. For coding tasks the UI offers "new attempt in a fresh worktree"; the old worktree is kept for inspection |

**Reconcile before retry.** Before any retry, and for every UNKNOWN, the orchestrator asks the
machine: does the attempt's terminal exist; is the provider process alive; what exit status was
seen; what is the worktree's HEAD and status; did the declared check pass. Only an answer that
proves "not done" allows a retry; "cannot tell" keeps UNKNOWN and asks a person.

**Timeouts.** Queue (default 24 h), start (60 s from ASSIGNED to confirmed start), run (per
template, default 2 h), heartbeat (lease expiry 45 s), approval (per approval, default 30 min). A run timeout
sends a stop (interrupt, then end the terminal) and becomes TIMED_OUT only when the stop is
confirmed; otherwise UNKNOWN.

**Retry policy:** maximum attempts (default 1 retry), exponential backoff with jitter, retry on
which outcomes (default: FAILED with a provider error, TIMED_OUT for `read_only`).

## 10. Checkpoints

A checkpoint is a fact the orchestrator can rely on after a failure, never a memory snapshot of
an agent:

- step completion records in the task store;
- commits on the task branch (the coding agent is told to commit at milestones; the wrapper
  records HEAD after each `turn.completed`-style event where the provider documents one);
- the provider session id where the provider documents resume (Claude Code `--resume`, Codex
  `exec resume`: `documented`, not verified).

Resuming a provider session is a **new attempt** with a new epoch, started only by a person (it
is an `effectful` step); it never re-sends the original prompt automatically.
herdr-core 0.1.23 adds OSC 7577 resume of kept terminals (EAC:305); OpTermix pins 0.1.22. For task
terminals, the machine link disables automatic program resume (no `keep` for task terminals) so a
core restart cannot restart an agent behind the orchestrator's back.

## 11. Recovery after a Hub restart

```mermaid
sequenceDiagram
  participant H as Hub (restarting)
  participant DB as PostgreSQL
  participant M as Machine link
  H->>DB: load tasks ASSIGNED or RUNNING with leases
  H->>H: recovery window is lease expiry plus 60 s, no new claims on those tasks
  M->>H: reconnect, attempts.report (task, attempt, epoch, local state)
  H->>DB: if epoch current, renew lease and take state from the report
  Note over H,M: running gives RUNNING, exited with code gives SUCCEEDED or FAILED, lost gives UNKNOWN
  H->>H: window ends: tasks with no report -> UNKNOWN
  H->>H: resume dispatch of QUEUED and RETRY_SCHEDULED
```

Nothing that was ASSIGNED or RUNNING is started again by the recovery. Machine links keep their
attempt records in local SQLite so a link restart can report too; after a machine reboot the
agent process is gone and the attempt reports `lost` (UNKNOWN until reconciled). Master prompt
acceptance test 11 maps to OR-4.

## 12. Approvals (O6)

An approval record: `approval_id`, `task_id`, `attempt`, `epoch`, `requested_by` (provider
adapter, policy, or the template), `action` (typed: `task.start`, `provider.permission`,
`git.push`, `deploy`, `nas.change`, …), `action_digest` (hash of the exact request: tool, argv or
summary, target), `machine_id`, `approvers` (persons or roles holding `approve` on that machine),
`expires_at`, `decision`, `decided_by`, `decided_device_id`, `decided_at`.

- A decision applies only to that digest, that epoch and before expiry; an expired request is
  never treated as approved and moves the task to TIMED_OUT. No "always allow" (pattern of
  `gateway/src/agents.rs:17-28`).
- Sensitive production changes (template flag `production: true`) need step-up and, when the
  policy says four-eyes, a second approver other than the requester.
- A revoked creator's queued tasks become CANCELLED (`authority_revoked`), running ones are
  stopped, and approvals addressed to a revoked identity are voided (ORCHESTRATION-PLANE section 7).
- Delivering a decision to a running agent needs a **verified** adapter for that provider and
  version (for example a `PermissionRequest` hook for Claude Code, `documented` only). Without
  one, the approval gates only the orchestrator's own steps, and the item says "answer in the
  terminal" as today (EAC:111-125).
- Device capability (TO-BE section 9 step 5): a watch may decide only actions marked
  `glance_ok`; Android may decide once M23 adds the route.
- Every decision is a security event (ACTIVITY-INTELLIGENCE section 4).

## 13. Worktree isolation

- A coding task on a repository gets its own worktree and branch on the execution machine:
  branch `optermix/task-<short id>`, created as an `idempotent` step through the existing
  worktree add operation (`gateway/src/api_v2.rs:116`; the desktop dialog uses the same
  `git worktree add -b` form, `defaults/mods/worktree/main.js:217-219`) under the machine's
  `git_write` policy.
- Creation is serialized per (machine, repository); two tasks never share a worktree.
- Results are a branch, its commits and a diff summary. Merging is never automatic: a merge is a
  separate `effectful` step that needs an approval, or a person's action. Pushing needs the
  `git` grant with `commit` and, for shared branches, an approval.
- Unmerged worktrees are kept until the person removes them or the retention policy ends them,
  with a warning first.

## 14. Usage capture

Only where the provider exposes it, stored as `ai.usage.reported` with the provider's own field
names and the provider version, never estimated, never converted to cost unless the provider
reports cost. Today: Gemini CLI documents token usage in `stats` of its JSON output (`documented`);
Claude Code and Codex usage fields: NOT CONFIRMED; others UNKNOWN. Rate limits and quotas are
never inferred: a provider error that says "rate limited" is recorded as `provider.rate_limited`
with the provider's text, and the scheduler backs off that provider account on that machine.

## 15. Result aggregation

Each task has a result record: final state, exit status, the provider's final message (untrusted
text), artifacts in object storage (task log, diff, test report), files changed, commits, usage
if reported. A workflow run aggregates counts per state, the branches produced and links to each
task's result. An optional written summary of a run is `generated` (labelled, with sources), per
the rules of [../knowledge/SECOND-BRAIN-INTEGRATION.md](../knowledge/SECOND-BRAIN-INTEGRATION.md)
section 3.

## 16. Workflow templates

A template is a versioned document (JSON or YAML, stored in PostgreSQL): name, parameters with
types, steps (provider, prompt template, machine selector, idempotency class, approval rules,
timeouts, retry policy, outputs), edges, `production` flag. A run pins the template version.
Creating or changing a template needs Admin (or Operator for their own project, by policy) and is
recorded. Upstream role templates (`hc templates`, EAC:300) may be referenced as a step's
"role" on machines that have them; OpTermix does not copy them. The Workflow Builder, Agent
Dashboard, Task Timeline and Approval Inbox screens are designed in stage E (master prompt
section 23) on top of these records.

## 17. Security considerations

- Unauthorized execution (threat 7, Critical, `design/audit/SECURITY-GAP-ANALYSIS.md:97`): every
  task start passes the full authorization chain (TO-BE section 9) for the requester, at claim
  time and again on the machine; a service identity cannot submit tasks (TO-BE section 10).
- Prompt injection (threat 8, same file:98): outputs passed between tasks are quoted data; a task
  cannot change its own or another task's provider, machine, permissions or approvals; templates
  are not editable by agents.
- Least privilege: provider switches per declaration (read-only modes where they exist,
  EAC:340-342), worktree confinement, machine policy as the last word, no Hub-held provider
  logins.
- A compromised machine can lie about its own tasks; fencing stops it from affecting tasks
  leased to other machines.
- Runaway fan-out: DAG limits, concurrency limits and a per-organization daily task cap.

## 18. Acceptance tests

| # | Milestone | Test |
|---|---|---|
| OR-1 | M21 | Each provider's declaration matches a recorded test for its version; an item without a test shows `documented` or `unknown`, never `supported` |
| OR-2 | M22 | A three-task DAG (two parallel, one join) across two machines completes; the join starts only after both (acceptance test 9) |
| OR-3 | M22 | Killing the machine link of a RUNNING task for 60 s moves it to UNKNOWN; on return, reconcile finds the process alive and the task continues under a new epoch; no second process exists |
| OR-4 | M23 | Restarting the Hub with two RUNNING and three QUEUED tasks: the running ones are reconciled, not restarted; the queued ones run after the window (acceptance test 11) |
| OR-5 | M22 | A machine holding a stale epoch reports success: the Hub ignores it and records the refusal |
| OR-6 | M22 | An `effectful` step that times out or fails is never retried automatically |
| OR-7 | M23 | An approval used after expiry, for another digest, or by a person without `approve` on that machine is refused; an expired request moves the task to TIMED_OUT (acceptance test 10) |
| OR-8 | M22 | Two coding tasks on one repository on one machine get two worktrees and two branches; neither sees the other's changes |
| OR-9 | M22 | After a reconnection, no prompt, input or approval is sent again (acceptance test 21) |
| OR-10 | M22 | A workflow started from the Android app runs with the requester's device recorded on every task (acceptance test 8) |
| OR-11 | M21 | Usage is shown only for a provider whose declaration has `usage_data` verified; others show "not reported by this provider" |

## 19. Not confirmed

- Every `documented` item in section 3.3: none was run by OpTermix.
- Usage fields of Claude Code and Codex structured output; Antigravity's non-interactive mode.
- Whether removing `hc` from an agent's `PATH` is enough to stop agent-initiated delegation.
- Remote delegation through `--on` (issue #24, EAC:145).
