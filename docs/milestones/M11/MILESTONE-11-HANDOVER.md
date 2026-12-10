# Milestone 11: handover

For the owner and for whoever starts Milestone 12. Times are UTC.

**Milestone 11 status: PARTIALLY COMPLETE.** The audit, the designs, UI/UX v2 with its FigCraft
file, System Map v2, the PostgreSQL prototype, the roadmap and the GitHub plan exist and passed
their checks, but B1 (herdr-core 0.1.23 execution tests, including protocol compatibility), B2
(reproducible build) and B3 (Mermaid rendering) are BLOCKED and stay BLOCKED; 28 of 33 acceptance
gates are MET and 5 PARTIALLY MET ([MILESTONE-11-ACCEPTANCE.md](MILESTONE-11-ACCEPTANCE.md)).
Nothing in M11 is a built feature.

## 1. State of the branch

| Item | State |
|---|---|
| Branch | `milestone/m11-architecture`, local only, **not pushed** |
| Base | `main` at `01311af7` (release v0.12.0, 2026-12-10) |
| HEAD | `3bbe0369` (2026-12-10T20:04:48Z), 16 commits on the base |
| Change | 203 files, +40,172 lines, 0 deletions; no product code ([MILESTONE-11-IMPLEMENTATION-REPORT.md](MILESTONE-11-IMPLEMENTATION-REPORT.md) section 1) |
| Uncommitted | the stage G report set: eight new files in `docs/milestones/M11/` and the updated stage table of `MILESTONE-11-PLAN.md` and status line of `MILESTONE-11-BLOCKERS.md` |
| Activity log | has no line for writing this report set yet; add one when committing it (this stage was limited to the files named in its task) |
| GitHub | unchanged: no issue, milestone, label, project field or card created or edited; no pull request |
| Live Hub | untouched (0.12.0, SQLite schema 3) |

Commits, oldest first (author time in UTC; detail in the implementation report section 2):

| SHA | Time | Stage |
|---|---|---|
| `860013dc` | 2026-12-10T14:00:45Z | A: baseline audit |
| `c12437a6` | 2026-12-10T14:18:59Z | B: upstream, namespace, licences, agent capabilities |
| `ecf80f75` | 2026-12-10T14:30:15Z | C: product vision, AS-IS, TO-BE, gap analysis |
| `fcbb5922` | 2026-12-10T14:56:26Z | D: target architecture |
| `2af56c54` | 2026-12-10T18:43:25Z | owner decisions OD-1 to OD-12 recorded |
| `f6d15187` | 2026-12-10T18:55:25Z | OD-1 to OD-12 applied to 31 design files |
| `02da1aab` | 2026-12-10T18:59:31Z | E: orchestrator, ecosystem, state boards |
| `700951d3` | 2026-12-10T19:16:57Z | E: web infrastructure and desktop boards |
| `2ec9c141` | 2026-12-10T19:17:42Z | E: administration boards |
| `39a88427` | 2026-12-10T19:24:44Z | F: herdr-core 0.1.23 integrity checks |
| `94962914` | 2026-12-10T19:25:05Z | E: Android, iOS, tablet, Wear OS boards |
| `e4a4ea98` | 2026-12-10T19:29:38Z | E: canvas, FigCraft file, PDFs |
| `c0e6b1ed` | 2026-12-10T19:29:51Z | name-check allow-list for v2 boards |
| `7501294d` | 2026-12-10T19:46:22Z | F: PostgreSQL 18 + pgvector prototype |
| `d0dafc57` | 2026-12-10T19:54:01Z | F findings folded into the designs |
| `3bbe0369` | 2026-12-10T20:04:48Z | G: roadmap and GitHub plan |

## 2. Checks on this report set

Re-run at 2026-12-10T20:08Z before writing, exact output in
[MILESTONE-11-TEST-REPORT.md](MILESTONE-11-TEST-REPORT.md) section 2: name check PASS, FigCraft
info 23,857 nodes, PDFs 79 and 93 pages, `openapi.yaml` parses, manifest JSON parses, relative
links 453 in 58 files with 0 broken, no product code in the diff. After the ten files were written,
the link check and the name check were run again over the same folders: see the final lines of
section 7 below.

## 3. How to review

1. Read [MILESTONE-11-ACCEPTANCE.md](MILESTONE-11-ACCEPTANCE.md) (one page), then
   [MILESTONE-11-BLOCKERS.md](MILESTONE-11-BLOCKERS.md).
2. Decisions register: [design/ARCHITECTURE-DECISIONS.md](../../../design/ARCHITECTURE-DECISIONS.md)
   (SD-1 to SD-9, D1 to D5, SC-1 to SC-8, OD-1 to OD-12).
3. Target and plan: [design/system-map/TO-BE.md](../../../design/system-map/TO-BE.md),
   [design/ROADMAP-v2.md](../../../design/ROADMAP-v2.md) (sections 2, 4 and the M12 part of 5).
4. UI/UX v2: open `design/ui-ux/v2/UI-UX-v2-boards.pdf` (one board per page), or a board file
   `design/ui-ux/v2/project/*.dc.html` in a browser, or `figcraft design/OpTermix-Master-v2.figcraft`.
   Index: [design/ui-ux/v2/README.md](../../../design/ui-ux/v2/README.md).
5. Evidence: [evidence/stageF-core/](evidence/stageF-core/CORE-0.1.23-VERIFICATION.md) and
   [evidence/stageF-postgres/](evidence/stageF-postgres/POSTGRES-PROTOTYPE-RESULTS.md).
6. GitHub plan: [GITHUB-PLAN.md](GITHUB-PLAN.md) sections 2-4 and 6 (commands, not run).
7. Reproduce the cheap checks from the repository root:

```
git diff --stat main..HEAD -- src crates gateway connector web/src android protocol   # must be empty
node scripts/name-check.mjs
figcraft-cli info design/OpTermix-Master-v2.figcraft | head -3
pdfinfo design/system-map/SYSTEM-MAP-v2.pdf | grep Pages
pdfinfo design/ui-ux/v2/UI-UX-v2-boards.pdf | grep Pages
python3 -c "import yaml;yaml.safe_load(open('design/api-contracts/openapi.yaml'))"
python3 -m json.tool docs/milestones/M11/github-issue-manifest.json >/dev/null
```

The FigCraft rebuild (`design/figcraft-uiux-v2/build.sh`) and the PostgreSQL prototype are heavy:
one at a time on the homelab, through `scripts/heavy.sh`.

## 4. What the owner must decide

### 4.1 Open questions Q7 to Q14

Q7-Q13 have a proposal written into the design, marked "owner to confirm"
([MILESTONE-11-BLOCKERS.md](MILESTONE-11-BLOCKERS.md):51-57). Q14 is new.

| # | Question | Proposal or options | Needed by |
|---|---|---|---|
| Q7 | SC-4 workspace vs space; SC-5 Mode B relays bytes to allow-listed targets with SSH end to end from the Hub; SC-6 connector and headless agent as one library with two modes | keep as proposed | M13 (SC-4, SC-6), M16 (SC-5) |
| Q8 | retention not named by OD-7; hot and warm boundaries; audit floor | 5 years; project life + 90 days; 14 days; floor not below 1 year | M13 (audit, pairing), M18 |
| Q9 | personal history across machines of independent client organizations | assembled at query time; nothing copied across the boundary | M18 |
| Q10 | index personal-workspace AI prompt text by default? | off until enabled | M26 |
| Q11 | 128-bit fingerprints also for device pairing, and from which release | yes, from M14 or M16 | M14 |
| Q12 | emergency access: approval by the Organization Owner or visibility afterwards | reason, step-up, time limit, read-only, visible to Owner and Auditors | M13 |
| Q13 | a `nas_admin` grant | add it, with approval and step-up | M14 |
| **Q14** | how a Mode A host key is shown to a person who confirms it: a 128-bit fingerprint in grouped hex (the OD-10 "human-verifiable, at least 128 bits" form) or the OpenSSH `SHA256:` base64 form | no proposal yet. Facts: the Hub today shows `SHA256:…` plus a 4×4 grid (`gateway/src/hostkey.rs:12-14`), which matches what `ssh-keygen -l` prints on the machine; grouped hex is shorter to read aloud but is a new format. Raised in stage E (activity log :41); **not yet in the blockers file or in the GitHub manifest** | M14 (machine registry screens) or M15 (vault onboarding) |

Before the GitHub plan is applied, Q14 should get its own owner-action card like OWN-07 to OWN-13.

### 4.2 Accepted risks to re-accept or decide

From [design/security/THREAT-MODEL.md](../../../design/security/THREAT-MODEL.md):321-339 and the
manifest cards OWN-14 to OWN-18: AR-2 and AR-7 before the M13 merge; AR-3 before the vault stores a
real credential (M15); AR-1 by the M16 merge; AR-4 by the M17 merge; the new AR-8 to AR-11 (AR-11
before M16, AR-8 and AR-9 before M19, AR-10 before M22).

### 4.3 Unblocking B1-B3

| # | Blocked | What the owner can do | Card |
|---|---|---|---|
| B1 | herdr-core 0.1.23 execution tests T1-T6, W1 | provide a disposable VM or separate staging machine (Linux x86-64; a Windows 11 VM for W1), networking off during tests | OWN-05 |
| B2 | reproducible build of 0.1.23 | the same VM or a CI job; or accept in writing that origin stays unproven | OWN-05 |
| B3 | Mermaid rendering | allow fetching a pinned mermaid release, or installing `@mermaid-js/mermaid-cli`, for rendering only | OWN-06 |

### 4.4 Two stage F proofs not executed

"Existing runtime behavior" (v0.12.0 suites in a sandbox) and the branding compatibility proofs
were neither run nor listed as blocked (test report section 4.3). Choose: accept them as SKIPPED
for M11 (their first runs are M12-S8 for the hand-run suites and E2E-25 for branding), or ask for a
sandbox run before M11 is closed.

### 4.5 GitHub apply go-ahead

[GITHUB-PLAN.md](GITHUB-PLAN.md) section 6 holds the commands (not run): labels, 19 milestone
objects, a Project 8 "Workflow" field, retitles of #32, #33, #20, #21, then 174 new issues added to
Project 8 as real issues (never drafts), then a verification (233 issues, 20 milestone objects).
Separate decisions (section 8): close the M08 milestone object; close #19 [M10]; a wiki roadmap
page after its current content has been read. The go-ahead is card OWN-04.

### 4.6 Push and merge go-ahead

Proposed order, each step only with the owner's word:

1. Commit this report set and the activity-log line on the milestone branch.
2. Push the branch once (every push starts all CI workflows) and open one pull request to `main`.
3. The owner reviews and merges; the merge method is the owner's choice (a merge commit keeps the
   sixteen stage commits traceable).
4. No release and no live Hub change come from M11.

## 5. Evidence-based scope of Milestone 12

From [design/ROADMAP-v2.md](../../../design/ROADMAP-v2.md):146-194 and [GITHUB-PLAN.md](GITHUB-PLAN.md)
(M12 block). M12 is **not started** by this hand-over.

**Objective.** One pinned, verified source for every upstream version; no floating `latest`; the
first backend rebranding release with a tested compatibility path; the hand-run test suites in CI.

| Work | Why (evidence) |
|---|---|
| M12-S1 upstream lock file and `scripts/upstream-pins check` | core version is a literal in about 40 places ([TECHNICAL-DEBT.md](../../../design/audit/TECHNICAL-DEBT.md) H) |
| M12-S2 pinned core install and update paths | three desktop paths fetch the latest unchecked (upstream report section 2) |
| M12-S3 monitor, compatibility, core-integration and release-validation workflows | [UPSTREAM-INTEGRATION-PLAN.md](../../../design/upstream/UPSTREAM-INTEGRATION-PLAN.md) section 4 |
| M12-S4 adopt herdr-core 0.1.23 behind T1-T6 and W1 | **gated**: B1 closed, R6 and R7 measures proven; ship only after B2 or written acceptance. M12 can ship on 0.1.22 without it |
| M12-S5, S6 brand releases R1 and R2, the `opx` name | [BRAND-MIGRATION-PLAN.md](../../../design/branding/BRAND-MIGRATION-PLAN.md) section 5; dual names, `OPTERMIX_*` read first with `REA_*` fallback |
| M12-S7 Settings › Updates › Runtime & Dependencies | integration plan section 6; boards `V2-Admin-Updates`, `V2-Win-Settings-Updates` |
| M12-S8 hand-run Hub and desktop suites into CI | evidence debt: 12 of 13 Hub suites, `crates/herdr-shell`, Bun tests not in CI ([CODEBASE-AUDIT.md](../../../design/audit/CODEBASE-AUDIT.md):412-421) |
| SEC-12 blocking dependency scans and an SBOM for every lockfile; SEC-13 decision on open item 27(h) | [SECURITY-GAP-ANALYSIS.md](../../../design/audit/SECURITY-GAP-ANALYSIS.md) section 4 |
| E2E-23, E2E-24, E2E-25 | core upgrade without destructive changes; rollback of a failed integration; upgrade of pre-0.9.0 installations |
| #27 desktop uninstall, DPI and reboot checks | touched by the program renames of R1 and R2 |

Closed before M12 starts: the owner's acceptance of M11 (this status). Not in M12: PostgreSQL,
tenants and roles (M13-M14), the vault (M15), anything that needs B3 (Mermaid by the end of M13).

## 6. Risks carried into M12

R6 and R7 (0.1.23 resume and PATH); upstream origin unproven (no signatures, B2); the desktop's
unpinned install and update paths until M12-S2 lands; F2 (RLS and GIN indexes) and F4 (id overflow
check) before the M13 cutover; renames that cannot be transparent (CasaOS app id, Compose volumes,
key-store ids, signed-string prefixes).

## 7. Post-write checks

Run at 2026-12-10T20:17Z, after the ten files were written, from the repository root:

| Check | Output | Result |
|---|---|---|
| Relative-link check over `design/**/*.md` and `docs/milestones/M11/*.md` (now including the new reports) | `files 66, relative links 610, broken 0` (one false match, a link-like text in inline code in the test report, was reworded first) | PASS |
| `node scripts/name-check.mjs` | `name-check: 1285 files scanned, 0 text and 59 comment findings, 462 allowed, 89 in history; PASS` | PASS for tracked files; the new reports are untracked, so the script does not scan them yet |
| The script's old-name pattern (`scripts/name-check.mjs:30`) applied to the ten report files with `grep -P` | 0 files match | PASS |

Run the name check again after the reports are committed.
