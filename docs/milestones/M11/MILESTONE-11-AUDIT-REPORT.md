# Milestone 11: audit report

Stages A to C of Milestone 11: what OpTermix 0.12.0 is, measured against the reference documents
and the owner's master prompt. Baseline: `main` at `01311af7` (v0.12.0, 2026-12-10). The audit
files were committed as `860013dc` (stage A, 2026-12-10T14:00:45Z), `c12437a6` (stage B,
14:18:59Z) and `ecf80f75` (stage C, 14:30:15Z), all UTC, local only.

**No test was run for this audit.** Every test result cited below is a recorded one, with its date
and source (rule: [MILESTONE-11-PLAN.md](MILESTONE-11-PLAN.md) "Rules for this milestone"). The
detail is in the audit files; this report gives the findings and points to them.

## 1. Sources

| Source | State | Evidence |
|---|---|---|
| Eight reference PDFs (System Map 29 p., UI/UX v1: Admin 9, Ecosystem 3, Linux 3, Mobile 7, Tablet 3, Web 4, Windows 5) | all present and readable, 63 pages; kept outside the repository | [design/references/SOURCE-REGISTER.md](../../../design/references/SOURCE-REGISTER.md) section 1 |
| Page-by-page traceability | 34 UI frames with a status each; 29 System Map pages marked AS-IS, TO-BE or PLAN; conflicts listed (role names, version strings drawn into frames) | [DOCUMENT-TRACEABILITY.md](../../../design/references/DOCUMENT-TRACEABILITY.md) sections 1-3 |
| Master prompt | kept outside the repository (OD-5); sanitized requirements and decisions are in `design/` | [ARCHITECTURE-DECISIONS.md](../../../design/ARCHITECTURE-DECISIONS.md):74 |
| Repository documents, ADRs, milestone reports, release notes | read as sources, cited by path | SOURCE-REGISTER.md section 3 |
| GitHub issues, milestones, Project 8, pull requests | read with `gh`, read-only | [GITHUB-PLAN.md](GITHUB-PLAN.md) section 1 |
| GitHub wiki pages | **not read** (NOT CONFIRMED what they hold) | GITHUB-PLAN.md section 9 |

## 2. Findings in short

1. **The product is a working single-owner terminal ecosystem, not yet the centralized platform the
   vision describes.** Of 126 feature rows, 49 are IMPLEMENTED AND VERIFIED, 6 IMPLEMENTED BUT
   UNVERIFIED, 8 PARTIALLY IMPLEMENTED, 5 DESIGN ONLY, 43 NOT IMPLEMENTED, 14 DISABLED BY
   CONFIGURATION, 1 DEPRECATED, 0 BLOCKED (counted from
   [design/audit/FEATURE-EVIDENCE-MATRIX.md](../../../design/audit/FEATURE-EVIDENCE-MATRIX.md)).
2. **Everything assumes one owner.** No user id exists in the Hub schema; 332 inline SQL call
   sites in 17 files are SQLite-specific ([TECHNICAL-DEBT.md](../../../design/audit/TECHNICAL-DEBT.md):18-34).
3. **Evidence debt.** 12 of 13 Hub Node suites, 16 Bun script test files and all of
   `crates/herdr-shell` (383 unit + 376 GPUI tests) are not run by CI; `herdr-shell` has no
   recorded outcome at all ([CODEBASE-AUDIT.md](../../../design/audit/CODEBASE-AUDIT.md):412-421).
   Most security PASS results date from 2026-11-28 on the M08 tree
   ([SECURITY-GAP-ANALYSIS.md](../../../design/audit/SECURITY-GAP-ANALYSIS.md):12-17).
4. **The desktop installs and updates herdr-core unpinned.** "Install" pipes the upstream
   installer to a shell and "Update" runs `hc update` to the latest, in two places plus WSL
   (`src/core_bin.rs:239-258,272-300`, `src/wsl.rs:526-545`; [HERDR-CORE-COMPARISON.md](../../../design/upstream/HERDR-CORE-COMPARISON.md):24-37).
5. **Three platforms in the vision have no code**: macOS, iOS, Wear OS; and no headless agent
   binary exists ([PLATFORM-PARITY-MATRIX.md](../../../design/audit/PLATFORM-PARITY-MATRIX.md):40-53).
6. **Agents are started and watched, not orchestrated.** Capabilities 1-2 are verified; 3-5 and 7
   partial; central workflow orchestration and persistent scheduling are NOT IMPLEMENTED
   ([EXISTING-AGENT-CAPABILITY-AUDIT.md](../../../design/orchestration/EXISTING-AGENT-CAPABILITY-AUDIT.md):47-54).

## 3. Codebase and runtime (stage A)

| Topic | Finding | File |
|---|---|---|
| Inventory | Rust desktop (`herdr-app` crate, GPUI, libghostty-vt), Rust Hub (`gateway/`, SQLite schema 3 via `rusqlite` 0.43.0), Rust connector, shared protocol crate, Angular web app with xterm.js, Kotlin Android app with libghostty-vt over JNI; upstream herdr-core 0.1.22 as a separate binary | [CODEBASE-AUDIT.md](../../../design/audit/CODEBASE-AUDIT.md) sections 2-6 |
| Earlier findings named in the prompt | all six re-confirmed: root crate `herdr-app`; version 0.12.0; CI fetches core 0.1.22 in seven steps with SHA-256; minimum core 0.1.22 in docs and code; SQLite through `rusqlite`; the legacy `HC_SESSION` value kept deliberately | CODEBASE-AUDIT.md:31-46 |
| Versions and toolchains | Rust 1.95.0, Node 22.23.5, Gradle 9.9.3 (checksum-pinned), AGP 9.5.3, Kotlin 2.5.0, Android compile 37.2 / min 29, Playwright 1.65.1, cargo-audit 0.23.0; Bun not pinned; JDK and NDK pinned only in CI | [DEPENDENCY-INVENTORY.md](../../../design/audit/DEPENDENCY-INVENTORY.md) section 3 |
| Supply chain | Rust and web locked; Android has no Gradle lockfile or verification metadata; images pinned by tag, not digest; no SBOM; releases unsigned except the Android APK | SECURITY-GAP-ANALYSIS.md section 4 |
| Technical debt | 13 areas, from "one owner assumed" to a 3,097-line `gateway/src/link.rs`; 14 places where documents disagree with code | [TECHNICAL-DEBT.md](../../../design/audit/TECHNICAL-DEBT.md) section 1 |
| Platform parity | Web, Windows, Linux, Android phone and tablet, Hub image ship; macOS, iOS, Wear OS, headless agent: nothing | [PLATFORM-PARITY-MATRIX.md](../../../design/audit/PLATFORM-PARITY-MATRIX.md) |
| Baseline tests | recorded only; see [MILESTONE-11-TEST-REPORT.md](MILESTONE-11-TEST-REPORT.md) section 6 | CODEBASE-AUDIT.md section 8 |

Correction made during the milestone: stage A called herdr-core "closed-to-this-repository"; its
source is public under Apache-2.0 (corrected in stage B, [HERDR-CORE-COMPARISON.md](../../../design/upstream/HERDR-CORE-COMPARISON.md):68-70).

## 4. Security today (stage A)

Sixteen threats of master prompt section 27 were rated against the target system; four are
Critical (Hub compromise, cross-tenant access, unauthorized command execution; backup compromise
once a vault exists) ([SECURITY-GAP-ANALYSIS.md](../../../design/audit/SECURITY-GAP-ANALYSIS.md):82-105).
Detail and mitigations: [MILESTONE-11-SECURITY-REPORT.md](MILESTONE-11-SECURITY-REPORT.md).

## 5. Upstream and branding (stage B)

| Topic | Finding | File |
|---|---|---|
| herdr-core | pinned 0.1.22; latest stable 0.1.23 (2026-12-01); generation 1 unchanged; two blocking ADAPT items (PATH order, OSC 7577 resume) | [MILESTONE-11-UPSTREAM-REPORT.md](MILESTONE-11-UPSTREAM-REPORT.md) |
| herdr-app (desktop fork base) | 0.1.20 in OpTermix; upstream 0.1.21 (2026-12-08) | [HERDR-DESKTOP-COMPARISON.md](../../../design/upstream/HERDR-DESKTOP-COMPARISON.md) |
| Original TUI | 0.9.5 (2026-10-14); ideas only, not in any OpTermix product | same, section 5 |
| Brand namespace | legacy identifiers counted by kind (crates, programs, paths, environment, services, Docker and CasaOS, wire names); nothing renamed in M11 (SD-5) | [BRAND-NAMESPACE-INVENTORY.md](../../../design/branding/BRAND-NAMESPACE-INVENTORY.md) |
| Branding migration | ten groups G1-G10, dual-name period, what cannot be transparent (CasaOS app id, Compose volumes, key-store ids, 17 signed-string prefixes) | [BRAND-MIGRATION-PLAN.md](../../../design/branding/BRAND-MIGRATION-PLAN.md), [BACKWARD-COMPATIBILITY.md](../../../design/branding/BACKWARD-COMPATIBILITY.md) |
| Licences | obligations for renamed redistributed binaries and the About screens on desktop, web and Android | [LICENSE-ATTRIBUTION.md](../../../design/branding/LICENSE-ATTRIBUTION.md) |
| Name check | failed once on the branch because audit files quote old names; allow-list entries with reasons added; PASS since (re-run in stage G) | activity log :25 |

## 6. Product gaps (stage C)

[design/PRODUCT-VISION.md](../../../design/PRODUCT-VISION.md) states the vision;
[system-map/AS-IS.md](../../../design/system-map/AS-IS.md) the product as built (3 Mermaid
diagrams); [TO-BE.md](../../../design/system-map/TO-BE.md) the target (43 modules in 5 planes);
[GAP-ANALYSIS.md](../../../design/system-map/GAP-ANALYSIS.md) the gap per module and a roadmap order
check that found ten places where the master prompt's order builds a feature before the control
it needs (GAP-ANALYSIS.md:104-121). The owner's OD-8 reordering resolved all ten
([ROADMAP-v2.md](../../../design/ROADMAP-v2.md):812-815).

Top risks to the programme (GAP-ANALYSIS.md:157-170): authorization arriving after the features
it governs; migrating the live Hub off SQLite; the vault concentrating every SSH credential;
people sharing one OS user on Hub-owned machines; recording reversing a shipped privacy promise;
upstream drift and integrity; orchestration over untrusted text; breadth (three platforms without
code); evidence debt; renames that cannot be transparent.

## 7. Decisions the audit produced

| Set | Content | State |
|---|---|---|
| SD-1 to SD-9 | earlier project rules the master prompt supersedes (SQLite only, nothing recorded, keys never leave a machine, one owner, legacy names, Hub as relay, one process, old roadmap, no orchestration) | recorded with the limits kept ([ARCHITECTURE-DECISIONS.md](../../../design/ARCHITECTURE-DECISIONS.md):15-23) |
| D1 to D5 | System Map proposals the prompt overrides | superseded or confirmed by OD-3, OD-4, OD-9, OD-10 (:33-37) |
| SC-1 to SC-8 | stage C proposals | SC-1, SC-2, SC-3, SC-7 confirmed; SC-8 superseded by OD-4; **SC-4, SC-5, SC-6 pending (Q7)** (:49-56) |
| OD-1 to OD-12 | the owner's decisions of 2026-12-10 | approved (:70-81) |

## 8. NOT CONFIRMED (from the audit files)

- What the live Hub runs with (environment, toggles, proxy); the live container was not read
  (SECURITY-GAP-ANALYSIS.md:388-392).
- Whether the security tests pass on v0.12.0; current advisory counts; GitHub branch protection
  and secret scanning (same, :393-402).
- herdr-core internals beyond the files read; upstream release signing (same).
- The wiki's content.
- The tree a local ignored test log ran on (CODEBASE-AUDIT.md:386).

## 9. Final validation (2026-12-11)

The audit files of stages A-C were not rewritten. The final validation (commits `f8796dd6` to
`87eb49b4`, HEAD `87eb49b4`) added executed evidence that answers some of the audit's open points.
Results below were executed by the final-validation agents on 2026-12-10 (UTC) and are cited from
their evidence files; this report's author did not re-run them.

| Audit point | Before (stage A-C) | After the final validation |
|---|---|---|
| Do the security tests pass on v0.12.0? (section 8; SECURITY-GAP-ANALYSIS.md:393-402) | NOT CONFIRMED; most results recorded 2026-11-28 on the M08 tree | 10 of the 12 Hub suites outside CI **PASS** on the 0.12.0 code in sandboxes, 0 FAIL; `ssh-e2e` and `agents-e2e` SKIPPED with reasons ([REGRESSION-RESULTS.md](evidence/final-regression/REGRESSION-RESULTS.md) section 3.2) |
| Suites with no recorded outcome (`crates/herdr-shell`, Bun script tests, cutproxy, `test_distribution.py`, `test_bench.py`) | no recorded outcome (CODEBASE-AUDIT.md:412-421) | executed: `herdr-shell` 754/0; Bun 245 pass, 1 file could not load (missing dev dependency); the others PASS |
| The tree a local ignored test log ran on (CODEBASE-AUDIT.md:386) | NOT CONFIRMED | superseded: the desktop suite was re-run on the 0.12.0 code (D1b: 734/5, the 5 allow-listed); `third_party_notices_are_current_and_complete` passed |
| Upstream release signing (section 8) | NOT CONFIRMED | Windows files: valid Authenticode signatures (offline check); Linux: none; origin still unproven without B2 ([CORE-0.1.23-VERIFICATION.md](evidence/stageF-core/CORE-0.1.23-VERIFICATION.md) F1) |
| Homelab capacity for builds and tests | not audited | read-only storage audit: 24 GB free on a 95 % full root disk; proposals not applied (private infrastructure evidence, retained by the owner outside the public repository) |
| The wiki's content | not read | still not read |
| The live Hub's settings and proxy | NOT CONFIRMED | still NOT CONFIRMED (the live container was not read) |

New facts the audit did not have: one timing-sensitive connector test
(`connector/tests/files.rs:1772-1781`, REGRESSION-RESULTS.md section 4.2); `cargo test --release`
in `target/linux` re-links the release binary with test features (rebuild before packaging, as
`scripts/test-linux.sh:33-36` warns); `scripts/m07-gateway-run.sh stop` leaves programs of sandbox
terminals running (REGRESSION-RESULTS.md section 7). None changes a feature status of the audit:
they are test and tooling facts.

## Closure (2026-12-11)

Owner decisions of 2026-12-11, given after reviewing the export at `3246d9c1`, are recorded in
[OWNER-DECISIONS-PENDING.md](OWNER-DECISIONS-PENDING.md) Part 5. M11 is accepted as **PARTIALLY
COMPLETE** (OC-5), not COMPLETE AND VERIFIED. Gates: **31 MET, 2 PARTIALLY MET** (4, 24), after the
owner accepted the new-name branding proofs as SKIPPED for M11 (OC-6;
[MILESTONE-11-ACCEPTANCE.md](MILESTONE-11-ACCEPTANCE.md) section "Closure"). B1 and B2 stay
BLOCKED and are M12-S4 release gates; B3 is CLOSED for the 39 rendered diagrams. No product code
changed; no test of the product was re-run for the closure. M12 is PREPARED, NOT STARTED.

The audit findings are unchanged by the closure. Stale lines found by the OC-3 check, outside M11's
files and not changed: `docs/MILESTONE-10-PLAN.md:7` and `docs/MILESTONE-08-PLAN.md:7` say IN
PROGRESS, `docs/MILESTONE-08-RELEASE.md:3` says not released, `docs/MASTER-ROADMAP.md:57` says M10
needs an SDK; the wiki is written for 0.9.0 ([GITHUB-OC3-PROPOSAL.md](GITHUB-OC3-PROPOSAL.md)).
