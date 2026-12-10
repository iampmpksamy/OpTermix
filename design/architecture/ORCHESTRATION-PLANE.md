# Orchestration plane (target design)

**Status: PROPOSAL, NOT BUILT.** Milestone 11, stage D, written 2026-12-10 against release v0.12.0
(commit `01311af7`). OpTermix has no task, queue, workflow, scheduler, execution lease or
approval record today ([../orchestration/EXISTING-AGENT-CAPABILITY-AUDIT.md](../orchestration/EXISTING-AGENT-CAPABILITY-AUDIT.md),
called EAC below, lines 8-13). No test was run for this file. **Corrected 2026-12-11:** the M11 final corrections in [../orchestration/ORCHESTRATOR-DESIGN.md](../orchestration/ORCHESTRATOR-DESIGN.md) section 20 win over this file where they differ; the lines below that contradicted them were fixed in place.

It refines modules O1 to O6 of [../system-map/TO-BE.md](../system-map/TO-BE.md) (section 2.2) and
answers master prompt sections 10.2 and 19, under SD-9 and the owner decision OD-11 (the
orchestrator is mandatory and gets complete wireframes) in
[../ARCHITECTURE-DECISIONS.md](../ARCHITECTURE-DECISIONS.md). Machine-side parts are in
[EXECUTION-PLANE.md](EXECUTION-PLANE.md); access checks in [CONTROL-PLANE.md](CONTROL-PLANE.md).

## 1. What this file decides

1. Agent processes are **unreliable external executors**. The Hub never promises exactly-once
   execution; it promises *at most once for non-idempotent steps* and *reconcile before retry*.
2. A task step is classed `read_only`, `idempotent` or `effectful`. Only the first two are ever
   retried without a person. `read_only` must be earned by machine-verified isolation; running tests or builds is `effectful` unless that isolation is verified, and an unknown command is `effectful` (ORCHESTRATOR-DESIGN section 20.2).
3. Every dispatch carries a **fencing token** and an **idempotency key**; the machine refuses
   stale tokens and answers a repeated key with the first answer.
4. Approvals are records scoped to user, agent, task, machine, action and expiry, one decision
   each, no "always"; a binding hash also covers repository, branch, commit SHA, workflow version and authorized actor, and any change invalidates the approval (ORCHESTRATOR-DESIGN section 20.12).
5. Delegation on a machine uses upstream herdr-core primitives (`hc run --parent`, `hc send`,
   `hc wait --children`); the Hub models parent and child *tasks* on top.
6. The orchestrator is a run mode of the Hub binary with its queue in PostgreSQL (TO-BE section 11).

## 2. Building blocks reused

| Block today | Evidence | Becomes |
|---|---|---|
| Agent registry and launch argv rules; no client-supplied program | `gateway/src/registry.rs:21-55`; EAC:58-63 | O1 provider registry entries |
| Install detection per machine | `connector/src/agents.rs:1-20`; `gateway/src/agents.rs:110-131` | adapter `detect` |
| OSC 7501 status pipeline | EAC:229-250 | adapter status input; `WAITING_APPROVAL` signal |
| Op ids with stored answers, 24 h (`op_log`) | `gateway/src/workspace_ops.rs:105-121` | idempotency keys |
| Connector replay returns the first reply, never runs twice | `connector/src/ops.rs:8-12` | reconciliation query |
| "Sent, no reply: kept as unknown, never sent again" | `gateway/src/agents.rs:353-354` | the `UNKNOWN` state |
| Controller leases with epochs and compare-and-set | `docs/ARCHITECTURE-DECISIONS.md:209-236` | pattern for execution leases (they are input leases, not execution leases, EAC:360) |
| Answer bound to (turn, status_ms), lease epoch, 15 s, once per prompt | `gateway/src/agents.rs:17-28`; `connector/src/answers.rs:16-32,132-137` | scoped approval delivery |
| Desktop Delegate dialog and its read-only switches | `defaults/mods/delegate/plan.js:7-11,59-64` | least-privilege profiles per provider |
| Manual worktree dialog; Hub worktree add route | `defaults/mods/worktree/main.js:217`; `gateway/src/api_v2.rs:116` | per-task worktrees |

## 3. Agent registry and provider adapter contract (O1, E7)

A **provider entry** is declared data: id, display name, launch argv rules, prompt placement,
least-privilege switches, and a **capability declaration per provider version range**. A
capability is listed only with evidence (a recorded run or a published provider document cited in
the entry); otherwise it is `unknown` and the orchestrator treats it as absent. The adapter code
runs on the execution machine next to the provider's login (E7).

Status of each contract item today, from EAC section 5 (lines 322-338). CC Claude Code, CX Codex,
AG Antigravity, OC OpenCode, GM Gemini CLI, CA Craft Anything, LA local AI (Ollama), OT other and
custom CLI agents. K = KNOWN, U = UNKNOWN, NA = NOT AVAILABLE.

| Contract item | CC | CX | AG | OC | GM | CA | LA | OT | Adapter design (no provider API is assumed) |
|---|---|---|---|---|---|---|---|---|---|
| Installation detection | K | K | K | K | K | NA | NA | K | `command -v` in the login shell, as today |
| Version detection | K desktop | K desktop | K desktop | K desktop | U | NA | NA | U | `<cmd> --version` where the entry declares it; else `unknown` |
| Authentication status | U | U | K (`blocked` `auth` report) | U | U | NA | NA | U | only from a status report; never read provider credential files |
| Session creation | K | K | K | K | K argv, never run | NA | NA | K | start in a terminal through the core (`TerminalStart`) |
| Prompt submission | K first message | K | K `-i` | K `--prompt` | K argv, untested | NA | NA | K last argument | first message in argv only; later prompts are a person's typing or an `effectful` step |
| Session attachment | K terminal | K | K | K | K | NA | NA | K | attach by terminal; agent conversation identity U for all |
| Status reporting | K | K partial | K | K | U | NA | NA | U | OSC 7501 only; nothing from screen text |
| Structured events | K one 7501 record | same | same | same | U | NA | NA | same | fields `state, kind, app, msg, title, progress` |
| Tool execution events | NA | NA | NA | NA | NA | NA | NA | NA | none until a provider documents one and a run records it |
| Approval requests | K `blocked` `permission` | U | K `blocked` | U | U | NA | NA | U | becomes an approval record; answering needs a verified adapter (none today, `connector/src/answers.rs:83-85`) |
| Cancellation | K generic | K generic | K generic | K generic | K generic | NA | NA | K generic | `hc interrupt` where the core has it (documented for 0.1.23, NOT CONFIRMED in 0.1.22), else end the terminal |
| Resume and recovery | NA | NA | NA | NA | NA | NA | NA | NA | core OSC 7577 after upgrade; upstream names only `pi` as sending it (EAC:335) |
| Usage data | NA | NA | NA | NA | NA | NA | NA | NA | none; field reserved, filled only from a documented source |
| Rate-limit information | NA | NA | NA | NA | NA | NA | NA | NA | none; same rule |
| Output and artifact collection | K screen and scrollback | same | same | same | same | NA | NA | same | `terminal.read`, Git diff and worktree contents as artifacts |

Craft Anything and local AI are not agent entries today (EAC:211-217); adding one is a registry
change with its own evidence. OD-11 asks for adapters for Claude Code, Codex, Antigravity,
OpenCode, Gemini CLI and Craft Anything **wherever supported**: the Craft Anything adapter is
therefore **conditional**. It is built only if Craft Anything is shown to run as an agent program
the core can start and watch; until then its column stays NA and no capability is invented. A custom CLI agent becomes startable by an administrator adding an
entry; it never runs a client-supplied argv (`docs/ARCHITECTURE-DECISIONS.md:63-68`).

## 4. Task model (O2)

A **task** is one unit of agent or command work on one machine. Fields (logical; schema in
`../database/POSTGRESQL-SCHEMA.md`): id, organization, client, project, workflow run, parent task,
creator (person or service identity), initiating device, provider entry, machine (requested and
assigned, i.e. the execution machine), created, started and ended timestamps, priority,
timeout, retry policy, step class, idempotency key, state, attempt count, current lease, result
summary, artifacts. Every task is correlated with initiating device, execution machine,
timestamps, user and project (OD-11). Each try is a **task attempt** with its own fencing token, start and end
times, and outcome. Task text (the prompt) is stored as activity data under the recording and
redaction rules of [DATA-PLANE.md](DATA-PLANE.md); it is history, never a queue to replay.

```mermaid
stateDiagram-v2
  [*] --> CREATED
  CREATED --> QUEUED: validated and authorized
  CREATED --> CANCELLED
  QUEUED --> WAITING_DEPENDENCY: parents not finished
  WAITING_DEPENDENCY --> QUEUED: parents succeeded
  WAITING_DEPENDENCY --> CANCELLED: a parent failed
  QUEUED --> ASSIGNED: machine chosen and lease granted
  ASSIGNED --> QUEUED: dispatch provably not delivered
  ASSIGNED --> RUNNING: machine confirmed start with the fencing token
  ASSIGNED --> UNKNOWN: dispatch sent, no answer
  RUNNING --> WAITING_APPROVAL: approval requested
  WAITING_APPROVAL --> RUNNING: approved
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

Rules: `UNKNOWN` has no timer that leaves it; only reconciliation or a person's decision does. A
person may move `UNKNOWN` to `FAILED` or `CANCELLED`, never to `RETRY_SCHEDULED` for an
`effectful` step without seeing the reconciliation result. If a stop cannot be confirmed, the task
stays `UNKNOWN`.

## 5. Scheduling (O3): machine selection, resources, concurrency, priorities

A queued task is placed on a machine that passes every filter, then ranked:

1. The creator holds `tasks` and `start` grants on it (checked at dispatch, not only at creation).
2. The machine's policy allows `start` (copy from its last hello; the machine checks again).
3. The provider is detected installed, at a version whose declaration covers the step's needs.
4. Online, healthy, and under its concurrency limits.
5. Labels and tags match the task's requirements (operating system, repository present, client).

Rank: requested machine first, then fewest running tasks, then most recent heartbeat. Concurrency
limits are counted per organization, client, machine, provider and person; the smallest
remaining limit wins. Priority is an integer with ageing so low priority work is not starved.
The queue is a PostgreSQL table; workers claim rows with `SELECT … FOR UPDATE SKIP LOCKED` in a
short transaction that also writes the lease (feature to be verified against the PostgreSQL
version chosen in `../database/POSTGRESQL-SCHEMA.md`).

## 6. Workflows (O4) and delegation

A **workflow template** is a versioned DAG: nodes are task specifications, edges are dependencies
with a condition (`on_success`, `on_failure`, `on_timeout`, `on_cancel`, `on_approval_denied`, `always`; ORCHESTRATOR-DESIGN section 20.1). A **workflow run** instantiates it, pinned to one template version and one commit SHA per repository (section 20.3 there).
Parallel branches run when their parents finish; a join waits for all or any (declared). Limits:
maximum nodes per run and maximum fan-out per node, set by policy, to stop runaway delegation.
Result aggregation collects each node's result summary and artifact references into the run.

**Delegation on a machine** uses upstream herdr-core (EAC section 4, lines 293-311):

| Need | Upstream primitive | Use |
|---|---|---|
| Child agent that ends with its parent | `hc run --parent <t>` (children end with parent since 0.1.13) | child task's terminal is started as a child of the parent task's terminal |
| Child reports back | `hc send <parent>`; refused while the parent is `blocked` unless `--force` | adapter sends a report as an `effectful` step; OpTermix never uses `--force` |
| Parent waits | `hc wait --children all/any` (present by 0.1.18) | executor observes completion; the Hub's state comes from events, not from the wait |
| Role templates | `hc templates`, `hc run <template> <task>` | optional source for workflow node definitions |

An agent may also start helpers itself with `hc` from inside its terminal (EAC:136-137). The Hub
cannot see parent links today: `TerminalFacts` has no parent field
(`protocol/rea-protocol/src/wire_connector.rs:627`). The design adds a parent field to terminal
facts (a new message field with negotiation) and records such helpers as **observed child
tasks** (origin `agent`), bounded by the machine's policy, never by an OpTermix approval they did
not ask for.

## 7. Durable execution: leases, fencing, idempotency, retries, reconciliation (O5)

```mermaid
sequenceDiagram
  participant S as Scheduler
  participant DB as PostgreSQL
  participant M as Machine executor E4
  S->>DB: claim task, write lease with fencing token N and expiry
  S->>M: dispatch step with token N and idempotency key K
  M->>M: refuse if highest token seen for this task is above N
  M-->>S: started under N
  loop every heartbeat
    M-->>DB: heartbeat for lease N extends expiry
  end
  Note over S,M: link lost, lease N expires
  S->>DB: task to UNKNOWN, new token N+1
  S->>M: reconcile query with key K and token N+1
  M-->>S: first answer for K, or never seen, or still running
```

- **Lease:** one row per active attempt: task, attempt, machine, fencing token, expiry, last
  heartbeat. Proposed heartbeat 15 s and expiry 45 s, mirroring the machine link's own numbers
  (`protocol/rea-protocol/src/limits.rs:50-51`); to be measured in M22. Leases are bounded:
  a machine cut off from the Hub stops claiming new steps when its lease expires and fails
  closed (OD-10).
- **Fencing token:** a database sequence value, strictly increasing per task. The Hub writes task
  state only with `WHERE fencing_token = N`. The machine executor keeps the highest token per
  task in its local store and refuses any operation with a lower one.
- **Idempotency key:** per step, in today's op-id format (`op_` + 26 characters or a UUID,
  `gateway/src/workspace_ops.rs:105-106`). The machine keeps keys for at least the longest task
  timeout plus a margin, longer than today's 24 h if a timeout needs it.
- **Retries:** only `read_only` and `idempotent` steps, with exponential backoff and a maximum
  attempt count. An `effectful` step (prompt submission, file write, commit, destructive
  command, approval delivery) is never retried automatically; after a failure a person decides,
  seeing the reconciliation result. Typed input, prompts, approvals, file writes and commits are
  never replayed after a reconnection (master prompt section 11).
- **Reconciliation before any retry:** ask the machine (a) whether key K was seen and its first
  answer (the connector's replay rule, `connector/src/ops.rs:8-12`), (b) whether a terminal
  labelled with the task attempt exists and its status, (c) for Git steps, whether the expected
  commit or branch exists. Upstream itself warns that `hc run` can report an error after the
  program started and says to check `hc ls --all` before running again (M11 scratchpad
  `upstream-raw/core/CHANGELOG-v0.1.23.md:27`). If the machine is unreachable, the task stays
  `UNKNOWN`.
- **Checkpoints:** a step may record a checkpoint (artifact reference, commit id). Recovery starts
  from the last checkpoint only for idempotent continuations.
- **Revoked creator:** queued tasks of a revoked identity move to `CANCELLED` with reason
  `authority_revoked`; running ones are stopped (interrupt, then end) and approvals addressed to
  that identity are voided. An organization policy may instead hand them to an Admin.

## 8. Scoped approvals (O6)

| Field | Meaning |
|---|---|
| organization, client | tenant scope |
| addressees | users (or a role within the client) who may decide |
| agent session, task, attempt, fencing token | what asked |
| machine | where it would act |
| action | a typed action (`provider.permission`, `git.push`, `production.change`, …) and a digest of its parameters; the record's `binding_hash` also covers repository, branch, commit SHA, workflow version and authorized actor (ORCHESTRATOR-DESIGN section 20.12) |
| binding | for provider prompts: the (turn, status_ms) of the status report, as today |
| expires_at | default short (policy); expiry moves the task to `TIMED_OUT` |
| decision | approve or deny, decided by, from which device, assurance level, time |

One decision per record. No "always" (`gateway/src/agents.rs:17-28`). A policy may require
step-up, a passkey, or a second approver for sensitive production changes. A glance device (watch)
may decide only records whose policy marks them `glance_ok`. Delivery of an approval to a provider
needs a verified adapter for that provider and version; where none exists the record says so and
the person answers in the terminal under the control lease, as today (EAC:111-125). An approval is
never inferred from screen text.

## 9. Worktree isolation

Every agent task that touches a repository (not only two coding tasks sharing one; ORCHESTRATOR-DESIGN section 20.4, which also adds disposable and read-only modes) gets, at the run's pinned commit SHA, its own Git
worktree and branch (`optermix/task-<short id>`), created by an `idempotent` step through the
existing worktree add operation (`gateway/src/api_v2.rs:116`) and the machine's `git_write`
policy. The task's terminal starts in that worktree. Merging back is a separate `effectful` step
that needs an approval. Worktrees are removed only after the run's result is accepted.

## 10. Functions behind the orchestration screens (screens in stage E)

| Screen | Functions it needs |
|---|---|
| Workflow Builder | list, create, version and validate templates (DAG check, limit check, provider capability check); dry-run placement; start a run |
| Agent Dashboard | providers per machine with detected version and declared capabilities; running tasks with state, lease age, machine; concurrency use |
| Task Timeline | per task and run: state changes, attempts, fencing tokens, reconciliations, approvals, artifacts, linked activity events |
| Approval Inbox | pending approvals addressed to me, with context, expiry and binding; decide with the required assurance; history |

OD-11 requires complete wireframes for every orchestrator function. Where each one sits:

| OD-11 function | Screen | Backed by |
|---|---|---|
| Workflow builder, DAG view, dependencies, parallel and sequential execution | Workflow Builder | O4 templates and runs (section 6) |
| Provider registry | Agent Dashboard (provider tab) | O1 (section 3) |
| Machine selection | Workflow Builder, task form | O3 placement with grants checked at dispatch (section 5) |
| Parent-child delegation, agent-to-agent communication | Task Timeline (tree view) | parent and child tasks; `hc send`, `hc wait --children` (section 6) |
| Task queue | Agent Dashboard (queue tab) | O2 queue |
| Approval inbox | Approval Inbox | O6 (section 8) |
| Execution timeline, failure and retry management | Task Timeline | O5 attempts, reconciliation, person decisions (section 7) |
| Prompt history | Task Timeline, activity search | task text as activity under OD-1 (on after the workspace setup authorization) |
| Token usage and rate limits | Agent Dashboard | only where a provider documents a source; NA for every provider today (section 3); reset counters unsupported for every provider today (ORCHESTRATOR-DESIGN section 20.11) |
| Artifacts | Task Timeline | output and artifact collection (section 3) |
| Workflow history | Workflow Builder (runs tab) | O4 run records; history, never a queue; replay is view-only and "run again" is a new run with new approvals (ORCHESTRATOR-DESIGN section 20.13) |
| Session continuity | Agent Dashboard, Task Timeline | the task's terminal on its core; resume only as section 3 allows |

## 11. Left open

- Which providers get a verified approval adapter first (needs recorded runs per version).
- Default timeouts, backoff and limits (M22 measurements).
- Whether observed child tasks may later be adopted into a workflow run.
- The OSC 7577 resume interaction with tasks after the core upgrade ([EXECUTION-PLANE.md](EXECUTION-PLANE.md) section 3).

## 12. Acceptance criteria (M21 adapters; M22 tasks, DAG, leases; M23 approvals, templates)

1. Every state transition in section 4 has a test; a test proves no timer leaves `UNKNOWN`.
2. Fault test: the machine link is cut after dispatch; the task reaches `UNKNOWN`, reconciliation
   finds the first answer, and the step runs exactly once on the machine.
3. Fencing test: a stale executor with token N is refused after token N+1 exists.
4. An `effectful` step that fails is never re-dispatched without a recorded person decision.
5. An approval used after expiry, by a non-addressee, or for a changed binding is refused and audited.
6. Two coding tasks on one repository run in two worktrees; neither sees the other's changes.
7. Every provider capability shown on the Agent Dashboard links to its evidence.

## 13. Security considerations

- Placement must check the creator's grants at dispatch time; a task must not outlive its
  creator's authority.
- Prompts may hold secrets: stored only through the redaction path, never in logs.
- Fan-out and recursion limits stop delegation loops; observed child tasks are counted.
- Provider logins stay on the execution machine; the Hub never asks for them.
- Least privilege: the Delegate dialog's read-only switches become per-provider profiles; any
  limit the provider cannot enforce is stated as "text only" (`defaults/mods/delegate/plan.js:7-11`).
