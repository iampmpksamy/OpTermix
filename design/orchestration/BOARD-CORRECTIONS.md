# Orchestrator boards: corrections to apply

**Status: instructions for the board agent, written 2026-12-11.** Source of truth:
[ORCHESTRATOR-DESIGN.md](ORCHESTRATOR-DESIGN.md) section 20 ("M11 final corrections", cited as
"ORCH 20.x" below), which answers section 5 of the owner's M11 final-validation prompt. This file
changes no board itself. The boards are in [../ui-ux/v2/project/](../ui-ux/v2/project/); "line"
is the line of the `.dc.html` file where the quoted text sits (found by reading the files on
2026-12-11; several strings share one long line). Quoted text is exact; "→" gives the
replacement or the addition. Keep each board's layout, tokens and "v2 design · sample data"
marker; all new values are sample values and must look like samples.

Sample values to use everywhere, so the boards agree with each other (all fake, all marked
"sample"):

| Thing | Sample value |
|---|---|
| pinned base commit of run #42 (optermix-core, from `main`) | `3f9a1c2e7b40` (12 of 40 hex characters shown) |
| result commit of "Implement fix" (task-7f3a) | `9c1e5a07d2b4` |
| docs push of run #40: commit pushed / remote commit it replaces | `a41f9c0e2b77` / `5e02d1b8c3f1` |
| release push of "Release check": commit pushed | `7d41c0a9e3f2` |
| binding hash (display) | `sha256:0f3a…91be` (keep the existing sample string, renamed "binding hash") |
| artifact digests | `sha256:6b2e…a410` (test report), `sha256:c81d…07f9` (build log) |

## 1. Rules that apply to every orchestrator board

| # | Rule | Design |
|---|---|---|
| G1 | A `read_only` chip is shown only with the reason it was **earned** next to it: "read_only · earned: disposable worktree @3f9a1c2 · network none · no credentials · sandbox verified on <machine>". Without those details the chip is `effectful`. Test, build, audit and other repository commands, and every agent prompt, are `effectful` unless earned | ORCH 20.2 |
| G2 | Where a step's declared and effective class differ, show both: "declared read_only → effective effectful (no verified sandbox on dev-laptop)" | ORCH 20.2 rule 5 |
| G3 | Edges carry one of six labels: `on_success` (default, may stay unlabelled), `on_failure`, `on_timeout`, `on_cancel`, `on_approval_denied`, `always`. Each non-default edge has a **text label**, not colour alone. A legend lists all six | ORCH 20.1 |
| G4 | A node skipped because its edge was not taken shows "skipped (branch not taken)", not "CANCELLED". A node waiting on an UNKNOWN parent shows "waits: parent UNKNOWN fires no edge" | ORCH 20.1 rules 1, 2 |
| G5 | Every approval surface (inbox, panel, menu bar, tablet, watch, flow) shows before Approve: repository, branch, commit SHA (12 characters, full value one tap away), machine, task with attempt and epoch, workflow name and version, the authorized actor, expiry. The word "digest" that meant the whole binding becomes "binding hash"; the action's own digest may stay as "action digest" | ORCH 20.12 |
| G6 | Approval texts say: one use only; any change of a bound field replaces the request ("Request replaced: new commit on <branch>"); unanswered by the deadline = denied (`on_approval_denied`); an approved request must be used by its use-by time; revocable until used. No "always allow" (keep) | ORCH 20.12 |
| G7 | Runs show the pinned source ("optermix-core @ 3f9a1c2 (from main), pinned at start") and the template version with its digest. Outputs between tasks are commit SHAs and artifact digests; a branch name is display only | ORCH 20.3, 20.6, 20.8 |
| G8 | History surfaces offer "View replay (read-only)" and "Run again (new run, new approvals)"; never "Retry from history", "Resume", or "Send again" | ORCH 20.13 |
| G9 | Usage surfaces show a "Reset" value per provider: "not reported by this provider" for every provider today | ORCH 20.11 |
| G10 | Machine limit surfaces show, besides task slots, worktrees, free disk, exclusive labels (for example `heavy` 0/1) and when the machine's own policy lowered a value ("set by machine") | ORCH 20.9 |

Choice for the "Run the test suite" step, used by several boards: **apply option B** unless the
board cannot show the isolation chips, then option A. Do not mix them across boards.

| Option | Step as shown | State in run #42 |
|---|---|---|
| A (simplest) | agent step, OpenCode, `effectful`, no automatic retry | attempt 1 FAILED (`provider_error`); "needs a person" instead of RETRY_SCHEDULED; its `on_failure` edge to a "Report test failure" node is taken |
| **B (recommended)** | `command` step `cargo test --workspace` on dev-laptop, `read_only · earned` (G1), retry 1× | attempt 1 FAILED (exit 101), attempt 2 RETRY_SCHEDULED in a new disposable worktree @9c1e5a0 |

## 2. Board by board

### 2.1 `V2-Orch-Workflow-Builder.dc.html` (Web, Workflow builder)

| # | Line | Now | Change |
|---|---|---|---|
| WB-1 | 57 | "Edges: on_success" | → an edge-condition picker with the six values of G3, and a legend (G3). In the sample DAG add at least: `on_failure` and `on_timeout` from "Run the test suite" to a new node "Report test failure" (Hub step, read_only); `on_approval_denied` from "Approve merge" to a new node "Keep branch, notify owner" (Hub step) |
| WB-2 | 62 | node "Run the test suite · OpenCode · read_only · retry 1× · dev-laptop" | → option B of section 1: "Run the test suite · command `cargo test --workspace` · read_only · earned (disposable worktree, network none, no credentials, sandbox verified) · retry 1× · dev-laptop" (or option A: "OpenCode · effectful · no retry") |
| WB-3 | 62 | node "Review the branch · Codex · read_only · retry 1× · build-01" | → "Review the branch · Codex · effectful · no retry" with a small note "read_only not earned: Codex read-only mode documented, not verified for 0.169.0" |
| WB-4 | 64 | legend "read_only · retried by policy" | → "read_only · only when earned (read-only mount or disposable worktree, no network, no credentials, verified by the machine) · retried by policy"; add a fourth legend line "unknown commands, tests and builds: effectful unless earned" |
| WB-5 | 84-85 | "Step class · read_only · idempotent · effectful" and "Prompt submission changes files: effectful." | → two rows: "Declared class" (the three buttons) and "Effective on build-01: effectful · prompt submission to an agent" (read from the machine); add an "Isolation" group showing R1 source (writable worktree / disposable worktree / read-only mount), R2 network, R3 credentials, R4 host writes, R5 "sandbox verified on this machine: no" |
| WB-6 | 61 | "Start · inputs: issue, repo" | → "Start · inputs: issue (integer), repo (repository), ref → pinned to one commit SHA when the run starts"; node settings gain "Inputs" and "Outputs" rows with types, for "Implement fix": outputs `result_commit_sha: commit SHA`, `diff_summary: untrusted text ≤ 4 KB` |
| WB-7 | 62 | "Prepare worktree · machine link · idempotent · retry 2× · build-01" | → add "at the pinned SHA · one worktree per task" |
| WB-8 | 62 | approval node "Approve merge · git.push · approval gate · 30 min, deny on expiry · Owner, Admin" | → action `git.merge` into `main` (a merge is not a push), and a line "binds at run time: repository, branch main, commit from Implement fix, task, machine, workflow version, actor" |
| WB-9 | 48, 51 | "v4 draft · v3 published" and "Save version" | → "v3 published · sha256:…sample" and "v4 draft"; "Save version" → "Save draft"; add "Publish v4" (step-up). "Start run" → "Start run (v3, pins one commit SHA)" |
| WB-10 | 50 | "Valid DAG · 7 of 50 tasks · fan-out 2 of 10" | → append "· contracts ok · edge conditions ok · 1 step cannot earn read_only on any machine" (sample result of Validate) |
| WB-11 | 55 | palette "Task · Approval gate · Parallel fork · Join" | → add "Command" and "Knowledge (Second Brain)". Add one sample node "Find past fixes · Knowledge" before "Implement fix" with settings: "runs with the starter's audience · Personal only · every hit has sources · max 20 hits"; its output `knowledge_context` feeds "Implement fix" as quoted data |
| WB-12 | 78-82 | machine list "build-01 grants ok · Claude Code 2.1.331" … | → add per machine "slots 2/2 · worktrees 3/8 · disk ok" and "Claude Code 2.1.331 · declaration covers this version" (or "not covered: interactive only") |

### 2.2 `V2-Orch-Workflow-Run.dc.html` (Web, Workflow run)

| # | Line | Now | Change |
|---|---|---|---|
| WR-1 | 48 | "fix-and-review v3 · started by Owner (you) from Chrome on Windows · optermix-core" | → append "· optermix-core @ 3f9a1c2 (from main, pinned at start) · v3 sha256:…sample" |
| WR-2 | 54, 59, 66-67 | "1 RETRY_SCHEDULED"; "Run the test suite · OpenCode · RETRY_SCHEDULED"; "Run the test suite failed with a provider error. It is read_only, so policy schedules attempt 2 of 2 after a backoff with jitter." | → option B: "Run the test suite · command · read_only (earned) · RETRY_SCHEDULED" and "Run the test suite failed (exit 101). It earned read_only on dev-laptop (disposable worktree, no network, no credentials), so policy schedules attempt 2 of 2 in a new disposable worktree." Option A: counts "1 FAILED", text "…failed with a provider error. It is effectful, so it is not retried; a person decides. Its on_failure edge to Report test failure was taken." |
| WR-3 | 59 | DAG edges (no labels) | → G3 labels; the `on_failure`/`on_timeout` edge to "Report test failure" and the `on_approval_denied` edge from "Approve merge" are drawn as "pending" |
| WR-4 | 59 | "Review the branch · Codex · RUNNING · epoch 4" | → add "effectful" chip |
| WR-5 | 63-64 | "Write unit tests · child of n2 · origin: agent · Observed child, started by the agent with hc run --parent; bounded by build-01 policy" | → add "works in its parent's worktree: not isolated (observed child)" |
| WR-6 | 72 | "Prepare worktree → Implement fix · Output worktree passed as quoted data: ~/src/optermix-core/.wt/task-7f3a" | → "Prepare worktree → Implement fix · created Implement fix's own worktree at 3f9a1c2 (writable, branch optermix/task-7f3a)". A worktree path is not passed between tasks |
| WR-7 | 74 | "Implement fix → Review, Run tests · Outputs branch, diff_summary (capped 4 KB): optermix/task-7f3a · +142 −37 in 6 files" | → "Outputs result_commit_sha 9c1e5a0 (commit SHA) and diff_summary (untrusted text, capped 4 KB) · branch optermix/task-7f3a shown for reference · Review gets its own worktree at 9c1e5a0 on build-01; dev-laptop receives the commit as bundle sha256:…sample, verified" |
| WR-8 | 71 | tab "Artifacts" | → artifact rows show name, size and digest (`test report · sha256:6b2e…a410`) |
| WR-9 | 50 | "Cancel run" | → tooltip or note "Cancelling the run stops its tasks; it fires no on_cancel edge" |

### 2.3 `V2-Win-Orchestrator-Panel.dc.html` (Windows, Orchestrator panel)

| # | Line | Now | Change |
|---|---|---|---|
| WP-1 | 18 | strip "Codex on build-01 asks to push · git push origin release · Approve · Deny · Open" | → add "optermix-web · release · 7d41c0a" before the buttons; if there is no room, keep only "Open" on the strip (G5) |
| WP-2 | 24 | "Codex asks to push · git push origin release · build-01 · task Release check · workflow release-2.4 · This request only · never approved after expiry" | → add a binding line "repository optermix-web · branch release · commit 7d41c0a (sample) · build-01 · Release check, attempt 1, epoch 3 · workflow release-check v2 · for Owner (you)" and replace the last text by "This exact request only · expires 9:56 · revocable until used" |
| WP-3 | 24 | "Not approved. Retry from the task if it is still needed." | → "Expired = denied (on_approval_denied). Starting it again makes a new attempt with a new approval request." |
| WP-4 | — (after Approve) | none | → show the approved state once: "Approved · use by 9:51 · Revoke" |

### 2.4 `V2-Eco-Workflow-Phone-Watch.dc.html` (Flow, workflow from phone, approval on watch)

| # | Line | Now | Change |
|---|---|---|---|
| EW-1 | 33 (step 2) | "Plan the run · A ∥ B, then C · 3 tasks · QUEUED · run_4K…" | → add "optermix-web @ 7d41c0a… pinned from main · release-check v2" |
| EW-2 | 38 (step 3) | "A · Claude Code · RUNNING · run tests · epoch 3" | → add "effectful · own worktree on build-01" |
| EW-3 | 39 (step 4) | "B · Codex · build the Windows package · RUNNING → SUCCEEDED" | → add "effectful · own worktree on win-02 at the same SHA" |
| EW-4 | 41 (step 5) | "A asks before git push · digest 9f3c…e1 · 10 min · WAITING_APPROVAL" | → "binding hash 9f3c…e1 · optermix-web · release · 7d41c0a · build-01 · release-check v2 · for Owner · 10 min" |
| EW-5 | 43 (step 6) | watch "Push to release? · Approve · build-01 · Claude Code · this push only. Marked glance_ok." | → the watch face shows "optermix-web · release · 7d41c0a" and "build-01"; caption adds "If the branch gets another commit before the push, the watch shows 'Request replaced' and asks again" |
| EW-6 | 46 (step 7) | "A resumes, then C · A and B succeeded → C on build-01" | → "on_success edges A→C and B→C taken · C receives A's and B's result commits (B's from win-02 as a verified bundle)" |
| EW-7 | 48 (step 8) | "Run finished · 18 min · test report, build log" | → "test report sha256:6b2e…, build log sha256:c81d… (artifacts by digest)" |
| EW-8 | 50 | card "Approval rules · Binds to one digest and epoch. Expired → TIMED_OUT. No 'always allow'." | → "Binds action, repository, branch, commit, task, attempt, epoch, machine, workflow version and actor. Any change → new request. Unanswered = denied → on_approval_denied. Revocable until used. No 'always allow'." |
| EW-9 | 49 | "History is a record, never re-run." | → "History is a record: replay is view-only; run again = a new run with new approvals." |
| EW-10 | new card | none | → card "Branches": "on_success, on_failure, on_timeout, on_cancel, on_approval_denied, always. A task in UNKNOWN fires no edge." |

### 2.5 Approval surfaces

`V2-Orch-Approval-Inbox.dc.html` and `V2-Tablet-Approvals.dc.html` (same content):

| # | Line (inbox) | Now | Change |
|---|---|---|---|
| AI-1 | 72 | "Binding · attempt 1 · epoch 6 · organization Personal · project website" | → rows: "Repository website (origin)", "Branch docs/sync-1210", "Commit a41f9c0 (replaces remote 5e02d1b)", "Task Push docs branch · attempt 1 · epoch 6", "Machine dev-laptop", "Workflow docs-sync v1 · sha256:…sample", "Authorized actor: Administrator who started run #40", "Binding hash sha256:0f3a…91be" |
| AI-2 | 79 | "digest sha256:0f3a…sample…91be" | → "action digest sha256:…" (the exact command); the full-binding value moves to AI-1 as "binding hash" |
| AI-3 | 84-85 | "This decision covers only this digest, attempt 1 and epoch 6, until 14:41. If nobody decides, it is denied and the task moves to TIMED_OUT. There is no "Always allow"…" | → "This decision covers only this binding: repository, branch, commit, task, attempt 1, epoch 6, dev-laptop, docs-sync v1 and its actor. If any of them changes before the push starts, it is replaced by a new request. Unanswered by 14:41 = denied (on_approval_denied). Once approved, it must be used within 10 min; you can revoke it until then. There is no "Always allow"…" |
| AI-4 | 56-59 | "Decided today" rows | → add "invalidated · git.push · run #40 · new commit on docs/sync-1210 · replaced by a new request" and "revoked · git.push · run #39 · by Owner (you) before use"; the expired row adds "→ on_approval_denied" |
| AI-5 | 88 | "Approve this push · Deny" | → after approval the panel shows "Approved · use by 14:51 · Revoke" |

`V2-Wear-Approval.dc.html`: line 18 "git.push · dev-laptop · Push docs branch · git push origin docs/sync-1210 · This request only · run #40" → add "website · a41f9c0 · docs-sync v1"; add a second state "Request replaced: new commit, decide again". The same line keeps "Options listed by the request (glance_ok)".

`V2-Mac-MenuBar-Approvals.dc.html`: line 18 "Codex asks to push · git push origin release · build-01 · task Release check · This request only · expires 9:41" → add "optermix-web · release · 7d41c0a · release-check v2" and "This exact request only · expires 9:41 · revocable until used"; the expired row "Deploy to nas-01 · expired 9:12 · not approved" adds "= denied".

### 2.6 Task and run detail

`V2-Orch-Task-Detail.dc.html`:

| # | Line | Now | Change |
|---|---|---|---|
| TD-1 | 50-57 | header grid | → add "Source optermix-core @ 3f9a1c2 (pinned)" and change "Step class · retry · effectful" to "Declared effectful · effective effectful" |
| TD-2 | 64 | "terminal t-14 · worktree branch optermix/task-91c2" | → append "· own worktree, writable, base 3f9a1c2" |
| TD-3 | 74-76 | "Artifacts · Task log 212 KB · output only, redacted" | → add digests ("sha256:…sample") |
| TD-4 | — | none | → when final, show "end reason" and "edges: on_success → …" |

`V2-Android-Task-Detail.dc.html`: line 18 "provider error, exit 101 · retry 2 of 2 (read_only)" → option B "exit 101 · retry 2 of 2 (read_only, earned on dev-laptop)" or option A "provider error · effectful, needs a person"; the "outputs passed as quoted data · 1 line redacted" line → "result commit 9c1e5a0 and diff summary passed as typed outputs · 1 line redacted".

`V2-Tablet-DAG-Run.dc.html`: line 18 legend "solid: on_success" → full G3 legend; "Run the test suite · RETRY_SCHEDULED · read_only" and "Automatic retry only because this step is read_only. An effectful step that fails is never retried without a person." → option B "read_only (earned: disposable worktree @9c1e5a0, network none, no credentials, sandbox verified on dev-laptop)" and keep the second sentence; "Depends on · Implement fix (outputs branch)" → "Implement fix (output result commit 9c1e5a0, received as a verified bundle)".

### 2.7 Queue, failures, history, templates

| # | Board, line | Now | Change |
|---|---|---|---|
| TQ-1 | `V2-Orch-Task-Queue.dc.html`, 51 | "read_only · attempt 2 of 2 · waits for a dev-laptop slot" | → option B "read_only (earned) · attempt 2 of 2 · waits for a dev-laptop slot" |
| TQ-2 | same, limits panel | "build-01 2 / 2 · max_tasks 2 · full" … "nas-01 1 / 1 · max_tasks 1" | → G10: add "worktrees 3/8 · disk ok · heavy 0/1" per machine and "nas-01 max_tasks 1 (set by machine policy)" |
| TF-1 | `V2-Orch-Failures.dc.html`, 55 | "Run the test suite · run #42 · OpenCode · dev-laptop · read_only" | → option B "Run the test suite · run #42 · command · dev-laptop · read_only (earned)" (option A: "… effectful · needs a person", moved to "Needs a person") |
| TF-2 | same, 56 | "TIMED_OUT · approval expired 09:15" | → "TIMED_OUT · approval expired 09:15 (= denied) · on_approval_denied edge taken" |
| TF-3 | same, 57 | "Only read_only and idempotent steps retry on their own, and only after reconciliation proves "not done"." | → add "read_only only when the machine verified the isolation" |
| HT-1 | `V2-Orch-History-Templates.dc.html`, 65-66 | "dep-audit v5 · 2 steps · read_only" | → "effectful" (a dependency audit fetches advisories over the network), or "read_only (earned, offline advisory copy)" with G1 details |
| HT-2 | same, templates list | "fix-and-review v3 · v4 draft" … | → each template shows "v3 published · sha256:…" and "v4 draft"; add a tab "Agent templates" (reusable agents with versions, for example "fix-issue (Claude Code) v2 published") |
| HT-3 | same, runs table | columns Run · Template · Started by · Tasks · Duration · Result | → add "Source" (pinned SHA) and "Trigger" (manual, or the schedule name); run #41 "weekly" → "schedule weekly-nas-check" |
| HT-4 | same, new tab | none | → "Schedules": name, template and version, cron, time zone (UTC in samples), overlap (`skip`), missed runs (`skip` or `run once`), authority person, next fire, state; one sample row "suspended · authority person lost the grant on nas-01" |
| HT-5 | same, run rows | "Start run · Edit · Versions" | → per run row "View replay (read-only)" and "Run again (new run, new approvals)" |
| HT-6 | same, footer | "A finished run is a record. Starting it again creates a new run from the template with fresh inputs; nothing from an old run is re-sent." | → keep, and add "Replay only shows what happened; it never sends anything again." |

### 2.8 Usage, providers, dashboard

| # | Board, line | Now | Change |
|---|---|---|---|
| US-1 | `V2-Orch-Usage.dc.html`, header | "Nothing on this page is estimated or converted to cost…" | → add "Reset counters appear only where a provider reports when its limit resets; none does today." |
| US-2 | same, each provider card | e.g. "Gemini CLI · reported · experimental" | → add a line "Reset: not reported by this provider" on every card (Gemini: "token usage documented and enabled as experimental; reset: not reported") |
| US-3 | `V2-Wear-Usage.dc.html`, 18 | per-provider rows | → add "no reset time reported" under the counters |
| PR-1 | `V2-Orch-Providers.dc.html`, capability matrix | 15 contract items | → add a row "Reset counter" with "—" for every provider; add a machine column "Sandbox for read_only: verified / not verified" |
| PR-2 | same, providers table | "Detected on · version" | → per machine add "declaration covers this version: yes / no (interactive only)" and "last checked" |
| AD-1 | `V2-Orch-Agent-Dashboard.dc.html`, "Machines · Limits" | "build-01 2/2 full" … | → G10 (worktrees, disk, exclusive labels) |

## 3. Boards that need no change for section 5

`V2-Orch-Denied-Viewer`, `V2-Orch-Empty-No-Providers` and `V2-Orch-Prompt-History` (its "Never
replayed." already matches ORCH 20.13) were read and need no change for these corrections. Other
boards were not read for this file.

## 4. Check before the board agent reports done

1. No board shows `read_only` on a test, build, audit or agent step without the G1 details.
2. Every approval surface shows repository, branch, commit SHA, machine, workflow version and
   actor before Approve, and says "replaced if anything changes".
3. The Workflow Builder and Tablet DAG legends list all six edge conditions with text labels,
   and the builder's sample DAG contains `on_failure`, `on_timeout` and `on_approval_denied`
   edges.
4. Runs show a pinned commit SHA; no output passes a branch name or a worktree path to another
   task.
5. History shows "View replay (read-only)" and "Run again (new run, new approvals)"; nothing
   offers retry or resume from history.
6. Usage surfaces show "Reset: not reported by this provider".
7. The option chosen for "Run the test suite" (A or B) is the same on the Builder, Run, Tablet
   DAG, Task Queue, Failures and Android task boards.
8. Sample person names on boards (for example the Administrator who started run #40 and denied a bulk rename): replace by a
   role label if the "no personal names" rule of the M11 agent rules applies to boards; NOT
   CONFIRMED whether it does.
