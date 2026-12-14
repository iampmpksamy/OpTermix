# Milestone 11: test report

**Final validation and closure (2026-12-11): see the sections of those names at the end; sections 1-8 are the stage G record.** Branch `milestone/m11-architecture`, HEAD `3bbe0369` (16 local commits on `main` at `01311af7`,
release v0.12.0). Times are UTC. The local date was already 2026-12-11 while UTC was 2026-12-10
from 18:30Z on; the design files use the local date.

## 1. What this report covers

Milestone 11 is an audit and design milestone. **In stages A-G no product test suite (cargo test, npm test,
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
| C1 | 2026-12-10T14:30Z | Mermaid structure check of `AS-IS.md` and `system-map.mmd` (script; no renderer) | PASS (structure only); rendering BLOCKED at the time, B3 closed 2026-12-11 (section "Final validation") | :28 |
| D1 | 2026-12-10T14:53Z | `openapi.yaml` YAML parse; OAS 3.1 JSON Schema check by the stage D agent | PASS (parse); schema check recorded by the agent, not re-run (NOT CONFIRMED) | :33 |
| D2 | 2026-12-10T14:56Z | Relative-link check over `design/` and `docs/milestones/M11` | PASS: 0 broken | :35 |
| D3 | 2026-12-10T18:55Z | Link check, name check, openapi parse after applying OD-1..OD-12 to 31 files | PASS (0 broken; PASS; parses) | :38 |
| E1 | 2026-12-10T19:29Z | Canvas merge: every board file exists, every page exists, no overlap, each board once | PASS: 12 pages, 92 boards, 29 notes | :46; [ui-ux/v2/README.md](../../../design/ui-ux/v2/README.md):30-40 |
| E2 | 2026-12-10T19:29Z | FigCraft build `design/figcraft-uiux-v2/build.sh` (`figcraft-cli run`) | PASS: 22,654 steps, 23,857 layers | same |
| E3 | 2026-12-10T19:29Z | Reopen: `figcraft-cli convert` to JSON and back, `figcraft-cli diff` | PASS: "same counts: 23857 layers, 0 styles, 0 variables, 0 images" | same |
| E4 | 2026-12-10T19:29Z | Export every page, compare with browser render (`score.py`, pixels off by more than 40) | PASS with a known difference: 92 of 92 exported, mean 2.83 %, median 1.65 %; the five Wear OS boards 22.6-23.7 % (round watch face against square frame) | `design/figcraft-uiux-v2/score.json` |
| E5 | 2026-12-10T19:29Z | `SYSTEM-MAP-v2.pdf` (79 p.) and `UI-UX-v2-boards.pdf` (93 p.) generated; `pdftotext` finds board titles | PASS | :46 |
| E6 | 2026-12-10T19:29Z | Fetch a pinned mermaid library to render the diagrams | **BLOCKED** at the time (refused by the session safety check; B3); superseded: 39 of 39 rendered 2026-12-11 | :46 |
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
| M1 | Rendering the 39 Mermaid blocks in 20 design files and `system-map.mmd` | B3 (closed 2026-12-11) | done: pinned Mermaid 12.4.1, design/system-map/build/README.md |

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

## Final validation (2026-12-11)

Times are UTC; the local date was 2026-12-11 throughout. Branch `milestone/m11-architecture`, HEAD
`87eb49b4` at the end (26 commits on `main` `01311af7`). The final validation ran on the homelab
host, one heavy job at a time through `scripts/heavy.sh`, in sandboxes and throwaway containers;
the live Hub, its container and its data were not touched. Three kinds of rows, kept apart:

| Kind | Meaning | Section |
|---|---|---|
| Run by this re-evaluation | executed by this report's author, read-only, exact output below | F.1 |
| Newly executed in the final validation | executed on 2026-12-10 21:33Z-23:44Z by the final-validation agents; recorded in the named evidence file with its commands and output; **cited here, not re-run** | F.2 |
| Recorded, earlier | stage A-G or earlier milestones; unchanged, still not re-run | sections 3-6 above |

### F.1 Run by this re-evaluation (2026-12-10T23:55Z to 2026-12-11T00:30Z)

All from the repository root, read-only.

| # | Command | Output | Result |
|---|---|---|---|
| V1 | `git diff --stat main..HEAD -- src crates gateway connector web/src android protocol .github deployment packaging distribution web Cargo.toml Cargo.lock \| wc -l` | `0` | PASS (no product, CI, packaging or web change) |
| V2 | `git diff --shortstat main..HEAD`; `git diff --name-status main..HEAD \| cut -f1 \| sort \| uniq -c` | ` 338 files changed, 55119 insertions(+)`; `336 A`, `2 M` | PASS (0 deletions) |
| V3 | `pdfinfo design/system-map/SYSTEM-MAP-v2.pdf \| grep Pages`; same for `design/ui-ux/v2/UI-UX-v2-boards.pdf` | `Pages: 125`; `Pages: 93` | PASS |
| V4 | `pdftotext design/system-map/SYSTEM-MAP-v2.pdf -` then `grep -c 'Diagram [0-9]* of 39'`; `grep -c` of `flowchart`, `sequenceDiagram`, `graph TD`, `graph LR` | `39`; `0` (no Mermaid source text in the PDF) | PASS |
| V5 | `pdftoppm -f 121 -l 121 -r 60 -png` of the System Map PDF, looked at as an image | appendix page "Diagram 35 of 39 · design/system-map/AS-IS.md:41": a drawn flowchart with boxes, groups and labelled arrows | PASS (one page; small text at this resolution) |
| V6 | `python3` over `docs/milestones/M11/evidence/final-mermaid/render-result.json` | `mermaid 12.4.1`, `blockedRequests 0`, `39` results, `39` ok, `0` issues | PASS |
| V7 | `figcraft-cli info design/OpTermix-Master-v2.figcraft \| head -1` | `… OpTermix-Master-v2 (24385 nodes, 0 styles, 0 variables, 0 images)` | PASS |
| V8 | `sha256sum design/OpTermix-Master-v2.figcraft` | `1dfa57b9…927266a5`, equal to the rebuild record (FIGCRAFT-VALIDATION.md section 4) | PASS |
| V9 | `python3 -c "import yaml;yaml.safe_load(open('design/api-contracts/openapi.yaml'))"`; `python3 -m json.tool` on `github-issue-manifest.json` and the two `final-mermaid/*.json` | exit 0 each | PASS (parse only) |
| V10 | pre-push scans of `git log -p main..HEAD` added lines (keys, tokens, addresses, names, paths), blob sizes, duplicate blobs, master-prompt overlap | see [PRE-PUSH-REVIEW.md](PRE-PUSH-REVIEW.md) | PASS with findings P-1 to P-9 |
| V11 | `node scripts/name-check.mjs` (after writing this report set) | see the last rows of [MILESTONE-11-HANDOVER.md](MILESTONE-11-HANDOVER.md) section "Final validation (2026-12-11)" | see there |
| V12 | relative-link check over `design/**/*.md` and `docs/milestones/M11/**/*.md` (after writing) | same | see there |

No test suite, build, container or browser was run by this re-evaluation.

### F.2 Newly executed in the final validation (cited from the evidence, not re-run here)

**Baseline regression on the 0.12.0 code** (2026-12-10 21:40:06Z-22:26:45Z;
[evidence/final-regression/REGRESSION-RESULTS.md](evidence/final-regression/REGRESSION-RESULTS.md)
sections 3-6; logs in `evidence/final-regression/logs/`). Each command ran as
`HEAVY_WAIT_LOCK=7200 scripts/heavy.sh <timeout> <scratch>/iso.sh <command>` with a throwaway home.

| ID | Command (short) | Result |
|---|---|---|
| NC1 | `node --test scripts/name-check.test.mjs` | PASS 13/0 |
| NC2 | `node scripts/name-check.mjs` | PASS |
| P1 | `cargo test --locked` in `protocol/rea-protocol` | PASS 157/0 |
| P2 | same, `--all-features` | PASS 182/0, 1 ignored (run in P3) |
| P3 | `hc_core` test against a sandbox herdr-core 0.1.22 (`scripts/m08-sandbox.sh exec … --ignored`) | PASS 1/0 |
| M1 | `cargo test --locked` in `crates/optermix-migrate` | **FAIL** 35/1 (socket path longer than 108 bytes in the scratch `TMPDIR`; environmental) |
| M1b | same with a short `TMPDIR` | PASS 36/0 |
| G1 | `cargo test --locked` in `gateway` | PASS 219/0 |
| G2 | `cargo build --locked` in `gateway` | build ok |
| C1 | `cargo test --locked --no-fail-fast` in `connector` | **FAIL** 231/1, 4 ignored (one timing-sensitive test; green in CI on the same code) |
| C1b | the failed test alone, three times | PASS 3/0 (C1 stays FAIL) |
| C2 | `cargo build --locked` in `connector` | build ok |
| D1 | desktop suite wrapper | not started (wrapper fault: Zig not on PATH); replaced by D1b |
| D1b | the commands of `scripts/test-linux.sh` (delegate plan, Python packaging tests, `cargo test --release` of the desktop) | PASS (known): 734/5, the 5 allow-listed by `scripts/test-linux.sh:44-49` and CI |
| D2 | `cargo test --release -p herdr-shell` | PASS 754/0, 3 ignored (first recorded run) |
| B1 | `.tools/bun/bin/bun test` with 16 script test files | **FAIL** 245/1 (`api-lock.test.ts` could not load: dev dependency `typescript` not installed) |
| PY1, PY2 | `python3 -m unittest` of `test_distribution.py`, `test_bench.py` | PASS 14/0; 1/0, 1 skipped |
| N1 | `node --test scripts/m08/cutproxy.test.mjs` | PASS 8/0 |
| AN1 | `./gradlew --offline testDebugUnitTest` | not executed (restored from the build cache); replaced by AN1b |
| AN1b | same with `--rerun` | PASS 35/0 |
| SB0 | `scripts/m08-sandbox.sh self-test` | PASS 26/0 |
| E2E | `gateway/tests/e2e.mjs` against a sandbox Hub (CI's suite) | PASS 53/0 |
| CP | `connector/tests/gateway_pairing.mjs` | PASS 18/0 |
| CH | `scripts/ci/connector-harness.mjs --sandbox` | PASS 35, 1 INFO, 1 SKIP (Windows-only phase) |
| S1-S10 | `m08-pairing` 72, `m08-sync` 47, `m08-connector` 54, `m10-mobile` 28, `m08-migrate` 14, `m10-migrate` 8, `m08-files` 40, `m08-security` 35 + 1 OBSERVED (AR-2), `lifetime-e2e` 10, `m08-machines` 40 | PASS, 0 fail in each |
| S11, S12 | `ssh-e2e.mjs`, `agents-e2e.mjs` | **SKIPPED** (two sshd fixtures at once and `/api/v1` without step-up; real signed-in agent CLIs, not a sandbox) |
| BR1, BR2 | M09 branding proofs with the wrong sandbox roots | refused by the scripts; replaced by BR1b, BR2b |
| BR1b | `scripts/m09-sandbox-isolation.mjs` | PASS 6/0 |
| BR2b | `scripts/m09-s2-home-move.mjs` (a 0.8.0 home moved by the new connector) | PASS 10/0 |
| W1 | `npx ng test --watch=false` | PASS 141/0 |
| W2 | `npx ng build` | build ok |
| W3, W4, W5 | Playwright e2e against a sandbox Hub: Chrome, Firefox, WebKit | PASS 20/0/10, 19/0/11, 19/0/11 (skips are the specs' own) |

Totals: 37 runs executed their tests, **34 PASS, 3 FAIL** (M1, C1, B1; none points at a product
defect, each explained in REGRESSION-RESULTS.md section 4), 3 builds ok, 4 runs did not execute and
were replaced, 2 Hub suites SKIPPED; also SKIPPED: browser specs needing a sandbox connector or the
sshd fixture, desktop GUI suites, Android device tests, Windows tests, upgrade drills, dependency
audits (reasons in section 6 of that file).

**PostgreSQL F1-F5 and rollback security** (2026-12-10 21:35Z-23:44Z, one container from
`pgvector/pgvector@sha256:63e9cea0…3d2f2d`, no network, no port;
[evidence/final-postgres/RESULTS.md](evidence/final-postgres/RESULTS.md) sections 1 and 10):

| Command (through `scripts/heavy.sh`) | Final run (UTC) | Result |
|---|---|---|
| `scripts/run-perf.sh <out> all`, then `… measure` | 22:39:17-22:49:20 | F2 isolation F2.N1-N5 PASS; performance MEASURED (no target exists) |
| `scripts/run-fixture-suite.sh <out>` (catalog, `t-f1`, `t-f3`, `t-f3-concurrent.sh`, `t-f5`) | 23:42:14-23:42:22 | catalog 12/12, F1 43/43, F3 13/13, F3 concurrent 10/10, F5 40/40 |
| `gen_sqlite.py --seed 11`, `inject_legacy_ids.py` | 23:43:11-23:43:13 | fresh fixture, 18 ids changed |
| `scripts/run-f4-rollback.sh` (`migrate.py`, `t-rollback.sh`) | 23:43:19-23:43:51 | F4 PASS; rollback 22 PASS, 0 FAIL |
| F5 API negative tests | — | DESIGN ONLY / NOT RUN (no PostgreSQL Hub) |

Earlier failed attempts and what changed are in RESULTS.md section 9 (for example a deadlock in
the first concurrent round, fixed by locking the batch's streams first); none was marked PASS.

**herdr-core 0.1.23 and 0.1.22, read-only** (2026-12-10 21:33Z-21:53Z;
[CORE-0.1.23-VERIFICATION.md](evidence/stageF-core/CORE-0.1.23-VERIFICATION.md) F1-F5). No
binary executed.

| Command | Result |
|---|---|
| `pip install --require-hashes --only-binary :all: --no-deps -r requirements.txt` into a scratch venv (21:33:18Z) | pinned signify 0.9.3 and dependencies |
| `python -I -m signify.authenticode.cli` on 0.1.23 `herdr-core.exe`, `conpty.dll`, `OpenConsole.exe` and the 0.1.22 exe | `OK` for each |
| `python3 -I authcheck.py <file> <out>` (standard library; packaged as `staging-package/scripts/authenticode_check.py`) | PE digest equals the signed digest for each file |
| `openssl dgst -sha256 -verify`, `openssl verify -attime …` against roots downloaded from Microsoft, `openssl crl …` | signatures `Verified OK`; chains and timestamps valid; CRLs checked (the ConPTY leaf CRL not fetched) |
| download of the 0.1.22 Windows archive (21:39:52Z) | equal to the repository pin |
| `bash -n` on every staging script | syntax only; **nothing run** |
| execution tests T1-T6, W1 (native) | **BLOCKED** (B1) |
| reproducible build R1 | **BLOCKED** (B2) |

**System Map v2 rendering** ([design/system-map/build/README.md](../../../design/system-map/build/README.md);
[evidence/final-mermaid/](evidence/final-mermaid/render-result.json); commits `f8796dd6`, `036f573e`):
tarball integrity recomputed against the registry (`sha512` and `sha1` match), `npm audit
signatures` in a throw-away project outside the repository (0 invalid, 0 missing; SLSA provenance
present), then `scripts/heavy.sh 1200 design/system-map/build/build.sh <work-dir>`
(`extract.py`, `render.mjs`, `build_sysmap.py`, `topdf.mjs`): 39 of 39 rendered, 0 blocked
requests, 0 issues; PDF 125 pages. The exact start time of the build is not recorded in the
evidence (NOT CONFIRMED; the PDF was committed at 23:47:11Z).

**FigCraft and boards** ([FIGCRAFT-VALIDATION.md](evidence/final-figcraft/FIGCRAFT-VALIDATION.md)):

| Command | Time | Result |
|---|---|---|
| board generators re-run into a scratch folder, compared with the 92 committed boards | before changes | 92 of 92 byte-identical |
| render and text checks of all 92 boards in Chromium | 2026-12-10 | changed boards clean; minor pre-existing findings on 8 boards |
| `scripts/heavy.sh 6000 bash <scratch>/all.sh` → `design/figcraft-uiux-v2/build.sh` | 22:45:06Z, 1 min 39 s | PASS: 92 of 92 boards, 24,385 layers, mean difference 1.73 % |
| `val/validate.sh`: `figcraft-cli info`, `convert` round trips (JSON, `--strict`, `.fig`), `diff`, `export`, `component.list` | 22:48:17Z | PASS: same counts in all three round trips; 61 mains, 172 instances |
| native GUI test: `xvfb-run` + `figcraft` on a copy, `figcraft-cli mcp --attach` driver | 22:48:29Z-22:48:47Z | PASS: text edited, frame moved, saved; exactly 5 field differences |
| boards PDF rebuild | 2026-12-10 | PASS: 93 pages |

**GitHub dry run** ([GITHUB-DRY-RUN.md](GITHUB-DRY-RUN.md) section 5): read-only `gh` calls at
21:58:35Z; `python3 scripts/m11-github-dry-run.py` at 22:06:21Z, exit 0, "all checks passed";
rehearsal of the apply commands against a fake `gh` at 22:06:59Z (as committed in `3bbe0369`: exit 1,
stops after step 4; as fixed: exit 0); refusal tests of the script (`--apply` and write calls refused).
Nothing applied.

**Storage audit** (private infrastructure evidence, retained by the owner outside the public repository),
2026-12-10T21:38Z: `df -h`, `lsblk`, `docker system df [-v]`, `docker ps -s`, `du -sh` on listed
paths (no `sudo`), `journalctl --disk-usage`. Read-only; 24 GB free on `/`.

### F.3 Updates to the earlier tables

| Earlier row | Then | Now |
|---|---|---|
| E6 / section 5 M1: rendering the Mermaid diagrams | BLOCKED (B3) | **PASS** (39 of 39 rendered; B3 closed). `system-map.mmd` itself not rendered (PRE-PUSH-REVIEW.md P-8) |
| E7: opening the FigCraft file in the desktop window | SKIPPED | **PASS** (native GUI test on a virtual display) |
| F-C5b: Authenticode on `herdr-core.exe` | present, validity NOT CONFIRMED | **PASS offline** (0.1.23 and 0.1.22); Windows-native W1 still BLOCKED |
| 4.3 "Existing runtime behavior" | SKIPPED | **PASS** (D1b, D2, P3, E2E, S9), with the three FAIL rows above recorded as FAIL |
| 4.3 "Branding compatibility strategy" | SKIPPED | shipped migration paths **PASS** (NC1, NC2, M1b, BR1b, BR2b, legacy autostart in C1, `m09-brand` in W3-W5); designed proofs of the new names still **SKIPPED** (nothing renamed yet; owner choice OC-6) |
| 4.3 "Protocol compatibility" | BLOCKED (T5) | with core 0.1.22: **PASS** (P1-P3, S2-S4, AN1b); with 0.1.23: still **BLOCKED** (T5, B1) |
| 4.3 "Representative authorization boundaries" | PASS at the database; Hub/API SKIPPED | database F1 and F5 **PASS** on the revised schema; existing Hub authentication suites **PASS** (G1, S1, S8, S4); PostgreSQL Hub API tests still SKIPPED (not built) |
| Section 5: T1-T6, W1, R1 | BLOCKED | still **BLOCKED** (B1, B2) |
| Section 6: Hub Node suites recorded 2026-12-09 | recorded | ten of them newly executed 2026-12-10 (F.2); the 2026-12-09 records stay as recorded |
| Section 6 "No recorded outcome": `crates/herdr-shell`, Bun files, cutproxy, `test_distribution.py`, `test_bench.py` | no outcome | now executed (D2 754/0, B1 245/1, N1, PY1, PY2) |

### F.4 Totals of the final validation

| Group | PASS | FAIL | SKIPPED | BLOCKED |
|---|---|---|---|---|
| Run by this re-evaluation (V1-V10) | 10 | 0 | 0 | 0 |
| Regression runs (F.2) | 34 | 3 (M1, C1, B1) | 2 Hub suites, plus the groups named above | 0 |
| PostgreSQL final (F.2) | 7 result lines (catalog, F1, F3, F3 concurrent, F5, F4, rollback) + F2 isolation | 0 final | 1 (F5 API: DESIGN ONLY) | 0 |
| Core, read-only (F.2) | Authenticode on 4 files, 0.1.22 archive pin | 0 | 0 | T1-T6, W1 (B1); R1 (B2) |
| Mermaid render (F.2) | 1 (39 of 39) | 0 | 0 | 0 (was 1) |
| FigCraft and boards (F.2) | 6 | 0 | 0 | 0 |
| GitHub dry run (F.2) | script and refusal checks | 0 final (the plan's committed apply script failed the rehearsal and was fixed) | 0 | 0 |

Builds (G2, C2, W2, the FigCraft and System Map builds) are not counted as tests. F2 performance
is MEASURED, not PASS or FAIL.

## Closure (2026-12-11)

Owner decisions of 2026-12-11, given after reviewing the export at `3246d9c1`, are recorded in
[OWNER-DECISIONS-PENDING.md](OWNER-DECISIONS-PENDING.md) Part 5. M11 is accepted as **PARTIALLY
COMPLETE** (OC-5), not COMPLETE AND VERIFIED. Gates: **31 MET, 2 PARTIALLY MET** (4, 24), after the
owner accepted the new-name branding proofs as SKIPPED for M11 (OC-6;
[MILESTONE-11-ACCEPTANCE.md](MILESTONE-11-ACCEPTANCE.md) section "Closure"). B1 and B2 stay
BLOCKED and are M12-S4 release gates; B3 is CLOSED for the 39 rendered diagrams. No product code
changed; no test of the product was re-run for the closure. M12 is PREPARED, NOT STARTED.

Checks run for the closure (2026-12-11 UTC):

| Check | Result |
|---|---|
| System Map rebuild (`design/system-map/build/build.sh` through `scripts/heavy.sh`) | PASS: 39 of 39 rendered, 0 issues, 0 blocked network requests; PDF 127 pages; 0 `file://` links, repository links instead |
| Name check (`node scripts/name-check.mjs`) on the closure tree | see [PRE-PUSH-REVIEW.md](PRE-PUSH-REVIEW.md) section 6 |
| GitHub dry run (read-only) | see [GITHUB-DRY-RUN.md](GITHUB-DRY-RUN.md) |
| Pre-push scan of every commit that would become public | see PRE-PUSH-REVIEW.md section 6 |
| Export with checksum manifest (`scripts/m11-export.sh`) | see the export manifest in the owner's export folder |

No product test was re-run; the regression results of 2026-12-10 stay as recorded.
