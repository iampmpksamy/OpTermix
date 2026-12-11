# Milestone 11: GitHub dry run of the M12-M30 plan (fresh run after the owner's decisions)

**Status: NOT APPLIED. Nothing on GitHub was created, edited, labelled, commented, closed or
deleted.** Fresh run of **2026-12-11T04:08Z UTC** for the owner's decisions OC-1 (option A) and
OC-2 of 2026-12-11. It replaces the report of the dry run of 2026-12-11 local time
(2026-12-10T22:06Z UTC); that report is kept in the git history (commit `3246d9c1`), and what
changed since then is in section 6.

**Apply preconditions (owner decision OC-2, 2026-12-11): the plan is not applied before the M11
pull request is merged AND the owner gives a separate apply authorization.** Section 5.

Inputs: [GITHUB-PLAN.md](GITHUB-PLAN.md) (section 11 records this revision),
[github-issue-manifest.json](github-issue-manifest.json) (19 milestones, **179 issues**, 21 labels,
12 updates of existing issues), [../../../design/ROADMAP-v2.md](../../../design/ROADMAP-v2.md) as
accepted by the owner on 2026-12-11 (OC-19; sections 3, 4, 6 rows 50 to 64, 10.3 to 10.5), the
owner decisions of 2026-12-11 ([OWNER-DECISIONS-PENDING.md](OWNER-DECISIONS-PENDING.md) Part 5),
and the owner's card rule (every Project 8 card is a real issue with an `[ID]` title and an estimate;
never a draft). Branch `milestone/m11-architecture`, HEAD `3246d9c1` plus the uncommitted closure
edits of 2026-12-11 (this file, the manifest, GITHUB-PLAN.md and the roadmap among them).

How it was made (read-only on GitHub; `gh` 2.45.0):

- 2026-12-11T04:08:20Z to 04:08:30Z: `python3 scripts/m11-github-dry-run.py` (live `gh`,
  read-only), **exit 0, "all checks passed"**, 451 lines. Sections 1 to 4 below are its output,
  unedited except for heading levels and the split of its section 4 into 3.2 and 3.3.
- 2026-12-11T04:08:47Z: `gh issue list --state all -L 1000 --json number,comments,state,updatedAt`,
  `gh pr list --state all`, `gh release list`, `gh project view 8` (the "Also read" table).
- Right after: the same five reads the script makes (`gh issue list`, `gh api
  repos/<repo>/milestones?state=all&per_page=100`, `gh label list`, `gh project field-list 8`,
  `gh project item-list 8`) saved as JSON in the M11 scratchpad folder `closure-github/`
  (outside the repository), compared with the saved answers of the earlier dry run
  (`final/github-dryrun/`), and the script run again with `--snapshot` on them: exit 0, output
  identical to the live run except the "Read ... UTC" line.
- No apply command, no fake-`gh` rehearsal and no write of any kind was run for this report.

## 1. GitHub now

Read 2026-12-11T04:08:27 UTC from live gh (read-only).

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
| Comments on existing issues | 25 comments on 21 issues; the 12 open issues have none; the latest issue update is 2026-12-08T23:32Z |
| Pull requests | 16, all merged, none open |
| Releases | 10; latest v0.12.0, 2026-12-10 |
| Project 8 | "OpTermix Project", private, 18 fields, 59 items |
| Issue numbers | issues #3-#61 and pull requests up to #75: the 179 new issues would be about #76-#254 if nothing else is created first |

**Changes on GitHub since the earlier dry run (2026-12-10T22:06Z UTC):** none. The 59 issues
(number, title, state, milestone, labels), the milestone object, the 20 labels and the 59 Project 8
cards (Status, Priority, Size, Estimate, content type) are equal to the saved answers of that run.
The label count stays 20 against the 21 stated in GITHUB-PLAN.md section 1 (NOT CONFIRMED why; it
changes nothing: all 21 labels the plan creates are new).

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
| #32 | [M11] OpTermix Wear (Wear OS) | none | type:milestone | [M27] OpTermix Wear (Wear OS) | M27 Wear OS companion and agent monitoring | +m27 | yes (2979 chars) |
| #33 | [M12] iOS | none | type:milestone | [M25-S3] iOS app (native client of the Hub) | M25 Android, iOS, macOS and tablet feature completion | +m25 +type:slice -type:milestone | no |
| #58 | [TEST-07] Real-device checks: iPhone/Safari, installed PWA, Firefox/WebKit | none | type:test | (unchanged) | M25 Android, iOS, macOS and tablet feature completion | +m25 | no |

### 2.5 New issues to create, each added to Project 8 as an issue card (179)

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
| 39 | M13-S10 | [M13-S10] One client per Hub-owned execution machine (OC-16): record and data rule | M13 | type:slice, m13, priority:P1 | P1 | S | 1 | Backlog | — |
| 40 | M14-S1 | [M14-S1] Authorization engine: roles and the seven-step chain | M14 | type:slice, m14, priority:P0 | P0 | XL | 8 | Backlog | — |
| 41 | M14-S2 | [M14-S2] Machine grants and capabilities | M14 | type:slice, m14, priority:P0 | P0 | L | 5 | Backlog | M14-S1, OWN-13 |
| 42 | M14-S3 | [M14-S3] Audience filtering for sync events, counts and snapshots | M14 | type:slice, m14, priority:P0 | P0 | L | 5 | Backlog | M14-S1 |
| 43 | M14-S4 | [M14-S4] Durable sync: event log, cursors, snapshot recovery, offline-queue rules | M14 | type:slice, m14, priority:P0 | P0 | L | 5 | Backlog | M14-S3 |
| 44 | M14-S5 | [M14-S5] Machine registry v2 with add-machine on desktop and Android | M14 | type:slice, m14, priority:P1 | P1 | L | 5 | Backlog | M14-S2, OWN-19 |
| 45 | M14-S6 | [M14-S6] Revocation propagation within 5 s (30 s maximum) | M14 | type:slice, m14, priority:P0 | P0 | M | 3 | Backlog | M14-S1, OWN-11 |
| 46 | M14-S7 | [M14-S7] Close the v1 machine routes | M14 | type:slice, m14, priority:P0 | P0 | S | 1 | Backlog | M14-S1 |
| 47 | M14-S8 | [M14-S8] Grant checks on terminal streams and Files/Git | M14 | type:slice, m14, priority:P0 | P0 | M | 3 | Backlog | M14-S2 |
| 48 | M15-S1 | [M15-S1] Vault process, KEK and recovery kit | M15 | type:slice, m15, priority:P0 | P0 | L | 5 | Backlog | OWN-15 |
| 49 | M15-S2 | [M15-S2] Key generation, explicit-selection import and SSH config import | M15 | type:slice, m15, priority:P1 | P1 | L | 5 | Backlog | M15-S1 |
| 50 | M15-S3 | [M15-S3] Password onboarding, host keys, rotation, revocation, jump hosts | M15 | type:slice, m15, priority:P1 | P1 | L | 5 | Backlog | M15-S1, OWN-19 |
| 51 | M15-S4 | [M15-S4] Mode A with a lent credential and scoped SSH agent socket | M15 | type:slice, m15, priority:P1 | P1 | M | 3 | Backlog | M15-S3 |
| 52 | M15-S5 | [M15-S5] Vault use screens on web, desktop and Android | M15 | type:slice, m15, priority:P2 | P2 | M | 3 | Backlog | M15-S4 |
| 53 | M16-S1 | [M16-S1] Enrollment requests, single-use tokens and Admin approval | M16 | type:slice, m16, priority:P1 | P1 | L | 5 | Backlog | — |
| 54 | M16-S2 | [M16-S2] optermix-agent headless mode with its own machine key | M16 | type:slice, m16, priority:P1 | P1 | L | 5 | Backlog | M16-S1, OWN-07 |
| 55 | M16-S3 | [M16-S3] 128-bit fingerprints with full public-key pinning | M16 | type:slice, m16, priority:P1 | P1 | M | 3 | Backlog | M16-S1, OWN-19 |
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
| 93 | M22-S8 | [M22-S8] Effective step classes and the verified machine sandbox capability | M22 | type:slice, m22, priority:P0 | P0 | M | 3 | Backlog | M22-S4 |
| 94 | M22-S9 | [M22-S9] Content-addressed artifact transfer between dependent tasks | M22 | type:slice, m22, priority:P1 | P1 | M | 3 | Backlog | M22-S3 |
| 95 | SEC-14 | [SEC-14] Containment of repository content and prompt injection in automated tasks | M22 | security, type:slice, m22, priority:P0 | P0 | M | 3 | Backlog | OWN-18 |
| 96 | M23-S1 | [M23-S1] Checkpoints and recovery after Hub restart | M23 | type:slice, m23, priority:P1 | P1 | L | 5 | Backlog | — |
| 97 | M23-S2 | [M23-S2] Approval inbox on web, desktop and Android | M23 | type:slice, m23, priority:P1 | P1 | M | 3 | Backlog | — |
| 98 | M23-S3 | [M23-S3] Workflow templates | M23 | type:slice, m23, priority:P2 | P2 | M | 3 | Backlog | — |
| 99 | M23-S4 | [M23-S4] Workflow analytics and history | M23 | type:slice, m23, priority:P2 | P2 | M | 3 | Backlog | — |
| 100 | M23-S5 | [M23-S5] Failure and retry management screens | M23 | type:slice, m23, priority:P2 | P2 | S | 1 | Backlog | M23-S1 |
| 101 | M23-S6 | [M23-S6] Scheduled workflows with time zone, overlap and authority rules | M23 | type:slice, m23, priority:P1 | P1 | M | 3 | Backlog | M23-S3 |
| 102 | M24-S1 | [M24-S1] Web screens for every new module | M24 | type:slice, m24, priority:P1 | P1 | XL | 8 | Backlog | — |
| 103 | M24-S2 | [M24-S2] Native remote terminals in the Windows and Linux desktop apps | M24 | type:slice, m24, priority:P1 | P1 | XL | 8 | Backlog | — |
| 104 | M24-S3 | [M24-S3] Desktop Hub integration with local mode preserved | M24 | type:slice, m24, priority:P1 | P1 | M | 3 | Backlog | M24-S2 |
| 105 | M24-S4 | [M24-S4] opx CLI functions | M24 | type:slice, m24, priority:P2 | P2 | M | 3 | Backlog | — |
| 106 | M25-S1 | [M25-S1] Android parity: start, Files, Git, tasks, approval inbox | M25 | type:slice, m25, priority:P2 | P2 | L | 5 | Backlog | — |
| 107 | M25-S2 | [M25-S2] Apple developer setup, test signing and macOS CI runner | M25 | type:slice, m25, priority:P2 | P2 | M | 3 | Backlog | — |
| 108 | M25-S4 | [M25-S4] macOS desktop app | M25 | type:slice, m25, priority:P2 | P2 | XL | 8 | Backlog | M25-S2 |
| 109 | M25-S5 | [M25-S5] Tablet layouts for Android and iPad | M25 | type:slice, m25, priority:P2 | P2 | M | 3 | Backlog | — |
| 110 | M25-S6 | [M25-S6] Start the Play closed-test track | M25 | type:slice, m25, priority:P2 | P2 | S | 1 | Backlog | — |
| 111 | M26-S1 | [M26-S1] Indexer with permissions on every chunk | M26 | type:slice, m26, priority:P2 | P2 | L | 5 | Backlog | OWN-10 |
| 112 | M26-S2 | [M26-S2] Hybrid search filtered before ranking | M26 | type:slice, m26, priority:P2 | P2 | L | 5 | Backlog | M26-S1 |
| 113 | M26-S3 | [M26-S3] Journals and summaries linked to sources | M26 | type:slice, m26, priority:P2 | P2 | M | 3 | Backlog | M26-S2 |
| 114 | M26-S4 | [M26-S4] Knowledge API, webhooks and exports | M26 | type:slice, m26, priority:P2 | P2 | M | 3 | Backlog | M26-S2 |
| 115 | M26-S5 | [M26-S5] Read-only MCP server | M26 | type:slice, m26, priority:P2 | P2 | M | 3 | Backlog | M26-S2 |
| 116 | M26-S6 | [M26-S6] Optional local model runtime | M26 | type:slice, m26, priority:P2 | P2 | S | 1 | Backlog | — |
| 117 | M26-S7 | [M26-S7] Workflow step `knowledge_retrieve` with source references | M26 | type:slice, m26, priority:P2 | P2 | S | 1 | Backlog | M26-S2 |
| 118 | M27-S1 | [M27-S1] Wear OS app: notifications, status and counters | M27 | type:slice, m27, priority:P2 | P2 | L | 5 | Backlog | — |
| 119 | M27-S2 | [M27-S2] Scoped approvals on the watch | M27 | type:slice, m27, priority:P2 | P2 | M | 3 | Backlog | M27-S1 |
| 120 | M27-S3 | [M27-S3] Complications, Tiles and optional watch face | M27 | type:slice, m27, priority:P2 | P2 | M | 3 | Backlog | M27-S1 |
| 121 | M28-S1 | [M28-S1] Threat rows T1-T16 with recorded passes on the release tree | M28 | type:slice, m28, priority:P0 | P0 | L | 5 | Backlog | — |
| 122 | M28-S2 | [M28-S2] Performance measurement of the engineering targets | M28 | type:slice, m28, priority:P1 | P1 | M | 3 | Backlog | — |
| 123 | M28-S3 | [M28-S3] Disaster-recovery drills against RPO 15 min and RTO 60 min | M28 | type:slice, m28, priority:P0 | P0 | L | 5 | Backlog | — |
| 124 | M28-S4 | [M28-S4] OpenTelemetry collector | M28 | type:slice, m28, priority:P2 | P2 | M | 3 | Backlog | — |
| 125 | SEC-15 | [SEC-15] External security review of the release tree | M28 | security, type:slice, m28, priority:P1 | P1 | M | 3 | Backlog | M28-S1 |
| 126 | M29-S1 | [M29-S1] Full end-to-end suite on the release tree | M29 | type:slice, m29, priority:P0 | P0 | XL | 8 | Backlog | — |
| 127 | M29-S2 | [M29-S2] Protocol version negotiation matrix across all clients | M29 | type:slice, m29, priority:P0 | P0 | M | 3 | Backlog | — |
| 128 | M29-S3 | [M29-S3] Platform feature-parity verification | M29 | type:slice, m29, priority:P0 | P0 | L | 5 | Backlog | — |
| 129 | M30-S1 | [M30-S1] Apple signing, notarization and App Store submission | M30 | type:slice, m30, priority:P1 | P1 | L | 5 | Backlog | — |
| 130 | M30-S2 | [M30-S2] Google Play production release | M30 | type:slice, m30, priority:P1 | P1 | M | 3 | Backlog | M25-S6 |
| 131 | M30-S3 | [M30-S3] Linux package signing and repository; Flathub id decision | M30 | type:slice, m30, priority:P1 | P1 | M | 3 | Backlog | — |
| 132 | M30-S4 | [M30-S4] Brand 1.0 items | M30 | type:slice, m30, priority:P1 | P1 | M | 3 | Backlog | — |
| 133 | REL-03 | [REL-03] Publish the signed 1.0 release | M30 | type:release, m30, priority:P0 | P0 | M | 3 | Backlog | M30-S1, M30-S2, M30-S3, M30-S4, M29-S1 |
| 134 | E2E-01 | [E2E-01] Add a machine from Windows and access it from Web | M14 | type:test, m14, priority:P0 | P0 | S | 1 | Backlog | — |
| 135 | E2E-02 | [E2E-02] Add a machine from Android and access it from Linux | M24 | type:test, m24, priority:P1 | P1 | S | 1 | Backlog | — |
| 136 | E2E-03 | [E2E-03] Edit a machine from Web and verify synchronization on all authorized clients | M14 | type:test, m14, priority:P0 | P0 | S | 1 | Backlog | — |
| 137 | E2E-04 | [E2E-04] Configure passwordless SSH once and reuse it across authorized devices | M15 | type:test, m15, priority:P1 | P1 | S | 1 | Backlog | — |
| 138 | E2E-05 | [E2E-05] Enroll a Linux server behind NAT using OpTermix Agent | M16 | type:test, m16, priority:P1 | P1 | S | 1 | Backlog | — |
| 139 | E2E-06 | [E2E-06] Access an authorized client NAS through the centralized Hub | M20 | type:test, m20, priority:P2 | P2 | S | 1 | Backlog | — |
| 140 | E2E-07 | [E2E-07] Start Claude Code from Windows and continue the same session from Android | M21 | type:test, m21, priority:P1 | P1 | S | 1 | Backlog | — |
| 141 | E2E-08 | [E2E-08] Launch a multi-agent workflow from a mobile device | M22 | type:test, m22, priority:P1 | P1 | S | 1 | Backlog | — |
| 142 | E2E-09 | [E2E-09] Run dependent tasks across multiple execution machines | M22 | type:test, m22, priority:P1 | P1 | S | 1 | Backlog | — |
| 143 | E2E-10 | [E2E-10] Verify agent approval authorization and expiration | M23 | type:test, m23, priority:P1 | P1 | S | 1 | Backlog | — |
| 144 | E2E-11 | [E2E-11] Recover task state after Hub restart | M23 | type:test, m23, priority:P1 | P1 | S | 1 | Backlog | — |
| 145 | E2E-12 | [E2E-12] Capture an executed command with timestamp, source device and target machine | M19 | type:test, m19, priority:P1 | P1 | S | 1 | Backlog | — |
| 146 | E2E-13 | [E2E-13] Capture supported AI prompts, tool calls and task outcomes | M21 | type:test, m21, priority:P1 | P1 | S | 1 | Backlog | — |
| 147 | E2E-14 | [E2E-14] Search command history by client, machine, device and date | M19 | type:test, m19, priority:P1 | P1 | S | 1 | Backlog | — |
| 148 | E2E-15 | [E2E-15] Replay an authorized recorded terminal session | M19 | type:test, m19, priority:P1 | P1 | S | 1 | Backlog | — |
| 149 | E2E-16 | [E2E-16] Verify sensitive authentication input is excluded from recordings | M19 | type:test, m19, priority:P1 | P1 | S | 1 | Backlog | — |
| 150 | E2E-17 | [E2E-17] Verify Second Brain retrieves source-linked technical knowledge | M26 | type:test, m26, priority:P2 | P2 | S | 1 | Backlog | — |
| 151 | E2E-18 | [E2E-18] Verify cross-tenant access is denied | M17 | type:test, m17, priority:P1 | P1 | S | 1 | Backlog | — |
| 152 | E2E-19 | [E2E-19] Revoke a paired device and verify active access is removed | M14 | type:test, m14, priority:P0 | P0 | S | 1 | Backlog | — |
| 153 | E2E-20 | [E2E-20] Recover authorized history after temporary network interruption | M18 | type:test, m18, priority:P1 | P1 | S | 1 | Backlog | — |
| 154 | E2E-21 | [E2E-21] Verify reconnect does not replay commands or prompts | M14 | type:test, m14, priority:P0 | P0 | S | 1 | Backlog | — |
| 155 | E2E-22 | [E2E-22] Restore database and recording storage from verified backups | M28 | type:test, m28, priority:P0 | P0 | S | 1 | Backlog | — |
| 156 | E2E-23 | [E2E-23] Upgrade the Core runtime without destructive configuration changes | M12 | type:test, m12, priority:P0 | P0 | S | 1 | Backlog | — |
| 157 | E2E-24 | [E2E-24] Roll back a failed upstream integration | M12 | type:test, m12, priority:P0 | P0 | S | 1 | Backlog | — |
| 158 | E2E-25 | [E2E-25] Upgrade legacy pre-0.9.0 installations to branded OpTermix | M12 | type:test, m12, priority:P0 | P0 | S | 1 | Backlog | — |
| 159 | E2E-26 | [E2E-26] Verify all supported clients negotiate compatible protocol versions | M29 | type:test, m29, priority:P0 | P0 | S | 1 | Backlog | — |
| 160 | E2E-27 | [E2E-27] Validate native desktop remote access without mandatory browser redirection | M24 | type:test, m24, priority:P1 | P1 | S | 1 | Backlog | — |
| 161 | E2E-28 | [E2E-28] Verify local mode remains usable when the Hub is unavailable | M24 | type:test, m24, priority:P1 | P1 | S | 1 | Backlog | — |
| 162 | E2E-29 | [E2E-29] Validate event integrity, retention and export controls | M18 | type:test, m18, priority:P1 | P1 | S | 1 | Backlog | — |
| 163 | E2E-30 | [E2E-30] Verify every supported platform against its feature-parity requirements | M29 | type:test, m29, priority:P0 | P0 | S | 1 | Backlog | — |
| 164 | OWN-04 | [OWN-04] Approve applying the M12-M30 GitHub plan | none | owner-action, priority:P0 | P0 | XS | 1 | Backlog | — |
| 165 | OWN-05 | [OWN-05] Provide dedicated disposable Linux and Windows staging for herdr-core 0.1.23 tests (B1, B2) | M12 | owner-action, m12, priority:P1 | P1 | S | 1 | Backlog | — |
| 166 | OWN-06 | [OWN-06] Allow a pinned Mermaid renderer for the design diagrams (B3) | M13 | owner-action, m13, priority:P2 | P2 | XS | 1 | Backlog | — |
| 167 | OWN-07 | [OWN-07] Decide Q7: workspace vs space (SC-4), Mode B relay form (SC-5), one library two modes (SC-6) | M13 | owner-action, m13, priority:P1 | P1 | XS | 1 | Backlog | — |
| 168 | OWN-08 | [OWN-08] Decide Q8: retention not named by OD-7 and the audit floor | M13 | owner-action, m13, priority:P1 | P1 | XS | 1 | Backlog | — |
| 169 | OWN-09 | [OWN-09] Decide Q9: personal history across client organizations | M18 | owner-action, m18, priority:P1 | P1 | XS | 1 | Backlog | — |
| 170 | OWN-10 | [OWN-10] Decide Q10: index personal-workspace AI prompt text by default? | M26 | owner-action, m26, priority:P2 | P2 | XS | 1 | Backlog | — |
| 171 | OWN-11 | [OWN-11] Decide Q11: 128-bit fingerprints for device pairing, and from which release | M14 | owner-action, m14, priority:P1 | P1 | XS | 1 | Backlog | — |
| 172 | OWN-12 | [OWN-12] Decide Q12: emergency access approval | M13 | owner-action, m13, priority:P1 | P1 | XS | 1 | Backlog | — |
| 173 | OWN-13 | [OWN-13] Decide Q13: the nas_admin grant | M14 | owner-action, m14, priority:P2 | P2 | XS | 1 | Backlog | — |
| 174 | OWN-14 | [OWN-14] Re-accept AR-2 and AR-7 for the PostgreSQL deployment | M13 | owner-action, m13, priority:P1 | P1 | XS | 1 | Backlog | — |
| 175 | OWN-15 | [OWN-15] Re-accept AR-3 before the vault stores a real credential | M15 | owner-action, m15, priority:P0 | P0 | XS | 1 | Backlog | — |
| 176 | OWN-16 | [OWN-16] Decide AR-1: TLS terminator trust for all tenants | M16 | owner-action, m16, priority:P1 | P1 | XS | 1 | Backlog | — |
| 177 | OWN-17 | [OWN-17] Re-accept AR-4: Admins approve members' devices | M17 | owner-action, m17, priority:P1 | P1 | XS | 1 | Backlog | — |
| 178 | OWN-18 | [OWN-18] Decide proposed accepted risks AR-8 to AR-11 | M16 | owner-action, m16, priority:P1 | P1 | XS | 1 | Backlog | — |
| 179 | OWN-19 | [OWN-19] Confirm the Q14 fingerprint display in boards and screens (SHA256 host keys, grouped hex device keys) | M14 | owner-action, m14, priority:P1 | P1 | XS | 1 | Backlog | — |

### 2.6 Project 8 cards

- add 179 new issue cards (never drafts), each with Priority, Size, Estimate, Status and Workflow set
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
| New issues created | 179 (e2e 30, milestone 19, owner-action 16, release 1, security 4, slice 109) |
| New Project 8 issue cards | 179 |
| Workflow values set on existing cards | 59 |
| Existing issues closed, deleted or with Status changed | 0 |

New issues by priority: P0 48, P1 89, P2 42; estimate total 601.

After apply (expected): 238 issues, 20 milestone objects, 238 Project 8 items, 0 drafts.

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

The two near-duplicates are distinct tests or slices (Android to Linux against Windows to Web; vault screens against the approval inbox), as in the earlier run. Neither matches an existing issue.

### 3.2 Preservation rules

| Rule | Result |
|---|---|
| Existing-issue updates carry only title, milestone, labels and comment keys | yes |
| An existing issue is closed, reopened, deleted or transferred | no (the manifest has no such action; the apply script of GITHUB-PLAN.md section 6 has no `close`, `delete`, `transfer` or `--state`) |
| Status of an existing card is written | no (step 6 writes only the new Workflow field) |
| An existing card is removed from Project 8 | no (no `item-delete` or `item-archive`) |
| Priority, Size or Estimate of an existing card is written | no |
| A new card is a draft | no (`gh project item-add --url` of a real issue) |

### 3.3 Every existing card and how the plan touches it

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

### 3.4 The open issues mapped to the roadmap (no duplicates)

Subjects that overlap on purpose: the new issues point to the existing issue instead of copying it.
None of the five issues added on 2026-12-11 overlaps an existing issue (0 near-duplicates for them).

| Existing issue | Status (kept) | Subject | Roadmap place | New issue that refers to it | Duplicate created? |
|---|---|---|---|---|---|
| #19 [M10] Android | In progress | M10 | history (M10); remaining parity M25-S1 | listed, no change; closing it is the separate OC-3 proposal | no |
| #20 [M13] Customization | Backlog | customization | M24 | becomes `[M24-S5]` | no |
| #21 [M14] Launch / commercial | Backlog | launch | M30 | becomes `[M30-S5]` | no |
| #24 [TEST-02] | Backlog | remote delegation | M22 | M22, M22-S3 body "(#24)" | no |
| #25 [TEST-03] | Backlog | GitHub Copilot CLI | M21 | M21, M21-S2 body | no |
| #26 [TEST-04] | Backlog | disconnect / reconnect | M14 | M14 body; E2E-21 is a different test (no replay) | no |
| #27 [TEST-05] | Backlog | uninstall, DPI, reboot | M12 | M12 body | no |
| #28 [TEST-06] | Backlog | Android dynamic analysis | M25 | M25 body | no |
| #29 [REL-02] | Backlog | Windows signing | M30 | M30 body; M30-S3 is Linux signing | no |
| #32 [M11] Wear OS | Backlog | Wear OS | M27 | becomes `[M27]`; M27-S1 to S3 are its slices; **no new `[M27]` issue** | no |
| #33 [M12] iOS | Backlog | iOS | M25 | becomes `[M25-S3]`; the M25 body names its undrawn screens (iOS add-machine, task detail) | no |
| #58 [TEST-07] | Backlog | real devices | M25 (desktop browsers M24) | M25 body | no |

Findings on the existing cards (no change proposed here; the owner decides):

- **No card is deleted, archived, closed or reopened, and no Status value is written.** Step 6 only
  fills the new Workflow field (Done -> Done, Backlog -> Backlog, In progress -> In progress).
- **Comments and history are kept:** the plan adds one comment (on #32) and edits no comment, no
  issue body of an existing issue and no closed issue. The milestone object "M08 Unified ecosystem
  Hub (0.8.0)" is not touched by the apply.
- #32 keeps its card values Priority P2, Size XL, Estimate 8, while the comment the plan adds says
  "Size L, Estimate 5" for M27. The card and the comment would disagree (unchanged since the
  earlier run).
- #20, #21 and #33 become slices but keep their milestone-sized card values (M/3, XL/8, XL/8).

## 4. Drift between the manifest and ROADMAP-v2.md

| Check | Result |
|---|---|
| Milestones in the roadmap but not the manifest | none |
| Milestones in the manifest but not the roadmap | none |
| E2E tests whose milestone differs from the register (section 7) | none (30 of 30 match) |
| Existing issues placed differently (section 8, changes 7 and 8) | none (11 of 11 match) |
| Milestone titles worded differently (roadmap heading vs manifest) | 9 |
| Milestones whose roadmap acceptance criteria (OR-nn) or threats (T17-T23) are missing from every manifest issue of that milestone | none |
| Corrections OR-12 to OR-26 owned by no slice or test card (milestone issue only) | none |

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

The nine shorter milestone titles are the stage G wording choice (GITHUB-PLAN.md section 3); unchanged.

## 5. Apply preconditions and what the go-ahead would write (NOT APPLIED)

Nothing below has been run. GitHub stays as in section 1 until both conditions hold:

1. **the M11 pull request is merged** (the issue bodies cite files on the M11 branch; they resolve
   on `main` only after the merge), and
2. **the owner gives a separate apply authorization** (OC-2, owner decision 2026-12-11; card
   OWN-04).

On the day: run `python3 scripts/m11-github-dry-run.py` again; it must end with "all checks passed"
and show no issue number above #61 (or the new numbers must be reviewed first).

**Suggested wording:** "Apply docs/milestones/M11/github-issue-manifest.json at commit `<sha>` to the
OpTermix repository and Project 8 with GITHUB-PLAN.md section 6, steps 0 to 7."

The OC-3 proposal (close the M08 milestone object and issue #19 after checking their acceptance
evidence; read the wiki first) is **separate and not part of this apply**:
[GITHUB-OC3-PROPOSAL.md](GITHUB-OC3-PROPOSAL.md).

What would be written, in this order (from the repository root, `gh` with the `project` scope):

| Step | Writes | Count |
|---|---|---|
| 0 | none: re-reads issues and cards; must print only `M11 M12 M13 M14`; stop on anything else | 0 |
| 1 | labels `m11`-`m30`, `priority:P2` | 21 |
| 2 | milestone objects M12-M30, no due dates | 19 |
| 3 | Project 8 field `Workflow` (8 options) | 1 |
| 4 | existing issues: 4 retitles, 11 milestones, label changes on 11, 1 comment on #32 | 12 entries |
| 5 | new issues, each added to Project 8 as an issue card with Priority, Size, Estimate, Status, Workflow | 179 issues, 179 cards, 895 field values |
| 6 | Workflow on the 59 existing cards, mirrored from Status | 59 field values |
| 7 | none: counts (expected 238 issues, 20 milestone objects, 238 cards, 0 drafts) | 0 |

How to undo (NOT RUN; keep the work folder that step 0 prints, it holds `created.tsv` and
`items-before.json`):

| Step | Undo |
|---|---|
| 6 | `gh project field-delete --id <Workflow field id>` removes the field and its values from every card; Status is untouched |
| 5 | for each line of `created.tsv`: `gh project item-delete 8 --owner <owner> --id <card id>`, then `gh issue delete <number> -R <repo> --yes` (or close as "not planned" if deletion is not wanted) |
| 4 | `gh issue edit <n> -R <repo> --title "<current title from section 2.4>" --remove-label <added> --add-label <removed>` and `gh api -X PATCH repos/<repo>/issues/<n> -F milestone=null` for each of the 11; delete the #32 comment with `gh api -X DELETE repos/<repo>/issues/comments/<id>` |
| 3 | as step 6 |
| 2 | `gh api -X DELETE repos/<repo>/milestones/<number>` for M12-M30 |
| 1 | `gh label delete <name> -R <repo> --yes` for the 21 new labels |

Undo is in reverse order. Deleting issues needs admin rights on the repository.

## 6. Changes since the 2026-12-11 dry run

The earlier run: 2026-12-11 local time, 2026-12-10T22:06:21Z UTC, 174 issues (commit `3246d9c1`).

| Item | Then | Now | Why |
|---|---|---|---|
| New issues | 174 | **179** | OC-1 option A: M22-S8, M22-S9, M23-S6, M26-S7; OWN-19 for Q14 (M14, P1, XS) |
| Kinds | slice 105, owner-action 15 | slice 109, owner-action 16 | the same five; milestone 19, e2e 30, security 4, release 1 unchanged |
| Estimate | 590 (P0 47, P1 86, P2 41) | **601** (P0 48, P1 89, P2 42) | 3 + 3 + 3 + 1 + 1 |
| Issues and cards after apply | 233 | **238** | 59 + 179 |
| Field values in step 5 | 870 | 895 | 179 x 5 |
| Corrections OR-12 to OR-26 without a slice card | OR-13, OR-17 (M22), OR-18 (M23), OR-26 (M26) | **none** | the four new slices |
| `depends_on` | 0 unknown, 0 later | 0 unknown, 0 later (91 edges) | OWN-19 added to M14-S5, M15-S3, M16-S3 |
| Titles before creation | — | OWN-05, M13-S10 corrected | OC-7, OC-8; OC-16 |
| Bodies | — | 73 manifest issues changed | decided wording for Q7a-Q14; ROADMAP-v2 sections 3, 4, 10 (detail: GITHUB-PLAN.md section 11.1) |
| #32 comment (not posted) | — | gains the provider-reported usage rule (M27) | ROADMAP-v2 section 3 rule 12 |
| Apply condition | the owner's go-ahead (OWN-04) | **M11 pull request merged AND a separate apply authorization** | OC-2 |
| GitHub | 59 issues, 1 milestone object, 20 labels, 59 cards | unchanged | read-only comparison, section 1 |
| `scripts/m11-github-dry-run.py` | — | **not changed**: it handles the new entries | section 7 |

## 7. The dry-run script

`scripts/m11-github-dry-run.py` was **not changed**: it reads the five new manifest entries like the
others and needs no new field. It calls `gh` only through `gh_read` (issue list, label list, project
field-list, item-list, view, `api <path>` without `graphql`, `-X`, `--method`, `-f`, `-F`,
`--field`, `--raw-field` or `--input`) and has no apply mode.

Checks run for this report (2026-12-11, 04:08 to 04:12 UTC):

| Command | Result |
|---|---|
| `python3 scripts/m11-github-dry-run.py` (live, read-only) | exit 0, "all checks passed", 451 lines |
| `... --snapshot <saved answers>` | exit 0, identical output except the "Read ... UTC" line |
| `... --apply`, `--apply=yes`, `--yes`, `apply`, `--force` | exit 2 each ("refused: unknown argument") |
| `python3 -m json.tool docs/milestones/M11/github-issue-manifest.json` | valid JSON |
| `node scripts/name-check.mjs` (repository root) | PASS (0 text findings) |

## 8. NOT CONFIRMED

- Whether the token in use has the write `project` scope; the reads of Project 8 worked, which
  needs read access only.
- What `gh project item-add --format json -q .id` prints on GitHub; the flags exist in gh 2.45.0,
  the command was not run.
- Whether GitHub limits the pace of 179 issue creations in one run; the apply script has no pause.
- Whether deleting an issue also removes its Project 8 card; the undo removes the card first.
- Why GitHub shows 20 labels where GITHUB-PLAN.md section 1 says 21.
- The fake-`gh` rehearsal of the apply commands was not re-run for this report. Since it was run
  (2026-12-10T22:06:59Z UTC, exit 0), section 6 of GITHUB-PLAN.md changed only in its intro sentence
  and a comment line (233 -> 238); the commands are the same. Real `gh` answers were never exercised.
- Whether the Q14 boards `V2-Eco-SSH-Onboarding` and `V2-Eco-Add-Machine-Once` draw a visual grid
  (card OWN-19).
