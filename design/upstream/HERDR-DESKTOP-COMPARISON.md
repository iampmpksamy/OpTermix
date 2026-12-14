# Herdr desktop: the OpTermix fork against upstream herdr-app (Milestone 11)

Written 2026-12-10. Read-only. **Nothing was merged, built or tested.** Upstream facts come from
the GitHub API and `releases.herdr.dev`, saved in the M11 scratchpad folder `m11/upstream-raw/`
(called `raw/` below; a scratch folder that may be cleared). Repository paths are relative to the
repository root at `01311af7` (v0.12.0).

Decision labels: ADOPT, ADAPT, DEFER, ALREADY PRESENT, NOT APPLICABLE (as in
`HERDR-CORE-COMPARISON.md`).

## 1. Where the fork started and where it is now

OpTermix's desktop is herdr-app's source imported as files, not a Git fork: "Our git history does
not contain upstream's commits", so each sync is one three-way patch (`docs/UPSTREAM-SYNC.md:3-7`).
Every OpTermix change carries the marker `HERDR REA` (`docs/UPSTREAM-SYNC.md:3`, `NOTICE.md:24-26`).

| When | Base (herdr-app commit) | Upstream version | What was taken | Evidence |
|---|---|---|---|---|
| M01, 2026-11-24 | `e7c0296` | 0.1.17 + 1 commit | initial import | `docs/UPSTREAM-SYNC.md:11`, `docs/MILESTONE-02-BASELINE.md:7` |
| M05, 2026-11-24 | `2d1464e` | after 0.1.17 | 8 commits, 21 files, applied cleanly | `docs/UPSTREAM-SYNC.md:12` |
| 0.9.1, 2026-12-08 | **`4db83ff8e282aa4fb2fbfb35b7b3b9b302dd525e`** | **0.1.20** | herdr-app 0.1.18 to 0.1.20; 39 files with conflicts, resolved by hand (PR #65); 5 upstream test failures allow-listed in CI | `docs/UPSTREAM-SYNC.md:13`, `CHANGELOG.md:43-46` |

The current base is recorded the same way in `NOTICE.md:12`, `docs/ARCHITECTURE.md:19` and the
Windows build manifest (`packaging/windows/build-msi.ps1:112-117`). The build manifest also records
two reference commits: herdr-core `300a455b…` and the TUI `e8d7d970…` (`build-msi.ps1:115-116`).

Upstream confirms `4db83ff8…` is the tag `v0.1.20`, "chore: release 0.1.20", 2026-12-03
(`raw/commit-herdr-app-v0.1.20.json`, `raw/tags-herdr-app.json`).

Documents that disagree with the current base (stale, not wrong at the time):
- `docs/LINUX-BUILD-REQUIREMENTS.md:11` and `docs/MILESTONE-06-DEVELOPER-REPORT.md:17` name `2d1464e`.
- `design/herdr-rea-architecture.html:97,204,699` name `2d1464e`.
- `docs/UPSTREAM-README.md` is upstream's README as copied on 2026-11-24 (`git log` of the file:
  one commit, `e3fe5331`); it does not state a version.
- `CHANGELOG.md` keeps upstream's own entries only up to 0.1.17 (`CHANGELOG.md:127`); 0.1.18 to
  0.1.20 are summarised in OpTermix's 0.9.1 entry (`CHANGELOG.md:46`).

## 2. Upstream desktop releases since the base

| Item | Value | Source |
|---|---|---|
| Latest stable | **0.1.21**, released 2026-12-08 | `raw/app/CHANGELOG-v0.1.21.md:3`; `https://releases.herdr.dev/app/latest.json` (`raw/recheck/app-latest.json`) |
| Tag and commit | `v0.1.21` = `4e6c8b3b3a146925aeae9069d4c06d328c2c44a1` (not signed) | `raw/recheck/tags-herdr-app.json`, `raw/commit-herdr-app-v0.1.21.json` |
| Minimum core of 0.1.21 | 0.1.11 (unchanged) | `raw/app/core-version-v0.1.21`, manifest `core_min` |
| GitHub releases | none (`gh release list -R herdrdev/herdr-app` prints nothing) | `raw/recheck/gh-release-list-herdr-app.txt` |
| After 0.1.21 | 5 commits on `master`, head `68723d07…` (2026-12-09), unreleased | `raw/app/compare-v0.1.21-master.json` |

`v0.1.20...v0.1.21` is 15 commits and 53 files (`raw/app/compare-v0.1.20-v0.1.21.json`).

### 2.1 Changes in 0.1.21 and decisions

| Change (commit) | Decision | Reason | OpTermix area |
|---|---|---|---|
| Overflowing tabs show hidden-tab counts instead of a scrollbar (`29d8995c`, `f8838b86`) | ADAPT | A visible UI change. The UI/UX v1 canvas leads the apps (owner rule); check the canvas before taking it | `defaults/mods/sheet-tabs/main.js` (+105/-8 upstream), `scripts/tabs.test.ts` |
| Update modes Automatic / Notify only / Off, and `HERDR_APP_NO_UPDATE=1` (#207, `678c25f1`) | NOT APPLICABLE | OpTermix keeps upstream's updater switched off (`src/update.rs:1-14,122-127`; `docs/UPDATE-ARCHITECTURE.md:7`) and never replaces itself with Herdr (`NOTICE.md:34`). The mode idea feeds the Settings design in `UPSTREAM-INTEGRATION-PLAN.md` section 6 | `src/update.rs` (+591/-121 upstream), `src/settings.rs`, `defaults/frame/settings/main.js` |
| Show when another client controls a pane; fit panes from a streamed size control (`793d99a7`, `a5b0c750`) | DEFER | The app asks the core for a `size_control` feature (`src/hc.rs` patch in the compare) that only herdr-core `master` has (`469c7c30`, after 0.1.23; see `HERDR-CORE-COMPARISON.md` section 4). With core 0.1.22 or 0.1.23 the code stays dormant. OpTermix has its own control lease (Hub "Take control", `gateway/src/attach_v2.rs:1-20`; desktop `src/control_lease.rs`), so the two models must be reconciled first | `src/hc.rs`, `src/terminal.rs`, `src/window.rs`, `protocol/rea-protocol/src/hc.rs` |
| Terminal: redraw first after pointer input; refresh negotiated cell geometry (`f83a1c26`, `14b5102d`) | ADOPT | small terminal fixes, all platforms | `src/terminal.rs`, `src/vt.rs` |
| macOS: CADisplayLink ticks from the main queue (#1755, `8736fa8f`); smooth wheel scrolling (macOS-only note) | NOT APPLICABLE | OpTermix ships Windows, Linux and Android only (`docs/MILESTONE-10-PLAN.md:888-891`) | `vendor/gpui-pre-apple`, `vendor/gpui-pre-macos` |
| Harden dependencies and CI; add `deny.toml` (cargo-deny: advisories fail, licence allow-list, crates.io only) (`61a8dc83`, `2c5e460b`) | ADOPT | OpTermix's desktop lock audit only warns (`.github/workflows/ci.yml:651-656`); a deny policy is a supply-chain gain | new `deny.toml`, `.github/workflows/ci.yml` |
| Drop `web-time` from `herdr-shell` (`5878172f`) | ADOPT | dependency removal | `crates/herdr-shell/Cargo.toml`, `src/dependencies.rs`, `src/metrics.rs` |
| serde_json 1.0.157 and refreshed notices (`d36da244`, `56d71594`) | ALREADY PRESENT | root lock already has serde_json 1.0.157 (`design/audit/DEPENDENCY-INVENTORY.md:133`); 111 of 119 added notice lines are already in `THIRD-PARTY-NOTICES` (line comparison, this pass) | `Cargo.lock`, `THIRD-PARTY-NOTICES` |
| `scripts/gpui-base.Cargo.lock` (new, 8,858 lines) | DEFER | build aid for upstream's vendored gpui-kit; take with the next full sync | `scripts/` |
| CI: macOS signing split from builds (`49a5473c`) | NOT APPLICABLE | no macOS build | n/a |

### 2.2 Unreleased upstream work after 0.1.21

| Change (commit) | Decision | Reason | OpTermix area |
|---|---|---|---|
| Run terminal launch off the UI thread (`85bad9d8`) | DEFER | wanted, but only on `master`; touches `src/window.rs` (+371/-78), the most edited OpTermix file after `src/terminal.rs` | `src/window.rs`, `src/control.rs`, `src/model.rs` |
| Keep kitty images during synchronized output (#1754, `3190cc0e`) | DEFER | unreleased | `src/vt.rs` |
| Sandbox refuses a git checkout as its folder (`90ca15f6`) | DEFER | unreleased; OpTermix has `scripts/sandbox` from upstream | `scripts/sandbox` |
| Windows uninstaller and Installed Apps entry (#1892, `68723d07`) | NOT APPLICABLE | OpTermix installs through its own MSI (`packaging/windows/build-msi.ps1`) | `distribution/` |

## 3. Expected conflicts

For every file upstream changed from `v0.1.20` to `master`, the file was looked up in this
repository and its `HERDR REA` markers counted (Python, this pass). The 0.9.1 sync already saw 39
conflicted files (`docs/UPSTREAM-SYNC.md:13`).

| OpTermix area | Upstream change (+/- lines, both ranges) | `HERDR REA` markers here | Expected conflict |
|---|---|---|---|
| `src/terminal.rs` | +308/-51 | 23 | high: terminal is where OpTermix adds control, Linux and connector behaviour |
| `src/window.rs` | +408/-88 | 14 | high |
| `src/update.rs` | +622/-129 | 1 | high in size: OpTermix disabled the updater; upstream rewrote it. Taking 2.1 "update modes" would mean re-disabling a new design |
| `defaults/frame/settings/main.js` (built-in Settings screens) | +85/-52 | 18 | high: OpTermix's Settings › Updates and › Ecosystem live here (`defaults/frame/settings/main.js:1195-1227`; `ecosystem.js`) |
| `src/hc.rs` | +121/-16 | 4 | medium: size control and attach changes |
| `src/settings.rs`, `src/main.rs`, `src/control.rs` | +84/-5, +5/-4, +17/-2 | 4, 4, 4 | medium |
| `defaults/mods/sheet-tabs`, `sheet-side`, `workspace-chrome` | +110/-11 | 0 | low in code; the UI must match the canvas |
| `crates/herdr-shell` | +14/-18 | 0 | low |
| `.github/workflows/ci.yml` | +31/-4 | 6 | do not take upstream CI; copy only the deny step |
| `CHANGELOG.md`, `README.md`, `defaults/AGENTS.md`, `src/SKILL.md` | prose | 0, 0, 1, 1 | manual (`docs/UPSTREAM-SYNC.md:28-29`) |
| Connector integration | none upstream | n/a | no upstream file touches `connector/`, `gateway/`, `protocol/` or `web/`; the risk is indirect, through `src/hc.rs` and the attach contract the connector also speaks (`protocol/rea-protocol/src/hc.rs:243-290`) |

Six files upstream changed are absent here: `.github/workflows/release.yml`, `deny.toml`,
`distribution/uninstall.ps1`, `docs/security.md`, `scripts/gpui-base.Cargo.lock`,
`scripts/test-uninstall-windows.ps1`. They would arrive as new files, not conflicts.

Line comparison of added lines (a rough test for "already present"): in `src/terminal.rs` 16 of 166
upstream added lines are already here, in `src/update.rs` 32 of 309, in `defaults/mods/sheet-tabs/main.js`
1 of 68. So 0.1.21 is, except the dependency bumps, not yet in OpTermix.

## 4. Recommended path

1. Do not sync `master`. Take the tag `v0.1.21` with `scripts/upstream-sync.ps1 -Target v0.1.21`
   (`docs/UPSTREAM-SYNC.md:18-22`) on an isolated branch, only after the owner approves.
2. Keep OpTermix's disabled updater; resolve `src/update.rs` toward OpTermix, take only fixes.
3. Hold the size-control code dormant until a released core offers `size_control`, then design how
   it meets OpTermix's control lease.
4. Check the tab-count UI against the UI/UX v1 canvas before release.
5. Tests listed in `UPSTREAM-COMPATIBILITY-MATRIX.md` (desktop columns) must pass before merge.

## 5. Ideas from the original Herdr TUI (`herdrdev/herdr`)

| Item | Value | Source |
|---|---|---|
| Latest stable | `v0.9.5`, 2026-10-14, commit `2ecf19a92fc3…`; release assets carry GitHub sha256 digests | `raw/tui/release-latest.json`, `raw/recheck/tags-herdr.json` |
| Newer | preview build `preview-2026-12-05-47171967debc` (pre-release) | `raw/recheck/gh-release-list-herdr.txt` |
| OpTermix reference | `e8d7d970…` (2026-11-19), recorded but not built | `packaging/windows/build-msi.ps1:116`, `docs/DEVELOPMENT-LOG.md:10` |
| Since that reference | 5 commits: honour OSC 7501 program status (#6349), Copilot CLI working/permission detection, reporting agents own pane identity and status | `raw/tui/compare-e8d7d97-master.json` |

Ideas worth a look (all DEFER; none is code OpTermix uses):
- Screen-detection rules for agents that do not report OSC 7501 (Copilot CLI). The Hub already
  trusts 7501 reports (`gateway/src/agents.rs:7,20,87`); detection rules could fill the gap.
- "A reporting agent owns its pane identity": a rule for when a 7501 report overrides a guessed
  agent name; relevant to the Hub's agent list.
- The TUI restores the saved layout after a server or machine restart (README, `raw/tui/README-master.md`),
  which matches the OSC 7577 resume work in herdr-core 0.1.23.
- Release assets with GitHub-computed digests: a model for OpTermix's own releases.

## NOT CONFIRMED or not reached

- Whether `v0.1.21` applies to OpTermix with the counts above: no trial merge was made.
- Whether the five upstream Windows test failures allow-listed at 0.9.1 are fixed in 0.1.21.
- `https://herdr.dev/app` and `https://herdr.dev/releases` return the home page
  (`raw/site/_index.txt`); release notes were read from the repository changelog instead.
- Behaviour of herdr-app 0.1.21 with core 0.1.22 or 0.1.23: not run.
