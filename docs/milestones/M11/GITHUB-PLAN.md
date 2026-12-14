# Milestone 11: GitHub plan for the roadmap M12 to M30

Written 2026-12-11 for Milestone 11, stage G. **Status: PROPOSAL. Nothing on GitHub was created,
edited, renamed or closed.** GitHub is changed only after the owner's go-ahead (risk R5,
[MILESTONE-11-BLOCKERS.md](MILESTONE-11-BLOCKERS.md):29; M11 rules,
[../../../design/ARCHITECTURE-DECISIONS.md](../../../design/ARCHITECTURE-DECISIONS.md):83-85).

The roadmap this plan carries out is [../../../design/ROADMAP-v2.md](../../../design/ROADMAP-v2.md).
The importable manifest is [github-issue-manifest.json](github-issue-manifest.json) (179 issues since the owner's OC-1 option A of 2026-12-11, section 11;
19 milestones, 21 labels, 12 updates of existing issues). Apply only after the M11 pull request is merged and the owner's separate apply authorization (OC-2).

## 1. What exists on GitHub now

Read on 2026-12-11 with read-only commands only:
`gh issue list -R iampmpksamy/OpTermix --state all -L 200 --json number,title,state,milestone,labels`,
`gh api repos/iampmpksamy/OpTermix/milestones?state=all`,
`gh project item-list 8 --owner iampmpksamy --format json -L 200`,
`gh project field-list 8 --owner iampmpksamy`, `gh label list`, `gh release list`,
`gh api repos/iampmpksamy/OpTermix` and `.../pulls?state=all`, `git ls-remote` of the wiki. The raw
answers are kept in the M11 scratchpad folder `m11/stageG/` (outside the repository).

| Item | State on 2026-12-11 |
|---|---|
| Repository | `iampmpksamy/OpTermix`, public, default branch `main`, wiki and projects enabled |
| Issues | **59**: 47 closed, **12 open**. Same counts as the M11 baseline ([MILESTONE-11-PLAN.md](MILESTONE-11-PLAN.md):27) |
| Milestone objects | **1**: "M08 Unified ecosystem Hub (0.8.0)", state **open**, 0 open and 32 closed issues |
| Milestones M00-M10 as issues | `type:milestone` issues #11-#19, #30, #31 ([M00]-[M10]); all closed except #19 [M10] Android |
| Project 8 "OpTermix Project" | **59 items, all real issues (no drafts)**; Status: 47 Done, 11 Backlog, 1 In progress |
| Project 8 fields used | Status (Backlog, Ready, In progress, In review, Done), Priority (P0, P1, P2), Size (XS, S, M, L, XL), Estimate (number), Start date, Target date |
| Labels | 21, incl. `type:milestone`, `type:slice`, `type:test`, `type:release`, `owner-action`, `security`, `priority:P0`, `priority:P1`, `m08`, `m08-s14`; no `priority:P2`, no `m11`-`m30` |
| Releases | 10: v0.3.0 to v0.6.0 and v0.8.0 (as Herdr REA, the former product name), v0.9.0 to v0.12.0 (OpTermix); latest v0.12.0, 2026-12-10 <!-- name-check: keep (release names on GitHub are history) --> |
| Pull requests | 16 in total, **none open** |
| Wiki | exists (a wiki repository with a `master` branch); its pages were **not read** for this plan (NOT CONFIRMED what it holds) |
| Owner convention for cards | every card is a real issue titled with an ID prefix (`[M08-S11]`, `[SEC-05]`, `[TEST-02]`, `[REL-01]`, `[OWN-01]`, `[M09]`); the body starts with `**Priority:** · **Size:** · **Estimate:** · **Status:** · **Milestone:**`; Estimate XS/S = 1, M = 3, L = 5, XL = 8 (e.g. #38, #59, #32) |

## 2. The open issues and where each goes in the new roadmap

Nothing is renamed or closed now. The "Proposed" column is applied only in step 4 of section 6.

| # | Title today | Project status | Goes to | Proposed change (not applied) |
|---|---|---|---|---|
| #19 | [M10] Android | In progress | history (M10) | keep; the owner may close it once M10 is confirmed closed (0.10.0-0.12.0 released, `docs/MILESTONE-10-PLAN.md:882-896`); remaining Android parity is M25-S1 |
| #20 | [M13] Customization | Backlog | M24 | retitle to `[M24-S5] Customization: layouts, themes and mods`; label type:milestone -> type:slice; milestone M24 |
| #21 | [M14] Launch / commercial (M14–M15) | Backlog | M30 | retitle to `[M30-S5] Launch / commercial: store listings, pricing, licensing review`; label type:milestone -> type:slice; milestone M30 |
| #24 | [TEST-02] Test remote delegation and remote agent detection (--on) | Backlog | M22 | milestone M22 (with M22-S3) |
| #25 | [TEST-03] Test GitHub Copilot CLI as an agent | Backlog | M21 | milestone M21 (with M21-S2) |
| #26 | [TEST-04] Live disconnect / reconnect test | Backlog | M14 | milestone M14 (with E2E-21) |
| #27 | [TEST-05] Uninstall, DPI scaling and reboot checks | Backlog | M12 | milestone M12 (program renames of R1 and R2) |
| #28 | [TEST-06] Android dynamic analysis | Backlog | M25 | milestone M25 |
| #29 | [REL-02] Code signing for the Windows installer | Backlog | M30 | milestone M30; keeps its title |
| #32 | [M11] OpTermix Wear (Wear OS) | Backlog | M27 | retitle to `[M27] OpTermix Wear (Wear OS)`; becomes the M27 milestone issue; add a comment with the M27 sections; milestone M27 |
| #33 | [M12] iOS | Backlog | M25 | retitle to `[M25-S3] iOS app (native client of the Hub)`; label type:milestone -> type:slice; milestone M25 |
| #58 | [TEST-07] Real-device checks: iPhone/Safari, installed PWA, Firefox/WebKit | Backlog | M25 | milestone M25 (desktop-browser parts with M24-S1) |

Why: SD-8 ([ARCHITECTURE-DECISIONS.md](../../../design/ARCHITECTURE-DECISIONS.md):22) moves Wear OS
to M27 and iOS into M25; customization and launch, which SD-8 does not place, go to M24 and M30;
each test and release item goes to the milestone where its subject first changes
([ROADMAP-v2.md](../../../design/ROADMAP-v2.md) section 8, changes 7 and 8).

Reuse instead of duplicates: #32 becomes the M27 milestone issue (no new `[M27]` issue is
created; its M27 sections are added as a comment, its description stays); #33, #20 and #21 become
slices of M25, M24 and M30. Their ID prefixes `[M11]`, `[M12]`, `[M13]`, `[M14]` are freed for the
new milestone issues by the retitles, which is why step 4 runs before step 5.

## 3. Proposed GitHub milestones

Nineteen new milestone objects, in the form of the existing one ("M08 Unified ecosystem Hub
(0.8.0)"), without a version in the title because release numbers are not set
([ROADMAP-v2.md](../../../design/ROADMAP-v2.md) section 9). M00 to M11 get no new milestone object
(only M08 has one): their history stays in the `type:milestone` issues and `docs/MASTER-ROADMAP.md`.

| Key | Title (after the key) | Phase | Milestone issue | Slices, security, release | E2E tests | Owner actions | Estimate total |
|---|---|---|---|---|---|---|---|
| M12 | Upstream runtime, backend rebranding and compatibility migration | 1 | [M12] | 10 | 3 | 1 | 45 |
| M13 | PostgreSQL, identity and tenant data foundation | 1 | [M13] | 10 | 0 | 5 | 52 |
| M14 | Authorization engine, machine registry and authorization-aware sync | 2 | [M14] | 8 | 4 | 3 | 50 |
| M15 | SSH credential vault and passwordless access | 2 | [M15] | 5 | 1 | 1 | 28 |
| M16 | Connector relay, headless enrollment and event envelope | 2 | [M16] | 6 | 1 | 2 | 37 |
| M17 | Multi-user management, invitations and client workspaces | 2 | [M17] | 6 | 1 | 1 | 27 |
| M18 | Centralized event store and security audit engine | 3 | [M18] | 6 | 2 | 1 | 28 |
| M19 | Command auditing and terminal session recording | 3 | [M19] | 6 | 4 | 0 | 34 |
| M20 | NAS management and infrastructure observability | 3 | [M20] | 4 | 1 | 0 | 18 |
| M21 | Provider adapters, AI prompt history and usage capture | 4 | [M21] | 5 | 2 | 0 | 32 |
| M22 | Distributed tasks, delegation, workflow DAG and approval core | 4 | [M22] | 10 | 2 | 0 | 46 |
| M23 | Human approvals, recovery, templates and analytics | 4 | [M23] | 6 | 2 | 0 | 25 |
| M24 | Angular web and Rust desktop integration | 5 | [M24] | 4 | 3 | 0 | 33 |
| M25 | Android, iOS, macOS and tablet feature completion | 5 | [M25] | 5 | 0 | 0 | 28 |
| M26 | OpTermix memory, semantic search, Second Brain and MCP | 5 | [M26] | 7 | 1 | 1 | 28 |
| M27 | Wear OS companion and agent monitoring | 5 | #32 (existing, retitled) | 3 | 0 | 0 | 11 |
| M28 | Security hardening, performance and disaster recovery | 6 | [M28] | 5 | 1 | 0 | 25 |
| M29 | Complete ecosystem integration and acceptance testing | 6 | [M29] | 3 | 2 | 0 | 23 |
| M30 | Signed production distribution and release | 6 | [M30] | 5 | 0 | 0 | 22 |

Not in a milestone object: `[M11]` (the M11 milestone issue, In progress) and `[OWN-04]` (the
go-ahead for this plan). **Total: 179 new issues, estimate 601** (P0 48, P1 89, P2 42; was 174, estimate 590, before OC-1 option A and OWN-19, section 11).

## 4. Proposed issues per milestone

Kinds: `milestone` = the milestone issue (type:milestone) with the ten sections of master prompt
section 28 (objective, implementation scope, dependencies, relevant architecture, security,
acceptance criteria, test requirements, expected artifacts, rollback, evidence for closure);
`slice` = a piece of work (type:slice) with objective, scope, depends on, acceptance, evidence;
`security` = a `[SEC-nn]` card (labels `security`, `type:slice`); `release` = `[REL-nn]`;
`e2e` = one of the 30 end-to-end tests of master prompt section 32 as `[E2E-nn]` (type:test) with
preconditions, expected result, evidence and cleanup; `owner-action` = `[OWN-nn]` for a blocker or
open question of [MILESTONE-11-BLOCKERS.md](MILESTONE-11-BLOCKERS.md) that the owner must close.
ID numbering continues the existing series: SEC-12 after SEC-11, REL-03 after REL-02, OWN-04
after OWN-03; E2E-nn uses the test's number in section 32. "Depends on" lists issue IDs; every
dependency was checked to be in the same or an earlier milestone (section 7).

#### No milestone (M11 and plan-wide)

| ID | Title | Kind | Priority | Size | Depends on |
|---|---|---|---|---|---|
| M11 | Master architecture reconciliation, artifact-first design and upstream audit | milestone | P0 | XL | — |
| OWN-04 | Approve applying the M12-M30 GitHub plan | owner-action | P0 | XS | — |

#### M12 Upstream runtime, backend rebranding and compatibility migration

| ID | Title | Kind | Priority | Size | Depends on |
|---|---|---|---|---|---|
| M12 | Upstream runtime, backend rebranding and compatibility migration | milestone | P0 | L | — |
| M12-S1 | Upstream lock file and pin check | slice | P0 | L | — |
| M12-S2 | Pinned core install and update paths (no floating latest) | slice | P0 | M | M12-S1 |
| M12-S3 | Upstream monitor, compatibility, core-integration and release-validation workflows | slice | P1 | L | M12-S1 |
| M12-S4 | Adopt herdr-core 0.1.23 behind tests T1-T6 and W1 | slice | P1 | L | M12-S3, OWN-05 |
| M12-S5 | Backend rebranding release R1 | slice | P1 | L | M12-S1 |
| M12-S6 | Backend rebranding release R2 and the opx name | slice | P2 | M | M12-S5 |
| M12-S7 | Settings > Updates > Runtime & Dependencies | slice | P2 | M | M12-S1 |
| M12-S8 | Hand-run Hub and desktop suites in CI | slice | P1 | M | — |
| SEC-12 | Blocking dependency scanning and an SBOM for every lockfile | security | P0 | M | — |
| SEC-13 | Decide open item 27(h): repository config runs a program at a non-dot path | security | P1 | S | — |
| E2E-23 | Upgrade the Core runtime without destructive configuration changes | e2e | P0 | S | — |
| E2E-24 | Roll back a failed upstream integration | e2e | P0 | S | — |
| E2E-25 | Upgrade legacy pre-0.9.0 installations to branded OpTermix | e2e | P0 | S | — |
| OWN-05 | Provide dedicated disposable Linux and Windows staging for herdr-core 0.1.23 tests (B1, B2) | owner-action | P1 | S | — |
| #27 (existing) | [TEST-05] Uninstall, DPI scaling and reboot checks | existing | — | — | — |

#### M13 PostgreSQL, identity and tenant data foundation

| ID | Title | Kind | Priority | Size | Depends on |
|---|---|---|---|---|---|
| M13 | PostgreSQL, identity and tenant data foundation | milestone | P0 | XL | — |
| M13-S1 | PostgreSQL with pgvector in the default Compose deployment | slice | P0 | M | — |
| M13-S2 | Schemas, roles, forced row-level security and composite tenant keys | slice | P0 | L | M13-S1 |
| M13-S3 | Identity and tenancy data: people, sessions, organizations, clients, workspaces, projects | slice | P0 | L | M13-S2, OWN-07, OWN-12 |
| M13-S4 | SQLite to PostgreSQL importer and staged cutover | slice | P0 | XL | M13-S3 |
| M13-S5 | Rollback drill and point-in-time recovery | slice | P0 | L | M13-S4, M13-S7 |
| M13-S6 | Minimal hash-chained security audit and audit/pairing retention | slice | P0 | M | M13-S2, OWN-08 |
| M13-S7 | Scheduled encrypted backups with separate keys | slice | P0 | L | M13-S1 |
| M13-S8 | TOTP and recovery codes | slice | P1 | M | M13-S3 |
| M13-S9 | Knowledge schema fields and the GIN-under-RLS pattern (F2) | slice | P2 | S | M13-S2 |
| M13-S10 | One client per Hub-owned execution machine (OC-16): record and data rule | slice | P1 | S | — |
| OWN-06 | Allow a pinned Mermaid renderer for the design diagrams (B3) | owner-action | P2 | XS | — |
| OWN-07 | Decide Q7: workspace vs space (SC-4), Mode B relay form (SC-5), one library two modes (SC-6) | owner-action | P1 | XS | — |
| OWN-08 | Decide Q8: retention not named by OD-7 and the audit floor | owner-action | P1 | XS | — |
| OWN-12 | Decide Q12: emergency access approval | owner-action | P1 | XS | — |
| OWN-14 | Re-accept AR-2 and AR-7 for the PostgreSQL deployment | owner-action | P1 | XS | — |

#### M14 Authorization engine, machine registry and authorization-aware sync

| ID | Title | Kind | Priority | Size | Depends on |
|---|---|---|---|---|---|
| M14 | Authorization engine, machine registry and authorization-aware sync | milestone | P0 | XL | — |
| M14-S1 | Authorization engine: roles and the seven-step chain | slice | P0 | XL | — |
| M14-S2 | Machine grants and capabilities | slice | P0 | L | M14-S1, OWN-13 |
| M14-S3 | Audience filtering for sync events, counts and snapshots | slice | P0 | L | M14-S1 |
| M14-S4 | Durable sync: event log, cursors, snapshot recovery, offline-queue rules | slice | P0 | L | M14-S3 |
| M14-S5 | Machine registry v2 with add-machine on desktop and Android | slice | P1 | L | M14-S2, OWN-19 |
| M14-S6 | Revocation propagation within 5 s (30 s maximum) | slice | P0 | M | M14-S1, OWN-11 |
| M14-S7 | Close the v1 machine routes | slice | P0 | S | M14-S1 |
| M14-S8 | Grant checks on terminal streams and Files/Git | slice | P0 | M | M14-S2 |
| E2E-01 | Add a machine from Windows and access it from Web | e2e | P0 | S | — |
| E2E-03 | Edit a machine from Web and verify synchronization on all authorized clients | e2e | P0 | S | — |
| E2E-19 | Revoke a paired device and verify active access is removed | e2e | P0 | S | — |
| E2E-21 | Verify reconnect does not replay commands or prompts | e2e | P0 | S | — |
| OWN-11 | Decide Q11: 128-bit fingerprints for device pairing, and from which release | owner-action | P1 | XS | — |
| OWN-13 | Decide Q13: the nas_admin grant | owner-action | P2 | XS | — |
| OWN-19 | Confirm the Q14 fingerprint display in boards and screens (SHA256 host keys, grouped hex device keys) | owner-action | P1 | XS | — |
| #26 (existing) | [TEST-04] Live disconnect / reconnect test | existing | — | — | — |

#### M15 SSH credential vault and passwordless access

| ID | Title | Kind | Priority | Size | Depends on |
|---|---|---|---|---|---|
| M15 | SSH credential vault and passwordless access | milestone | P1 | L | — |
| M15-S1 | Vault process, KEK and recovery kit | slice | P0 | L | OWN-15 |
| M15-S2 | Key generation, explicit-selection import and SSH config import | slice | P1 | L | M15-S1 |
| M15-S3 | Password onboarding, host keys, rotation, revocation, jump hosts | slice | P1 | L | M15-S1, OWN-19 |
| M15-S4 | Mode A with a lent credential and scoped SSH agent socket | slice | P1 | M | M15-S3 |
| M15-S5 | Vault use screens on web, desktop and Android | slice | P2 | M | M15-S4 |
| E2E-04 | Configure passwordless SSH once and reuse it across authorized devices | e2e | P1 | S | — |
| OWN-15 | Re-accept AR-3 before the vault stores a real credential | owner-action | P0 | XS | — |

#### M16 Connector relay, headless enrollment and event envelope

| ID | Title | Kind | Priority | Size | Depends on |
|---|---|---|---|---|---|
| M16 | Connector relay, headless enrollment and event envelope | milestone | P1 | XL | — |
| M16-S1 | Enrollment requests, single-use tokens and Admin approval | slice | P1 | L | — |
| M16-S2 | optermix-agent headless mode with its own machine key | slice | P1 | L | M16-S1, OWN-07 |
| M16-S3 | 128-bit fingerprints with full public-key pinning | slice | P1 | M | M16-S1, OWN-19 |
| M16-S4 | Mode B connector relay to allow-listed targets | slice | P1 | L | M16-S2 |
| M16-S5 | Event envelope v1 and idempotent ingestion endpoint | slice | P1 | L | OWN-18 |
| M16-S6 | Bounded leases and fail-closed behaviour | slice | P1 | M | M16-S2 |
| E2E-05 | Enroll a Linux server behind NAT using OpTermix Agent | e2e | P1 | S | — |
| OWN-16 | Decide AR-1: TLS terminator trust for all tenants | owner-action | P1 | XS | — |
| OWN-18 | Decide proposed accepted risks AR-8 to AR-11 | owner-action | P1 | XS | — |

#### M17 Multi-user management, invitations and client workspaces

| ID | Title | Kind | Priority | Size | Depends on |
|---|---|---|---|---|---|
| M17 | Multi-user management, invitations and client workspaces | milestone | P1 | L | — |
| M17-S1 | Invitations and membership management | slice | P1 | M | — |
| M17-S2 | Organization switcher and independent client organizations | slice | P1 | L | M17-S1 |
| M17-S3 | Per-person devices and Admin approval of members' devices | slice | P1 | M | M17-S1, OWN-17 |
| M17-S4 | Passkeys (WebAuthn) | slice | P1 | M | — |
| M17-S5 | Policy store v1 | slice | P1 | M | — |
| M17-S6 | Admin API and client workspace administration screens | slice | P2 | M | M17-S2 |
| E2E-18 | Verify cross-tenant access is denied | e2e | P1 | S | — |
| OWN-17 | Re-accept AR-4: Admins approve members' devices | owner-action | P1 | XS | — |

#### M18 Centralized event store and security audit engine

| ID | Title | Kind | Priority | Size | Depends on |
|---|---|---|---|---|---|
| M18 | Centralized event store and security audit engine | milestone | P1 | L | — |
| M18-S1 | Event catalogue and ingestion pipeline (activity worker) | slice | P1 | L | — |
| M18-S2 | Activity store with partitions and filtered queries | slice | P1 | L | M18-S1, OWN-09 |
| M18-S3 | Full security audit log, Auditor queries, old rows migrated | slice | P1 | M | M18-S1 |
| M18-S4 | Retention, deletion propagation and controlled exports | slice | P1 | L | M18-S2, OWN-08 |
| M18-S5 | File and Git activity events | slice | P2 | S | M18-S1 |
| M18-S6 | Clock-skew and gap detection | slice | P2 | S | M18-S1 |
| E2E-20 | Recover authorized history after temporary network interruption | e2e | P1 | S | — |
| E2E-29 | Validate event integrity, retention and export controls | e2e | P1 | S | — |
| OWN-09 | Decide Q9: personal history across client organizations | owner-action | P1 | XS | — |

#### M19 Command auditing and terminal session recording

| ID | Title | Kind | Priority | Size | Depends on |
|---|---|---|---|---|---|
| M19 | Command auditing and terminal session recording | milestone | P1 | XL | — |
| M19-S1 | Shell integration hooks with local redaction and outbox | slice | P1 | L | OWN-18 |
| M19-S2 | Output-only recorder and recording service | slice | P1 | L | M19-S3, M19-S5 |
| M19-S3 | Encrypted object storage | slice | P1 | M | — |
| M19-S4 | Redaction service with a measured miss rate | slice | P0 | M | — |
| M19-S5 | Recording consent, indicator, policies and privacy text change | slice | P0 | M | — |
| M19-S6 | Web player and asciinema export | slice | P2 | M | M19-S2 |
| E2E-12 | Capture an executed command with timestamp, source device and target machine | e2e | P1 | S | — |
| E2E-14 | Search command history by client, machine, device and date | e2e | P1 | S | — |
| E2E-15 | Replay an authorized recorded terminal session | e2e | P1 | S | — |
| E2E-16 | Verify sensitive authentication input is excluded from recordings | e2e | P1 | S | — |

#### M20 NAS management and infrastructure observability

| ID | Title | Kind | Priority | Size | Depends on |
|---|---|---|---|---|---|
| M20 | NAS management and infrastructure observability | milestone | P2 | L | — |
| M20-S1 | Read-only NAS collectors | slice | P2 | L | — |
| M20-S2 | NAS capability matrix with sources | slice | P2 | S | — |
| M20-S3 | NAS administrative actions with nas_admin, approval and step-up | slice | P2 | M | M20-S1 |
| M20-S4 | NAS screens | slice | P2 | M | M20-S1 |
| E2E-06 | Access an authorized client NAS through the centralized Hub | e2e | P2 | S | — |

#### M21 Provider adapters, AI prompt history and usage capture

| ID | Title | Kind | Priority | Size | Depends on |
|---|---|---|---|---|---|
| M21 | Provider adapters, AI prompt history and usage capture | milestone | P1 | XL | — |
| M21-S1 | Provider registry with per-version capability declarations | slice | P1 | M | — |
| M21-S2 | Provider adapters for Claude Code, Codex, Antigravity, OpenCode, Gemini CLI and Craft Anything | slice | P1 | XL | M21-S1 |
| M21-S3 | AI prompt, tool-call and outcome capture under redaction | slice | P1 | L | M21-S2 |
| M21-S4 | Usage and rate-limit capture where supported | slice | P2 | M | M21-S2 |
| M21-S5 | Agent Dashboard with evidence links | slice | P2 | M | M21-S1 |
| E2E-07 | Start Claude Code from Windows and continue the same session from Android | e2e | P1 | S | — |
| E2E-13 | Capture supported AI prompts, tool calls and task outcomes | e2e | P1 | S | — |
| #25 (existing) | [TEST-03] Test GitHub Copilot CLI as an agent | existing | — | — | — |

#### M22 Distributed tasks, delegation, workflow DAG and approval core

| ID | Title | Kind | Priority | Size | Depends on |
|---|---|---|---|---|---|
| M22 | Distributed tasks, delegation, workflow DAG and approval core | milestone | P1 | XL | — |
| M22-S1 | Task store and queue with twelve states | slice | P1 | L | — |
| M22-S2 | Scheduler: machine selection, availability, timeouts | slice | P1 | M | M22-S1 |
| M22-S3 | Workflow DAG, delegation, parallel and sequential steps | slice | P1 | L | M22-S1 |
| M22-S4 | Execution leases, fencing tokens and reconcile-before-retry | slice | P0 | L | M22-S1 |
| M22-S5 | Approval service core: scope, expiry, deny by default | slice | P0 | M | M22-S1 |
| M22-S6 | Worktree isolation for coding tasks | slice | P1 | M | M22-S1 |
| M22-S7 | Workflow launch from web and Android | slice | P1 | M | M22-S3 |
| M22-S8 | Effective step classes and the verified machine sandbox capability | slice | P0 | M | M22-S4 |
| M22-S9 | Content-addressed artifact transfer between dependent tasks | slice | P1 | M | M22-S3 |
| SEC-14 | Containment of repository content and prompt injection in automated tasks | security | P0 | M | OWN-18 |
| E2E-08 | Launch a multi-agent workflow from a mobile device | e2e | P1 | S | — |
| E2E-09 | Run dependent tasks across multiple execution machines | e2e | P1 | S | — |
| #24 (existing) | [TEST-02] Test remote delegation and remote agent detection (--on) | existing | — | — | — |

#### M23 Human approvals, recovery, templates and analytics

| ID | Title | Kind | Priority | Size | Depends on |
|---|---|---|---|---|---|
| M23 | Human approvals, recovery, templates and analytics | milestone | P1 | L | — |
| M23-S1 | Checkpoints and recovery after Hub restart | slice | P1 | L | — |
| M23-S2 | Approval inbox on web, desktop and Android | slice | P1 | M | — |
| M23-S3 | Workflow templates | slice | P2 | M | — |
| M23-S4 | Workflow analytics and history | slice | P2 | M | — |
| M23-S5 | Failure and retry management screens | slice | P2 | S | M23-S1 |
| M23-S6 | Scheduled workflows with time zone, overlap and authority rules | slice | P1 | M | M23-S3 |
| E2E-10 | Verify agent approval authorization and expiration | e2e | P1 | S | — |
| E2E-11 | Recover task state after Hub restart | e2e | P1 | S | — |

#### M24 Angular web and Rust desktop integration

| ID | Title | Kind | Priority | Size | Depends on |
|---|---|---|---|---|---|
| M24 | Angular web and Rust desktop integration | milestone | P1 | XL | — |
| M24-S1 | Web screens for every new module | slice | P1 | XL | — |
| M24-S2 | Native remote terminals in the Windows and Linux desktop apps | slice | P1 | XL | — |
| M24-S3 | Desktop Hub integration with local mode preserved | slice | P1 | M | M24-S2 |
| M24-S4 | opx CLI functions | slice | P2 | M | — |
| E2E-02 | Add a machine from Android and access it from Linux | e2e | P1 | S | — |
| E2E-27 | Validate native desktop remote access without mandatory browser redirection | e2e | P1 | S | — |
| E2E-28 | Verify local mode remains usable when the Hub is unavailable | e2e | P1 | S | — |
| #20 (existing) | [M24-S5] Customization: layouts, themes and mods | existing | — | — | — |

#### M25 Android, iOS, macOS and tablet feature completion

| ID | Title | Kind | Priority | Size | Depends on |
|---|---|---|---|---|---|
| M25 | Android, iOS, macOS and tablet feature completion | milestone | P2 | XL | — |
| M25-S1 | Android parity: start, Files, Git, tasks, approval inbox | slice | P2 | L | — |
| M25-S2 | Apple developer setup, test signing and macOS CI runner | slice | P2 | M | — |
| M25-S4 | macOS desktop app | slice | P2 | XL | M25-S2 |
| M25-S5 | Tablet layouts for Android and iPad | slice | P2 | M | — |
| M25-S6 | Start the Play closed-test track | slice | P2 | S | — |
| #28 (existing) | [TEST-06] Android dynamic analysis | existing | — | — | — |
| #33 (existing) | [M25-S3] iOS app (native client of the Hub) | existing | — | — | — |
| #58 (existing) | [TEST-07] Real-device checks: iPhone/Safari, installed PWA, Firefox/WebKit | existing | — | — | — |

#### M26 OpTermix memory, semantic search, Second Brain and MCP

| ID | Title | Kind | Priority | Size | Depends on |
|---|---|---|---|---|---|
| M26 | OpTermix memory, semantic search, Second Brain and MCP | milestone | P2 | L | — |
| M26-S1 | Indexer with permissions on every chunk | slice | P2 | L | OWN-10 |
| M26-S2 | Hybrid search filtered before ranking | slice | P2 | L | M26-S1 |
| M26-S3 | Journals and summaries linked to sources | slice | P2 | M | M26-S2 |
| M26-S4 | Knowledge API, webhooks and exports | slice | P2 | M | M26-S2 |
| M26-S5 | Read-only MCP server | slice | P2 | M | M26-S2 |
| M26-S6 | Optional local model runtime | slice | P2 | S | — |
| M26-S7 | Workflow step `knowledge_retrieve` with source references | slice | P2 | S | M26-S2 |
| E2E-17 | Verify Second Brain retrieves source-linked technical knowledge | e2e | P2 | S | — |
| OWN-10 | Decide Q10: index personal-workspace AI prompt text by default? | owner-action | P2 | XS | — |

#### M27 Wear OS companion and agent monitoring

| ID | Title | Kind | Priority | Size | Depends on |
|---|---|---|---|---|---|
| M27-S1 | Wear OS app: notifications, status and counters | slice | P2 | L | — |
| M27-S2 | Scoped approvals on the watch | slice | P2 | M | M27-S1 |
| M27-S3 | Complications, Tiles and optional watch face | slice | P2 | M | M27-S1 |
| #32 (existing) | [M27] OpTermix Wear (Wear OS) | existing | — | — | — |

#### M28 Security hardening, performance and disaster recovery

| ID | Title | Kind | Priority | Size | Depends on |
|---|---|---|---|---|---|
| M28 | Security hardening, performance and disaster recovery | milestone | P0 | L | — |
| M28-S1 | Threat rows T1-T16 with recorded passes on the release tree | slice | P0 | L | — |
| M28-S2 | Performance measurement of the engineering targets | slice | P1 | M | — |
| M28-S3 | Disaster-recovery drills against RPO 15 min and RTO 60 min | slice | P0 | L | — |
| M28-S4 | OpenTelemetry collector | slice | P2 | M | — |
| SEC-15 | External security review of the release tree | security | P1 | M | M28-S1 |
| E2E-22 | Restore database and recording storage from verified backups | e2e | P0 | S | — |

#### M29 Complete ecosystem integration and acceptance testing

| ID | Title | Kind | Priority | Size | Depends on |
|---|---|---|---|---|---|
| M29 | Complete ecosystem integration and acceptance testing | milestone | P0 | L | — |
| M29-S1 | Full end-to-end suite on the release tree | slice | P0 | XL | — |
| M29-S2 | Protocol version negotiation matrix across all clients | slice | P0 | M | — |
| M29-S3 | Platform feature-parity verification | slice | P0 | L | — |
| E2E-26 | Verify all supported clients negotiate compatible protocol versions | e2e | P0 | S | — |
| E2E-30 | Verify every supported platform against its feature-parity requirements | e2e | P0 | S | — |

#### M30 Signed production distribution and release

| ID | Title | Kind | Priority | Size | Depends on |
|---|---|---|---|---|---|
| M30 | Signed production distribution and release | milestone | P1 | L | — |
| M30-S1 | Apple signing, notarization and App Store submission | slice | P1 | L | — |
| M30-S2 | Google Play production release | slice | P1 | M | M25-S6 |
| M30-S3 | Linux package signing and repository; Flathub id decision | slice | P1 | M | — |
| M30-S4 | Brand 1.0 items | slice | P1 | M | — |
| REL-03 | Publish the signed 1.0 release | release | P0 | M | M30-S1, M30-S2, M30-S3, M30-S4, M29-S1 |
| #21 (existing) | [M30-S5] Launch / commercial: store listings, pricing, licensing review | existing | — | — | — |
| #29 (existing) | [REL-02] Code signing for the Windows installer | existing | — | — | — |

## 5. Workflow

Master prompt section 28 asks for BACKLOG → READY → IN PROGRESS → REVIEW → TESTING → BLOCKED or VERIFIED → DONE. Project 8's Status field has only Backlog, Ready, In progress, In review and Done.
**Proposal: add a new single-select field `Workflow`** with the eight states and leave Status as it is, because whether rewriting Status's options through the API keeps the values of the 59 existing cards is NOT CONFIRMED. Status stays as the board's column and mirrors Workflow.

| Workflow | Enter when | Leave when | Status mirror |
|---|---|---|---|
| Backlog | the issue exists | its dependencies are Verified or Done, its gates of ROADMAP-v2 section 4 are closed, and its acceptance is written | Backlog |
| Ready | as above | someone starts; a branch exists | Ready |
| In progress | work started | a pull request is open and self-reviewed | In progress |
| Review | pull request open | review approved | In review |
| Testing | approved; tests run on the release tree | every acceptance item has a recorded PASS (to Verified), or a blocker appears (to Blocked) | In review |
| Blocked | a named blocker, linked in the issue, stops the work or a mandatory test | the blocker is closed; returns to the state it left | unchanged (last value) |
| Verified | every acceptance item has recorded evidence (run id or evidence path) on the release tree | merged and, where it applies, released with the owner's go-ahead | In review |
| Done | merged or released; issue closed | — | Done |

Rules: an issue or milestone is never closed without its acceptance criteria passing (master prompt section 28); a blocked mandatory test stays Blocked, never Done (section 31); a milestone
object is closed only when every issue in it is Done and its milestone issue lists the evidence;
`owner-action` issues are closed by the owner's recorded decision.

## 6. Commands that would apply the plan (NOT RUN)

Run from the repository root, only after the M11 pull request is merged and the owner's separate apply authorization (OC-2, 2026-12-11; OWN-04). Each step is idempotent:
it skips what already exists. Requires `gh` (with the `project` scope) and `jq`.

```bash
set -euo pipefail
R=iampmpksamy/OpTermix; OWNER=iampmpksamy; P=8
MF=docs/milestones/M11/github-issue-manifest.json
W=$(mktemp -d); echo "work dir (keep it for undo): $W"

# 0. Fresh state and duplicate check (read only). Expected before step 4: M11 M12 M13 M14.
#    Expected after step 4: nothing. Stop if anything else is printed.
gh issue list -R "$R" --state all -L 1000 --json number,title > "$W/existing.json"
jq -r '.[].title' "$W/existing.json" | sed -n 's/^\[\([^]]*\)\].*/\1/p' | tr a-z A-Z | sort -u > "$W/ex-ids"
jq -r '.issues[].id' "$MF" | tr a-z A-Z | sort -u > "$W/new-ids"
comm -12 "$W/ex-ids" "$W/new-ids"
jq -r '.[].title | ascii_downcase' "$W/existing.json" | sort -u > "$W/ex-t"
jq -r '.issues[].title | ascii_downcase' "$MF" | sort -u > "$W/new-t"
comm -12 "$W/ex-t" "$W/new-t"          # exact title duplicates: expected none
gh project item-list "$P" --owner "$OWNER" --format json -L 1000 > "$W/items-before.json"  # the existing cards, for step 6

# 1. Labels (m11..m30, priority:P2)
gh label list -R "$R" -L 500 --json name -q '.[].name' > "$W/labels"
jq -c '.labels[]' "$MF" | while read -r l; do
  n=$(jq -r .name <<<"$l")
  grep -qxF "$n" "$W/labels" || gh label create "$n" -R "$R" \
    --color "$(jq -r .color <<<"$l")" --description "$(jq -r .description <<<"$l")"
done

# 2. Milestone objects M12..M30
gh api "repos/$R/milestones?state=all&per_page=100" -q '.[].title' > "$W/ms"
jq -c '.milestones[]' "$MF" | while read -r m; do
  t=$(jq -r .title <<<"$m")
  grep -qxF "$t" "$W/ms" || gh api "repos/$R/milestones" -f title="$t" \
    -f description="$(jq -r .description <<<"$m")" -f state=open > /dev/null
done

# 3. Project 8 field "Workflow" (Status is left unchanged)
gh project field-list "$P" --owner "$OWNER" --format json -q '.fields[].name' > "$W/field-names"
grep -qxF Workflow "$W/field-names" \
  || gh project field-create "$P" --owner "$OWNER" --name Workflow --data-type SINGLE_SELECT \
       --single-select-options "Backlog,Ready,In progress,Review,Testing,Blocked,Verified,Done"

# 4. Existing issues: retitle, milestone, labels, the #32 comment (see section 2)
jq -c '.existing_issue_updates[]' "$MF" | while read -r u; do
  n=$(jq -r .number <<<"$u"); args=()
  t=$(jq -r '.new_title // empty' <<<"$u"); [ -n "$t" ] && args+=(--title "$t")
  m=$(jq -r '.milestone // empty' <<<"$u"); [ -n "$m" ] && args+=(--milestone "$m")
  for l in $(jq -r '.add_labels[]' <<<"$u"); do args+=(--add-label "$l"); done
  for l in $(jq -r '.remove_labels[]' <<<"$u"); do args+=(--remove-label "$l"); done
  if [ ${#args[@]} -gt 0 ]; then gh issue edit "$n" -R "$R" "${args[@]}"; fi
  jq -r '.comment_body // empty' <<<"$u" > "$W/c.md"
  if [ -s "$W/c.md" ]; then gh issue comment "$n" -R "$R" --body-file "$W/c.md"; fi
done

# 5. New issues: create, add to Project 8 (never as drafts), set the fields
PID=$(gh project view "$P" --owner "$OWNER" --format json -q .id)
gh project field-list "$P" --owner "$OWNER" --format json > "$W/fields.json"
fid() { jq -r --arg n "$1" '.fields[] | select(.name==$n) | .id' "$W/fields.json"; }
oid() { jq -r --arg n "$1" --arg o "$2" '.fields[] | select(.name==$n) | .options[] | select(.name==$o) | .id' "$W/fields.json"; }
setsel() { gh project item-edit --id "$1" --project-id "$PID" --field-id "$(fid "$2")" --single-select-option-id "$(oid "$2" "$3")" > /dev/null; }
gh issue list -R "$R" --state all -L 1000 --json title -q '.[].title' > "$W/titles"
jq -c '.issues[]' "$MF" | while read -r i; do
  id=$(jq -r .id <<<"$i")
  if grep -qiF "[$id]" "$W/titles"; then echo "skip $id (an issue with this ID exists)"; continue; fi
  jq -r .body <<<"$i" > "$W/b.md"
  args=(--title "$(jq -r .title <<<"$i")" --body-file "$W/b.md")
  for l in $(jq -r '.labels[]' <<<"$i"); do args+=(--label "$l"); done
  m=$(jq -r '.milestone // empty' <<<"$i"); [ -n "$m" ] && args+=(--milestone "$m")
  url=$(gh issue create -R "$R" "${args[@]}")
  jq -r .title <<<"$i" >> "$W/titles"
  item=$(gh project item-add "$P" --owner "$OWNER" --url "$url" --format json -q .id)
  setsel "$item" Priority "$(jq -r .priority <<<"$i")"
  setsel "$item" Size "$(jq -r .size <<<"$i")"
  gh project item-edit --id "$item" --project-id "$PID" --field-id "$(fid Estimate)" --number "$(jq -r .estimate <<<"$i")" > /dev/null
  setsel "$item" Status "$(jq -r .status <<<"$i")"
  setsel "$item" Workflow "$(jq -r .workflow <<<"$i")"
  printf '%s\t%s\t%s\n' "$id" "$url" "$item" >> "$W/created.tsv"   # for undo
done

# 6. Workflow value for the 59 existing cards (saved in step 0), mirrored from Status
jq -r '.items[] | select(.status != null) | [.id, .status] | @tsv' "$W/items-before.json" | while IFS=$'\t' read -r item st; do
  case "$st" in "In review") wf=Review ;; *) wf="$st" ;; esac
  setsel "$item" Workflow "$wf"
done

# 7. Verify: 238 issues (59 + 179), 20 milestone objects, 238 Project 8 items, no draft items
gh issue list -R "$R" --state all -L 1000 --json number -q length
gh api "repos/$R/milestones?state=all&per_page=100" -q length
gh project item-list "$P" --owner "$OWNER" --format json -L 1000 -q '[.items[] | select(.content.type != "Issue")] | length'
```

Step 6 sets Workflow only; it does not change Status, titles or states of existing cards.
Ordering inside step 5 follows the manifest (milestone issues before their slices), so a slice's
"Depends on" names an ID that exists by then or is in an earlier milestone.

## 7. Duplicate and dependency check (run 2026-12-11 on the manifest, offline)

Method: the manifest generator compared every proposed title with the 59 existing titles read in
section 1 (case- and space-insensitive), and every proposed ID prefix with the ID prefixes of the
existing titles, before and after the retitles of step 4; it also checked the manifest against
itself and every `depends_on` against the milestone order.

| Check | Result |
|---|---|
| Exact title duplicates with existing issues | **0** |
| ID-prefix collisions with existing issues before step 4 | 4: `[M11]` (#32), `[M12]` (#33), `[M13]` (#20), `[M14]` (#21) |
| ID-prefix collisions after step 4 | **0** |
| Retitled existing issues colliding with new IDs (`[M27]`, `[M25-S3]`, `[M24-S5]`, `[M30-S5]`) | **0** (no new issue uses these IDs) |
| Duplicate titles or IDs inside the manifest | **0** |
| `depends_on` naming an unknown ID | **0** |
| `depends_on` pointing to a later milestone | **0** |
| JSON parses (`python3 -m json.tool`) | yes |
| Old-name pattern of `scripts/name-check.mjs:30` in the manifest | 0 (test 25 is titled "pre-0.9.0 installations"; its body quotes the master prompt's meaning) |

The step-0 commands of section 6 repeat the first two checks against GitHub at apply time,
because issues may be created between now and then.

## 8. Owner decisions outside the automatic apply

| Item | Proposal | Command (NOT RUN) |
|---|---|---|
| Milestone object "M08 Unified ecosystem Hub (0.8.0)" is open with 0 open issues | close it (M08 is released, `docs/MASTER-ROADMAP.md:55`) | `gh api -X PATCH repos/iampmpksamy/OpTermix/milestones/1 -f state=closed` |
| #19 [M10] Android is open, "In progress" | close it once the owner confirms M10 closed (0.12.0 published 2026-12-10, `docs/MILESTONE-10-PLAN.md:882-896`); its remaining work is M25-S1 | `gh issue close 19 -R iampmpksamy/OpTermix --comment "M10 released as 0.10.0-0.12.0; remaining Android parity is M25-S1"` |
| Wiki | add a "Roadmap" page that links to `design/ROADMAP-v2.md` after M11 is merged; its current pages were not read | none proposed until its content is read |
| `docs/MASTER-ROADMAP.md` | add one line pointing to `design/ROADMAP-v2.md` in a later milestone; M01-M10 rows stay as written | none (repository edit, not GitHub) |

## 9. NOT CONFIRMED

- Whether replacing the options of Project 8's Status field through the API keeps existing card
  values; the plan avoids it by adding a separate field.
- Whether `gh project item-add ... --format json -q .id` returns the item id in the installed `gh`
  version (the commands were not run). The flags exist in `gh project item-add --help` of gh 2.45.0
  (checked 2026-12-10 UTC, [GITHUB-DRY-RUN.md](GITHUB-DRY-RUN.md)); the output shape is still not run.
- What the wiki pages contain.
- Whether issues were created on GitHub after the read of 2026-12-11; step 0 re-checks.
- No issue, milestone, label, field or card was created, edited or closed by this stage.

## 10. Revision after the dry run (2026-12-11 local, 2026-12-10 UTC)

Made with [GITHUB-DRY-RUN.md](GITHUB-DRY-RUN.md) and `scripts/m11-github-dry-run.py`. Nothing on
GitHub was changed.

| Change | Why |
|---|---|
| Fourteen issue bodies in the manifest (M21, M21-S1, M21-S4, M22, M22-S2, M22-S3, M22-S5, M22-S6, E2E-09, M23, M23-S3, M23-S4, E2E-10, M26) carry the M11 final corrections: scope, threats T17 to T23, acceptance OR-12 to OR-26, the M22 sandbox gate | [../../../design/ROADMAP-v2.md](../../../design/ROADMAP-v2.md) section 8 change 9 added them after the manifest was written; counts, titles, labels, milestones, priorities, sizes, estimates and dependencies are unchanged (still 174 issues, estimate 590) |
| Section 6, step 4: the two `[ ... ] && cmd` lines became `if ...; then ...; fi` | under `set -euo pipefail` the loop ended with a false test for #58 (no comment), the pipeline returned 1 and the script stopped before step 5 (reproduced with a local bash fixture, GITHUB-DRY-RUN.md section 7) |
| Section 6, step 3: the field list is saved to a file before `grep -q` | with `pipefail`, `grep -q` closing the pipe early could make an existing field look missing |
| Section 6, steps 0 and 6: the existing cards are saved in step 0 and step 6 uses that list | step 6 read the card list after step 5, so it also rewrote the 174 new cards; it now touches only the 59 existing cards, as its heading says |
| Section 6: the work folder is printed and step 5 logs ID, issue URL and card id to `$W/created.tsv` | an undo needs the numbers of the created issues and cards |
| Section 1 says 21 labels; GitHub shows 20 now | no label list was saved at the plan, so whether one was removed or the count was a miscount is NOT CONFIRMED; the plan creates 21 new labels either way, none of which exists |

Resolved on 2026-12-11 (owner decision OC-1, option A; section 11): the four corrections without a
slice card, OR-13 and OR-17 (M22), OR-18 (M23), OR-26 (M26), now have their own slices M22-S8,
M22-S9, M23-S6 and M26-S7.

## 11. Revision after the owner's decisions of 2026-12-11 (OC-1 option A, OC-2)

Source: owner decisions of 2026-12-11 (OC-1, OC-2, Q7a to Q14, OC-16, OC-6 to OC-8, OC-17, OC-18;
[OWNER-DECISIONS-PENDING.md](OWNER-DECISIONS-PENDING.md) Part 5) and the accepted
[../../../design/ROADMAP-v2.md](../../../design/ROADMAP-v2.md) (sections 3, 4, 5, 6 rows 50 to 64,
10.1 to 10.5). Only the repository files changed. **Nothing on GitHub was created, edited, labelled,
commented or closed.** Fresh dry run: [GITHUB-DRY-RUN.md](GITHUB-DRY-RUN.md).

### 11.1 What changed in the manifest

| Change | Detail |
|---|---|
| Five issues added | M22-S8, M22-S9, M23-S6, M26-S7 (text of ROADMAP-v2 section 10.4; OC-1 option A) and OWN-19 "Confirm the Q14 fingerprint display in boards and screens" (M14, P1, XS, estimate 1). OWN-19 is an owner-action card: Q14 is decided, and the card checks that board `V2-Web-Add-Machine` (which conflicts with Q14) and the M14 to M16 screens follow it (OWNER-DECISIONS-PENDING.md section 5.6) |
| Dependencies added | OWN-19 to M14-S5, M15-S3 and M16-S3 (ROADMAP-v2 section 4 row "Q11, Q14": Q14 before the M14 registry and pairing screens, M15 vault onboarding and M16 enrollment) |
| Titles corrected before creation | OWN-05 (B1 needs dedicated disposable Linux and Windows staging, OC-7; B2 may run in ephemeral, secret-free CI, OC-8); M13-S10 (the shared-OS-user question is decided, OC-16). No existing GitHub issue is retitled beyond section 2 |
| Bodies of 73 manifest issues | Q7a to Q14 written as decided with the date and "owner decision"; OWN-06 records B3 CLOSED; OWN-14 to OWN-18 say each accepted risk keeps its own gate and is reviewed with test evidence. M12: provenance and SBOM acceptance, OC-6 proofs (E2E-25) run in M12, B1 and B2 as M12-S4 release gates with the staging rules, optional herdr-app 0.1.21 work on an isolated branch (OC-17), R6 and R7 drafts not filed automatically (OC-18). M13: a real backup restoration drill, Q8 boundary measurement, Q12, RG-1 to RG-8. M14: SSH fixtures for M15, Q11, Q14, OC-16. M15: depends on the M14 fixtures; no real credential before the vault gates pass. M16: Q7b, Q7c, Q14, verified device attribution. M17: Q12 owner approval, OC-16. M18: the knowledge-node contract. M20: `nas_admin`, a minimal approval control or administrative operations disabled (Q13), capability extensions gated. M21, M24, M27: provider-reported usage only. M26: retrieval on the M18 contract, Q10. The rollback gate RG-1 to RG-8 on M13 to M19, M22, M23 and M26 and on their migrating slices; M28 for migrating fixes. The undrawn screens of ROADMAP-v2 section 10.3 as artifact-first acceptance lines in M14, M15, M16, M17, M22, M24 and M25 and their slices (no extra issues). The list is in the manifest's `revisions` entry |
| Existing-issue updates (section 2) | unchanged, except that the #32 comment text (not yet posted) gains the provider-reported usage rule for M27 |
| Not changed | labels (21), milestone objects (19), the Workflow field, the apply order, every priority, size and estimate of the 174 earlier issues, the E2E register |

### 11.2 Counts after the revision (counted from the manifest, not from the forecast)

| By kind | Issues | Estimate |
|---|---|---|
| milestone | 19 | 122 |
| slice | 109 | 420 |
| security | 4 | 10 |
| release | 1 | 3 |
| e2e | 30 | 30 |
| owner-action | 16 | 16 |
| **Total** | **179** (was 174) | **601** (was 590) |

By priority: P0 48, P1 89, P2 42 (was P0 47, P1 86, P2 41). Per milestone: section 3 (changed rows
M14, M22, M23, M26). GitHub milestone objects to create: 19 (M12 to M30; M27's milestone issue is
the existing #32). The forecast of 2026-12-11 (178 issues, estimate 600, then one more for OWN-19)
matches the count.

After an apply: 59 + 179 = **238 issues and 238 Project 8 cards**, 20 milestone objects, 0 drafts
(section 6, step 7; was 233).

### 11.3 Dependency check (re-run on the revised manifest)

| Check | Result |
|---|---|
| `depends_on` edges | 91 |
| Naming an unknown ID | **0** |
| Pointing to a later milestone | **0** (the conditional OSC 7577 resume of ROADMAP-v2 section 6 row 29 is a gate, not an issue dependency) |
| `Depends on` line of each body equals its `depends_on` list | yes |
| Duplicates (exact, [ID], inside the manifest) | **0**; near-duplicates unchanged: 2 known distinct pairs ([GITHUB-DRY-RUN.md](GITHUB-DRY-RUN.md) section 3) |
| Corrections OR-12 to OR-26 owned by no slice or test card | **none** (was OR-13, OR-17, OR-18, OR-26) |

### 11.4 Apply preconditions (owner decision OC-2, 2026-12-11)

1. The M11 pull request is merged (the bodies cite files on the M11 branch).
2. The owner gives a **separate** apply authorization (OWN-04).
3. `python3 scripts/m11-github-dry-run.py` is run again on the day and ends with "all checks
   passed" and no new issue numbers.

Existing issues, comments, milestones, history and Project 8 cards are preserved: section 6 closes,
deletes and reopens nothing and writes no Status value. The OC-3 proposal (M08 milestone object and
#19) is separate and not part of the apply: [GITHUB-OC3-PROPOSAL.md](GITHUB-OC3-PROPOSAL.md).

### 11.5 NOT CONFIRMED

- Whether the Q14 boards `V2-Eco-SSH-Onboarding` and `V2-Eco-Add-Machine-Once` draw a visual grid
  (OWN-19 carries the check).
- The estimates of the four new slices are the roadmap's (section 10.4); OWN-19's XS is this
  revision's choice under OC-1.
- No apply command was run; the GitHub read of this revision is in GITHUB-DRY-RUN.md.
