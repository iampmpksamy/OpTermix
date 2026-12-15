# Upstream compatibility matrix (Milestone 11)

Written 2026-12-10. **No test was run for this document.** A cell says COMPATIBLE only where a test
result is already recorded or CI runs that combination today; the record is cited. Everything else
is UNTESTED or, where the code refuses the combination, INCOMPATIBLE. Upstream facts:
`HERDR-CORE-COMPARISON.md`, `HERDR-DESKTOP-COMPARISON.md`. Paths are relative to the repository root
at `01311af7` (v0.12.0).

How each OpTermix part meets upstream code:
- **Hub**: runs herdr-core in its image and speaks `hc connect` to it (`gateway/src/core.rs:11-42`).
- **Connector**: ships beside the desktop, runs the bundled core (`connector/src/core_link.rs:452-473`).
- **Desktop Windows / Linux**: herdr-app 0.1.20 source plus OpTermix changes; bundles core 0.1.22.
- **Android** and **web**: no upstream code; they reach terminals only through the Hub
  (`design/audit/CODEBASE-AUDIT.md` section 4.2), so they depend on the Hub's core.

## 1. Matrix

| Upstream component and version | Hub | Connector | Desktop Windows | Desktop Linux | Android | Web |
|---|---|---|---|---|---|---|
| herdr-core **0.1.22** (pinned) | COMPATIBLE [E1, E2] | COMPATIBLE [E3] | COMPATIBLE [E4, E2] | COMPATIBLE [E5, E2] | COMPATIBLE [E6] | COMPATIBLE [E7, E2] |
| herdr-core **0.1.23** (candidate, latest stable) | UNTESTED [R1, R2] | UNTESTED [R2] | UNTESTED [R1] | UNTESTED [R1] | UNTESTED | UNTESTED |
| herdr-core 0.1.11 to 0.1.21 (accepted by the desktop's minimum) | INCOMPATIBLE [C1] | INCOMPATIBLE [C1] | UNTESTED [C2] | UNTESTED [C2] | INCOMPATIBLE (through the Hub) [C1] | INCOMPATIBLE (through the Hub) [C1] |
| herdr-core `master` after 0.1.23 (unreleased) | UNTESTED (not a candidate) | UNTESTED | UNTESTED | UNTESTED | UNTESTED | UNTESTED |
| herdr-app **0.1.20** (`4db83ff8`, fork base in 0.12.0) | COMPATIBLE [E2] | COMPATIBLE [E3, E2] | COMPATIBLE [E2, E8] | COMPATIBLE [E2, E5] | COMPATIBLE [E2] | COMPATIBLE [E2] |
| herdr-app **0.1.21** (`4e6c8b3b`, candidate) | UNTESTED | UNTESTED | UNTESTED [R3] | UNTESTED [R3] | UNTESTED | UNTESTED |

The original Herdr TUI (`herdrdev/herdr` 0.9.5) is not in any OpTermix product and has no row.

## 2. Evidence for COMPATIBLE cells

| Id | What is recorded | Source |
|---|---|---|
| E1 | CI job `web-gateway` fetches core 0.1.22 (two SHA-256 checks), runs the Hub's tests and `gateway/tests/e2e.mjs` against a real core | `.github/workflows/ci.yml:319-333` |
| E2 | "13 of 13 green on `4d3c997c`", the tree tagged v0.12.0; release of 0.12.0 with core 0.1.22 in every package; drill 0.11.0 → 0.12.0 → back: 23 pass, 0 fail | recorded 2026-12-10, `docs/MILESTONE-10-PLAN.md:886-893` |
| E3 | CI jobs `connector-linux` and `connector-windows` run `scripts/ci/connector-harness.mjs` end to end against core 0.1.22 | `.github/workflows/ci.yml:391-598`, summary `design/audit/CODEBASE-AUDIT.md` section 7.1 |
| E4 | Windows desktop used the bundled core 0.1.22, the official Herdr's core untouched: PASS | recorded (M03), `docs/MILESTONE-03-TEST-REPORT.md:69` |
| E5 | Linux packages built with the bundled core 0.1.22 (SHA-256 `b8a6ed37…`); remote machine connected with core 0.1.22 | recorded (M06), `docs/MILESTONE-06-TEST-REPORT.md:102,156,165`; CI `desktop-linux` `.github/workflows/ci.yml:107-137` |
| E6 | `gateway/tests/m10-mobile.mjs` with a sandbox Hub and core and a Node P-256 "phone": 27 pass, 0 fail; the real core 0.1.22 with agent reports | recorded 2026-12-09, `docs/MILESTONE-10-PLAN.md:185,201,415` |
| E7 | CI runs all `web/e2e` specs in Chrome, Firefox and WebKit against a Hub with core 0.1.22 | `.github/workflows/ci.yml:334-347` |
| E8 | Windows MSI and ZIP of 0.12.0 built by `release-windows` with core 0.1.22 and checked against `SHA256SUMS-windows.txt` | recorded 2026-12-10, `docs/MILESTONE-10-PLAN.md:889` |

## 3. Reasons and refusals

| Id | Note | Source |
|---|---|---|
| C1 | The Hub and the connector refuse a core older than 0.1.22 (`MIN_CORE_VERSION`) | `protocol/rea-protocol/src/wire_connector.rs:576`, `gateway/src/core.rs:36-42`, `connector/src/core_link.rs:452` |
| C2 | The desktop accepts any core from 0.1.11 with generation 1 (`distribution/core-version`); no recorded test with an older core for this release | `src/hc.rs:291-314` |
| R1 | Known risk in 0.1.23: a self-started core resets `PATH`, so the bundled `hc` may no longer be first in terminals (desktop `src/rea.rs:177-190`, Hub image `deployment/self-host/Dockerfile:51`) | `HERDR-CORE-COMPARISON.md` 3.2 |
| R2 | Kept terminals may restart their program by OSC 7577 after a restart; the Hub and connector keep every terminal they start | `HERDR-CORE-COMPARISON.md` 3.1 |
| R3 | 0.1.21's size-control code needs a core feature only on core `master`; 39 files conflicted at the last sync | `HERDR-DESKTOP-COMPARISON.md` 2.1, 3 |

On paper 0.1.23 keeps the protocol: same generation (1), same OpenRPC methods, one optional event
field (`status_ms`). That is a reading of the diff, not a result.

## 4. Tests that would turn UNTESTED into a result

Rules for every test: an isolated sandbox (scratch `XDG_*` folders, test shells with an empty
`HISTFILE`), never the live Hub or the owner's own core session, one heavy job at a time on the
host. Record each run under `docs/evidence/` with date, versions and checksums.

### 4.1 herdr-core 0.1.23

| Column | Test | Existing tool | Pass when |
|---|---|---|---|
| Hub | Build the Hub image with the 0.1.23 archive and its SHA-256 from the published manifest; Compose smoke test; `gateway/tests/e2e.mjs`; the M08 and M10 Hub suites | `self-host-image` job (`ci.yml:360-389`), `scripts/m07-gateway-run.sh`, `gateway/tests/*.mjs` | all pass; `hc` inside a Hub terminal resolves to `/opt/optermix/core/hc` |
| Hub | Restart the container with a kept terminal running an OSC 7577 program, and one running a plain shell | new script | the shell terminal behaves as with 0.1.22; the resumed program is reported, not shown as lost by mistake |
| Hub | Status event for a terminal on an SSH machine | `gateway/tests/m08-machines.mjs` (the Hub-SSH machine; `ssh-e2e.mjs` was retired by OC-20), extended with this check | `status_ms` present and equal to `terminal.get` |
| Connector | `scripts/ci/connector-harness.mjs` on Linux and Windows with 0.1.23 | `connector-linux`, `connector-windows` jobs | all pass |
| Desktop Windows | Locked build with the 0.1.23 zip; the CI subset; open a terminal and run `where hc` | `desktop-windows` job, `scripts/m09/upgrade.ps1` | pass; `hc` is the bundled core |
| Desktop Linux | `scripts/test-linux.sh` with 0.1.23 in `core/`; `command -v hc` in a new terminal | `desktop-linux` job | pass; bundled core first |
| Desktop (both) | Upgrade a running 0.1.22 session to 0.1.23 with terminals open; then replace the binary back to 0.1.22 | `upgrade-windows`, `upgrade-linux` (extend) | terminals and screens survive both ways |
| Android | Pair a phone with a Hub on 0.1.23; Needs-you notification; attach and type | `gateway/tests/m10-mobile.mjs`; Android instrumented tests on a real device | same results as E6 |
| Web | All `web/e2e` specs against a Hub on 0.1.23, three browsers | `web-gateway` job | all pass; a high-output terminal shows every line |

### 4.2 herdr-core 0.1.11 to 0.1.21 with the desktop

Run the desktop suite with a 0.1.21 core on `PATH` and no bundled core. Expected: either it works or
the desktop names the core too old. A decision is needed first: raise `distribution/core-version` to
the pinned version (see `UPSTREAM-INTEGRATION-PLAN.md` section 5).

### 4.3 herdr-app 0.1.21

After a trial sync on an isolated branch (`HERDR-DESKTOP-COMPARISON.md` section 4): the full desktop
suite on Windows and Linux with the allow-listed failures only (`docs/UPSTREAM-SYNC.md:25-27`),
`herdr-app check` on every default mod, the tab-overflow test (`scripts/tabs.test.ts`), a check that
the updater stays off, and the connector, Hub, Android and web suites unchanged.

## 5. Proposed machine-readable form

The same table as `upstream/compatibility-matrix.json` (layout in `UPSTREAM-INTEGRATION-PLAN.md`):
one entry per component and version, one result per column with `status`, `evidence` (path or CI
run id) and `checked` (date). The upstream-compatibility workflow would write it.

## NOT CONFIRMED or not reached

- The date of E4 and E5 beyond their milestone names; the test reports do not repeat the date on
  the cited lines.
- Whether any Android test ran against a Hub on a core other than 0.1.22: none found.
- Every 0.1.23 and 0.1.21 cell: not tested.
