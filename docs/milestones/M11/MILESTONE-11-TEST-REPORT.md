# Milestone 11: test report

Branch `milestone/m11-architecture`, HEAD `3bbe0369` (16 local commits on `main` at `01311af7`,
release v0.12.0). Times are UTC. The local date was already 2026-12-11 while UTC was 2026-12-10
from 18:30Z on; the design files use the local date.

## 1. What this report covers

Milestone 11 is an audit and design milestone. **No product test suite (cargo test, npm test,
Gradle, the Hub Node suites, Playwright) was run in M11**: the milestone rules forbid builds and
product tests on this host ([../../../design/audit/CODEBASE-AUDIT.md](../../../design/audit/CODEBASE-AUDIT.md):375).
What was executed are document checks, artifact builds, and two isolated stage F proofs.

Results use exactly: **PASS**, **FAIL**, **SKIPPED** (deliberately not run, with the reason),
**BLOCKED** (could not be run; stays blocked until the named blocker is closed).

Three kinds of rows are kept apart:

| Kind | Meaning | Section |
|---|---|---|
| Re-run in stage G | executed by this report's author at 2026-12-10T20:08Z; exact output below | 2 |
| Newly executed in M11 | executed during stages A-G of M11, recorded in the activity log or an evidence file | 3, 4 |
| Recorded, earlier milestone | a result from M08-M10, cited with its date and source; **not re-run in M11** | 6 |

## 2. Checks re-run in stage G (2026-12-10T20:08Z)

Run from the repository root at `3bbe0369`. Tools: node v22.23.5, Python 3.12.3, figcraft-cli
0.20.0, pdfinfo 24.02.0. All read-only.

| # | Command | Exact output | Result |
|---|---|---|---|
| G1 | `node scripts/name-check.mjs` | `name-check: 1285 files scanned, 0 text and 59 comment findings, 462 allowed, 89 in history; PASS` (exit 0) | PASS |
| G2 | `figcraft-cli info design/OpTermix-Master-v2.figcraft \| head -3` | `design/OpTermix-Master-v2.figcraft — OpTermix-Master-v2 (23857 nodes, 0 styles, 0 variables, 0 images)`<br>`page 1 "Ecosystem v2": 1444 nodes, 8 top-level`<br>`  2 FRAME "Note · Ecosystem v2. Boards follow design/syste" 1440.0×144.0` (exit 0) | PASS |
| G3 | `pdfinfo design/system-map/SYSTEM-MAP-v2.pdf \| grep Pages` | `Pages:           79` | PASS |
| G4 | `pdfinfo design/ui-ux/v2/UI-UX-v2-boards.pdf \| grep Pages` | `Pages:           93` | PASS |
| G5 | `python3 -c "import yaml;yaml.safe_load(open('design/api-contracts/openapi.yaml'))"` | no output, exit 0 | PASS (parses; not a schema validation) |
| G6 | `python3 -m json.tool docs/milestones/M11/github-issue-manifest.json >/dev/null` | no output, exit 0 | PASS |
| G7 | Relative-link check over `design/**/*.md` and `docs/milestones/M11/*.md` (Python: every Markdown link target outside code fences that is not a URL or an anchor must exist relative to its file) | `files 58, relative links 453, broken 0` | PASS |
| G8 | `git diff --stat main..HEAD -- src crates gateway connector web/src android protocol` | empty output | PASS (no product code changed) |
| G9 | `git diff --shortstat main..HEAD` | ` 203 files changed, 40172 insertions(+)` | PASS (0 deletions) |
| G10 | Secrets and hosts scan of the added lines (`git diff main..HEAD \| grep '^+'` for private-key headers, common token prefixes, IPv4 addresses, the owner's domain) | 0 key or token matches; IPv4 matches are only `127.0.0.1`, `0.0.0.0`, documentation ranges (`192.0.2.x`, `198.51.100.x`, `203.0.113.x`) and non-address numbers; 0 domain matches | PASS |

G7 found the same as the stage D and stage F link checks (activity log :38, :48). The ten files of
this stage were written after G7; their links were checked again before hand-over (section 8).

## 3. Newly executed in M11, stages A-E and G

Source: [BUILD-ACTIVITY-LOG.md](BUILD-ACTIVITY-LOG.md) (line numbers given as `:n`).

| # | Time (UTC) | Command or check | Result | Evidence |
|---|---|---|---|---|
| A1 | 2026-12-10T07:57Z | Baseline: `git status`, branch, tags, stash | PASS: `main` at `01311af7`, clean, latest tag v0.12.0, no stash | :7 |
| A2 | 2026-12-10T07:57Z | `pdfinfo` on the eight reference PDFs | PASS: all present, 63 pages | :8 |
| A3 | 2026-12-10T08:05Z | `gh` read-only: milestones, issues, Project 8, pull requests | PASS: 47 closed and 12 open issues, 1 milestone object, 59 project items, no open PR | :12 |
| B1n | 2026-12-10T14:18Z | `node scripts/name-check.mjs` after stage B | **FAIL**, then PASS after allow-list entries with reasons were added (`scripts/name-check.allow.json`, +72 lines over M11) | :25 |
| C1 | 2026-12-10T14:30Z | Mermaid structure check of `AS-IS.md` and `system-map.mmd` (script; no renderer) | PASS (structure only); rendering BLOCKED, see B3 | :28 |
| D1 | 2026-12-10T14:53Z | `openapi.yaml` YAML parse; OAS 3.1 JSON Schema check by the stage D agent | PASS (parse); schema check recorded by the agent, not re-run (NOT CONFIRMED) | :33 |
| D2 | 2026-12-10T14:56Z | Relative-link check over `design/` and `docs/milestones/M11` | PASS: 0 broken | :35 |
| D3 | 2026-12-10T18:55Z | Link check, name check, openapi parse after applying OD-1..OD-12 to 31 files | PASS (0 broken; PASS; parses) | :38 |
| E1 | 2026-12-10T19:29Z | Canvas merge: every board file exists, every page exists, no overlap, each board once | PASS: 12 pages, 92 boards, 29 notes | :46; [ui-ux/v2/README.md](../../../design/ui-ux/v2/README.md):30-40 |
| E2 | 2026-12-10T19:29Z | FigCraft build `design/figcraft-uiux-v2/build.sh` (`figcraft-cli run`) | PASS: 22,654 steps, 23,857 layers | same |
| E3 | 2026-12-10T19:29Z | Reopen: `figcraft-cli convert` to JSON and back, `figcraft-cli diff` | PASS: "same counts: 23857 layers, 0 styles, 0 variables, 0 images" | same |
| E4 | 2026-12-10T19:29Z | Export every page, compare with browser render (`score.py`, pixels off by more than 40) | PASS with a known difference: 92 of 92 exported, mean 2.83 %, median 1.65 %; the five Wear OS boards 22.6-23.7 % (round watch face against square frame) | `design/figcraft-uiux-v2/score.json` |
| E5 | 2026-12-10T19:29Z | `SYSTEM-MAP-v2.pdf` (79 p.) and `UI-UX-v2-boards.pdf` (93 p.) generated; `pdftotext` finds board titles | PASS | :46 |
| E6 | 2026-12-10T19:29Z | Fetch a pinned mermaid library to render the diagrams | **BLOCKED** (refused by the session safety check; B3) | :46 |
| E7 | 2026-12-10T19:29Z | Opening the FigCraft file in the FigCraft desktop window | SKIPPED (command-line reopen used instead) | README:40 |
| G-1 | 2026-12-10T19:54Z | Link check and name check after folding stage F findings into 8 files | PASS | :48 |
| G-2 | 2026-12-10T20:04Z | Roadmap dependency check (49 rows) | PASS after one fix: 47 OK, 1 inversion found and fixed, 1 conditional on B1 | [ROADMAP-v2.md](../../../design/ROADMAP-v2.md):812-815 |
| G-3 | 2026-12-11 (local) | Manifest duplicate and dependency check, offline (titles and IDs against 59 existing issues; `depends_on`; JSON parse; name pattern) | PASS: 0 duplicates, 0 collisions after step 4, 0 unknown or later dependencies | [GITHUB-PLAN.md](GITHUB-PLAN.md):516-536 |
| G-4 | 2026-12-11 (local) | `gh` read-only state for the GitHub plan | PASS: same counts as the baseline | GITHUB-PLAN.md:12-34 |

## 4. Stage F proofs, newly executed in M11

### 4.1 herdr-core 0.1.23 integrity (from 2026-12-10T19:17:20Z; no binary executed)

Source: [evidence/stageF-core/CORE-0.1.23-VERIFICATION.md](evidence/stageF-core/CORE-0.1.23-VERIFICATION.md):20-39.

| # | Check | Result |
|---|---|---|
| F-C1 | Latest stable still 0.1.23, tag `v0.1.23`, commit `d2148434…` | PASS |
| F-C2 | Download 0.1.23 Linux x86-64, Linux aarch64, Windows x86-64; 0.1.22 Linux x86-64; both manifests | PASS |
| F-C3a | Each archive SHA-256 equals its manifest entry (4 archives) | PASS |
| F-C3b | 0.1.22 Linux archive equals the repository pin (`Dockerfile`, `ci.yml`) | PASS |
| F-C3c | 0.1.22 binary in the archive equals the repository's binary pin | PASS |
| F-C3d | Manifests equal stage B's copies; `latest.json` equals the 0.1.23 manifest | PASS |
| F-C4a | Archive members safe (no absolute path, `..`, link or device) | PASS |
| F-C4b | Static file facts (type, architecture, interpreter, libraries, version string) | PASS (recorded) |
| F-C5a | Signature for manifest or archives | **FAIL as an origin check**: none published |
| F-C5b | Authenticode on Windows `herdr-core.exe` | present; validity NOT CONFIRMED (needs W1) |
| F-C5c | GitHub attestations, SBOM, provenance | not found (404; whether none exist: NOT CONFIRMED) |
| F-C6a | Source tarball of `v0.1.23` names commit `d2148434…` | PASS |
| F-C6b | Reproducible build comparison | **BLOCKED** (B2) |
| F-C7a | PATH change read in source | PASS, with a correction to stage B (risk R7) |
| F-C7b | OSC 7577 resume read in source | PASS; no switch to turn it off (risk R6) |
| F-C8 | All execution tests (T1-T6, W1) | **BLOCKED** (B1), section 5 |

### 4.2 PostgreSQL 18 + pgvector prototype (2026-12-10, 19:19-19:45Z)

One throwaway container from `pgvector/pgvector@sha256:63e9cea0…3d2f2d` (PostgreSQL 18.7, pgvector
1.0.0), `--network none`, no port, no mount, `--cap-drop ALL` plus `CHOWN SETUID SETGID`, tmpfs
data, 1 CPU, 1 GiB; generated fixtures only. Removed by exact name afterwards; Docker counts
unchanged (140 containers, 42 volumes, 54 networks). Scripts and SQL are committed under
[evidence/stageF-postgres/](evidence/stageF-postgres/). Source:
[POSTGRES-PROTOTYPE-RESULTS.md](evidence/stageF-postgres/POSTGRES-PROTOTYPE-RESULTS.md):18-38.

| # | Check | Result | Finding |
|---|---|---|---|
| P1 | Startup | PASS | — |
| P2 | `CREATE EXTENSION vector` | PASS | — |
| P3 | Schema prototype (38 tables, 7 schemas, 5 partitions) | PASS | F5: `workspaces` statement does not parse |
| P4 | Foreign keys and integrity (19 bad rows refused) | PASS | F1: cross-tenant reference through plain foreign keys |
| P5 | Tenant isolation, RLS enabled and forced | PASS | — |
| P6 | JSONB payloads and GIN | PASS | F2: GIN unused by the app role under RLS (86 ms against 0.4 ms) |
| P7 | De-duplication by (stream, epoch, seq), with concurrency | PASS | F3: key not unique on the partitioned table; other tenant's stream swallows events |
| P8 | `timestamptz` with a skewed client clock | PASS | F5: `clock_skew_ms int` overflow |
| P9 | Full-text search under RLS | PASS | F2 applies |
| P10 | Vector search, HNSW, RLS filters (recall@10 0.994) | PASS | — |
| P11 | Transactional outbox, `SKIP LOCKED`, 2 workers, 601 rows | PASS | — |
| P12 | Durable task queue, 2,000 tasks, fencing token | PASS | — |
| P13 | SQLite schema 3 → PostgreSQL on generated fixtures (624,318 fields, 0 differences; 9 negative fixtures stop with named errors) | PASS (first run FAIL from a validator bug comparing `1` with `'1'`; validator fixed, run repeated) | F4: id overflow refused (`E_ID_OVERFLOW`) |
| P14 | Backup and restore (`pg_dump`, `pg_restore`) | PASS | — |
| P15 | Migration rollback (source SHA-256 unchanged; fence and roll back) | PASS | — |

Totals: 15 PASS, 0 FAIL, 0 BLOCKED. PASS means "the mechanism works on small synthetic data in
this container", not production volume, the Rust Hub or the owner's database
(POSTGRES-PROTOTYPE-RESULTS.md:14-16). Not tested: listed at :418-433.

### 4.3 Stage F items of master prompt section 30, item by item

| Item | Result | Evidence or reason |
|---|---|---|
| Herdr Core candidate compatibility | integrity PASS; execution **BLOCKED** (B1) | 4.1 |
| Existing runtime behavior | **SKIPPED**: no v0.12.0 suite was run in a sandbox; M11 rules forbid product tests on this host. Only recorded results exist (section 6). Not listed in the blockers file | this report |
| PostgreSQL connection and schema prototypes | PASS (P1-P3, P5) | 4.2 |
| Migration against sanitized fixtures | PASS (P13, P15), generated fixtures, not a sanitized copy of a real database | 4.2 |
| Structured event contract | PASS for de-duplication and time handling (P7, P8); the event envelope JSON schema of `EVENT-SCHEMA.md` was not validated against samples (SKIPPED) | 4.2 |
| Protocol compatibility | **BLOCKED** (test T5, part of B1) | 5 |
| Branding compatibility strategy | **SKIPPED**: designed only (`BRAND-MIGRATION-PLAN.md` section 3); first proof is E2E-25 in M12. Not listed in the blockers file | — |
| Representative authorization boundaries | PASS at the database level (P4 with F1, P5, P10); Hub and API authorization not exercised (SKIPPED; the engine is M14) | 4.2 |

## 5. Blocked tests

| # | Test | Blocker | What unblocks it |
|---|---|---|---|
| T1 | PATH order on implicit and explicit core start (Linux, Hub image, Windows) | B1 | disposable VM, networking off (OD-12) |
| T2 | Process lifecycle (stop, kill, reboot; no stopped or zombie process) | B1 | same |
| T3 | Session continuity 0.1.22 → 0.1.23, two viewers, 50 MB output | B1 | same |
| T4 | Agent recovery with resume off by default (OSC 7577) | B1 (and risk R6) | same, plus a chosen OpTermix measure |
| T5 | Protocol compatibility with OpTermix 0.12.0 (cargo suites, `e2e.mjs`, connector harness against 0.1.23) | B1 | same |
| T6 | Rollback to 0.1.22 | B1 | same |
| W1 | Windows Authenticode validity of `herdr-core.exe`, `conpty.dll`, `OpenConsole.exe` | B1 | Windows VM |
| R1 | Reproducible build of 0.1.23 | B2 | build VM or CI job |
| M1 | Rendering the 39 Mermaid blocks in 20 design files and `system-map.mmd` | B3 | owner allows a pinned mermaid release or `@mermaid-js/mermaid-cli` |

Plans and pass criteria: CORE-0.1.23-VERIFICATION.md:332-358.

## 6. Recorded results from earlier milestones (not re-run in M11)

These describe the v0.12.0 baseline. Source table: [CODEBASE-AUDIT.md](../../../design/audit/CODEBASE-AUDIT.md):382-410.

| Suite | Recorded outcome | Date and source |
|---|---|---|
| CI, all jobs, on `4d3c997c` (tree tagged v0.12.0) | 13 of 13 green (job totals only) | recorded 2026-12-10, `docs/MILESTONE-10-PLAN.md:886` |
| Desktop unit and integration (`src/`, `tests/`) | green in CI with 5 allow-listed failures | recorded 2026-12-10, same |
| Hub unit (219) | 219 pass on Linux; 4 fail on Windows (known issue 18) | recorded 2026-12-09, `docs/MILESTONE-10-PLAN.md:194-195`; `docs/MILESTONE-08-RELEASE.md` |
| Shared protocol | 121 tests with all features pass | recorded 2026-12-09, `docs/MILESTONE-10-PLAN.md:191-192` |
| Connector, connector harness, home migration | CI green | recorded 2026-12-10 |
| Web unit | 141 pass | recorded 2026-12-10, `docs/MILESTONE-10-PLAN.md:861` |
| Browser (Chrome, local) | 27 tests: 19 pass, 8 skipped, 0 fail | recorded 2026-12-10, `docs/MILESTONE-10-PLAN.md:856-860` |
| Hub Node suites | `m10-mobile` 27 and 28, `m10-migrate` 8, `m08-migrate` 14, `m08-pairing` 72, `m08-sync` 47, `m08-connector` 54 pass, 0 fail | recorded 2026-12-09, `docs/MILESTONE-10-PLAN.md:201-204,384` |
| Android JVM | 35 pass | recorded 2026-12-10, `docs/MILESTONE-10-PLAN.md:829` |
| Android device tests | phone: 11 pass, 2 skipped; tablet: 12 pass, 1 skipped; engine self-test ok on both | recorded 2026-12-10, `docs/MILESTONE-10-PLAN.md:825-827` |
| Hub image upgrade drill 0.11.0 → 0.12.0 → back | 23 pass, 0 fail | recorded 2026-12-10, `docs/MILESTONE-10-PLAN.md:893` |
| Security threat rows TM-n | PASS / PARTIAL per row on the M08 tree | recorded 2026-11-28, `docs/MILESTONE-08-SECURITY-REPORT.md` section 3 |
| Dependency advisories | desktop lockfile 19 advisories (warning only) | recorded 2026-11-28, same report :338-343 |

No recorded outcome: `crates/herdr-shell` (383 unit + 376 GPUI tests; CI does not run them), 14
of 16 Bun script test files since M08, `scripts/m08/cutproxy.test.mjs`, `scripts/test_distribution.py`,
`scripts/test_bench.py` (CODEBASE-AUDIT.md:412-421). Android dependencies were never scanned.

## 7. Totals

| Group | PASS | FAIL | SKIPPED | BLOCKED |
|---|---|---|---|---|
| Re-run in stage G (G1-G10) | 10 | 0 | 0 | 0 |
| Stages A-E, G (section 3) | 17 (B1n counted once, as finally PASS) | 0 final (1 interim FAIL fixed: B1n) | 1 (E7) | 1 (E6) |
| Stage F core integrity (4.1) | 11 | 1 (F-C5a, origin) | 0 | 2 (F-C6b, F-C8) |
| Stage F PostgreSQL (4.2) | 15 | 0 final (1 interim validator FAIL fixed) | 0 | 0 |
| Execution tests (section 5) | 0 | 0 | 0 | 9 (T1-T6, W1, R1, M1) |

F-C5b and F-C5c are not counted in any column: they are observations (present, not found), not
pass or fail checks. Section 6 rows are recorded results and are not counted.

## 8. Checks of this report set

After writing the ten stage G files, the link check G7 was repeated over `docs/milestones/M11/*.md`
and `design/**/*.md`, and the name check G1 was repeated. The outcome is recorded in
[MILESTONE-11-HANDOVER.md](MILESTONE-11-HANDOVER.md) section 7.
