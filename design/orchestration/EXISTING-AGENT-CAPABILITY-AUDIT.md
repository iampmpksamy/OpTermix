# Existing AI-agent capability audit (OpTermix 0.12.0)

Milestone 11, stage C, 2026-12-10. Repository at release v0.12.0 (commit `01311af7`), branch
`milestone/m11-architecture`. Written by reading code, documents, recorded test results and saved
copies of the upstream herdr-core documents. **No test, build, agent or container was run for
this file.** Every test outcome below is a recorded one, with its date and its source.

**Short answer.** OpTermix today starts coding agents in terminals, shows what those agents report
about themselves, and keeps the terminals alive across devices. That is capabilities (1) to (3),
and it is not orchestration. There is no task record, no queue, no workflow, no scheduler and no
provider adapter for any real agent. The only agent-to-agent feature is a desktop dialog that a
person fills in, which calls the upstream core's parent/child feature. Approve/Deny from the apps
works only for a test-only fake agent; real agents are answered by typing in their terminal.

## Short forms used here

| Short | Path or source |
|---|---|
| GW, CN, PR | `gateway/src`, `connector/src`, `protocol/rea-protocol/src` |
| WEB, KT | `web/src/app`, `android/app/src/main/kotlin/com/optermix/app` |
| AI | `docs/AGENT-INTEGRATION.md` |
| ADR, SFP, SC, ECA | `docs/ARCHITECTURE-DECISIONS.md`, `docs/SYNC-FEATURE-PARITY.md`, `docs/SESSION-CONTINUITY.md`, `docs/ECOSYSTEM-ARCHITECTURE.md` |
| AOB | `docs/ADVANCED-ORCHESTRATION-BACKLOG.md` |
| M04T, M07T, M08T, M08P, M08R, M10, AND | `docs/MILESTONE-04-TEST-REPORT.md`, `-07-TEST-REPORT.md`, `-08-TEST-REPORT.md`, `-08-PLAN.md`, `-08-RELEASE.md`, `-10-PLAN.md`, `docs/ANDROID-APP.md` |
| DLG | `defaults/mods/delegate/` (desktop Delegate dialog) |
| FEM | `design/audit/FEATURE-EVIDENCE-MATRIX.md` (stage A) |
| UC-CMD, UC-SKILL, UC-README, UC-SCHEMA, UC-CL | herdr-core **v0.1.23** `docs/commands.md`, `hc --skill` manual, `README.md`, `schema/README.md`, `CHANGELOG.md`; copies saved in the M11 scratchpad folder `upstream-raw/core/` on 2026-12-10 |
| TUI-INT | herdr.dev page `/tui/docs/integrations/` (the older Herdr TUI, not herdr-core), fetched 2026-12-10 |

**Version caveat.** OpTermix pins herdr-core **0.1.22** (`.github/workflows/ci.yml:107`, `:402`).
The upstream documents read here are for 0.1.23. Where a feature arrived in 0.1.23, that is said.

**Recorded results** reused from FEM (lines 44-58): R-CI = CI on the 0.12.0 tree, 13/13 jobs green,
2026-12-10 (M10:886); R-AND = Android device tests, 2026-12-10 (M10:825-829); R-M07 =
`agents-e2e.mjs` 9/9, 2026-11-24, local only, never in CI (M07T:27); R-MOD = desktop mod tests,
not in CI (FEM:57). M04 real-agent run = 2026-11-24, Windows (M04T:1-29).

---

## 1. The eight capabilities

Strict reading: (1) to (3) are a terminal manager with status lights. They are counted, and they
are not evidence of orchestration.

| # | Capability | Status | Apps |
|---|---|---|---|
| 1 | Agent terminal launching | IMPLEMENTED AND VERIFIED | Web, desktop, Hub. Not Android |
| 2 | Agent status monitoring | IMPLEMENTED AND VERIFIED (only for agents that report) | Web, desktop, Android |
| 3 | Agent session management | PARTIALLY IMPLEMENTED | Web, desktop, Android (attach only) |
| 4 | Human-in-the-loop approval | PARTIALLY IMPLEMENTED | Notice: all three. In-app answer: test-only |
| 5 | Agent-to-agent delegation | PARTIALLY IMPLEMENTED | Desktop only |
| 6 | Centralized workflow orchestration | NOT IMPLEMENTED | none |
| 7 | Distributed execution | PARTIALLY IMPLEMENTED (manual start on a chosen machine only) | Web, desktop |
| 8 | Persistent task scheduling | NOT IMPLEMENTED | none |

### 1.1 Agent terminal launching — IMPLEMENTED AND VERIFIED

- **What exists.** A client names an agent id from `defaults/programs.json`; the Hub or connector
  builds the argv; no client-supplied program runs (GW/registry.rs:1-3, ADR:63-68). The first
  message goes where each agent reads it: last argument, OpenCode `--prompt`, Antigravity `-i`
  (GW/registry.rs:47-55; `src/programs.rs:220`; AI:76-88). Agents start inside the machine's login
  shell (GW/registry.rs:58-60). A one-word task and a task that starts with `-` are refused and the
  refusal is audited without the task text (GW/workspace_ops.rs:443-447, :582-591).
- **Web.** Launcher "Start an agent" with an optional first message (WEB/ui/launcher.ts:61-115);
  blocked when a desktop's `start` switch is off (WEB/ui/launcher.ts:28-31). Route
  `POST /api/v2/machines/{id}/terminals` (GW/api_v2.rs:89; GW/workspace_ops.rs:421).
- **Desktop.** "+" menu (README.md:54) and Delegate dialog (DLG/main.js:73-80).
- **Android.** Not available: "Agents are not started from the app" (AND:113).
- **Tests.** `GW/workspace_ops.rs:894` (Hub-core agent start rules), R-CI 2026-12-10.
  `gateway/tests/agents-e2e.mjs` 9/9 with real Claude Code and Antigravity, R-M07 2026-11-24.
  M04 real launch of Claude Code, Codex, OpenCode, Antigravity: PASS after two fixes (M04T:21-35),
  2026-11-24.
- **Missing.** Start from Android. A launch is not a task: nothing records who asked for what, or
  the result (SFP:260). An agent that is not installed is not refused before start on a Hub-owned
  machine (M08R:524).

### 1.2 Agent status monitoring — IMPLEMENTED AND VERIFIED (for reporting agents)

- **What exists.** Status comes only from the agent's own OSC 7501 report, kept by the core
  (AI:7-11; ECA:146-147). States `working`, `blocked`, `error`, `done`, `idle`, plus "No status"
  for a known agent that never reported (AI:13-30). The Hub lists running agents per machine
  (`GET /api/v2/agents`, GW/agents.rs:101-133; known agent by program name, GW/agents.rs:81-85).
- **Web.** Agents page and Home banner (WEB/pages/agents.ts:77, :160-172; `web/src/app/pages/home.html:16`).
- **Desktop.** Agents panel with sub-agents under their parent (`defaults/mods/agents/main.js:1`,
  `:176-178`); status publish with "unreported" (`src/window.rs:2235`); sound and toast
  (`src/window.rs:2755`, `:2780`). Alerts only for terminals with a pane in this window's spaces (SFP:233).
- **Android.** Agents tab, banner and notifications (KT/ui/Home.kt:150-163, :228-238;
  KT/notify/NeedsYouService.kt:90).
- **Tests.** `web/e2e/m08-inbox.spec.ts` (fake agent script that sends OSC 7501), R-CI
  2026-12-10. `GW/agents.rs:638` `agents_and_inbox_read_routes`, R-CI. Android
  `PairingFlowTest.kt:450` (fake agent), R-AND 2026-12-10. Real agents: M04T:21-29 (2026-11-24),
  M07T:27 (2026-11-24), AI:44-50 (checked 2026-12-09 against core 0.1.22).
- **Missing.** Agents that do not report have no status at all (Codex at its trust screen,
  AI:50). No history of status changes is kept anywhere (inbox is memory only, GW/agents.rs:9-12).
  No structured events beyond the single status record.

### 1.3 Agent session management — PARTIALLY IMPLEMENTED

- **What exists.** A terminal lives in its owning core and survives client loss; any authorized
  device can attach and, holding the lease, type (SC:11-13). Hub-started terminals are `keep`
  (GW/workspace_ops.rs:496). Controller leases with epochs in `rea.control` (ADR:209-236). Mark
  seen and pin through core labels `herdr.seen`, `herdr.pinned` (GW/agents.rs:13-18).
- **Tests.** `lifetime-e2e.mjs` 10/10: Hub restart keeps the program, core restart ends it and
  nothing is re-run (M07T:28), R-M07 2026-11-24. Sync and lease suites R-CI 2026-12-10 (FEM row
  "Real-time events").
- **Missing.** No agent session identity: OpTermix knows terminals, not agent conversations. No
  agent resume after a reboot or core stop: upstream added OSC 7577 resume in **0.1.23**
  (UC-CL:6), OpTermix pins 0.1.22, and no OpTermix code reads 7577 (repository search,
  2026-12-10). No persisted record of what an agent was asked or produced.

### 1.4 Human-in-the-loop approval — PARTIALLY IMPLEMENTED

| Part | Status | Evidence |
|---|---|---|
| "Needs you" notice on every client | IMPLEMENTED AND VERIFIED | section 3; tests above |
| Answer by typing in the agent's terminal after Take control | IMPLEMENTED AND VERIFIED | `web/e2e/m08-inbox.spec.ts:1-5`; M08R:523 |
| Approve/Deny route and buttons | DISABLED BY CONFIGURATION (build flag `test-adapters`; desktop switch `agent_answer` off) | CN/answers.rs:80-85; `connector/Cargo.toml:25`; M08R:402 |
| Verified adapter for any real provider | NOT IMPLEMENTED | CN/answers.rs:83-85; ADR:256 |
| Answer from Android | NOT IMPLEMENTED (route refused for phones) | GW/mobile.rs:69-72; AND:111 |
| Approvals scoped to user, agent, task, machine, action, expiry | NOT IMPLEMENTED | no task or approval record exists |

Tests for the answer route: `GW/agents.rs:439`, `:478`, `:555` (R-CI, unit); gate 19 PASS with
`s11-e2e` 15/0 and Playwright `m08-answer` on a `test-adapters` connector, recorded 2026-11-28
(M08P:132). CI never runs the answer paths: connector tests run with default features and
`m08-answer` skips without `REA_ANSWER_CMD` (M08R:535; `web/e2e/m08-answer.spec.ts:15`).

### 1.5 Agent-to-agent delegation — PARTIALLY IMPLEMENTED

- **What exists.** Desktop only. The Delegate dialog builds
  `hc run --bg --json --name … --cwd … --parent <parent> [--on <machine>] -- <agent argv> <task>`
  (DLG/plan.js:59-64). The helper is the parent's sub-agent in the core, ends with its parent,
  and is asked to report with `hc send <parent>` (AI:90-121). Permission switches are applied only
  for Claude Code (`--permission-mode plan`), Codex (`--sandbox …`) and Antigravity
  (`--mode plan`); every other limit is only written into the task text (DLG/plan.js:7-11, :41-49).
  Nothing runs until the person presses Delegate (DLG/main.js:1-4). The agent itself can also
  start helpers with upstream `hc` from inside its terminal (UC-SKILL:17-60); OpTermix adds
  nothing to that path.
- **Tests.** `scripts/delegate-plan.test.mjs` 9/9, 2026-11-24 (M04T:13), not in CI. Real round
  trip: helper `t12` with `parent: t3`, read-only held, report received: PASS, 2026-11-24
  (M04T:43-56). The dialog itself was not pressed through with real input (M04T:55-56).
- **Missing.** Web, Hub and Android have no delegation (no `parent` in GW, CN, PR, WEB or KT:
  repository search 2026-12-10). The Hub cannot even see parent links: `TerminalFacts` has no
  parent field (PR/wire_connector.rs:627), and the connector's `terminal.run` key allow-list is
  `argv, cwd, name, keep, size, labels` (CN/core_link.rs:60). Remote delegation (`--on`) is
  untested: open issue #24 "[TEST-02] Test remote delegation and remote agent detection (--on)"
  (read 2026-12-10; also M04T:74-75). Approving a Claude helper's plan ends read-only (AI:112-115).

### 1.6 Centralized workflow orchestration — NOT IMPLEMENTED

No workflow document, store, DAG executor, router or prompt store exists (AOB:18-32, audit of
2026-11-24; confirmed by a repository search for workflow, schedule, queue and DAG code on
2026-12-10, which found none outside unrelated UI timers). AOB itself states: "A Delegate dialog
is not a workflow engine" (AOB:5-6).

### 1.7 Distributed execution — PARTIALLY IMPLEMENTED (manual only)

- **What exists.** A person can start an agent on any reachable machine: the Hub's own core, its
  SSH machines through the core's `on` (`GW/api.rs:483`), or a paired desktop through its
  connector (GW/workspace_ops.rs:452-460). The connector never passes `on` and never relays into
  the desktop's own SSH machines (ADR:274). Detection asks each machine which agents are
  installed (GW/agents.rs:110-131).
- **Tests.** `GW/workspace_ops.rs:894`, R-CI; connector harness, R-CI 2026-12-10 (FEM row
  "Desktop device credential").
- **Missing.** No machine selection, placement, resource view, concurrency limit or dispatch.
  Every start is one person choosing one machine.

### 1.8 Persistent task scheduling — NOT IMPLEMENTED

No task record, timer, queue or retry exists in GW, CN, PR, WEB, KT, `src/` or `defaults/mods`
(repository search 2026-12-10). The Hub never queues input or answers by design (SFP:259-261;
GW/agents.rs:24-28).

## 2. Per agent program

Rules that hold for **every** agent below, so they are not repeated per row:

- **Answer adapter:** none verified for any real program. Release builds ship an empty registry
  (CN/answers.rs:83-85); the only adapter is the fake agent `rea-fake-agent` under the
  `test-adapters` feature (CN/answers.rs:49-50, :80-81).
- **Prompts:** the first message is passed once, inside the launch argv, and is not stored for a
  re-run (SFP:260; GW/registry.rs:47-55). The connector audit never writes task text
  (CN/audit.rs:4-6); a refused start is audited without it (GW/workspace_ops.rs:595-596). Later
  prompts exist only as keystrokes a person types while holding the lease; they are never queued
  or replayed (SFP:259). OpTermix keeps no prompt history.
- **Outputs:** stay in the core's terminal screen and scrollback, read by attaching (or the
  connector's `terminal.read`, CN/core_link.rs:35). OpTermix saves no transcript, file list,
  diff or artifact per agent run.
- **Status:** whatever the program reports over OSC 7501; nothing from screen text (AI:9-11).

"Startable" = the entry has a `run` command, so menus, the web launcher and the Hub registry offer
it (GW/registry.rs:21-41; AI:22-23). Observation dates: M04 = 2026-11-24 on Windows (M04T:21-27);
M07 = 2026-11-24 on the Linux Hub (M07T:27); AI = 2026-12-09, core 0.1.22, first screen only, no
model call (AI:44-50).

| Agent (`defaults/programs.json` line) | Start command | Startable | Status reports observed | Delegate limit enforced by the agent |
|---|---|---|---|---|
| Claude Code (`:5`) | `claude` (+ task last) | yes | M04 2.1.330: idle, working, done. M07 2.1.331: none, working, done. AI: `blocked`, kind `permission`, msg "trust this folder" | `--permission-mode plan` (DLG/plan.js:8) |
| Codex (`:6`) | `codex --no-daemon` | yes | M04 0.169.0: idle, working, done, idle; nothing while stopped at a Windows Terminal hooks dialog. AI: **no report** at its trust screen | `--sandbox read-only` / `workspace-write` (DLG/plan.js:9) |
| Pi (`:7`) | `pi` | yes | none recorded; "not installed" in M07 | task text only |
| PiG (`:8`) | `pig` | yes | none recorded | task text only |
| OpenCode (`:9`) | `opencode --prompt <task>` | yes | M04 2.3.2: idle, working, idle (after the `--prompt` fix); "not installed" in M07 | task text only |
| Cursor (`:10`) | `agent` | yes | none recorded | task text only |
| Copilot (`:11`) | `copilot` | yes | NOT RUN: only the VS Code shim existed (M04T:27) | task text only |
| Amp (`:12`), Grok (`:13`), DeepSeek Harness (`:14`), goose (`:15`) | `amp`, `grok`, `dsh-tui`, `goose` | yes | none recorded | task text only |
| Antigravity (`:16`) | `agy -i <task>` | yes | M04 1.5.16: `blocked` "Sign in required", `blocked` "Trust this folder?", working, done. M07 1.5.8: blocked. AI: `blocked`, kind `auth`, msg "Sign in required" | `--mode plan` (DLG/plan.js:10) |
| Kimi (`:17`), Kiro (`:18`) | `kimi`, `kiro-cli` | yes | none: "not installed here" (M04T:75) | task text only |
| Hermes (`:19`), Qoder (`:21`), Crush (`:23`), oh-my-pi (`:28`) | `hermes`, `qodercli`, `crush`, `omp` | yes | none recorded | task text only |
| Gemini CLI (`:26`) | `gemini` | yes | NOT CONFIRMED: never installed on a test machine (M04T:75; M07T:27) | task text only |
| Mastra Code (`:20`), Muse (`:22`), Command Code (`:24`), Prime (`:25`), Ollama (`:27`), generic Agent (`:29`) | none | **no**: icon only when the running process matches | a report would still be shown (any program that reports an `app` is a known agent, AI:22-23) | not offered |

Agents the brief or docs name that are **not** in the registry:

| Name | Finding |
|---|---|
| Craft Anything | Not an agent entry. The repository mentions it only as an analysis tool used on the project (`docs/CHATGPT-CONTEXT-ANALYSIS.md:69`). NOT AVAILABLE as an agent |
| Local AI integrations | Only `ollama` exists, with no `run` (`defaults/programs.json:27`). NOT AVAILABLE as an agent |
| Custom CLI agents | Any program that sends OSC 7501 gets a status and a Needs-you item (AI:22-23; UC-README:153-154). It cannot be started from a menu unless it is added to `programs.json` (ADR:63-68) |

How real agents come to send OSC 7501 is **NOT CONFIRMED**. The repository has no hook installer.
herdr-core says it "does not guess from screen text or recognize agent brands" (UC-README:153-154).
The older Herdr TUI installs per-agent hooks and states that Claude Code and Codex state there
"comes from Herdr's screen manifest detection", and that the Antigravity hook reports the session
but "not agent state" (TUI-INT, Claude Code, Codex and Antigravity CLI sections). Whether the
reports observed in M04, M07 and AI came from the agents themselves or from hooks installed on
the test machines is not recorded.

---

## 3. "Needs you" end to end

### 3.1 The path, hop by hop

| # | Hop | Evidence |
|---|---|---|
| 1 | The agent prints OSC 7501 (`state`, `kind`, `app`, `msg` as base64). A plain-text `msg` is dropped; a control character drops the whole report | AI:32-43; `web/e2e/m08-inbox.spec.ts:10-21` |
| 2 | The owning core stores the status with `turn` and `status_ms`; it never infers one | AI:9-11; UC-SCHEMA:137, :221-226 |
| 3a | **Desktop machine:** the connector holds one `events.subscribe` on its local core | CN/core_link.rs:119-120, :355-357 |
| 3b | The connector drops events of other machines, sanitizes the status (`msg` through `sanitize::msg`) and sends status events at once, never coalesced | PR/wire_connector.rs:653-662, :1076-1079; CN/events.rs:1-12 |
| 3c | The Hub replaces that core's terminal facts and publishes each changed terminal | GW/link.rs:1930-1936 |
| 3d | **Hub-owned machine:** the Hub's own watcher subscribes to its core and its SSH machines; status events are stamped from `terminal.get` | GW/corewatch.rs:4-10, :731; :805-811 |
| 4 | `publish_terminal` builds the inbox item and upserts it on the bus topic `inbox` | GW/corewatch.rs:549-566 |
| 5 | `inbox_kind`: `blocked` → permission, auth or question; `error`; `done` with `herdr.seen` < turn. Only live terminals | PR/wire_sync.rs:321-339 |
| 6 | `inbox_item`: actions `open` always; `mark_seen` only for `done`; `approve`/`deny` only with a verified adapter; `msg` sanitized again | PR/wire_sync.rs:341-372 |
| 7 | Adapter test: connector core, answers allowed, adapter matches app and kind | GW/corewatch.rs:72-78; PR/wire_connector.rs:394-403 |
| 8 | Web: sync signal `inbox`, Home banner, Agents cards and buttons | WEB/core/sync.ts:41, :232; `web/src/app/pages/home.html:16`; WEB/pages/agents.ts:160-172; WEB/core/terms.ts:258-277 |
| 9 | Android: sync model with topic `inbox`, banner, card with the agent's words | KT/core/Sync.kt:154, :183, :197; KT/ui/Home.kt:150-163, :204-221 |
| 10 | Android notifications: a foreground service subscribed to `inbox` only; locked screen shows "An agent needs you"; no buttons | KT/notify/NeedsYouService.kt:34, :90, :110-114; KT/notify/Notifier.kt:86; AND:83-85 |
| 11 | Desktop: its own core subscription, not the Hub; sound and toast "… needs you" for terminals of this window | ECA:150-153; `src/window.rs:2755`, `:2780`; SFP:233 |
| 12 | Mark seen: `POST /api/v2/inbox/{id}/seen` raises `herdr.seen` to the turn through the owning endpoint | GW/agents.rs:230-248, :151-190 |
| 13 | Answer (where listed): terminal view bar → `POST /api/v2/inbox/{id}/answer` → connector `agent.answer` → key bytes on the holder's own stream | WEB/ui/terminal-view.ts:88, :304-314; `web/src/app/core/hub.ts:129`; GW/agents.rs:267-364; CN/answers.rs:16-32 |

### 3.2 The 200-character limit and where the item is kept

- `msg` is cut and cleaned by `sanitize::msg` = `display(s, STATUS_MSG_MAX_CHARS)`
  (PR/sanitize.rs:52-55), with `STATUS_MSG_MAX_CHARS = 200` (PR/limits.rs:27-28). It is applied
  at the connector (PR/wire_connector.rs:659) and again when the item is built
  (PR/wire_sync.rs:366). The core itself accepted base64 text up to 900 characters in the test
  (AI:40); OpTermix shows at most 200. Android shows up to 4 lines of it (KT/ui/Home.kt:215).
- **Where kept:** nowhere durable. Items are "rebuilt in memory from terminal facts (never
  stored)" (GW/agents.rs:9-12; GW/corewatch.rs:219-232) and travel in the bus ring of 4096 events
  or 8 MiB (PR/limits.rs:193-194). After a Hub restart, items of live terminals come back from the
  cores; nothing about ended terminals survives. The only durable parts are the core label
  `herdr.seen` and, per desktop, `connector/answered.json` (one answer per prompt,
  CN/answers.rs:132-137).

### 3.3 Designed buttons versus what is built

| Where | Designed (UI/UX v1 canvas) | Built in 0.12.0 |
|---|---|---|
| Phone Agents | Approve, Deny (`design/uiux-v1/project/Mobile-Agents.dc.html:35-36`) | Open terminal; Mark seen only for a finished turn; no answer route for phones (KT/ui/Home.kt:219-221; GW/mobile.rs:69-72) |
| Tablet | Approve, Deny (`design/uiux-v1/project/Tablet.dc.html:54-55`) | Same as phone |
| Web workspace | Prompt buttons "Yes, run it", "Always for cargo test", "No, tell Claude" (`design/uiux-v1/project/Web-Workspace.dc.html:204-206`) | Open terminal; "Take control & answer" then Approve/Deny in the terminal view **only** when the item lists them (WEB/core/terms.ts:258-277). No "Always" anywhere: `action` is approve or deny only (GW/agents.rs:277-281) |
| Desktop | Agents panel | No Approve/Deny UI; the person answers in the terminal (SFP:154) |

For every real agent the item lists `open` (and `mark_seen` when done) only, so the buttons are
"Open terminal" and, for a finished turn, "Mark seen" (M08R:523). The canvas guide records that the
apps leave out "Approve / Deny on the phone" (`design/uiux-v1/GUIDE.md:3-6`), and ADR-18 records
that the FigCraft Approve and Always buttons "are not built as drawn for real providers" (ADR:263).

**Document versus code.** ADR:254 and ECA:169 say every item offers "Mark seen" always. The code
offers it only for a `done` turn, because Mark seen cannot clear a blocked prompt
(PR/wire_sync.rs:341-345, :351-353; test `:1088-1091`). The code is the newer decision (M08 S11).

---

## 4. Upstream herdr-core capabilities and what OpTermix exposes

Upstream source: herdr-core 0.1.23 documents (see the version caveat at the top). "Since" gives the
changelog entry when one names the feature; otherwise its presence in the pinned 0.1.22 is NOT
CONFIRMED, except where OpTermix itself used it with an older core (M04, 2026-11-24).
Columns W / D / A = reachable from web / desktop / Android.

| Capability | Supported upstream (evidence) | Exposed by OpTermix | W | D | A | Missing in OpTermix | Unsupported |
|---|---|---|---|---|---|---|---|
| Run a program or agent in a terminal that stays alive | yes: `hc run`, `--keep`, `--bg` (UC-CMD:484-509) | yes: `terminal.run` from Hub and connector (GW/api.rs:491; CN/core_link.rs:45) | yes | yes | no | start from Android | — |
| OSC 7501 status: `idle/working/done/blocked/error`, `kind`, `msg` | yes (UC-README:153-154; UC-SKILL:244-253) | yes: status facts and inbox (section 3) | yes | yes | yes | per-key status `records` are not carried (UC-SCHEMA:137 vs `TerminalFacts`, PR/wire_connector.rs:627) | — |
| Parent/child terminals, notes to the parent, children end with parent | yes: `--parent`, `--no-parent`, `--no-notify`, `--outlive-parent` (UC-CMD:500-503); children end with their parent by default since 0.1.13 (UC-CL:155) | desktop Delegate only (DLG/plan.js:61-64) | no | yes | no | Hub, web and Android cannot start or see children (section 1.5) | — |
| Agent-to-agent messages `hc send` with `<hc from=…>` tags; refused while `blocked` unless `--force`; `--if idle` | yes (UC-CMD:523-541; UC-SKILL:125-140, :251-253) | only as text the desktop asks the helper to run (DLG/plan.js:48); Hub and connector never call it (CN/core_link.rs:24-38) | no | indirect | no | a send/steer operation with audit | — |
| Wait for children `hc wait --children all/any` | yes (UC-CMD:641-671; present by 0.1.18, UC-CL:94) | no | no | no | no | everything | — |
| Templates (role files with `command` and instructions) | yes: `hc templates`, `hc run <template> <task>` (UC-CMD:614-624; UC-SKILL:19-25) | no; the Delegate dialog writes nothing there (AI:117-119) | no | no | no | template catalogue | — |
| First-message delivery check `first_message.sent` | yes (UC-SKILL:52-57; retry since 0.1.18, UC-CL:98) | desktop Delegate reads it (DLG/main.js:78). Hub and connector put the task in argv instead (GW/registry.rs:48-55) | no | yes | no | delivery state for web starts | — |
| Run on another machine `--on`, `hc exec --on`, `hc file --on` | yes (UC-CMD:121-212, :498; UC-README:139-149) | Hub core uses `on` for its SSH machines (GW/api.rs:483; GW/agents.rs:121). Connector never passes `on` (ADR:274). Delegate passes `--on`, untested (issue #24) | yes | partly | no | remote delegation | — |
| Short-lived sandbox machine `machine add --temp` | yes in 0.1.23 docs (UC-CMD:357) | no | no | no | no | sandboxed task machines | — |
| Interrupt `hc interrupt` (stop key, report effect) | yes in 0.1.23 docs (UC-CMD:229-243) | no; only end a terminal (`terminal.kill`, PR/hc.rs:503) or type Ctrl+C under lease | no | no | no | cancel as an operation | — |
| Resume a lost program (OSC 7577) | yes **since 0.1.23** (UC-CL:6; UC-SKILL:285-306) | no: pinned 0.1.22; `keep` flag set (GW/workspace_ops.rs:496) | no | no | no | core upgrade (M12) and resume display | — |
| Event stream filters `--children-of`, `--label`, `--doc` | yes (UC-CMD:105-119; `--doc` since 0.1.22, UC-CL:21-24) | one unfiltered subscription (GW/corewatch.rs:4; CN/core_link.rs:119) | — | — | — | not needed today | — |
| Machine-readable API `hc schema` (OpenRPC) | yes (UC-CMD:511-521; UC-SCHEMA:4-12, "preview") | fixed method allow-list (CN/core_link.rs:24-38) | — | — | — | version negotiation (FEM row "Capability and protocol announcement") | — |
| Agent manual `hc --skill` | yes (UC-README:115; UC-SKILL) | no | no | no | no | — | — |
| Answering a provider's prompt | not offered: core refuses to `send` into a blocked terminal without `--force` (UC-CMD:535; UC-SKILL:251-253) | only via OpTermix's own verified-adapter route (empty) | — | — | — | adapters | — |
| Usage, cost, quotas, rate limits | no mention in the saved core documents (searched 2026-12-10) | no | no | no | no | everything | NOT CONFIRMED upstream; treat as unsupported |
| Task queue, workflow, scheduler, retries | none found in the saved core documents | no | no | no | no | everything | treat as unsupported by core |

---

## 5. Provider adapter contract (master prompt section 19) against each agent

KNOWN = the repository or a recorded run shows how OpTermix gets it today. UNKNOWN = no evidence
either way. NOT AVAILABLE = OpTermix has no path for it, or the program is not in the registry.
Columns: CC Claude Code, CX Codex, AG Antigravity, OC OpenCode, GM Gemini CLI, CA Craft Anything,
LA local AI (Ollama), OT other registry agents and custom programs.

| Contract item | CC | CX | AG | OC | GM | CA | LA | OT | Evidence |
|---|---|---|---|---|---|---|---|---|---|
| Installation detection | KNOWN | KNOWN | KNOWN | KNOWN | KNOWN | NOT AVAILABLE | NOT AVAILABLE | KNOWN (registry only) | `command -v` in the login shell: CN/agents.rs:1-20; GW/agents.rs:118-128. LA has no `run` (programs.json:27) |
| Version detection | KNOWN (desktop) | KNOWN (desktop) | KNOWN (desktop) | KNOWN (desktop) | UNKNOWN | NOT AVAILABLE | NOT AVAILABLE | UNKNOWN | desktop runs `<cmd> --version` (`defaults/frame/settings/main.js:1095-1103`); Hub and connector check presence only; the core reports no program version (CN/answers.rs:6-7); versions seen M04T:23-26 |
| Authentication status | UNKNOWN | UNKNOWN | KNOWN (only its `blocked` `auth` report) | UNKNOWN | UNKNOWN | NOT AVAILABLE | NOT AVAILABLE | UNKNOWN | AI:49; no auth query exists in OpTermix |
| Session creation | KNOWN | KNOWN | KNOWN | KNOWN | KNOWN (argv only, never run) | NOT AVAILABLE | NOT AVAILABLE | KNOWN (registry only) | GW/registry.rs:21-55; programs.json:5-26 |
| Prompt submission | KNOWN (first message at launch) | KNOWN (same) | KNOWN (`-i`) | KNOWN (`--prompt`) | KNOWN (argv, untested) | NOT AVAILABLE | NOT AVAILABLE | KNOWN (last argument) | AI:76-88. Later prompts: person types only; no send op (CN/core_link.rs:24-38) |
| Session attachment | KNOWN (terminal attach) | KNOWN | KNOWN | KNOWN | KNOWN | NOT AVAILABLE | NOT AVAILABLE | KNOWN | SC:11-13; agent conversation identity UNKNOWN for all |
| Status reporting | KNOWN | KNOWN (partial: none at trust screen) | KNOWN | KNOWN | UNKNOWN | NOT AVAILABLE | NOT AVAILABLE | UNKNOWN | section 2 table |
| Supported structured events | KNOWN: one 7501 record only | same | same | same | UNKNOWN | NOT AVAILABLE | NOT AVAILABLE | same as CC if it reports | fields `state, kind, app, msg, title, progress` (PR/wire_connector.rs:653-662) |
| Tool execution events | NOT AVAILABLE | NOT AVAILABLE | NOT AVAILABLE | NOT AVAILABLE | NOT AVAILABLE | NOT AVAILABLE | NOT AVAILABLE | NOT AVAILABLE | no such event in OpTermix or the core documents; what each provider could emit is UNKNOWN |
| Approval requests | KNOWN as `blocked` `permission` + `msg` | UNKNOWN (no report at trust screen) | KNOWN as `blocked` (trust, auth) | UNKNOWN | UNKNOWN | NOT AVAILABLE | NOT AVAILABLE | UNKNOWN | AI:48-50; M04T:26. **Answering**: NOT AVAILABLE for all (CN/answers.rs:83-85) |
| Cancellation | KNOWN (generic: Ctrl+C under lease, or end terminal) | same | same | same | same | NOT AVAILABLE | NOT AVAILABLE | same | PR/hc.rs:503; graceful per-provider cancel UNKNOWN |
| Resume and recovery | NOT AVAILABLE | NOT AVAILABLE | NOT AVAILABLE | NOT AVAILABLE | NOT AVAILABLE | NOT AVAILABLE | NOT AVAILABLE | NOT AVAILABLE | no 7577 in pinned core (section 4). Upstream names only `pi` as sending a resume command (UC-CL:6) |
| Usage data | NOT AVAILABLE | NOT AVAILABLE | NOT AVAILABLE | NOT AVAILABLE | NOT AVAILABLE | NOT AVAILABLE | NOT AVAILABLE | NOT AVAILABLE | no code; provider side UNKNOWN |
| Rate-limit information | NOT AVAILABLE | NOT AVAILABLE | NOT AVAILABLE | NOT AVAILABLE | NOT AVAILABLE | NOT AVAILABLE | NOT AVAILABLE | NOT AVAILABLE | no code; provider side UNKNOWN |
| Output and artifact collection | KNOWN (screen and scrollback only) | same | same | same | same | NOT AVAILABLE | NOT AVAILABLE | same | `terminal.read` (CN/core_link.rs:35; UC-CMD:453-467); no artifact store |

Least privilege today exists only as three command-line switch sets in the desktop Delegate
dialog (DLG/plan.js:7-11). Provider credentials stay on the machine that runs the agent; no
OpTermix code reads them (SFP:266, "unverified by exhaustive search").

---

## 6. Gap to the target orchestrator (master prompt section 19)

### 6.1 Building blocks that exist

These are real and tested, but each was built for terminals and people, not for tasks. They are
patterns and parts to reuse, not a partial orchestrator.

| Block | Evidence | Reuse for | Milestone |
|---|---|---|---|
| Agent registry, launch argv rules, per-machine install check | GW/registry.rs:21-55; CN/agents.rs:1-20; GW/agents.rs:101-133 | provider adapter: detection, session creation | M21 |
| Safe start: no client argv, task checks, refusals audited without the task | GW/workspace_ops.rs:443-447, :582-596; ADR:63-68 | executor launch step | M22 |
| OSC 7501 status pipeline and derived inbox | section 3 | adapter status input; `WAITING_APPROVAL` signal | M21, M23 |
| Op ids with stored answers (Hub `op_log`) and connector de-duplication for 24 h | GW/workspace_ops.rs:108-121; CN/ops.rs:11-12 | idempotency keys for task operations | M22 |
| "Outcome unknown" kept as unknown and never resent | GW/agents.rs:353-354; WEB/core/terms.ts:283-285 | reconcile on the machine before any retry | M22 |
| Controller leases with epochs, compare-and-set, 30 s expiry | ADR:209-236; PR/limits.rs:164 | design pattern for execution leases and fencing. They are **input** leases, not execution leases | M22 |
| Answer bound to (turn, status_ms), lease epoch, 15 s window, once per prompt across restarts, no "Always" | GW/agents.rs:19-28; CN/answers.rs:16-32, :132-137 | scoped, expiring approvals | M23 |
| Hub audit table and connector audit file | GW/db.rs:235; CN/audit.rs:1-12 | task history (with the event store of M18) | M23 |
| Upstream parent/child, `send`, `wait --children`, templates, `first_message.sent` | section 4 | delegation and template primitives on each machine | M22, M23 |
| Desktop Delegate dialog with per-provider read-only switches | DLG/plan.js:7-71 | least-privilege profiles per provider | M21 |
| Manual git worktree dialog on the desktop | `defaults/mods/worktree/main.js:217` | per-task worktree isolation | M22 |

### 6.2 What does not exist

| Missing piece | Today | Milestone |
|---|---|---|
| Task record with the section 19 states (CREATED … UNKNOWN) and task history | nothing; a launch leaves no record (SFP:260) | M22 |
| Centralized task queue, priorities, concurrency limits | nothing (section 1.8) | M22 |
| Workflow DAG, dependencies, parent-child **tasks**, parallel and sequential steps | nothing (AOB:20-21) | M22 |
| Machine selection and resource availability | a person picks one machine (section 1.7) | M22 |
| Execution leases with heartbeat expiry and fencing tokens | nothing; only terminal input leases exist | M22 |
| Retry policies and timeouts with reconcile-before-retry | nothing; answers and input are never retried by design | M22 |
| Checkpoints and failure recovery | nothing; agent resume needs the core upgrade (OSC 7577, 0.1.23) | M23 (core upgrade M12) |
| Scoped approvals (user, agent, task, machine, action, expiry), durable approval inbox | memory-only inbox (GW/agents.rs:9-12); one-shot answer route, test adapter only | M23 |
| Verified provider adapters (answer keys per provider and version, capability declaration) | none (CN/answers.rs:83-85) | M21 |
| Worktree isolation per task, automatic | manual dialog only | M22 |
| Usage capture and rate-limit information | nothing in OpTermix; nothing in the core documents | M21 |
| Prompt history | nothing stored, by design until now (SFP:260) | M21 |
| Workflow templates | upstream role templates not exposed (section 4) | M23 |
| Delegation and task control from web and Android | desktop only (section 1.5) | M22 (clients M24, M25) |
| Analytics | nothing | M23 |

Outside M21-M23 but needed first: users and tenants (M13), machine registry and durable sync
(M14), event store (M18) and the core upgrade to a version with OSC 7577 resume (M12). The
master prompt's roadmap places them earlier (master prompt section 29).

### 6.3 How far today's product is from a multi-agent orchestrator

OpTermix is a reliable **remote control and status display** for agents that a person starts.
It has none of the orchestrator's core objects: no task, no workflow, no queue, no execution
lease, no retry, no approval record and no usage record. Of the 15 provider-contract items, only
detection, launch, first message, attach, status for three agents and screen output are known
today, and no provider has a verified approval adapter. The parts that are closest to reuse are
the safety rules already proven around terminals: op-id de-duplication, "unknown means look
first", nothing queued, and answers bound to one exact prompt.

---

## Not confirmed in this audit

- Status reporting of Gemini CLI, Pi, PiG, Cursor, Copilot, Amp, Grok, DeepSeek Harness, goose,
  Kimi, Kiro, Hermes, Qoder, Crush and oh-my-pi: never observed.
- How Claude Code and Antigravity come to send OSC 7501 (native support or installed hooks).
- Presence in core 0.1.22 of `hc interrupt` and `machine add --temp` (documented for 0.1.23).
- Usage, cost and rate-limit data from any provider or from upstream.
- Remote delegation and remote agent detection with `--on` (issue #24 open).
