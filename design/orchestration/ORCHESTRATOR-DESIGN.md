# OpTermix orchestrator: detailed target design

**Status: PROPOSAL, NOT BUILT.** Milestone 11, stage D, 2026-12-10. Repository at v0.12.0. **Corrected 2026-12-11** (M11 final validation, section 5 of the owner's prompt): section 20 "M11 final corrections" wins over any older line; lines that contradicted it were fixed in place without moving line numbers.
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
| Approvals bound to one binding hash over action, repository, branch, commit SHA, task, machine, workflow version and authorized actor (section 20.12); any change invalidates; deny on expiry; revocable until used; no "always" | Approval UI per device size: stage E and M23 |
| One isolated worktree per agent task, created at the run's pinned commit SHA (sections 20.3, 20.4); merges never automatic | |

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
transition is a `task.state.changed` event with the reason. The end reasons that select workflow edges (`approval_denied`, `approval_expired`, `approval_revoked`, `run_timeout`, `branch_not_taken`, …) and the rule that `UNKNOWN` fires no edge are in section 20.1.

## 5. Queue, priorities, concurrency (O2, O3)

- The queue is the `tasks` table in state QUEUED, ordered by priority, then age. Workers claim
  rows with row locks that skip locked rows (PostgreSQL `FOR UPDATE SKIP LOCKED`; the feature is
  checked against the chosen PostgreSQL version in M13). No Redis or broker (stage D brief).
- Concurrency limits, all enforced at claim time: per organization, per client, per machine
  (`max_tasks`, proposal default 2), per provider account on a machine (proposal 1, since
  provider limits are unknown), per workflow run. Per-machine resource limits (disk, worktrees, CPU, memory, exclusive labels) and the machine's own lower limits: section 20.9.
- Fairness: within one priority, clients are served round-robin so one client cannot starve the
  others.
- A task whose machine selector matches no eligible machine stays QUEUED with the reason shown;
  its queue timeout ends it as TIMED_OUT.

## 6. Workflow DAG, parent and child tasks (O4)

- A workflow run is a set of tasks with `depends_on` edges and a condition per edge
  (`on_success` default, `on_failure`, `on_timeout`, `on_cancel`, `on_approval_denied`, `always`; exact firing rules in section 20.1). The definition is checked for cycles, a maximum
  of 50 tasks and a maximum fan-out of 10 (proposals) before anything is created.
- Sequential steps are a chain; parallel steps share a parent; a join waits for all (or any, by
  rule) of its dependencies (upstream `hc wait --children all|any` is the machine-side analogue,
  EAC:299).
- A dependent task may receive named, typed **outputs** of its dependencies (a commit SHA, never a branch name alone; a file
  list; an artifact by its SHA-256; a short report), checked against the template's contracts (sections 20.3, 20.5, 20.6). Text outputs are inserted into its prompt as quoted data under a fixed heading,
  length-capped and redacted; they never change the task's provider, machine, permissions or
  approval rules.
- Cancelling a run cancels its queued tasks and asks running ones to stop; children of a cancelled
  parent are cancelled. A run cancel fires no `on_cancel` edge; such an edge fires only for a task cancelled while its run goes on (section 20.1).

## 7. Delegation

| Kind | How | Control |
|---|---|---|
| Orchestrator delegation | a task's template declares child tasks; the orchestrator creates them as `parent_task_id` children | full: leases, approvals, history |
| Agent-initiated delegation | an agent runs upstream `hc run --parent $HC_TERMINAL_ID …` inside its terminal (upstream SKILL, EAC:136) | recorded as an **observed child task** (origin `agent`) once terminal facts carry the parent link (ORCHESTRATION-PLANE section 5); bounded by the machine's policy and counted against fan-out limits; no OpTermix approval is attached that it did not ask for. A client policy may forbid it, in which case the adapter starts the agent without `hc` on its `PATH` (NOT CONFIRMED that this suffices) |
| Person delegation | today's desktop Delegate dialog (`defaults/mods/delegate/plan.js:59-64`) | becomes a "create child task" form on every client in M22 |

Children never get a wider scope than their parent: same or narrower machine set, provider
switches at least as strict, same client, their own worktree (section 20.4). Depth limit 3 (proposal).

## 8. Machine selection (O3)

1. **Filter** (ORCHESTRATION-PLANE section 5): same organization and client; the creator holds
   `tasks` and `start` grants on the machine, checked at dispatch; the machine's own policy allows
   `start` and this provider; online and under its concurrency and resource limits (section 20.9); provider detected (section 20.10) at a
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

**Step class** (the three classes of ORCHESTRATION-PLANE section 7, declared per step; the **effective** class equals the declared one only when the step earns it on the chosen machine, section 20.2; an unknown command is always `effectful`):

| Class | Example | Automatic retry |
|---|---|---|
| `read_only` | only a step that **earns** it (section 20.2): source on a read-only mount or in a disposable worktree, no network, no credentials, all three enforced and reported by the machine. Running tests or builds is **not** `read_only` by itself: without verified isolation it is `effectful` | yes, up to the policy's count; each attempt in a fresh disposable worktree |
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
`binding` and `binding_hash` (section 20.12), `expires_at`, `use_by`, `decision`, `decided_by`, `decided_device_id`, `decided_at`, `revoked_at`, `invalidated_at`, `consumed_at`.

- A decision applies only to that binding hash (it covers the digest, repository, branch, commit SHA, task, attempt, epoch, machine, workflow version and authorized actor), once, and before expiry; a change of any bound field invalidates it (section 20.12); an expired request is
  never treated as approved and moves the task to TIMED_OUT. No "always allow" (pattern of
  `gateway/src/agents.rs:17-28`).
- Sensitive production changes (template flag `production: true`) need step-up and, when the
  policy says four-eyes, a second approver other than the requester.
- A revoked creator's queued tasks become CANCELLED (`authority_revoked`), running ones are
  stopped, and approvals addressed to a revoked identity are voided (ORCHESTRATION-PLANE section 7). A decider or an Admin may also revoke an approval until it is used (section 20.12).
- Delivering a decision to a running agent needs a **verified** adapter for that provider and
  version (for example a `PermissionRequest` hook for Claude Code, `documented` only). Without
  one, the approval gates only the orchestrator's own steps, and the item says "answer in the
  terminal" as today (EAC:111-125).
- Device capability (TO-BE section 9 step 5): a watch may decide only actions marked
  `glance_ok`; Android may decide once M23 adds the route.
- Every decision is a security event (ACTIVITY-INTELLIGENCE section 4).

## 13. Worktree isolation

- Every agent task that touches a repository (not only coding tasks; section 20.4) gets its own worktree, created at the run's pinned commit SHA (section 20.3), and, when it may write, its own branch on the execution machine:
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
with the provider's text, and the scheduler backs off that provider account on that machine. Reset counters (when a provider's limit window resets) are shown only where the provider reports them; today no provider does, per the support table of section 20.11.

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
timeouts, retry policy, outputs, input and output contracts), edges with conditions, `production` flag. A run pins the template version and its digest. Reusable agent templates, version states and the publish rule: section 20.8.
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
| OR-7 | M23 | An approval used after expiry, for another digest or binding hash (any bound field changed, section 20.12), after revocation, a second time, or by a person without `approve` on that machine is refused; an expired request moves the task to TIMED_OUT (acceptance test 10) |
| OR-8 | M22 | Two coding tasks on one repository on one machine get two worktrees and two branches; neither sees the other's changes |
| OR-9 | M22 | After a reconnection, no prompt, input or approval is sent again (acceptance test 21) |
| OR-10 | M22 | A workflow started from the Android app runs with the requester's device recorded on every task (acceptance test 8) |
| OR-11 | M21 | Usage is shown only for a provider whose declaration has `usage_data` verified; others show "not reported by this provider" |

## 19. Not confirmed

- Every `documented` item in section 3.3: none was run by OpTermix.
- Usage fields of Claude Code and Codex structured output; Antigravity's non-interactive mode.
- Whether removing `hc` from an agent's `PATH` is enough to stop agent-initiated delegation.
- Remote delegation through `--on` (issue #24, EAC:145).

## 20. M11 final corrections (2026-12-11)

**Status: PROPOSAL, NOT BUILT.** Written for section 5 of the owner's M11 final-validation prompt
("Orchestrator Architecture Corrections"). Design only: no orchestrator code, test or build was
written or run for it. Where this section and an older line of this file, of
[../architecture/ORCHESTRATION-PLANE.md](../architecture/ORCHESTRATION-PLANE.md) or of a board
disagree, this section wins. The boards are corrected by another agent from
[BOARD-CORRECTIONS.md](BOARD-CORRECTIONS.md). Storage:
[../database/POSTGRESQL-SCHEMA.md](../database/POSTGRESQL-SCHEMA.md) section 16; events:
[../database/EVENT-SCHEMA.md](../database/EVENT-SCHEMA.md) section 16; routes:
[../api-contracts/API-OVERVIEW.md](../api-contracts/API-OVERVIEW.md) section 13 and
[../api-contracts/openapi.yaml](../api-contracts/openapi.yaml); sockets and machine link:
[../api-contracts/WEBSOCKET-CONTRACTS.md](../api-contracts/WEBSOCKET-CONTRACTS.md) section 13;
threats: [../security/THREAT-MODEL.md](../security/THREAT-MODEL.md) section 12; milestones:
[../ROADMAP-v2.md](../ROADMAP-v2.md) M21 to M23 and M26.

### 20.0 Trace: each section 5 item, what the design said, where it is corrected

Line numbers are those of this repository on 2026-12-11 before this section was added (the
in-place fixes kept every line number).

| # | Section 5 item | What the design said before | Corrected in |
|---|---|---|---|
| 1 | Conditional branches for success, failure, timeout, cancellation and denied approvals | three edge conditions only, `on_success`, `on_failure`, `always` (this file:221-222; ORCHESTRATION-PLANE.md:150-151); a denied approval ends the task as CANCELLED and an expired one as TIMED_OUT (this file:181-182), so no edge could tell them apart; Workflow Builder board shows only "Edges: on_success" | 20.1 |
| 2 | Cross-machine source synchronization by immutable commit SHA or verified artifact | outputs passed as "a branch name" (this file:227); reconcile checks "the expected commit or branch" (ORCHESTRATION-PLANE.md:210-211); no rule pinned a run to a commit; nothing said how a second machine gets the first machine's commits | 20.3, 20.6 |
| 3 | Separate agent worktrees | only "a coding task" (this file:381) and only "when two or more coding tasks target the same repository" (ORCHESTRATION-PLANE.md:243-247) | 20.4 |
| 4 | Explicit workflow input and output contracts | "parameters with types" and "outputs" named, no contract, no check (this file:413-415); `RunCreate.inputs` is an untyped object (openapi.yaml:6336-6341) | 20.5 |
| 5 | Artifact transfer between dependent tasks | artifacts stored per task (this file:404-406; POSTGRESQL-SCHEMA.md:453-455, with `sha256` and `size_bytes`); no transfer, limit, verification or tenant rule | 20.6 |
| 6 | Scheduled workflows | not designed; "schedule" appears only as the state RETRY_SCHEDULED; the History board shows a "weekly" run with no schedule record | 20.7 |
| 7 | Reusable agent and workflow templates | workflow templates with versions (this file:411-420; POSTGRESQL-SCHEMA.md:417-418); no agent template; no publish or retire rule | 20.8 |
| 8 | Machine resource and concurrency limits | task counts only: `max_tasks`, per provider account, per run, per organization (this file:211-213; ORCHESTRATION-PLANE.md:141-143); no disk, worktree, CPU or memory limit | 20.9 |
| 9 | Provider capability detection | declaration per version (this file:47-64); detection by `command -v` and `--version` (ORCHESTRATION-PLANE.md:57-58); `agent_instances` has no version or effective capability column (POSTGRESQL-SCHEMA.md:412-413) | 20.10 |
| 10 | Supported token usage and reset counters | usage "only where the provider exposes it" (this file:393-400; `ai_usage`, POSTGRESQL-SCHEMA.md:450-451); reset counters not mentioned anywhere | 20.11 |
| 11 | Approval expiration and revocation | expiry denies (this file:364-365); approvals of a revoked creator are voided (this file:369-370); no revocation by the decider; `decision` has no `revoked` value (POSTGRESQL-SCHEMA.md:440-443) | 20.12 |
| 12 | Workflow execution history | result records and run aggregation (this file:402-409); "history, never a queue" (ORCHESTRATION-PLANE.md:272); `taskEvents` "never re-runnable" (openapi.yaml:4501-4523); replay not defined | 20.13 |
| 13 | Second Brain knowledge retrieval with source references | knowledge search with source ids and tenant filter before ranking ([../knowledge/SECOND-BRAIN-INTEGRATION.md](../knowledge/SECOND-BRAIN-INTEGRATION.md):129-138); no workflow step can retrieve knowledge | 20.14 |
| M1 | Tests are not read-only without verified side effects and isolation | `read_only` example "review, analysis, tests without side effects" (this file:301); Workflow Builder board marks "Run the test suite" (an OpenCode agent step) and "Review the branch" `read_only` with automatic retry | 20.2 |
| M2 | Approval binds action, repository, branch, commit SHA, task, machine and authorized actor; any change invalidates; replay is view-only | `action_digest` of "tool, argv or summary, target" plus task, epoch, machine (this file:358-366; ORCHESTRATION-PLANE.md:223-233); `approval.decided` carries a `scope_digest` (EVENT-SCHEMA.md:303); no repository, branch, commit, workflow version or actor in the binding; replay not defined | 20.12, 20.13 |

### 20.1 Edge conditions

Every edge `A → B` carries a non-empty set of conditions. When A reaches a final state, the
orchestrator resolves each outgoing edge to **taken** or **not taken** from A's state and its
`end_reason` (a new task field, stored and sent in `task.state.changed`).

| Condition | Taken when A ended as | `end_reason` values |
|---|---|---|
| `on_success` (default) | SUCCEEDED | `completed` |
| `on_failure` | FAILED | `exit_nonzero`, `provider_error`, `output_contract_violated`, `artifact_digest_mismatch`, `source_unavailable`, `isolation_not_enforced`, `reconciled_failed`, `person_marked_failed` |
| `on_timeout` | TIMED_OUT, except for an approval | `queue_timeout`, `start_timeout`, `run_timeout` |
| `on_cancel` | CANCELLED by a person or by authority loss while the run goes on | `cancelled_by_person`, `authority_revoked`, `parent_cancelled` |
| `on_approval_denied` | CANCELLED or TIMED_OUT because no valid approval exists | `approval_denied`, `approval_expired` (expiry is a deny, section 12), `approval_revoked` |
| `always` | any final state above | any, except `branch_not_taken` |

Rules:

1. **UNKNOWN fires nothing.** A task in UNKNOWN or RETRY_SCHEDULED is not final; its dependants
   stay WAITING_DEPENDENCY. Only reconciliation or a person's decision (section 4) makes it final.
2. **Not taken.** A task whose incoming edges are all resolved and whose join rule cannot be met
   ends CANCELLED with `end_reason = branch_not_taken`. It starts nothing, asks no approval, and
   all its own outgoing edges resolve as not taken (including `always`), so the skip propagates.
   The twelve states are kept; the reason tells "skipped" from "cancelled" in every view.
3. **Joins.** `all`: runs when every incoming edge is taken; skipped when any is not taken.
   `any`: runs on the first taken edge; skipped when all are not taken. Outputs of an input that
   did not run are absent, and the contract (20.5) must mark them optional or the template is
   refused at validation.
4. **Run cancel.** Cancelling the whole run fires no `on_cancel` edge; it cancels queued tasks
   (`end_reason = run_cancelled`, a value no condition selects) and asks running ones to stop.
5. **Approval invalidation is not a deny.** When a bound field changes (20.12) the approval is
   invalidated and a fresh request is made for the new context; the task stays WAITING_APPROVAL.
   Only denial, expiry or revocation select `on_approval_denied`.
6. **Run outcome.** `succeeded` when no task ended FAILED, TIMED_OUT or with an approval reason
   unless an outgoing edge selecting that outcome was taken (a handled failure); `failed`
   otherwise; `cancelled` after a run cancel; `needs_person` while any task is UNKNOWN. A node may
   be flagged `marks_run_failed` (for example a "report failure" step).
7. **Validation at save.** Conditions are from the list above; every `on_failure`,
   `on_timeout`, `on_cancel` or `on_approval_denied` target is allowed to run without the
   source's outputs; a cycle through condition edges is refused like any other cycle.
8. Each resolution is an event `workflow.edge.resolved` (condition, taken or not, reason).

### 20.2 Step classes: how a step earns `read_only` (mandatory correction 1)

The declared class is a claim by the template author. The **effective** class is computed per
attempt on the chosen machine and is the one every rule of section 9 uses.

1. **Default.** A step whose kind or command the orchestrator cannot classify is `effectful`. An
   agent step (a prompt submitted to a provider) is `effectful` unless it earns `read_only` below.
   A `command` step that runs tests, builds, package installs, scripts, `make`, container tools or
   anything named by the repository is `effectful` unless it earns `read_only`.
2. **Earning `read_only`.** All five must hold, enforced by the machine executor, not only
   declared:

| # | Check | Accepted forms | Not enough |
|---|---|---|---|
| R1 | Source is not writable in place | the repository mounted read-only into the step's sandbox, or a **disposable worktree** created at the pinned commit SHA (20.3) that is deleted after the attempt and never merged, pushed or used as another task's input | the task's own writable worktree; a shared checkout |
| R2 | No network | the step runs in a network namespace with no route out; for an agent step, egress limited to the provider endpoint by a machine-enforced allow-list | "the tests do not use the network"; a provider's own sandbox flag alone |
| R3 | No credentials | environment built from an allow-list (as EXECUTION-PLANE section 2.1 proposes for the core); no SSH agent socket, no vault lending, no Git push credential, no Docker or container socket, no cloud or registry credential, no NAS mount; for an agent step only that provider's own login | a scrubbed `PATH` only |
| R4 | No writes outside the sandbox | every host path outside R1 is read-only or absent; caches live inside the disposable area; resource limits of 20.9 apply | writes to `~/.cache`, `/tmp` of the host, a shared build cache |
| R5 | Verified and reported | the machine reports, with the attempt, which mechanism enforced R1 to R4 and that it held; after the step it checks that the source checkout is unchanged (HEAD equals the pinned SHA, no tracked or untracked change) and collects only declared outputs | a template flag; the provider's "plan" or "read-only" switch alone |

3. **Provider read-only switches** (`--permission-mode plan`, `--sandbox read-only`, `--mode plan`,
   EAC:131-134) count only as an extra measure. They are `documented` or recorded once (one
   PASS, 2026-11-24, EAC:138-139), and a person approving a Claude helper's plan ends read-only
   (EAC:146). An agent step needs R1 to R5 **and** its provider's read-only mode `supported` for
   that version before it is `read_only`.
4. **Machine capability.** R1 to R5 need a verified machine capability `sandbox` (a mechanism
   tested on that operating system and recorded like a provider capability, 20.10). Which
   mechanism (for example Linux namespaces through a rootless container or a namespace tool;
   Windows and macOS equivalents) is **NOT CONFIRMED** and decided by a test in M22. A machine
   without it runs every test and build step as `effectful`.
5. **Downgrade, never upgrade.** If any check fails or cannot be reported, the attempt is
   `effectful` (event `task.isolation.reported` with the reason). A machine can never raise a
   step's class above the declared one.
6. **Retry.** An earned `read_only` step may retry automatically, each attempt in a new
   disposable worktree. An `effectful` test or build step follows section 9: never retried
   without a person.
7. **`idempotent`** still needs a declared check that the machine evaluates (section 9);
   "re-running is harmless" is not a check.
8. **Hub-internal steps** (`knowledge_retrieve`, `join`) do not touch a machine. They are
   `read_only` because they only read under row-level security (20.14).

Example (the Workflow Builder board): "Run the test suite" with OpenCode is `effectful` (OpenCode
has no read-only switch, EAC:131-134, and no sandbox capability is verified anywhere). To be
`read_only` it must become a `command` step on a machine with the verified `sandbox` capability,
showing R1 to R5 in the node settings. "Review the branch" with Codex is `effectful` until Codex's
read-only mode is `supported` for 0.169.0 and R1 to R5 hold.

### 20.3 Source synchronization by commit SHA or verified artifact

1. **Pin once.** When a run starts, each repository it uses is pinned to one commit SHA. The
   person (or the schedule) may give a branch or tag; the Hub asks one machine that holds the
   repository to resolve it (`source.resolve`, a read on the machine), stores
   `requested_ref` (display only), `commit_sha`, the object format (SHA-1 or SHA-256 Git) and who
   resolved it when (`run_sources`, event `source.pinned`). Every task of the run uses the pinned
   SHA. A branch name never selects code after this point.
2. **Get the commit on each machine.** The machine executor runs `source.sync`: fetch the exact
   SHA from the repository's registered remote, verify that the object exists and is a commit,
   then create the task's worktree at that SHA (20.4) and check `HEAD` equals it.
3. **Verified artifact when fetching is not possible** (no access to the remote, or the commit
   exists only on another machine, for example a parent task's unpushed result): the producing
   machine writes a Git bundle of the needed commits, uploads it as an artifact (20.6) with its
   SHA-256, and the consuming machine downloads it, verifies the SHA-256 and size, imports it,
   and checks that the required SHA is now present and `HEAD` equals it. Git verifies object
   hashes on import; the digest check prevents a swapped bundle. Machines never connect to each
   other directly; bundles go through the Hub's object storage.
4. **Results.** A task that writes returns `result_commit_sha` (and its branch for display). A
   dependant receives the SHA as a typed output (`commit_sha`), never a branch name, and syncs it
   by rule 2 or 3.
5. **Pushing and merging** name a target branch, but the approval binds the exact SHA pushed and
   the remote branch's expected current SHA (20.12); the push is refused if either differs.
6. **Refused at validation in the first release:** submodules (Git in submodules is refused today,
   TM-19 in `docs/ECOSYSTEM-SECURITY.md`) and large-file storage objects. NOT CONFIRMED when they
   can be supported.
7. Failure to fetch or verify ends the task FAILED with `source_unavailable` or
   `artifact_digest_mismatch`; it is never "fixed" by using a branch head instead.

### 20.4 One isolated worktree per agent task

1. **Every** task that touches a repository gets its own worktree on its execution machine,
   created at the pinned SHA by the `idempotent` machine op `worktree.create` (serialized per
   machine and repository, section 13). Two tasks never share one; a parent and its child never
   share one; observed child tasks started by an agent (section 7) are counted against the
   machine's worktree limit and must also work in a worktree, or the agent's own worktree is
   marked "shared with an observed child" in history (NOT CONFIRMED that OpTermix can enforce
   this for `hc run` children; it is stated as a risk).
2. **Modes:** `writable` (own branch `optermix/task-<short id>`, for effectful coding steps),
   `disposable` (detached at the SHA, deleted after the attempt, for R1 of 20.2) and
   `read_only_mount` (no worktree; the sandbox mounts the repository read-only).
3. **Attempts:** a new attempt of an `effectful` step gets a fresh worktree; the old one is kept
   for inspection (section 9). Each attempt row records its worktree.
4. **Cleanup:** removal is a separate step: automatic for `disposable`; for `writable` after the
   run's result is accepted or by retention, with a warning first (section 13). Removal checks
   that the worktree path is one OpTermix created for that task.
5. **Equivalent isolation** on a machine without Git worktrees (for example a NAS collector) is a
   fresh temporary directory per task with the same modes and limits.

### 20.5 Typed input and output contracts

1. A workflow template version has an **input contract** (run inputs) and each node has an
   **input contract** (what it needs) and an **output contract** (what it promises). Contracts
   are JSON Schema 2020-12, restricted to: `string` (with `maxLength`, optional `pattern`),
   `integer`, `boolean`, `enum`, arrays of these, and the OpTermix formats `commit_sha` (40 or 64
   lowercase hexadecimal characters), `repository_ref` (a registered repository id),
   `artifact_ref` (`{sha256, size_bytes, media_type}`), `machine_ref`, `knowledge_context`
   (20.14) and `untrusted_text` (length-capped text that is only ever quoted).
2. **At save:** every node input is bound to a run input or to an upstream output reachable over
   an edge whose conditions guarantee the producer ran (20.1 rule 3); types must match; optional
   inputs are marked. A template that fails is not saved as a version (`422 contract_invalid`).
3. **At run start:** run inputs are validated before any task exists; a scheduled run validates
   again at each fire (20.7).
4. **At task end:** the task's outputs are validated; missing or invalid required outputs end it
   FAILED with `output_contract_violated`, which selects `on_failure` edges.
5. **Outputs are data.** No output can set or change a provider, machine, argv, permission,
   approval rule, step class or another task's contract. `untrusted_text` goes into prompts only
   as quoted data under a fixed heading, capped and redacted (section 6, section 17).
6. Run-time input values never become part of a command line or shell string: a `command` step's
   argv comes only from the published template version; inputs reach it as environment values
   or files in the worktree.

### 20.6 Artifact transfer between dependent tasks

1. **Content addressed.** An artifact is identified by the SHA-256 of its plaintext, stored
   encrypted in object storage ([../architecture/DATA-PLANE.md](../architecture/DATA-PLANE.md)
   section 8) with size and media type. Rows are keyed by `(organization_id, sha256)`: the same
   bytes in two organizations are two objects, so no tenant can learn that another holds them.
2. **Transfer.** When a dependant's input is bound to an `artifact_ref` output, the Hub issues a
   download right bound to `(task, attempt, epoch, sha256)`; the machine fetches the artifact over
   its link, checks SHA-256 and size before use, and records the result (`artifact_transfers`,
   event `artifact.transferred`). A mismatch ends the task FAILED with `artifact_digest_mismatch`;
   it is never retried with other content.
3. **Limits (proposals, measured in M22):** 256 MiB per artifact, 32 outputs per task, 2 GiB per
   run, an organization quota with warnings (OD-7 storage lifecycle). Over a limit the producing
   task ends FAILED (`output_contract_violated`).
4. **Tenant and audience.** A task can read only artifacts of its own run's organization that its
   input bindings name. Artifacts are visible in history to people who may see the producing
   task. Logs pass the redaction path before storage; code bundles are not redacted and keep the
   run's audience.
5. **Media types** come from an allow-list (text, JSON, Git bundle, archive, image). Archives are
   unpacked only inside the task's worktree, refusing absolute paths, `..` and links that leave
   it (the unpacking tool is NOT CONFIRMED; M22).
6. Retention follows the task artifact class ([../architecture/DATA-PLANE.md](../architecture/DATA-PLANE.md):166,
   owner to confirm); deletion removes the object, and history keeps the digest only.

### 20.7 Scheduled workflows

A schedule starts runs of one **published, pinned** workflow template version with fixed inputs.

| Field | Rule |
|---|---|
| `cron` | five-field cron (minute, hour, day of month, month, day of week), no seconds; minimum interval 5 minutes (proposal) |
| `timezone` | an IANA name; evaluated with the Hub's time-zone database; a local time skipped by a daylight-saving change fires once at the next valid minute; a repeated local time fires once (the first) |
| `inputs` | validated against the version's input contract when the schedule is saved and again at each fire |
| `overlap_policy` | `skip` (default: a fire while a run of this schedule is still open is recorded as `skipped_overlap`), `queue_one` (at most one waiting fire), `allow_parallel` with `max_parallel` 1 to 3 |
| `missed_run_policy` | for fires missed while the Hub was down or the schedule paused: `skip` (default, each recorded as `skipped_missed`) or `run_once` (one catch-up run if the latest missed fire is within `max_lateness`, default 1 h); never one run per missed slot |
| authority | one **person**, `authority_user_id`, owns the schedule's authority. Every fire runs with that person's grants, checked at fire time and again at dispatch, like any task. A service identity cannot own a schedule (TO-BE section 10). If the person loses membership, a grant on a target machine, or is disabled, the schedule becomes `suspended` (`authority_revoked`) within the revocation target of OD-10 and fires nothing until a person with the grants takes over. Taking over needs that person's own action and step-up; nobody can assign authority to someone else |
| approvals | a schedule carries no approval. Every approval gate of a scheduled run asks people at run time, with the normal expiry; unanswered gates deny |
| version | the schedule pins one version; a newer version needs the authority person to edit the schedule (step-up); retiring the pinned version suspends the schedule (`template_retired`) |

Every fire decision is one row keyed by `(schedule_id, scheduled_for)` with its outcome
(`started`, `queued`, `skipped_overlap`, `skipped_missed`, `refused_authority`, `refused_limit`,
`refused_contract`), so a Hub restart can never fire a slot twice. The run's `op_id` is derived
from the schedule id and the slot. Scheduled runs count against the organization's daily cap.

### 20.8 Reusable agent and workflow templates with versions

1. **Agent template:** provider and provider version range, run mode, prompt template with typed
   parameters, least-privilege profile (provider switches), declared step class and isolation
   profile (20.2), required capabilities (20.10), timeouts, retry policy, input and output
   contracts. It is used as a node of a workflow template or alone as a single task.
2. **Workflow template:** as section 16, with contracts (20.5) and edge conditions (20.1); each
   agent node references an agent template **version** by id.
3. **Versions:** `draft` → `published` → `retired`. A published version is immutable; its
   `definition_sha256` is the SHA-256 of its canonical JSON (RFC 8785). Editing creates a new
   draft. A workflow version references exact agent template versions, never "latest".
4. **Runs and schedules pin** the workflow version and its digest; approvals bind it (20.12).
   Retiring a version stops new runs and suspends schedules on it; running runs continue.
5. **Who:** Admin, or an Operator for their own project when the policy allows (section 16);
   publishing a version with `production: true` needs step-up. Agents cannot edit templates.
6. **Copying between organizations** is an export (no secrets, no machine or person ids) and an
   import as a draft in the target organization that a person reviews; there is no reference
   across tenants.

### 20.9 Per-machine resource and concurrency limits

| Limit | Default (proposal) | Enforced |
|---|---|---|
| `max_tasks` | 2 | Hub at claim; machine at start |
| per provider account on the machine | 1 | same |
| `max_worktrees` | 8 | machine at `worktree.create` |
| `max_worktree_bytes` and `min_free_disk_bytes` | set per machine | machine before start and during the run (health) |
| CPU and memory per task | none until a mechanism is verified | machine, through the `sandbox` capability (Linux control groups; Windows job objects: NOT CONFIRMED) |
| `max_run_s` | template run timeout, capped by the machine | both |
| `exclusive_labels` | none | at most one running task per label on the machine (for example `heavy`, matching the host rule "one heavy job at a time") |

The Hub's values are set by an Admin (step-up). The machine's own policy file may only **lower**
them; it reports what it enforces in `hello` and `health`, and the Hub uses the lower value. A
machine that refuses a start for a limit answers `limit_exceeded`; the dispatch is then provably
not started and the task returns to QUEUED (section 4, ASSIGNED → QUEUED) with the reason shown.

### 20.10 Provider capability detection

1. **When:** at link `hello`, when an Admin presses "Re-detect", and before dispatch when the
   last detection is older than 24 h (proposal) or the machine reports a version change.
2. **How:** `command -v` and `<cmd> --version` in the login shell, as today (`agents.detect`);
   never reading provider credential files; authentication status only from status reports.
3. **Result per machine and provider:** detected version, method, time, and the **effective
   capabilities**: the items of the declaration covering that version whose status is
   `supported`, plus `documented` items an Admin enabled as experimental on that machine
   (section 3.1). A version no declaration covers has every item `unknown`; only interactive
   mode is offered.
4. **Use:** placement (section 8) refuses a machine where a capability the step needs is not
   effective, with the reason `capability_missing`; validation of a template shows which steps
   no machine can run today.
5. **Verification records** (provider, version, item, status, test id, date, evidence) are
   reference data shipped with OpTermix; the machine-side `sandbox` capability (20.2) is
   recorded the same way per operating system and machine.

### 20.11 Token usage and reset counters

Counters are shown only where the provider reports them, with the provider's own field name,
provider version, time reported and machine; never estimated, never turned into cost or into a
"remaining" figure the provider did not send. The account is identified as machine plus OS user
plus provider, because OpTermix never reads provider logins.

| Provider | Token usage | Rate-limit signal | Reset counter (when a limit window resets) |
|---|---|---|---|
| Claude Code | NOT CONFIRMED (section 3.3) | provider error text only | **unsupported** (no documented source read) |
| Codex | NOT CONFIRMED | provider error text only | **unsupported** |
| Antigravity | UNKNOWN | provider error text only | **unsupported** |
| OpenCode | UNKNOWN (server API fields NOT CONFIRMED) | provider error text only | **unsupported** |
| Gemini CLI | `documented` (`stats` in JSON output; not verified by OpTermix) | provider error text only | **unsupported** (no reset field in the page read) |
| Craft Anything | NOT AVAILABLE (not an agent) | NOT AVAILABLE | NOT AVAILABLE |
| Ollama (model endpoint) | NOT CONFIRMED (no field read for this file) | not applicable | **unsupported** |
| Custom CLI agents | unknown until a verified declaration exists | provider error text only | **unsupported** |

A reset counter becomes supported for a provider and version only with a declaration item
`reset_counter: supported` backed by a recorded run. Until then every view says "not reported by
this provider". Rate limiting is recorded as `provider.rate_limited` from the provider's text
(section 14).

### 20.12 Approval binding, expiry, revocation and invalidation (mandatory correction 2)

**Binding.** Every approval request carries a `binding` object, canonical JSON (RFC 8785), and
`binding_hash = SHA-256(binding)`:

| Field | Meaning |
|---|---|
| `organization_id`, `client_id`, `project_id` | tenant scope |
| `action_kind`, `action_digest` | the typed action and the SHA-256 of its exact request (tool and arguments, argv, or the typed op and parameters) |
| `repository_id` and normalized remote URL (no user-info) | the repository acted on, or null for a non-repository action |
| `branch` | the target branch or ref, or null |
| `commit_sha` | the exact commit the action applies to (the SHA pushed, merged, deployed or checked out); for a push also `expected_remote_sha`, the remote branch's SHA the push may replace |
| `task_id`, `attempt`, `fencing_epoch`, `run_id` | the task attempt and its current lease |
| `machine_id`, `machine_key_fpr` | the execution machine and its pinned key fingerprint |
| `workflow_id`, `workflow_version`, `workflow_definition_sha256` | the pinned template version, or null for a single task |
| `actor_id` | the **authorized actor**: the person whose authority the task runs under (the run's creator, or the schedule's authority person) |
| `approver_rule` | who may decide (addressees or role on that machine), and `four_eyes` |
| `expires_at`, `use_by` | decision deadline; after approval, the time by which the action must start (proposal 10 min) |

**Checks.** The Hub checks the binding when the decision is made and again before dispatching the
action. The machine receives the binding and its hash with the operation, recomputes the hash,
and compares every field with what it is about to do (repository, branch, `HEAD` equals
`commit_sha`, remote SHA for a push, task, attempt, epoch, its own machine id). Any difference:
the machine refuses (`approval_binding_mismatch`), nothing runs.

**Invalidation.** Any change of a bound field invalidates the approval: a new commit on the
branch, a different target branch, placement on another machine, a new attempt or a new epoch
(also after a reconcile that renews the lease while the task waits), a new workflow version, a
change of the action's arguments, loss of the actor's authority, or loss of the approver's
`approve` grant before use. The record moves to `invalidated` with the changed fields, and, if
the task is still valid, a **new** request with the new binding is created (event
`approval.invalidated`). Nothing is approved by carrying a decision over.

**Expiry.** A pending request past `expires_at` is a deny (`expired`, section 12). An approved
request not used by `use_by` is `expired` unused and a new request is needed.

**Revocation.** The person who approved, or an Admin of the organization, may revoke an approved
request until it is used (`revoked`, step-up when the action is `production`). The action is not
executed; the task ends CANCELLED with `approval_revoked` (selects `on_approval_denied`).
Revocation reaches the machine within the OD-10 target (5 s, 30 s at most); a machine that has
not yet started the action re-checks the approval state at start. After use (`consumed`)
revocation is refused; the person stops the task instead.

**Life cycle:** `pending` → `approved` | `denied` | `expired` | `invalidated`; `approved` →
`consumed` | `revoked` | `expired` | `invalidated`. One use only; no "always".

### 20.13 Execution history and view-only replay

1. **History** of a run is its records: pinned version and digest, validated inputs, pinned
   source SHAs, every task, attempt, lease epoch, state change with `end_reason`, edge
   resolution, isolation report, approval with binding hash and life cycle, artifact digests,
   usage reports, linked terminal recordings where the recording policy allowed them. Retention
   follows OD-7 (AI task and workflow history 5 years).
2. **Replay is viewing.** A replay shows the run as it was at any moment (DAG state, timeline,
   messages, artifacts, terminal recording playback under its own policy). The replay routes
   are `GET` only, are marked `x-view-only` in openapi.yaml, and no client offers "resume from
   here", "retry from history" or "send again" on a history view.
3. **Run again** is a **new run**: the person opens the start form pre-filled from the old run
   (template version, inputs); they review it; the source is resolved again unless they choose
   to pin the old SHA explicitly (shown); the new run gets new ids, new tasks, new leases and
   new approval requests. It carries `rerun_of_run_id` for traceability only. No approval,
   prompt, input, output or artifact right of the old run is reused; artifacts are re-used only
   as content the new run's own tasks download by digest under the new run's rights, and only
   when the person bound them as inputs.
4. Reading history is audited like other activity reads; history is never a queue (SD-2, OD-6).

### 20.14 Second Brain knowledge retrieval with source references

1. **Step kind `knowledge_retrieve`.** Runs in the Hub's knowledge worker (no machine). It takes a
   query template filled from typed inputs and filters (client, project, machine, time range,
   kinds) and returns a typed `knowledge_context` output: a list of hits, each with `snippet`
   (`untrusted_text`), `record_id` or `event_id`, `source_refs` (event ids with `occurred_at` and
   `machine_id`), `generated` flag, model and version for generated records, and the search mode.
2. **Tenant scoping.** The step queries with the run's **authorized actor's** audience (tenant,
   client and grants, [../architecture/KNOWLEDGE-PLANE.md](../architecture/KNOWLEDGE-PLANE.md)
   sections 5 and 9), under row-level security, with the filter applied before ranking and counting
   ([../knowledge/SECOND-BRAIN-INTEGRATION.md](../knowledge/SECOND-BRAIN-INTEGRATION.md)
   section 5). It never runs as a service identity, never as the Instance Administrator (OD-9),
   and never across organizations. A scheduled run uses its authority person's audience at fire
   time.
3. **Source references are mandatory.** A hit without at least one source reference is dropped;
   the dependant receives the source ids with the snippet, and its prompt quotes them as data
   under a fixed heading. The task's history stores the ids (`task_knowledge_refs`), not a
   second copy of the text.
4. **Untrusted.** Retrieved text is data (rule 6 of section 2; KNOWLEDGE-PLANE section 1 item 7); it never
   changes a provider, machine, permission, approval or step class, and nothing in it is
   executed.
5. **Limits:** at most 20 hits and 16 KiB of snippet text per step (proposals). Every retrieval is
   an activity event `knowledge.retrieved` with the query's filters and the source ids.
6. **Deletion propagates:** when a source is deleted, the stored ids remain as tombstones and the
   history shows "source deleted"; no deleted text is kept in run records.
7. External Second Brain tools keep using the read-only export and MCP paths of
   [../knowledge/MCP-SERVER.md](../knowledge/MCP-SERVER.md); the orchestrator does not call an
   external Second Brain API (its API is NOT CONFIRMED, SECOND-BRAIN-INTEGRATION section 11).

### 20.15 Additional acceptance tests

| # | Milestone | Test |
|---|---|---|
| OR-12 | M22 | For each of `on_success`, `on_failure`, `on_timeout`, `on_cancel`, `on_approval_denied`, `always`: a two-node fixture takes exactly the matching edge and skips the others with `branch_not_taken`; a task held in UNKNOWN fires no edge |
| OR-13 | M22 | A test step declared `read_only` on a machine without a verified `sandbox` capability runs as `effectful` and is not retried automatically; on a machine with it, a test that writes outside the sandbox, opens a network connection or reads a planted credential fails the attempt and downgrades it |
| OR-14 | M22 | A run given a branch name pins one SHA; a commit pushed to that branch during the run reaches no task; a second machine without remote access receives the commit through a bundle whose SHA-256 it verifies; a swapped bundle is refused |
| OR-15 | M22 | Two agent tasks of one run on one machine, and a parent and its child, each have their own worktree; a read-only review gets a disposable worktree that is gone after the attempt |
| OR-16 | M22 | A template with an unbound or mistyped input is refused at save; a task whose output breaks its contract ends FAILED with `output_contract_violated`; a text output cannot change the next task's provider, machine or approvals |
| OR-17 | M22 | An artifact passed between tasks on two machines arrives with the same SHA-256; a changed byte is refused; organization B cannot fetch organization A's artifact by its digest, and the answer equals that for a random digest |
| OR-18 | M23 | A schedule in a daylight-saving time zone fires once per slot across the change; a Hub restart during a slot fires it once; overlap `skip` records `skipped_overlap`; removing the authority person's grant suspends the schedule within the revocation target |
| OR-19 | M23 | A published template version cannot be edited; a run pins its version and digest; retiring it suspends its schedules |
| OR-20 | M22 | A machine whose policy lowers `max_tasks` to 1 never runs two; a task over a machine limit returns to QUEUED with `limit_exceeded`; an `exclusive_labels` value admits one task at a time |
| OR-21 | M21 | A provider version without a declaration shows every item `unknown` and runs only interactive; a step that needs a non-effective capability is not placed (`capability_missing`) |
| OR-22 | M21 | No reset counter is shown for any provider today; a usage counter appears only with `source = provider_reported` and the provider's field name |
| OR-23 | M23 | An approval for a push is invalidated, and a new request is made, when the branch gets another commit, the task moves to another machine, the epoch changes or the workflow version changes; the machine refuses an action whose recomputed binding hash differs |
| OR-24 | M23 | Revoking an approved, unused approval stops the action and fires `on_approval_denied`; revoking a used one is refused; an approved request not used by `use_by` expires |
| OR-25 | M23 | Every history and replay route is `GET` and starts nothing (route list test); "run again" creates a new run with new approval requests and `rerun_of_run_id` set |
| OR-26 | M26 | A `knowledge_retrieve` step of a run started by a person of client A returns only A's hits, each with source ids; the same step for a person of client B returns nothing of A, not even a count; a hit without a source is dropped |

### 20.16 Not confirmed (added by these corrections)

- The sandbox mechanism for R1 to R5 on Linux, Windows and macOS, and whether an agent step's
  provider egress can be limited to its endpoint on each operating system.
- Whether children an agent starts with `hc run --parent` can be confined to their own worktree.
- Git bundle import behaviour across SHA-1 and SHA-256 object formats; submodules and large-file
  objects (refused in the first release).
- Every numeric default in 20.6, 20.7, 20.9 and 20.14 (proposals until measured in M22 and M23).
- Usage and reset fields of every provider (20.11); Ollama's usage fields were not read.
- The archive unpacking tool and its path checks (20.6 rule 5).
