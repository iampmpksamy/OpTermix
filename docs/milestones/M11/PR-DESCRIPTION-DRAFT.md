# Draft pull request: Milestone 11, architecture reconciliation, upstream audit and artifact-first design

**Text for one pull request** from `milestone/m11-architecture` to `main`. The owner authorized one
push and one pull request after the pre-push checks pass (OC-4, 2026-12-11). **Not posted yet:** the
closure pre-push check stopped the push (PRE-PUSH-REVIEW.md section 6, finding H-1). Nothing is merged
or released by this pull request without the owner's separate merge approval. Update the HEAD and
counts at posting time.

---

**Title:** `[M11] Architecture reconciliation, upstream audit and artifact-first design (docs and designs only)`

## Summary

Milestone 11 is an audit and design milestone. This branch adds the audit of OpTermix 0.12.0, the
target architecture (five planes, PostgreSQL with pgvector, SSH vault, recording, tenants,
orchestrator, Second Brain), UI/UX v2 (92 boards) with an editable FigCraft file, System Map v2
with all 39 Mermaid diagrams rendered, the roadmap M12 to M30 with a GitHub plan (not applied),
isolated prototypes and their evidence, and the ten milestone reports.

**Milestone status: PARTIALLY COMPLETE, accepted by the owner on 2026-12-11 (OC-5).** 31 of 33
acceptance gates MET, 2 PARTIALLY MET (4, 24), 0 NOT MET; the new-name branding proofs are SKIPPED
for M11 by owner decision (OC-6) and run in M12. B1 (herdr-core 0.1.23 execution tests) and B2
(reproducible build) stay BLOCKED and are M12-S4 release gates. Not COMPLETE AND VERIFIED. See
`docs/milestones/M11/MILESTONE-11-ACCEPTANCE.md` section "Closure (2026-12-11, owner decisions)".

The owner's decisions of 2026-12-11 (Q7a-Q14 approved, some with conditions; roadmap accepted as the
baseline with twelve corrections; GitHub option A; storage and upstream rules) are recorded in
`docs/milestones/M11/OWNER-DECISIONS-PENDING.md` Part 5 and `design/ARCHITECTURE-DECISIONS.md`.
Architecture approval is not risk acceptance: every AR keeps its own gate.

## What changed

- `design/`: audit (`audit/`), references and traceability, product vision, AS-IS and TO-BE maps,
  architecture (10 files), database (7 files incl. `ROLLBACK-SECURITY.md`), activity, knowledge,
  security (threat model T1-T23), API contracts (`openapi.yaml`, WebSocket), deployment, upstream
  comparisons and integration plan, branding inventory and migration plan, licences, orchestrator
  design with the final corrections (section 20) and `BOARD-CORRECTIONS.md`, `ROADMAP-v2.md`,
  `ARCHITECTURE-DECISIONS.md` (OD-1 to OD-12, and Q7a-Q14 decided 2026-12-11).
- `design/ui-ux/v2/`: 92 boards on 12 pages, canvas, boards PDF (93 pages);
  `design/OpTermix-Master-v2.figcraft` (24,385 layers, 61 components, 172 instances);
  `design/figcraft-uiux-v2/` build pipeline.
- `design/system-map/`: `SYSTEM-MAP-v2.pdf` (127 pages, 39 rendered diagrams as searchable SVG, repository links)
  and its offline build in `design/system-map/build/` (pinned Mermaid 12.4.1, not vendored).
- `docs/milestones/M11/`: the ten reports, blockers, owner decision register, M12 scope, GitHub plan,
  manifest and dry run (179 issues, not applied), OC-3 proposal, R6/R7 upstream issue drafts (not
  filed), storage plan (nothing removed), pre-push review, staging package for herdr-core 0.1.23, and evidence
  (stage F and final validation: core integrity and Authenticode, PostgreSQL F1-F5 and rollback
  security, baseline regression logs, FigCraft validation, Mermaid render results, storage audit, public summary).
- `scripts/`: `m11-export.sh` (export with checksum manifest, non-destructive),
  `m11-github-dry-run.py` (read-only `gh` only, refuses writes), and additive entries in
  `scripts/name-check.allow.json`.

## What did not change

- **No product code.** `git diff --stat main..HEAD -- src crates gateway connector web android protocol .github deployment packaging distribution Cargo.toml Cargo.lock`
  is empty. 336 files added, 2 modified (`design/README.md` +5 lines, `scripts/name-check.allow.json`
  +94 lines), 0 deleted, 0 lines removed.
- **No feature is implemented by this pull request.** Every designed capability stays DESIGN ONLY
  or NOT IMPLEMENTED until the milestone named in `design/ROADMAP-v2.md` builds and tests it.
- No release, no tag, no live Hub change, no database migration, no GitHub issue, milestone,
  label or Project 8 change.
- herdr-core stays at 0.1.22; 0.1.23 is not adopted.

## Evidence

| Area | Result | Where |
|---|---|---|
| Baseline regression on the 0.12.0 code (sandboxes, loopback) | 37 runs: 34 PASS, 3 FAIL (one intermittent connector test that passed 3 of 3 alone and in CI; a socket-path limit of the host; an uninstalled dev dependency), none a product defect; 10 of the 12 Hub suites CI does not run: 10 PASS, 2 SKIPPED with reasons | `docs/milestones/M11/evidence/final-regression/REGRESSION-RESULTS.md`, `SECURITY-SUITES-CI-PLAN.md` |
| PostgreSQL 18.7 + pgvector 1.0.0 (generated fixtures, isolated container) | stage F 15/15; final F1 43/43, F3 13/13 + 10/10 concurrent, F4 PASS (0 differences in 624,318 fields), F5 40/40 at the database (API tests DESIGN ONLY), F2 isolation PASS and performance measured; rollback security 22/22 | `evidence/stageF-postgres/`, `evidence/final-postgres/RESULTS.md` |
| herdr-core 0.1.23 | integrity PASS (hashes, archive contents, source); Authenticode valid offline for 0.1.23 and 0.1.22; no binary executed; execution tests BLOCKED (B1); reproducible build BLOCKED (B2) | `evidence/stageF-core/CORE-0.1.23-VERIFICATION.md`, `staging-package/` |
| System Map v2 | 39 of 39 diagrams rendered offline, 0 network requests, 0 automated issues; PDF 127 pages | `design/system-map/build/README.md`, `evidence/final-mermaid/` |
| FigCraft | rebuild, three round trips, native GUI test on a virtual display (edit and move, saved, diff shows exactly those changes) | `evidence/final-figcraft/FIGCRAFT-VALIDATION.md` |
| GitHub plan | fresh dry run 2026-12-11T04:08Z against live read-only data: 179 issues (estimate 601), 19 milestones, 91 dependencies checked, 0 duplicates, all 59 existing cards and statuses kept; nothing applied (after merge and a separate apply authorization only) | `docs/milestones/M11/GITHUB-DRY-RUN.md` |
| Pre-push review | no credential, key or token; P-1 to P-9 fixed in the tree; history finding H-1 handled as the owner decided (section 6) | `docs/milestones/M11/PRE-PUSH-REVIEW.md` |

## Blocked items

| # | Item | Unblocked by |
|---|---|---|
| B1 | herdr-core 0.1.23 execution tests T1-T6 and W1 (PATH order, lifecycle, session continuity, resume off by default, protocol compatibility with 0.1.23, rollback, Windows-native signature) | dedicated disposable Linux and Windows staging environments off the production host (not a normal hosted runner), networking off during tests; package ready in `docs/milestones/M11/staging-package/` |
| B2 | reproducible build and provenance of 0.1.23 | an ephemeral, secret-free CI job (source build and provenance only) or the staging machine; not waived |

B3 (Mermaid rendering) is closed for the 39 diagrams. M12 can start and ship on herdr-core 0.1.22
without B1 and B2; only adopting 0.1.23 waits for them.

## Review guide

1. `docs/milestones/M11/MILESTONE-11-ACCEPTANCE.md` (closure section): the 33 gates.
2. `docs/milestones/M11/MILESTONE-11-BLOCKERS.md` (end of file) and
   `docs/milestones/M11/OWNER-DECISIONS-PENDING.md` (Part 5, decision register).
3. `docs/milestones/M11/MILESTONE-11-HANDOVER.md` (closure section): commits, checks,
   M12 readiness.
4. Designs: `design/ARCHITECTURE-DECISIONS.md`, `design/system-map/TO-BE.md`, `design/ROADMAP-v2.md`;
   orchestrator corrections in `design/orchestration/ORCHESTRATOR-DESIGN.md` section 20.
5. Artifacts: `design/system-map/SYSTEM-MAP-v2.pdf`, `design/ui-ux/v2/UI-UX-v2-boards.pdf`,
   `design/OpTermix-Master-v2.figcraft`.
6. Large binaries need no line review: the two PDFs and the FigCraft file are generated from the
   committed sources (rebuild commands in `design/system-map/build/README.md` and
   `design/ui-ux/v2/README.md`).
7. Cheap checks from the repository root:

```
git diff --stat main..HEAD -- src crates gateway connector web android protocol   # empty
node scripts/name-check.mjs
pdfinfo design/system-map/SYSTEM-MAP-v2.pdf | grep Pages                         # 127
pdfinfo design/ui-ux/v2/UI-UX-v2-boards.pdf | grep Pages                         # 93
figcraft-cli info design/OpTermix-Master-v2.figcraft | head -1                   # 24385 nodes
python3 -c "import yaml;yaml.safe_load(open('design/api-contracts/openapi.yaml'))"
python3 -m json.tool docs/milestones/M11/github-issue-manifest.json >/dev/null
```

CI note: this branch changes no code, so the code jobs should behave as on `main`; every push still
starts all workflows.

## Owner decisions after this pull request

Recorded in `docs/milestones/M11/OWNER-DECISIONS-PENDING.md` Part 5.5:

- **Merge approval and merge method** (merge commit or squash; size note P-6). This pull request is
  not merged automatically.
- After the merge: the GitHub apply (OC-2), the OC-3 closures, filing the R6/R7 drafts (OC-18), the
  storage actions (OC-9 to OC-15), and the separate authorization of Milestone 12
  (`docs/milestones/M11/M12-SCOPE.md` section 1.1 lists the starting conditions).
- Dedicated Linux and Windows staging for B1 (M12-S4).

🤖 Generated with [Claude Code](https://claude.com/claude-code)

https://claude.ai/code/session_013a8usMWJ2CgADSVLpHMBCM
