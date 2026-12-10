# Milestone 11: GitHub dry run of the M12-M30 plan

**Status: NOT APPLIED. Nothing on GitHub was created, edited, labelled, commented, closed or
deleted.** Written 2026-12-11 (local time; 2026-12-10 UTC) for section 12 of the owner's M11
final-validation prompt: dry-run report, mapping of the open issues, Project 8 preservation.

Inputs: [GITHUB-PLAN.md](GITHUB-PLAN.md), [github-issue-manifest.json](github-issue-manifest.json)
(19 milestones, 174 issues, 21 labels, 12 updates of existing issues),
[../../../design/ROADMAP-v2.md](../../../design/ROADMAP-v2.md) (changed today by commit f8796dd6:
M21, M22, M23 and M26), the owner's card rule (every Project 8 card is a real issue with an `[ID]`
title; never a draft). Branch `milestone/m11-architecture`, HEAD a32bd4a6 plus the uncommitted
edits listed in section 4.4.

How it was made (read-only on GitHub):

- 2026-12-10T21:58:35Z: `gh issue list --state all -L 1000 --json ...`, `gh api
  repos/<repo>/milestones?state=all&per_page=100`, `gh label list -L 500`, `gh api
  repos/<repo>/labels?per_page=100` (20), `gh project field-list 8`, `gh project item-list 8 -L
  1000`, `gh project view 8`, `gh pr list --state all`, `gh release list`. Raw answers are kept in
  the M11 scratchpad folder `final/github-dryrun/` (outside the repository).
- 2026-12-10T22:06:21Z: `python3 scripts/m11-github-dry-run.py` (live gh, read-only), exit 0,
  "all checks passed". The tables of sections 1, 2.1 to 2.7, 3.1, 3.2 and 4.1 are its output, unedited except for heading
  levels.
- 2026-12-10T22:06:59Z: a local rehearsal of the apply commands of GITHUB-PLAN.md section 6
  against a fake `gh` (section 2.8). No real `gh` was reachable in that run.

## 1. GitHub now

Read 2026-12-10T22:06:21 UTC from live gh (read-only).

| Item | Now | At the plan | Change |
|---|---|---|---|
| Issues | 59 | 59 | none |
| Open issues | 12 | 12 | none |
| Closed issues | 47 | 47 | none |
| Highest issue number | 61 | 61 | none |
| Milestone objects | 1 | 1 | none |
| Labels | 20 | 21 (stated; no list was saved) | **differs** |
| Project 8 items | 59 | 59 | none |

Issues created since the plan (number above #61): **none**

Milestone objects:

| # | Title | State | Open | Closed | Due |
|---|---|---|---|---|---|
| 1 | M08 Unified ecosystem Hub (0.8.0) | open | 0 | 32 | none |

Labels: `accessibility`, `bug`, `documentation`, `duplicate`, `enhancement`, `good first issue`, `help wanted`, `invalid`, `m08`, `m08-s14`, `owner-action`, `priority:P0`, `priority:P1`, `question`, `security`, `type:milestone`, `type:release`, `type:slice`, `type:test`, `wontfix`

Project 8 fields with options or values:

| Field | Type | Options |
|---|---|---|
| Status | SingleSelectField | Backlog, Ready, In progress, In review, Done |
| Priority | SingleSelectField | P0, P1, P2 |
| Size | SingleSelectField | XS, S, M, L, XL |
| Estimate | Field | (free value) |
| Start date | Field | (free value) |
| Target date | Field | (free value) |

Project 8 items per Status: Backlog 11, Done 47, In progress 1

Draft or non-issue items: 0

Also read (not in the script):

| Item | Now |
|---|---|
| Pull requests | 16, all merged, none open (`gh pr list --state all`) |
| Releases | 10; latest v0.12.0, 2026-12-10 (`gh release list`) |
| Project 8 | "OpTermix Project", private, 18 fields, 59 items (`gh project view 8`) |
| Issue and pull request numbers | issues #3-#61, pull requests #1, #2 and #62-#75; the next number GitHub gives is #76, so the 174 new issues would be about #76-#249 if nothing else is created first |

**Changes since the plan:** none in issues (no number above #61; titles, states, labels and
milestones of all 59 equal the stage G read), none in the milestone object, none in Project 8
(the same 59 items with the same Status, Priority, Size and Estimate; compared with the stage G
file `stageG/project8.json`). One difference: GitHub shows **20 labels**, GITHUB-PLAN.md section 1
says 21. No label list was saved at the plan, so whether one was removed or the count was wrong is
NOT CONFIRMED. It changes nothing in the plan: all 21 labels it creates are new.

## 2. What applying the manifest would do (NOT APPLIED)

Order (GITHUB-PLAN.md section 6): step 0 checks, 1 labels, 2 milestones, 3 Project field, 4 existing issues, 5 new issues and their Project 8 cards, 6 Workflow on existing cards, 7 verify.

### 2.1 Labels to create (21)

| Name | Color | Description |
|---|---|---|
| `m11` | #1d76db | Milestone M11 |
| `m12` | #1d76db | Milestone M12 |
| `m13` | #1d76db | Milestone M13 |
| `m14` | #1d76db | Milestone M14 |
| `m15` | #1d76db | Milestone M15 |
| `m16` | #1d76db | Milestone M16 |
| `m17` | #1d76db | Milestone M17 |
| `m18` | #1d76db | Milestone M18 |
| `m19` | #1d76db | Milestone M19 |
| `m20` | #1d76db | Milestone M20 |
| `m21` | #1d76db | Milestone M21 |
| `m22` | #1d76db | Milestone M22 |
| `m23` | #1d76db | Milestone M23 |
| `m24` | #1d76db | Milestone M24 |
| `m25` | #1d76db | Milestone M25 |
| `m26` | #1d76db | Milestone M26 |
| `m27` | #1d76db | Milestone M27 |
| `m28` | #1d76db | Milestone M28 |
| `m29` | #1d76db | Milestone M29 |
| `m30` | #1d76db | Milestone M30 |
| `priority:P2` | #b60205 | Priority P2 |

### 2.2 Milestone objects to create (19)

| Key | Title | Due date | State |
|---|---|---|---|
| M12 | M12 Upstream runtime, backend rebranding and compatibility migration | none | open |
| M13 | M13 PostgreSQL, identity and tenant data foundation | none | open |
| M14 | M14 Authorization engine, machine registry and authorization-aware sync | none | open |
| M15 | M15 SSH credential vault and passwordless access | none | open |
| M16 | M16 Connector relay, headless enrollment and event envelope | none | open |
| M17 | M17 Multi-user management, invitations and client workspaces | none | open |
| M18 | M18 Centralized event store and security audit engine | none | open |
| M19 | M19 Command auditing and terminal session recording | none | open |
| M20 | M20 NAS management and infrastructure observability | none | open |
| M21 | M21 Provider adapters, AI prompt history and usage capture | none | open |
| M22 | M22 Distributed tasks, delegation, workflow DAG and approval core | none | open |
| M23 | M23 Human approvals, recovery, templates and analytics | none | open |
| M24 | M24 Angular web and Rust desktop integration | none | open |
| M25 | M25 Android, iOS, macOS and tablet feature completion | none | open |
| M26 | M26 OpTermix memory, semantic search, Second Brain and MCP | none | open |
| M27 | M27 Wear OS companion and agent monitoring | none | open |
| M28 | M28 Security hardening, performance and disaster recovery | none | open |
| M29 | M29 Complete ecosystem integration and acceptance testing | none | open |
| M30 | M30 Signed production distribution and release | none | open |

### 2.3 Project 8 field

Create `Workflow` (SINGLE_SELECT) with options: Backlog, Ready, In progress, Review, Testing, Blocked, Verified, Done. Status, Priority, Size and Estimate are used as they are; their options are not changed.

### 2.4 Existing issues to update (12 entries)

| # | Current title (live) | Current milestone | Current labels | Proposed title | Proposed milestone | Labels + / - | Comment |
|---|---|---|---|---|---|---|---|
| #19 | [M10] Android | none | type:milestone | (unchanged) | (unchanged) | (none) | no |
| #20 | [M13] Customization | none | type:milestone | [M24-S5] Customization: layouts, themes and mods | M24 Angular web and Rust desktop integration | +m24 +type:slice -type:milestone | no |
| #21 | [M14] Launch / commercial (M14–M15) | none | type:milestone | [M30-S5] Launch / commercial: store listings, pricing, licensing review | M30 Signed production distribution and release | +m30 +type:slice -type:milestone | no |
| #24 | [TEST-02] Test remote delegation and remote agent detection (--on) | none | type:test | (unchanged) | M22 Distributed tasks, delegation, workflow DAG and approval core | +m22 | no |
| #25 | [TEST-03] Test GitHub Copilot CLI as an agent | none | type:test | (unchanged) | M21 Provider adapters, AI prompt history and usage capture | +m21 | no |
| #26 | [TEST-04] Live disconnect / reconnect test | none | type:test | (unchanged) | M14 Authorization engine, machine registry and authorization-aware sync | +m14 | no |
| #27 | [TEST-05] Uninstall, DPI scaling and reboot checks | none | type:test | (unchanged) | M12 Upstream runtime, backend rebranding and compatibility migration | +m12 | no |
| #28 | [TEST-06] Android dynamic analysis | none | type:test | (unchanged) | M25 Android, iOS, macOS and tablet feature completion | +m25 | no |
| #29 | [REL-02] Code signing for the Windows installer | none | type:release | (unchanged) | M30 Signed production distribution and release | +m30 | no |
| #32 | [M11] OpTermix Wear (Wear OS) | none | type:milestone | [M27] OpTermix Wear (Wear OS) | M27 Wear OS companion and agent monitoring | +m27 | yes (2593 chars) |
| #33 | [M12] iOS | none | type:milestone | [M25-S3] iOS app (native client of the Hub) | M25 Android, iOS, macOS and tablet feature completion | +m25 +type:slice -type:milestone | no |
| #58 | [TEST-07] Real-device checks: iPhone/Safari, installed PWA, Firefox/WebKit | none | type:test | (unchanged) | M25 Android, iOS, macOS and tablet feature completion | +m25 | no |

### 2.5 New issues to create, each added to Project 8 as an issue card (174)

| # | ID | Title | Milestone | Labels | P | Size | Est | Status | Depends on |
|---|---|---|---|---|---|---|---|---|---|
| 1 | M11 | [M11] Master architecture reconciliation, artifact-first design and upstream audit | none | type:milestone, m11, priority:P0 | P0 | XL | 8 | In progress | — |
| 2 | M12 | [M12] Upstream runtime, backend rebranding and compatibility migration | M12 | type:milestone, m12, priority:P0 | P0 | L | 5 | Backlog | — |
| 3 | M13 | [M13] PostgreSQL, identity and tenant data foundation | M13 | type:milestone, m13, priority:P0 | P0 | XL | 8 | Backlog | — |
| 4 | M14 | [M14] Authorization engine, machine registry and authorization-aware sync | M14 | type:milestone, m14, priority:P0 | P0 | XL | 8 | Backlog | — |
| 5 | M15 | [M15] SSH credential vault and passwordless access | M15 | type:milestone, m15, priority:P1 | P1 | L | 5 | Backlog | — |
| 6 | M16 | [M16] Connector relay, headless enrollment and event envelope | M16 | type:milestone, m16, priority:P1 | P1 | XL | 8 | Backlog | — |
| 7 | M17 | [M17] Multi-user management, invitations and client workspaces | M17 | type:milestone, m17, priority:P1 | P1 | L | 5 | Backlog | — |
| 8 | M18 | [M18] Centralized event store and security audit engine | M18 | type:milestone, m18, priority:P1 | P1 | L | 5 | Backlog | — |
| 9 | M19 | [M19] Command auditing and terminal session recording | M19 | type:milestone, m19, priority:P1 | P1 | XL | 8 | Backlog | — |
| 10 | M20 | [M20] NAS management and infrastructure observability | M20 | type:milestone, m20, priority:P2 | P2 | L | 5 | Backlog | — |
| 11 | M21 | [M21] Provider adapters, AI prompt history and usage capture | M21 | type:milestone, m21, priority:P1 | P1 | XL | 8 | Backlog | — |
| 12 | M22 | [M22] Distributed tasks, delegation, workflow DAG and approval core | M22 | type:milestone, m22, priority:P1 | P1 | XL | 8 | Backlog | — |
| 13 | M23 | [M23] Human approvals, recovery, templates and analytics | M23 | type:milestone, m23, priority:P1 | P1 | L | 5 | Backlog | — |
| 14 | M24 | [M24] Angular web and Rust desktop integration | M24 | type:milestone, m24, priority:P1 | P1 | XL | 8 | Backlog | — |
| 15 | M25 | [M25] Android, iOS, macOS and tablet feature completion | M25 | type:milestone, m25, priority:P2 | P2 | XL | 8 | Backlog | — |
| 16 | M26 | [M26] OpTermix memory, semantic search, Second Brain and MCP | M26 | type:milestone, m26, priority:P2 | P2 | L | 5 | Backlog | — |
| 17 | M28 | [M28] Security hardening, performance and disaster recovery | M28 | type:milestone, m28, priority:P0 | P0 | L | 5 | Backlog | — |
| 18 | M29 | [M29] Complete ecosystem integration and acceptance testing | M29 | type:milestone, m29, priority:P0 | P0 | L | 5 | Backlog | — |
| 19 | M30 | [M30] Signed production distribution and release | M30 | type:milestone, m30, priority:P1 | P1 | L | 5 | Backlog | — |
| 20 | M12-S1 | [M12-S1] Upstream lock file and pin check | M12 | type:slice, m12, priority:P0 | P0 | L | 5 | Backlog | — |
| 21 | M12-S2 | [M12-S2] Pinned core install and update paths (no floating latest) | M12 | type:slice, m12, priority:P0 | P0 | M | 3 | Backlog | M12-S1 |
| 22 | M12-S3 | [M12-S3] Upstream monitor, compatibility, core-integration and release-validation workflows | M12 | type:slice, m12, priority:P1 | P1 | L | 5 | Backlog | M12-S1 |
| 23 | M12-S4 | [M12-S4] Adopt herdr-core 0.1.23 behind tests T1-T6 and W1 | M12 | type:slice, m12, priority:P1 | P1 | L | 5 | Backlog | M12-S3, OWN-05 |
| 24 | M12-S5 | [M12-S5] Backend rebranding release R1 | M12 | type:slice, m12, priority:P1 | P1 | L | 5 | Backlog | M12-S1 |
| 25 | M12-S6 | [M12-S6] Backend rebranding release R2 and the opx name | M12 | type:slice, m12, priority:P2 | P2 | M | 3 | Backlog | M12-S5 |
| 26 | M12-S7 | [M12-S7] Settings > Updates > Runtime & Dependencies | M12 | type:slice, m12, priority:P2 | P2 | M | 3 | Backlog | M12-S1 |
| 27 | M12-S8 | [M12-S8] Hand-run Hub and desktop suites in CI | M12 | type:slice, m12, priority:P1 | P1 | M | 3 | Backlog | — |
| 28 | SEC-12 | [SEC-12] Blocking dependency scanning and an SBOM for every lockfile | M12 | security, type:slice, m12, priority:P0 | P0 | M | 3 | Backlog | — |
| 29 | SEC-13 | [SEC-13] Decide open item 27(h): repository config runs a program at a non-dot path | M12 | security, type:slice, m12, priority:P1 | P1 | S | 1 | Backlog | — |
| 30 | M13-S1 | [M13-S1] PostgreSQL with pgvector in the default Compose deployment | M13 | type:slice, m13, priority:P0 | P0 | M | 3 | Backlog | — |
| 31 | M13-S2 | [M13-S2] Schemas, roles, forced row-level security and composite tenant keys | M13 | type:slice, m13, priority:P0 | P0 | L | 5 | Backlog | M13-S1 |
| 32 | M13-S3 | [M13-S3] Identity and tenancy data: people, sessions, organizations, clients, workspaces, projects | M13 | type:slice, m13, priority:P0 | P0 | L | 5 | Backlog | M13-S2, OWN-07, OWN-12 |
| 33 | M13-S4 | [M13-S4] SQLite to PostgreSQL importer and staged cutover | M13 | type:slice, m13, priority:P0 | P0 | XL | 8 | Backlog | M13-S3 |
| 34 | M13-S5 | [M13-S5] Rollback drill and point-in-time recovery | M13 | type:slice, m13, priority:P0 | P0 | L | 5 | Backlog | M13-S4, M13-S7 |
| 35 | M13-S6 | [M13-S6] Minimal hash-chained security audit and audit/pairing retention | M13 | type:slice, m13, priority:P0 | P0 | M | 3 | Backlog | M13-S2, OWN-08 |
| 36 | M13-S7 | [M13-S7] Scheduled encrypted backups with separate keys | M13 | type:slice, m13, priority:P0 | P0 | L | 5 | Backlog | M13-S1 |
| 37 | M13-S8 | [M13-S8] TOTP and recovery codes | M13 | type:slice, m13, priority:P1 | P1 | M | 3 | Backlog | M13-S3 |
| 38 | M13-S9 | [M13-S9] Knowledge schema fields and the GIN-under-RLS pattern (F2) | M13 | type:slice, m13, priority:P2 | P2 | S | 1 | Backlog | M13-S2 |
| 39 | M13-S10 | [M13-S10] Decide how people sharing the Hub OS user are separated | M13 | type:slice, m13, priority:P1 | P1 | S | 1 | Backlog | — |
| 40 | M14-S1 | [M14-S1] Authorization engine: roles and the seven-step chain | M14 | type:slice, m14, priority:P0 | P0 | XL | 8 | Backlog | — |
| 41 | M14-S2 | [M14-S2] Machine grants and capabilities | M14 | type:slice, m14, priority:P0 | P0 | L | 5 | Backlog | M14-S1, OWN-13 |
| 42 | M14-S3 | [M14-S3] Audience filtering for sync events, counts and snapshots | M14 | type:slice, m14, priority:P0 | P0 | L | 5 | Backlog | M14-S1 |
| 43 | M14-S4 | [M14-S4] Durable sync: event log, cursors, snapshot recovery, offline-queue rules | M14 | type:slice, m14, priority:P0 | P0 | L | 5 | Backlog | M14-S3 |
| 44 | M14-S5 | [M14-S5] Machine registry v2 with add-machine on desktop and Android | M14 | type:slice, m14, priority:P1 | P1 | L | 5 | Backlog | M14-S2 |
| 45 | M14-S6 | [M14-S6] Revocation propagation within 5 s (30 s maximum) | M14 | type:slice, m14, priority:P0 | P0 | M | 3 | Backlog | M14-S1, OWN-11 |
| 46 | M14-S7 | [M14-S7] Close the v1 machine routes | M14 | type:slice, m14, priority:P0 | P0 | S | 1 | Backlog | M14-S1 |
| 47 | M14-S8 | [M14-S8] Grant checks on terminal streams and Files/Git | M14 | type:slice, m14, priority:P0 | P0 | M | 3 | Backlog | M14-S2 |
| 48 | M15-S1 | [M15-S1] Vault process, KEK and recovery kit | M15 | type:slice, m15, priority:P0 | P0 | L | 5 | Backlog | OWN-15 |
| 49 | M15-S2 | [M15-S2] Key generation, explicit-selection import and SSH config import | M15 | type:slice, m15, priority:P1 | P1 | L | 5 | Backlog | M15-S1 |
| 50 | M15-S3 | [M15-S3] Password onboarding, host keys, rotation, revocation, jump hosts | M15 | type:slice, m15, priority:P1 | P1 | L | 5 | Backlog | M15-S1 |
| 51 | M15-S4 | [M15-S4] Mode A with a lent credential and scoped SSH agent socket | M15 | type:slice, m15, priority:P1 | P1 | M | 3 | Backlog | M15-S3 |
| 52 | M15-S5 | [M15-S5] Vault use screens on web, desktop and Android | M15 | type:slice, m15, priority:P2 | P2 | M | 3 | Backlog | M15-S4 |
| 53 | M16-S1 | [M16-S1] Enrollment requests, single-use tokens and Admin approval | M16 | type:slice, m16, priority:P1 | P1 | L | 5 | Backlog | — |
| 54 | M16-S2 | [M16-S2] optermix-agent headless mode with its own machine key | M16 | type:slice, m16, priority:P1 | P1 | L | 5 | Backlog | M16-S1, OWN-07 |
| 55 | M16-S3 | [M16-S3] 128-bit fingerprints with full public-key pinning | M16 | type:slice, m16, priority:P1 | P1 | M | 3 | Backlog | M16-S1 |
| 56 | M16-S4 | [M16-S4] Mode B connector relay to allow-listed targets | M16 | type:slice, m16, priority:P1 | P1 | L | 5 | Backlog | M16-S2 |
| 57 | M16-S5 | [M16-S5] Event envelope v1 and idempotent ingestion endpoint | M16 | type:slice, m16, priority:P1 | P1 | L | 5 | Backlog | OWN-18 |
| 58 | M16-S6 | [M16-S6] Bounded leases and fail-closed behaviour | M16 | type:slice, m16, priority:P1 | P1 | M | 3 | Backlog | M16-S2 |
| 59 | M17-S1 | [M17-S1] Invitations and membership management | M17 | type:slice, m17, priority:P1 | P1 | M | 3 | Backlog | — |
| 60 | M17-S2 | [M17-S2] Organization switcher and independent client organizations | M17 | type:slice, m17, priority:P1 | P1 | L | 5 | Backlog | M17-S1 |
| 61 | M17-S3 | [M17-S3] Per-person devices and Admin approval of members' devices | M17 | type:slice, m17, priority:P1 | P1 | M | 3 | Backlog | M17-S1, OWN-17 |
| 62 | M17-S4 | [M17-S4] Passkeys (WebAuthn) | M17 | type:slice, m17, priority:P1 | P1 | M | 3 | Backlog | — |
| 63 | M17-S5 | [M17-S5] Policy store v1 | M17 | type:slice, m17, priority:P1 | P1 | M | 3 | Backlog | — |
| 64 | M17-S6 | [M17-S6] Admin API and client workspace administration screens | M17 | type:slice, m17, priority:P2 | P2 | M | 3 | Backlog | M17-S2 |
| 65 | M18-S1 | [M18-S1] Event catalogue and ingestion pipeline (activity worker) | M18 | type:slice, m18, priority:P1 | P1 | L | 5 | Backlog | — |
| 66 | M18-S2 | [M18-S2] Activity store with partitions and filtered queries | M18 | type:slice, m18, priority:P1 | P1 | L | 5 | Backlog | M18-S1, OWN-09 |
| 67 | M18-S3 | [M18-S3] Full security audit log, Auditor queries, old rows migrated | M18 | type:slice, m18, priority:P1 | P1 | M | 3 | Backlog | M18-S1 |
| 68 | M18-S4 | [M18-S4] Retention, deletion propagation and controlled exports | M18 | type:slice, m18, priority:P1 | P1 | L | 5 | Backlog | M18-S2, OWN-08 |
| 69 | M18-S5 | [M18-S5] File and Git activity events | M18 | type:slice, m18, priority:P2 | P2 | S | 1 | Backlog | M18-S1 |
| 70 | M18-S6 | [M18-S6] Clock-skew and gap detection | M18 | type:slice, m18, priority:P2 | P2 | S | 1 | Backlog | M18-S1 |
| 71 | M19-S1 | [M19-S1] Shell integration hooks with local redaction and outbox | M19 | type:slice, m19, priority:P1 | P1 | L | 5 | Backlog | OWN-18 |
| 72 | M19-S2 | [M19-S2] Output-only recorder and recording service | M19 | type:slice, m19, priority:P1 | P1 | L | 5 | Backlog | M19-S3, M19-S5 |
| 73 | M19-S3 | [M19-S3] Encrypted object storage | M19 | type:slice, m19, priority:P1 | P1 | M | 3 | Backlog | — |
| 74 | M19-S4 | [M19-S4] Redaction service with a measured miss rate | M19 | type:slice, m19, priority:P0 | P0 | M | 3 | Backlog | — |
| 75 | M19-S5 | [M19-S5] Recording consent, indicator, policies and privacy text change | M19 | type:slice, m19, priority:P0 | P0 | M | 3 | Backlog | — |
| 76 | M19-S6 | [M19-S6] Web player and asciinema export | M19 | type:slice, m19, priority:P2 | P2 | M | 3 | Backlog | M19-S2 |
| 77 | M20-S1 | [M20-S1] Read-only NAS collectors | M20 | type:slice, m20, priority:P2 | P2 | L | 5 | Backlog | — |
| 78 | M20-S2 | [M20-S2] NAS capability matrix with sources | M20 | type:slice, m20, priority:P2 | P2 | S | 1 | Backlog | — |
| 79 | M20-S3 | [M20-S3] NAS administrative actions with nas_admin, approval and step-up | M20 | type:slice, m20, priority:P2 | P2 | M | 3 | Backlog | M20-S1 |
| 80 | M20-S4 | [M20-S4] NAS screens | M20 | type:slice, m20, priority:P2 | P2 | M | 3 | Backlog | M20-S1 |
| 81 | M21-S1 | [M21-S1] Provider registry with per-version capability declarations | M21 | type:slice, m21, priority:P1 | P1 | M | 3 | Backlog | — |
| 82 | M21-S2 | [M21-S2] Provider adapters for Claude Code, Codex, Antigravity, OpenCode, Gemini CLI and Craft Anything | M21 | type:slice, m21, priority:P1 | P1 | XL | 8 | Backlog | M21-S1 |
| 83 | M21-S3 | [M21-S3] AI prompt, tool-call and outcome capture under redaction | M21 | type:slice, m21, priority:P1 | P1 | L | 5 | Backlog | M21-S2 |
| 84 | M21-S4 | [M21-S4] Usage and rate-limit capture where supported | M21 | type:slice, m21, priority:P2 | P2 | M | 3 | Backlog | M21-S2 |
| 85 | M21-S5 | [M21-S5] Agent Dashboard with evidence links | M21 | type:slice, m21, priority:P2 | P2 | M | 3 | Backlog | M21-S1 |
| 86 | M22-S1 | [M22-S1] Task store and queue with twelve states | M22 | type:slice, m22, priority:P1 | P1 | L | 5 | Backlog | — |
| 87 | M22-S2 | [M22-S2] Scheduler: machine selection, availability, timeouts | M22 | type:slice, m22, priority:P1 | P1 | M | 3 | Backlog | M22-S1 |
| 88 | M22-S3 | [M22-S3] Workflow DAG, delegation, parallel and sequential steps | M22 | type:slice, m22, priority:P1 | P1 | L | 5 | Backlog | M22-S1 |
| 89 | M22-S4 | [M22-S4] Execution leases, fencing tokens and reconcile-before-retry | M22 | type:slice, m22, priority:P0 | P0 | L | 5 | Backlog | M22-S1 |
| 90 | M22-S5 | [M22-S5] Approval service core: scope, expiry, deny by default | M22 | type:slice, m22, priority:P0 | P0 | M | 3 | Backlog | M22-S1 |
| 91 | M22-S6 | [M22-S6] Worktree isolation for coding tasks | M22 | type:slice, m22, priority:P1 | P1 | M | 3 | Backlog | M22-S1 |
| 92 | M22-S7 | [M22-S7] Workflow launch from web and Android | M22 | type:slice, m22, priority:P1 | P1 | M | 3 | Backlog | M22-S3 |
| 93 | SEC-14 | [SEC-14] Containment of repository content and prompt injection in automated tasks | M22 | security, type:slice, m22, priority:P0 | P0 | M | 3 | Backlog | OWN-18 |
| 94 | M23-S1 | [M23-S1] Checkpoints and recovery after Hub restart | M23 | type:slice, m23, priority:P1 | P1 | L | 5 | Backlog | — |
| 95 | M23-S2 | [M23-S2] Approval inbox on web, desktop and Android | M23 | type:slice, m23, priority:P1 | P1 | M | 3 | Backlog | — |
| 96 | M23-S3 | [M23-S3] Workflow templates | M23 | type:slice, m23, priority:P2 | P2 | M | 3 | Backlog | — |
| 97 | M23-S4 | [M23-S4] Workflow analytics and history | M23 | type:slice, m23, priority:P2 | P2 | M | 3 | Backlog | — |
| 98 | M23-S5 | [M23-S5] Failure and retry management screens | M23 | type:slice, m23, priority:P2 | P2 | S | 1 | Backlog | M23-S1 |
| 99 | M24-S1 | [M24-S1] Web screens for every new module | M24 | type:slice, m24, priority:P1 | P1 | XL | 8 | Backlog | — |
| 100 | M24-S2 | [M24-S2] Native remote terminals in the Windows and Linux desktop apps | M24 | type:slice, m24, priority:P1 | P1 | XL | 8 | Backlog | — |
| 101 | M24-S3 | [M24-S3] Desktop Hub integration with local mode preserved | M24 | type:slice, m24, priority:P1 | P1 | M | 3 | Backlog | M24-S2 |
| 102 | M24-S4 | [M24-S4] opx CLI functions | M24 | type:slice, m24, priority:P2 | P2 | M | 3 | Backlog | — |
| 103 | M25-S1 | [M25-S1] Android parity: start, Files, Git, tasks, approval inbox | M25 | type:slice, m25, priority:P2 | P2 | L | 5 | Backlog | — |
| 104 | M25-S2 | [M25-S2] Apple developer setup, test signing and macOS CI runner | M25 | type:slice, m25, priority:P2 | P2 | M | 3 | Backlog | — |
| 105 | M25-S4 | [M25-S4] macOS desktop app | M25 | type:slice, m25, priority:P2 | P2 | XL | 8 | Backlog | M25-S2 |
| 106 | M25-S5 | [M25-S5] Tablet layouts for Android and iPad | M25 | type:slice, m25, priority:P2 | P2 | M | 3 | Backlog | — |
| 107 | M25-S6 | [M25-S6] Start the Play closed-test track | M25 | type:slice, m25, priority:P2 | P2 | S | 1 | Backlog | — |
| 108 | M26-S1 | [M26-S1] Indexer with permissions on every chunk | M26 | type:slice, m26, priority:P2 | P2 | L | 5 | Backlog | OWN-10 |
| 109 | M26-S2 | [M26-S2] Hybrid search filtered before ranking | M26 | type:slice, m26, priority:P2 | P2 | L | 5 | Backlog | M26-S1 |
| 110 | M26-S3 | [M26-S3] Journals and summaries linked to sources | M26 | type:slice, m26, priority:P2 | P2 | M | 3 | Backlog | M26-S2 |
| 111 | M26-S4 | [M26-S4] Knowledge API, webhooks and exports | M26 | type:slice, m26, priority:P2 | P2 | M | 3 | Backlog | M26-S2 |
| 112 | M26-S5 | [M26-S5] Read-only MCP server | M26 | type:slice, m26, priority:P2 | P2 | M | 3 | Backlog | M26-S2 |
| 113 | M26-S6 | [M26-S6] Optional local model runtime | M26 | type:slice, m26, priority:P2 | P2 | S | 1 | Backlog | — |
| 114 | M27-S1 | [M27-S1] Wear OS app: notifications, status and counters | M27 | type:slice, m27, priority:P2 | P2 | L | 5 | Backlog | — |
| 115 | M27-S2 | [M27-S2] Scoped approvals on the watch | M27 | type:slice, m27, priority:P2 | P2 | M | 3 | Backlog | M27-S1 |
| 116 | M27-S3 | [M27-S3] Complications, Tiles and optional watch face | M27 | type:slice, m27, priority:P2 | P2 | M | 3 | Backlog | M27-S1 |
| 117 | M28-S1 | [M28-S1] Threat rows T1-T16 with recorded passes on the release tree | M28 | type:slice, m28, priority:P0 | P0 | L | 5 | Backlog | — |
| 118 | M28-S2 | [M28-S2] Performance measurement of the engineering targets | M28 | type:slice, m28, priority:P1 | P1 | M | 3 | Backlog | — |
| 119 | M28-S3 | [M28-S3] Disaster-recovery drills against RPO 15 min and RTO 60 min | M28 | type:slice, m28, priority:P0 | P0 | L | 5 | Backlog | — |
| 120 | M28-S4 | [M28-S4] OpenTelemetry collector | M28 | type:slice, m28, priority:P2 | P2 | M | 3 | Backlog | — |
| 121 | SEC-15 | [SEC-15] External security review of the release tree | M28 | security, type:slice, m28, priority:P1 | P1 | M | 3 | Backlog | M28-S1 |
| 122 | M29-S1 | [M29-S1] Full end-to-end suite on the release tree | M29 | type:slice, m29, priority:P0 | P0 | XL | 8 | Backlog | — |
| 123 | M29-S2 | [M29-S2] Protocol version negotiation matrix across all clients | M29 | type:slice, m29, priority:P0 | P0 | M | 3 | Backlog | — |
| 124 | M29-S3 | [M29-S3] Platform feature-parity verification | M29 | type:slice, m29, priority:P0 | P0 | L | 5 | Backlog | — |
| 125 | M30-S1 | [M30-S1] Apple signing, notarization and App Store submission | M30 | type:slice, m30, priority:P1 | P1 | L | 5 | Backlog | — |
| 126 | M30-S2 | [M30-S2] Google Play production release | M30 | type:slice, m30, priority:P1 | P1 | M | 3 | Backlog | M25-S6 |
| 127 | M30-S3 | [M30-S3] Linux package signing and repository; Flathub id decision | M30 | type:slice, m30, priority:P1 | P1 | M | 3 | Backlog | — |
| 128 | M30-S4 | [M30-S4] Brand 1.0 items | M30 | type:slice, m30, priority:P1 | P1 | M | 3 | Backlog | — |
| 129 | REL-03 | [REL-03] Publish the signed 1.0 release | M30 | type:release, m30, priority:P0 | P0 | M | 3 | Backlog | M30-S1, M30-S2, M30-S3, M30-S4, M29-S1 |
| 130 | E2E-01 | [E2E-01] Add a machine from Windows and access it from Web | M14 | type:test, m14, priority:P0 | P0 | S | 1 | Backlog | — |
| 131 | E2E-02 | [E2E-02] Add a machine from Android and access it from Linux | M24 | type:test, m24, priority:P1 | P1 | S | 1 | Backlog | — |
| 132 | E2E-03 | [E2E-03] Edit a machine from Web and verify synchronization on all authorized clients | M14 | type:test, m14, priority:P0 | P0 | S | 1 | Backlog | — |
| 133 | E2E-04 | [E2E-04] Configure passwordless SSH once and reuse it across authorized devices | M15 | type:test, m15, priority:P1 | P1 | S | 1 | Backlog | — |
| 134 | E2E-05 | [E2E-05] Enroll a Linux server behind NAT using OpTermix Agent | M16 | type:test, m16, priority:P1 | P1 | S | 1 | Backlog | — |
| 135 | E2E-06 | [E2E-06] Access an authorized client NAS through the centralized Hub | M20 | type:test, m20, priority:P2 | P2 | S | 1 | Backlog | — |
| 136 | E2E-07 | [E2E-07] Start Claude Code from Windows and continue the same session from Android | M21 | type:test, m21, priority:P1 | P1 | S | 1 | Backlog | — |
| 137 | E2E-08 | [E2E-08] Launch a multi-agent workflow from a mobile device | M22 | type:test, m22, priority:P1 | P1 | S | 1 | Backlog | — |
| 138 | E2E-09 | [E2E-09] Run dependent tasks across multiple execution machines | M22 | type:test, m22, priority:P1 | P1 | S | 1 | Backlog | — |
| 139 | E2E-10 | [E2E-10] Verify agent approval authorization and expiration | M23 | type:test, m23, priority:P1 | P1 | S | 1 | Backlog | — |
| 140 | E2E-11 | [E2E-11] Recover task state after Hub restart | M23 | type:test, m23, priority:P1 | P1 | S | 1 | Backlog | — |
| 141 | E2E-12 | [E2E-12] Capture an executed command with timestamp, source device and target machine | M19 | type:test, m19, priority:P1 | P1 | S | 1 | Backlog | — |
| 142 | E2E-13 | [E2E-13] Capture supported AI prompts, tool calls and task outcomes | M21 | type:test, m21, priority:P1 | P1 | S | 1 | Backlog | — |
| 143 | E2E-14 | [E2E-14] Search command history by client, machine, device and date | M19 | type:test, m19, priority:P1 | P1 | S | 1 | Backlog | — |
| 144 | E2E-15 | [E2E-15] Replay an authorized recorded terminal session | M19 | type:test, m19, priority:P1 | P1 | S | 1 | Backlog | — |
| 145 | E2E-16 | [E2E-16] Verify sensitive authentication input is excluded from recordings | M19 | type:test, m19, priority:P1 | P1 | S | 1 | Backlog | — |
| 146 | E2E-17 | [E2E-17] Verify Second Brain retrieves source-linked technical knowledge | M26 | type:test, m26, priority:P2 | P2 | S | 1 | Backlog | — |
| 147 | E2E-18 | [E2E-18] Verify cross-tenant access is denied | M17 | type:test, m17, priority:P1 | P1 | S | 1 | Backlog | — |
| 148 | E2E-19 | [E2E-19] Revoke a paired device and verify active access is removed | M14 | type:test, m14, priority:P0 | P0 | S | 1 | Backlog | — |
| 149 | E2E-20 | [E2E-20] Recover authorized history after temporary network interruption | M18 | type:test, m18, priority:P1 | P1 | S | 1 | Backlog | — |
| 150 | E2E-21 | [E2E-21] Verify reconnect does not replay commands or prompts | M14 | type:test, m14, priority:P0 | P0 | S | 1 | Backlog | — |
| 151 | E2E-22 | [E2E-22] Restore database and recording storage from verified backups | M28 | type:test, m28, priority:P0 | P0 | S | 1 | Backlog | — |
| 152 | E2E-23 | [E2E-23] Upgrade the Core runtime without destructive configuration changes | M12 | type:test, m12, priority:P0 | P0 | S | 1 | Backlog | — |
| 153 | E2E-24 | [E2E-24] Roll back a failed upstream integration | M12 | type:test, m12, priority:P0 | P0 | S | 1 | Backlog | — |
| 154 | E2E-25 | [E2E-25] Upgrade legacy pre-0.9.0 installations to branded OpTermix | M12 | type:test, m12, priority:P0 | P0 | S | 1 | Backlog | — |
| 155 | E2E-26 | [E2E-26] Verify all supported clients negotiate compatible protocol versions | M29 | type:test, m29, priority:P0 | P0 | S | 1 | Backlog | — |
| 156 | E2E-27 | [E2E-27] Validate native desktop remote access without mandatory browser redirection | M24 | type:test, m24, priority:P1 | P1 | S | 1 | Backlog | — |
| 157 | E2E-28 | [E2E-28] Verify local mode remains usable when the Hub is unavailable | M24 | type:test, m24, priority:P1 | P1 | S | 1 | Backlog | — |
| 158 | E2E-29 | [E2E-29] Validate event integrity, retention and export controls | M18 | type:test, m18, priority:P1 | P1 | S | 1 | Backlog | — |
| 159 | E2E-30 | [E2E-30] Verify every supported platform against its feature-parity requirements | M29 | type:test, m29, priority:P0 | P0 | S | 1 | Backlog | — |
| 160 | OWN-04 | [OWN-04] Approve applying the M12-M30 GitHub plan | none | owner-action, priority:P0 | P0 | XS | 1 | Backlog | — |
| 161 | OWN-05 | [OWN-05] Provide a disposable VM or staging machine for herdr-core 0.1.23 tests (B1, B2) | M12 | owner-action, m12, priority:P1 | P1 | S | 1 | Backlog | — |
| 162 | OWN-06 | [OWN-06] Allow a pinned Mermaid renderer for the design diagrams (B3) | M13 | owner-action, m13, priority:P2 | P2 | XS | 1 | Backlog | — |
| 163 | OWN-07 | [OWN-07] Decide Q7: workspace vs space (SC-4), Mode B relay form (SC-5), one library two modes (SC-6) | M13 | owner-action, m13, priority:P1 | P1 | XS | 1 | Backlog | — |
| 164 | OWN-08 | [OWN-08] Decide Q8: retention not named by OD-7 and the audit floor | M13 | owner-action, m13, priority:P1 | P1 | XS | 1 | Backlog | — |
| 165 | OWN-09 | [OWN-09] Decide Q9: personal history across client organizations | M18 | owner-action, m18, priority:P1 | P1 | XS | 1 | Backlog | — |
| 166 | OWN-10 | [OWN-10] Decide Q10: index personal-workspace AI prompt text by default? | M26 | owner-action, m26, priority:P2 | P2 | XS | 1 | Backlog | — |
| 167 | OWN-11 | [OWN-11] Decide Q11: 128-bit fingerprints for device pairing, and from which release | M14 | owner-action, m14, priority:P1 | P1 | XS | 1 | Backlog | — |
| 168 | OWN-12 | [OWN-12] Decide Q12: emergency access approval | M13 | owner-action, m13, priority:P1 | P1 | XS | 1 | Backlog | — |
| 169 | OWN-13 | [OWN-13] Decide Q13: the nas_admin grant | M14 | owner-action, m14, priority:P2 | P2 | XS | 1 | Backlog | — |
| 170 | OWN-14 | [OWN-14] Re-accept AR-2 and AR-7 for the PostgreSQL deployment | M13 | owner-action, m13, priority:P1 | P1 | XS | 1 | Backlog | — |
| 171 | OWN-15 | [OWN-15] Re-accept AR-3 before the vault stores a real credential | M15 | owner-action, m15, priority:P0 | P0 | XS | 1 | Backlog | — |
| 172 | OWN-16 | [OWN-16] Decide AR-1: TLS terminator trust for all tenants | M16 | owner-action, m16, priority:P1 | P1 | XS | 1 | Backlog | — |
| 173 | OWN-17 | [OWN-17] Re-accept AR-4: Admins approve members' devices | M17 | owner-action, m17, priority:P1 | P1 | XS | 1 | Backlog | — |
| 174 | OWN-18 | [OWN-18] Decide proposed accepted risks AR-8 to AR-11 | M16 | owner-action, m16, priority:P1 | P1 | XS | 1 | Backlog | — |

### 2.6 Project 8 cards

- add 174 new issue cards (never drafts), each with Priority, Size, Estimate, Status and Workflow set
- set the new Workflow field on the 59 existing cards, mirrored from Status (In review -> Review, other values unchanged); Status itself is not written

### 2.7 Totals

| Kind of write | Count |
|---|---|
| Labels created | 21 |
| Milestone objects created | 19 |
| Project 8 fields created | 1 |
| Existing issues retitled | 4 |
| Existing issues given a milestone | 11 |
| Existing issues with label changes | 11 |
| Comments added to existing issues | 1 |
| Existing-issue entries with no change | 1 |
| New issues created | 174 (e2e 30, milestone 19, owner-action 15, release 1, security 4, slice 105) |
| New Project 8 issue cards | 174 |
| Workflow values set on existing cards | 59 |
| Existing issues closed, deleted or with Status changed | 0 |

New issues by priority: P0 47, P1 86, P2 41; estimate total 590.

After apply (expected): 233 issues, 20 milestone objects, 233 Project 8 items, 0 drafts.

### 2.8 Rehearsal of the apply commands against a fake gh

The bash block of GITHUB-PLAN.md section 6 was extracted and run with `PATH` starting at a fake
`gh` that only logs calls and answers from the saved JSON (`env -i`, `GH_TOKEN=invalid`,
`GH_HOST=example.invalid`, an empty `GH_CONFIG_DIR`; the run aborts if `command -v gh` is not the
fake). This tests the order, the loops and the counts of the script, not GitHub.

| Version of section 6 | Exit | Writes it would make |
|---|---|---|
| As committed in 3bbe0369 | **1, stops after step 4** | 21 labels, 19 milestones, 1 field, 11 issue edits, 1 comment; **no issue created** |
| As fixed today (section 4.4) | 0 | 21 labels, 19 milestones, 1 field, 11 issue edits, 1 comment, 174 issues, 174 card adds, 929 card field edits (174 x 5 + 59 Workflow values) |

In the fixed run, step 0 printed exactly `M11 M12 M13 M14` (the expected collisions before the
retitles), step 7 printed 233 issues and 0 non-issue cards, and every edit on an existing card
(59) set only the Workflow field; no edit on an existing card wrote Status, Priority, Size or
Estimate. The fake does not model milestone creation for step 7's count, so "20 milestone objects"
is not shown by the rehearsal.

## 3. Duplicate check and Project 8 preservation

### 3.1 Duplicates against GitHub now

| Check | Result |
|---|---|
| Exact title duplicates, normalized text without [ID] (new vs existing) | **0** |
| [ID] collisions before step 4 | [M11] #32, [M12] #33, [M13] #20, [M14] #21 |
| [ID] collisions after step 4 | **0** |
| Retitled IDs (M24-S5, M30-S5, M27, M25-S3) used by a new issue or another existing issue | **0** |
| Duplicate titles or IDs inside the manifest | **0** |
| Near-duplicate titles (similarity of normalized text >= 0.75) | 2 pair(s), listed below |
| `depends_on` naming an unknown ID | **0** |
| `depends_on` pointing to a later milestone | **0** |

Near-duplicates:

| New ID | Compared with | Its title | Similarity |
|---|---|---|---|
| E2E-01 | E2E-02 | [E2E-02] Add a machine from Android and access it from Linux | 0.84 |
| M15-S5 | M23-S2 | [M23-S2] Approval inbox on web, desktop and Android | 0.75 |

The two near-duplicates are distinct tests or slices (Android to Linux against Windows to Web;
vault screens against the approval inbox). Neither matches an existing issue.

Subjects that overlap on purpose: the new issues point to the existing issue instead of copying it.

| Existing issue | Subject | New issue that refers to it | Duplicate created? |
|---|---|---|---|
| #24 [TEST-02] | remote delegation | M22, M22-S3 body "(#24)" | no |
| #25 [TEST-03] | GitHub Copilot CLI | M21, M21-S2 body | no |
| #26 [TEST-04] | disconnect / reconnect | M14 body; E2E-21 is a different test (no replay) | no |
| #27 [TEST-05] | uninstall, DPI, reboot | M12 body | no |
| #28 [TEST-06], #58 [TEST-07] | Android analysis; real devices | M25 body (M24 for desktop browsers) | no |
| #29 [REL-02] | Windows signing | M30 body; M30-S3 is Linux signing | no |
| #32 [M11] Wear OS | Wear OS | becomes `[M27]`; M27-S1 to S3 are its slices; **no new `[M27]` issue** | no |
| #33 [M12] iOS | iOS | becomes `[M25-S3]`; the manifest has no other M25-S3 | no |
| #20 [M13], #21 [M14] | customization; launch | become `[M24-S5]`, `[M30-S5]` | no |
| #19 [M10] Android | M10 | listed, no change; remaining parity is M25-S1 | no |

### 3.2 Every existing card and how the plan touches it

| Rule | Result |
|---|---|
| Existing-issue updates carry only title, milestone, labels and comment keys | yes |
| An existing issue is closed, reopened, deleted or transferred | no (the manifest has no such action; the apply script of GITHUB-PLAN.md section 6 has no `close`, `delete`, `transfer` or `--state`) |
| Status of an existing card is written | no (step 6 writes only the new Workflow field) |
| An existing card is removed from Project 8 | no (no `item-delete` or `item-archive`) |
| Priority, Size or Estimate of an existing card is written | no |
| A new card is a draft | no (`gh project item-add --url` of a real issue) |

Every existing card and how the plan touches it:

| # | Status now (kept) | Workflow (new field) | Issue changes (step 4) |
|---|---|---|---|
| #3 | Done | Done | none |
| #4 | Done | Done | none |
| #5 | Done | Done | none |
| #6 | Done | Done | none |
| #7 | Done | Done | none |
| #8 | Done | Done | none |
| #9 | Done | Done | none |
| #10 | Done | Done | none |
| #11 | Done | Done | none |
| #12 | Done | Done | none |
| #13 | Done | Done | none |
| #14 | Done | Done | none |
| #15 | Done | Done | none |
| #16 | Done | Done | none |
| #17 | Done | Done | none |
| #18 | Done | Done | none |
| #19 | In progress | In progress | none (listed, no change) |
| #20 | Backlog | Backlog | retitle to `[M24-S5] Customization: layouts, themes and mods`; milestone M24; labels +m24 +type:slice -type:milestone |
| #21 | Backlog | Backlog | retitle to `[M30-S5] Launch / commercial: store listings, pricing, licensing review`; milestone M30; labels +m30 +type:slice -type:milestone |
| #22 | Done | Done | none |
| #23 | Done | Done | none |
| #24 | Backlog | Backlog | milestone M22; labels +m22 |
| #25 | Backlog | Backlog | milestone M21; labels +m21 |
| #26 | Backlog | Backlog | milestone M14; labels +m14 |
| #27 | Backlog | Backlog | milestone M12; labels +m12 |
| #28 | Backlog | Backlog | milestone M25; labels +m25 |
| #29 | Backlog | Backlog | milestone M30; labels +m30 |
| #30 | Done | Done | none |
| #31 | Done | Done | none |
| #32 | Backlog | Backlog | retitle to `[M27] OpTermix Wear (Wear OS)`; milestone M27; labels +m27; one comment |
| #33 | Backlog | Backlog | retitle to `[M25-S3] iOS app (native client of the Hub)`; milestone M25; labels +m25 +type:slice -type:milestone |
| #34 | Done | Done | none |
| #35 | Done | Done | none |
| #36 | Done | Done | none |
| #37 | Done | Done | none |
| #38 | Done | Done | none |
| #39 | Done | Done | none |
| #40 | Done | Done | none |
| #41 | Done | Done | none |
| #42 | Done | Done | none |
| #43 | Done | Done | none |
| #44 | Done | Done | none |
| #45 | Done | Done | none |
| #46 | Done | Done | none |
| #47 | Done | Done | none |
| #48 | Done | Done | none |
| #49 | Done | Done | none |
| #50 | Done | Done | none |
| #51 | Done | Done | none |
| #52 | Done | Done | none |
| #53 | Done | Done | none |
| #54 | Done | Done | none |
| #55 | Done | Done | none |
| #56 | Done | Done | none |
| #57 | Done | Done | none |
| #58 | Backlog | Backlog | milestone M25; labels +m25 |
| #59 | Done | Done | none |
| #60 | Done | Done | none |
| #61 | Done | Done | none |

Findings on the existing cards (no change proposed here; the owner decides):

- **No card is deleted, archived, closed or reopened, and no Status value is written.** Step 6
  only fills the new Workflow field (Done -> Done, Backlog -> Backlog, In progress -> In progress).
- #32 keeps its card values Priority P2, Size XL, Estimate 8, while the comment the plan adds says
  "Size L, Estimate 5" for M27. The card and the comment would disagree.
- #20, #21 and #33 become slices but keep their milestone-sized card values (M/3, XL/8, XL/8).
- #19's entry changes nothing; closing it is a separate owner decision (GITHUB-PLAN.md section 8).
- The issue bodies of the existing cards are not changed; only #32 gets a comment.

## 4. Drift between the manifest and ROADMAP-v2.md

### 4.1 After today's fixes (script output)

| Check | Result |
|---|---|
| Milestones in the roadmap but not the manifest | none |
| Milestones in the manifest but not the roadmap | none |
| E2E tests whose milestone differs from the register (section 7) | none (30 of 30 match) |
| Existing issues placed differently (section 8, changes 7 and 8) | none (11 of 11 match) |
| Milestone titles worded differently (roadmap heading vs manifest) | 9 |
| Milestones whose roadmap acceptance criteria (OR-nn) or threats (T17-T23) are missing from every manifest issue of that milestone | none |
| Corrections OR-12 to OR-26 owned by no slice or test card (milestone issue only) | M22 OR-13, M22 OR-17, M23 OR-18, M26 OR-26 |

Milestone titles (shortened in the manifest since stage G; GitHub milestone titles):

| Key | Roadmap heading | Manifest title |
|---|---|---|
| M12 | Upstream runtime integration, backend rebranding and compatibility migration | Upstream runtime, backend rebranding and compatibility migration |
| M13 | PostgreSQL migration, identity and tenant data foundation | PostgreSQL, identity and tenant data foundation |
| M14 | Authorization engine, universal machine registry and authorization-aware sync | Authorization engine, machine registry and authorization-aware sync |
| M16 | Connector relay, headless machine enrollment and event envelope v1 | Connector relay, headless enrollment and event envelope |
| M17 | Multi-user management, invitations and client workspace administration | Multi-user management, invitations and client workspaces |
| M22 | Distributed task scheduling, agent delegation, workflow DAG and approval core | Distributed tasks, delegation, workflow DAG and approval core |
| M23 | Human approvals, recovery, workflow templates and analytics | Human approvals, recovery, templates and analytics |
| M26 | OpTermix memory, semantic search, Second Brain and MCP integration | OpTermix memory, semantic search, Second Brain and MCP |
| M28 | Final security hardening, performance and disaster-recovery validation | Security hardening, performance and disaster recovery |

### 4.2 Before the fixes

The same check on the manifest as committed in 3bbe0369 (the script, run at about 22:00 UTC):

| Milestone | In ROADMAP-v2.md (change 9, 2026-12-11) but in no manifest issue |
|---|---|
| M21 | OR-21, OR-22 (capability detection per machine, `capability_missing`; usage only when provider-reported, no reset counters) |
| M22 | OR-12 to OR-17, OR-20; threats T17, T18, T19 (core), T22, T23; the sandbox gate; "POSTGRESQL-SCHEMA section 16" in rollback; orchestrator run mode in scope |
| M23 | OR-18, OR-19, OR-23, OR-24, OR-25; threats T19, T20, T21; schedules, template versions, approval invalidation and revocation, view-only history |
| M26 | OR-26; threat T22; the `knowledge_retrieve` step; knowledge worker run mode in scope |
| E2E-09, E2E-10 | the added expected results (pinned SHA, worktree per task; approval invalidation and revocation) and evidence |

Everything else matched: the 19 milestones, the 30 E2E tests and their milestones (register in
section 7), and the placement of all 11 placed existing issues (section 8, changes 7 and 8).

### 4.3 Milestone titles (not changed)

The manifest's milestone titles are shorter than the roadmap headings for nine milestones (table in
4.1). This was already so at stage G and GITHUB-PLAN.md section 3 uses the short titles. It is a
wording choice, not a content gap, so it was left as is. If the owner wants the long titles, only
the `milestones[].title`, each issue's `milestone` and the "Milestone:" line of the bodies change.

### 4.4 Changes applied today (repository files only)

`docs/milestones/M11/github-issue-manifest.json` (valid JSON: `python3 -m json.tool` passed):

| Issue | Change |
|---|---|
| M21 | scope: capability detection per machine, usage only when provider-reported; acceptance + OR-21, OR-22 |
| M21-S1 | scope: detection and `capability_missing`; acceptance + OR-21 |
| M21-S4 | scope: `source = provider_reported`, no reset counter; acceptance + OR-22 |
| M22 | scope: orchestrator run mode and the section 20 corrections (20.1-20.6, 20.9, 20.12 core); dependencies: sandbox gate (20.16); security: T17, T18, T19 core, T22, T23; acceptance + OR-12 to OR-17, OR-20 and the schema, API and WebSocket sections; rollback: schema section 16 |
| M22-S2 | scope: machine limits (20.9); acceptance + OR-20 |
| M22-S3 | scope: edge conditions (20.1), contracts (20.5); acceptance + OR-12, OR-16 |
| M22-S5 | scope: approval binding hash core and machine-side check (20.12) |
| M22-S6 | scope: one worktree per agent task (20.4), pinned commit SHA (20.3); acceptance + OR-14, OR-15 |
| E2E-09 | expected result + OR-14, OR-15; evidence + `source.pinned`, `source.synced` |
| M23 | scope: schedules (20.7), template versions (20.8), approval binding, invalidation, revocation (20.12), view-only history (20.13); security: T19, T20, T21; acceptance + OR-18, OR-19, OR-23, OR-24, OR-25 |
| M23-S3 | scope: template versions; acceptance + OR-19 |
| M23-S4 | scope: view-only history, "run again" is a new run; acceptance + OR-25 |
| E2E-10 | expected result + approval invalidation and revocation (OR-23, OR-24); evidence + binding hashes |
| M26 | scope: knowledge worker run mode, `knowledge_retrieve` (20.14); security: T22; acceptance + OR-26 |
| (top level) | new `revisions` entry naming these 14 issues; the apply commands ignore it |

The "Source:" line of each changed body now says it was updated with the M11 final corrections.
No issue was added or removed; no title, label, milestone, priority, size, estimate or dependency
changed: still 174 issues, estimate 590 (P0 47, P1 86, P2 41).

`docs/milestones/M11/GITHUB-PLAN.md`:

| Where | Change | Why |
|---|---|---|
| section 6, step 4 | `[ ... ] && cmd` lines became `if ...; then ...; fi` | under `set -euo pipefail` the loop's last test was false for #58, the pipeline returned 1 and the script stopped before step 5 (section 2.8) |
| section 6, step 3 | field names saved to a file before `grep -qxF` | with `pipefail`, an early-closing `grep -q` could make an existing field look missing |
| section 6, steps 0 and 6 | the existing cards are saved in step 0; step 6 reads that file | step 6 read the list after step 5 and rewrote Workflow on the 174 new cards too |
| section 6, start and step 5 | work folder printed; `created.tsv` logs ID, issue URL, card id | needed for an undo |
| section 9 | the `item-add` flags `--format json` and `-q` exist in `gh project item-add --help` (gh 2.45.0) | resolves half of that NOT CONFIRMED item; the output was not produced |
| new section 10 | records all of the above and the label count | traceability |

### 4.5 Proposed, not applied: four corrections without a slice card

OR-13 and OR-17 (M22), OR-18 (M23) and OR-26 (M26) are now acceptance lines of their milestone
issue only. Two options for the owner:

**Option A (adds 4 issues: 178 in total, estimate 600).**

| ID | Title | Milestone | Priority | Size | Est | Depends on | Acceptance |
|---|---|---|---|---|---|---|---|
| M22-S8 | Effective step classes and the verified machine sandbox capability | M22 | P0 | M | 3 | M22-S4 | OR-13; threat T17 |
| M22-S9 | Content-addressed artifact transfer between dependent tasks | M22 | P1 | M | 3 | M22-S3 | OR-17; threat T22 |
| M23-S6 | Scheduled workflows with time zone, overlap and authority rules | M23 | P1 | M | 3 | M23-S3 | OR-18; threat T21 |
| M26-S7 | Workflow step `knowledge_retrieve` with source references | M26 | P2 | S | 1 | M26-S2 | OR-26; threat T22 |

**Option B (keeps 174).** Add the acceptance lines to existing slices: OR-13 to M22-S4
(retry safety), OR-17 to M22-S3 (data between dependent steps), OR-18 to M23-S3 (retitled
"Workflow templates, versions and schedules"), OR-26 to M26-S2.

Either option is a small edit of the manifest; the script then shows "none" in the last row of 4.1.
Option A changes the numbers in GITHUB-PLAN.md sections 1, 3 and 6 (233 -> 237 issues and cards).

## 5. The dry-run script

`scripts/m11-github-dry-run.py` (Python 3, standard library only):

- reads the manifest, `design/ROADMAP-v2.md` and GitHub, and prints sections 1 to 6 as Markdown;
- calls `gh` only through `gh_read`, which allows `issue list`, `label list`, `project
  field-list`, `project item-list`, `project view` and `api <path>`, and refuses `api graphql` and
  any `-X`, `--method`, `-f`, `-F`, `--field`, `--raw-field` or `--input`;
- accepts only `--snapshot DIR`, `--section NAME`, `--repo-root DIR` and `-h`; anything else
  exits 2 with "refused";
- exits 1 when a check fails: duplicate title or ID, an ID collision after the retitles, an unknown
  or later dependency, an existing issue whose title changed since the plan, an update carrying a
  key other than title, milestone, labels or comment, or a milestone whose roadmap OR or threat ids
  are in no manifest issue.

Checks run on it (2026-12-10, about 22:03 UTC):

| Command | Result |
|---|---|
| `python3 scripts/m11-github-dry-run.py` (live) | exit 0, "all checks passed", 446 lines |
| `... --apply`, `--apply=yes`, `--yes`, `apply`, `--force`, `--section=plan --apply` | exit 2 each, "refused: unknown argument" |
| `gh_read` called with `api -X POST`, `api ... -f`, `api graphql`, `issue create`, `project item-add`, `api --method=PATCH`, `label create` | each refused (SystemExit) before `gh` runs |
| the drift section on the manifest before the fixes | exit 1, four failures (section 4.2) |

Output summary of the live run: GitHub unchanged since the plan (59 issues, 12 open, 1 milestone
object, 59 cards: Done 47, Backlog 11, In progress 1, no drafts; 20 labels); the plan would create
21 labels, 19 milestone objects, the Workflow field and 174 issues with 174 cards, edit 11 existing
issues (4 retitles), add 1 comment and set Workflow on 59 existing cards; 0 exact duplicates, 0
collisions after the retitles, 0 dependency problems; drift: none at milestone level, 4 corrections
without a slice card.

## 6. The go-ahead the owner must give (NOT APPLIED)

Nothing below has been run. GitHub stays as in section 1 until the owner writes a go-ahead.

**Suggested wording (OWN-04):** "Apply docs/milestones/M11/github-issue-manifest.json at commit
`<sha>` to the OpTermix repository and Project 8 with GITHUB-PLAN.md section 6, steps 0 to 7, with
Option A / Option B of GITHUB-DRY-RUN.md section 4.5. Keep the M08 milestone object and #19 as
they are" (or name the section 8 decisions to include).

What is written, in this order (all from the repository root, `gh` with the `project` scope):

| Step | Writes | Count |
|---|---|---|
| 0 | none: re-reads issues and cards; must print only `M11 M12 M13 M14`; stop on anything else | 0 |
| 1 | labels `m11`-`m30`, `priority:P2` | 21 |
| 2 | milestone objects M12-M30, no due dates | 19 |
| 3 | Project 8 field `Workflow` (8 options) | 1 |
| 4 | existing issues: 4 retitles, 11 milestones, label changes on 11, 1 comment on #32 | 12 calls |
| 5 | new issues, each added to Project 8 as an issue card with Priority, Size, Estimate, Status, Workflow | 174 issues, 174 cards, 870 field values |
| 6 | Workflow on the 59 existing cards, mirrored from Status | 59 field values |
| 7 | none: counts (expected 233 issues, 20 milestone objects, 233 cards, 0 drafts) | 0 |

Before giving it: run `python3 scripts/m11-github-dry-run.py` again on the day; it must end with
"all checks passed" and show no new issue numbers. The issue bodies cite files on the M11 branch;
they resolve on `main` only after the M11 pull request is merged.

How to undo (NOT RUN; keep the work folder that step 0 prints, it holds `created.tsv` and
`items-before.json`):

| Step | Undo |
|---|---|
| 6 | `gh project field-delete --id <Workflow field id>` removes the field and its values from every card; Status is untouched |
| 5 | for each line of `created.tsv`: `gh project item-delete 8 --owner <owner> --id <card id>`, then `gh issue delete <number> -R <repo> --yes` (or close as "not planned" if deletion is not wanted) |
| 4 | `gh issue edit <n> -R <repo> --title "<current title from section 2.4>" --remove-label <added> --add-label <removed>` and `gh api -X PATCH repos/<repo>/issues/<n> -F milestone=null` for each of the 11 (gh 2.45.0 has no `--remove-milestone`); delete the #32 comment with `gh api -X DELETE repos/<repo>/issues/comments/<id>` |
| 3 | as step 6 |
| 2 | `gh api -X DELETE repos/<repo>/milestones/<number>` for M12-M30 |
| 1 | `gh label delete <name> -R <repo> --yes` for the 21 new labels |

Undo is in reverse order. Deleting issues needs admin rights on the repository.

## 7. NOT CONFIRMED

- Whether the token in use has the write `project` scope; the reads of Project 8 worked, which
  needs read access only.
- What `gh project item-add --format json -q .id` prints on GitHub; the flags exist in gh 2.45.0,
  the command was not run.
- Whether GitHub limits the pace of 174 issue creations in one run (content-creation rate limits);
  the script has no pause. At about seven `gh` calls per issue the pace is slow, but this was not
  measured.
- Whether deleting an issue also removes its Project 8 card; the undo removes the card first.
- Whether a label was removed after the plan (20 now, 21 stated then).
- The fake `gh` rehearsal shows the script's control flow and counts only; real `gh` answers
  (field ids, option ids, errors) were not exercised.
