# E2E-23 (#232) and E2E-24 (#233): plan on GitHub-hosted runners

**Status: PLANNED 2026-12-16; step 1 implemented 2026-12-16 (section 7).** It records where the two
end-to-end tests run, what each check is, what can run now and what waits for M12-S4.

## 1. Decision: hosted runners, not homelab VMs (owner, 2026-12-16)

The tests ask for "a VM per platform". The owner decided (answer "Sari pannu", 2026-12-16) that
these are **GitHub-hosted runners** (fresh `ubuntu-24.04` and `windows-2022` machines, thrown away
after each job) and not VMs on the homelab host:

| | Homelab host (6DAiNAS-ASUS-Server) | GitHub-hosted runner |
|---|---|---|
| Free resources, 2026-12-16 | i7-7700K 4C/8T, 31 GB RAM (~19 GB available, 4 GB swap full), 165 GB on `/` | a fresh machine per job |
| Risk | runs production containers and the live Hub; froze on 2026-11-25 under a 4 vCPU/6 GB desktop VM plus a build (memory note "homelab testing, no VM") | none for the host |
| Windows | needs an image, a licence and ~64 GB | `windows-2022` |
| Already used for | — | `upgrade-linux`, `upgrade-windows` (0.8.0 -> tree install, upgrade, rollback) |

The Hub fixture stays a sandbox container (`scripts/m10-upgrade-drill.sh`), never the live Hub
(MILESTONE-12-PLAN section 2).

## 2. Limits that do not change

- **OC-8:** a core candidate (0.1.23) is never executed on a hosted runner. On a hosted runner
  `upstream-compatibility` only downloads, hashes, unpacks and reads the signature.
- **E2E-23 against 0.1.23 waits for M12-S4** (B1 staging, OWN-05 #241). What runs now is the same
  test with the pinned core 0.1.22: previous OpTermix release -> this tree. When M12-S4 adopts a
  new core, the same harness runs again in the staging of OC-7 with the candidate. Until then the
  issue's first box is recorded as "PASS on 0.1.22; candidate run pending S4", not as a full PASS.
- **The `upstream-compatibility` environment allows only `main`** (branch policy `main`, required
  reviewer; checked 2026-12-16). A run "on a test branch" is not possible as configured; see 4.1.

## 3. E2E-23: upgrade without destructive configuration changes

### 3.1 Where

New CI jobs `e2e23-linux` (`ubuntu-24.04`) and `e2e23-windows` (`windows-2022`). They reuse the
sandbox and recording helpers of `scripts/m09/upgrade.sh` and `scripts/m09/upgrade.ps1`, but
start from the **latest published release** (today 0.14.1, assets checked against its
`SHA256SUMS*.txt`) instead of 0.8.0. A third part runs `scripts/m10-upgrade-drill.sh` with
`REA_DRILL_OLD_IMAGE` = the latest release image and `REA_DRILL_NEW_IMAGE` = the tree's image.
They run on `workflow_dispatch` and on release branches, not on every pull request (about
30 minutes each).

### 3.2 Setup on the previous release

1. Install the previous release (deb on Linux, MSI on Windows) in the runner's sandbox user.
2. Write known settings: the desktop settings file, the connector config, the runtime settings
   of M12-S7, and an environment that sets `REA_*` values only (no `OPTERMIX_*`).
3. Start the Hub fixture from the previous image and pair the sandbox connector to it.
4. Start a kept terminal in the bundled core, print a marker of 2,000 lines, and record its
   address, pid and the hash of its scrollback.
5. Record the SHA-256 of every configuration file below the OpTermix config, data and state
   folders, and of the Hub `.env` and data folder (only the `hub_id`, `hub.key` hash and schema).

### 3.3 Upgrade and checks

| Expected (issue #232) | Check | Recorded as |
|---|---|---|
| Every settings file is byte-identical except fields the release notes name | before and after hashes; a file that differs must be listed in `docs/evidence/m12/e2e23/allowed-changes.json` with the release-notes line that names the field; the diff is shown field by field | `config-hashes.json` |
| Kept terminals and scrollback survive (T3) | the same terminal address and pid after the upgrade; scrollback hash equal; new output still arrives | `t3.log` |
| `hc` in a new terminal is the bundled core (T1) | a decoy `hc` first on the user's `PATH`; in a new terminal, `hc --version` and the resolved path are the bundled core's, on Linux, Windows and the Hub image | `t1.log` |
| No `REA_*` value is lost | after the upgrade the connector and Hub report the same effective values; the Hub `.env` is unchanged; `hub_id` and `hub.key` bytes equal | `env.json` |
| Paired sandbox connector | the connector is online on the same Hub without pairing again | `drill.json` |

Evidence: the JSON files above with the tree's commit and the CI run id, in
`docs/evidence/m12/e2e23/`. Cleanup: the runner is thrown away; the Hub drill removes its
container and volume by name (`m10-upgrade-drill.sh clean`).

## 4. E2E-24: roll back a failed upstream integration

### 4.1 Part A: a failing candidate, before merge

The expected run is `upstream-compatibility` with a candidate that fails one matrix cell. Two
ways; the owner chose A1 (section 6):

| Way | What changes | Note |
|---|---|---|
| **A1 (recommended)** a `drill` input on `upstream-compatibility` (`none` by default; `fail-windows-signature` makes that cell FAIL on purpose and titles the draft PR `[DRILL]`) | workflow code on `main`, reviewed like any change | it can only make a run fail; the environment rule stays `main`-only |
| A2 allow a test branch `e2e24/*` in the environment's branch policy for the drill, then remove it | a repository setting, twice | the setting is security-relevant; the drill's failure lives only on the test branch |

Run with version 0.1.23 (downloads, hashes and signature only, OC-8). Checks:

1. Record `main`'s commit and the SHA-256 of `upstream/upstream-lock.toml` before the run.
2. The run opens a draft PR marked FAIL, with the failing cell in its report.
3. Close the draft PR and delete its branch.
4. `main` is the same commit and the lock has the same hash.

### 4.2 Part B: a test merge, then revert

A new script `scripts/m12/e2e24-revert-drill.sh` (local or CI, in a temporary worktree, never on
`main`):

1. Branch `e2e24/merge-drill` from `main`; merge the draft PR's branch into it (before part A's
   step 3 deletes it).
2. `scripts/upstream-pins check` shows the candidate's pins (the merge changed them).
3. Revert the one merge commit.
4. `scripts/upstream-pins check` passes and `git diff main -- upstream` is empty.
5. Push the test branch so CI records the run; then delete it.

### 4.3 Part C: reinstall the previous release (T6)

- Desktop: the E2E-23 jobs get a last phase: reinstall the previous release over the tree build
  (deb downgrade, MSI of the previous version after uninstall), then the connector is online on
  the same Hub and the kept terminal is still listed.
- Hub: `m10-upgrade-drill.sh` in both directions (tree image, then the previous image on the same
  volume): the same `hub_id`, the owner session still valid.
- T6 (state written by the newer core read by the older one) is trivially met while both sides
  ship core 0.1.22; the real T6 run belongs to M12-S4 staging.

Evidence: the workflow run ids, the revert commit, the drill log in `docs/evidence/m12/e2e24/`.
Cleanup: delete the test branches, the draft PR's branch and any test release draft.

## 5. Order, size and the owner's steps

| Step | Size | Needs the owner's word |
|---|---|---|
| 1. E2E-24 part A1 (`drill` input) and part B script | S | the PR and merge; each `upstream-compatibility` run (environment reviewer) |
| 2. E2E-24 run: dispatch, close the draft PR, revert drill | S | dispatch, closing the PR, pushing and deleting the test branch |
| 3. E2E-23 Linux job | M | the PR and merge |
| 4. E2E-23 Windows job | M | the PR and merge |
| 5. E2E-23 Hub part and part C reinstall | S | the PR and merge |
| 6. Record PASS on the release tree; issues #232, #233 | S | issue and board edits |

## 6. Owner decisions (2026-12-16, answer "Sari continue pannu")

- **Q1:** E2E-24 part A uses **A1**, the `drill` input on `upstream-compatibility`; the
  environment's branch rule stays `main` only.
- **Q2:** E2E-23's first box is recorded as "PASS on 0.1.22; candidate run pending M12-S4" until
  M12-S4 runs it with the candidate in staging.

## 7. Step 1, implemented 2026-12-16

| File | Change |
|---|---|
| `scripts/compat-matrix` | `--drill` (`none` or `fail-windows-signature`): the drill turns only the Windows verification cell into FAIL, keeps the cell files as recorded, writes `drill` into the matrix and a DRILL line into the report |
| `scripts/compat-matrix.test.py` (new, run by the `upstream-pins` CI job) | 5 tests: both cells pass; a failed signature fails; a missing cell fails; the drill fails only the Windows cell and says so; an unknown drill is refused (exit 2, nothing written) |
| `.github/workflows/upstream-compatibility.yml` | input `drill` (choice, default `none`); the commit and the draft PR title start with `[DRILL]`. **Fix found by the drill test:** the branch step added `src packaging scripts deployment distribution protocol NOTICE.md docs` but `scripts/upstream-pins write` also changes `gateway/src/core.rs` (the Hub's minimum core version), so a candidate branch kept the old Hub pin; `gateway` is now added |
| `scripts/m12/e2e24-revert-drill.sh` (new) | part B (4.2) in a temporary worktree: fetch, test merge, revert, checks, one JSON record; never pushes |

Checked locally on a throwaway bare clone with a fake candidate 0.1.99 written by
`upstream-lock-set` and `upstream-pins write` (as the workflow does): after the test merge the lock
names 0.1.99 and `upstream-pins check` fails only on the `.github/workflows` pins (the workflow
token cannot write them, as documented); after the revert `upstream-pins check` passes (55 rules),
the tree equals `main`, the lock hash equals `main`'s, `main` is unchanged, no worktree is left:
PASS. A branch that is not `upstream/...` is refused (exit 2).

## 8. Step 2, the E2E-24 run (2026-12-16): parts A and B PASS

Evidence: [`docs/evidence/m12/e2e24/part-a.json`](../../evidence/m12/e2e24/part-a.json) and
[`revert-drill.json`](../../evidence/m12/e2e24/revert-drill.json).

| Check (4.1, 4.2) | Result |
|---|---|
| Before: `main` and lock hash | `01724034`, lock `cc08f462…` |
| Run 49880203109 (herdr-core 0.1.23, `drill=fail-windows-signature`, environment approved by the owner) | prepare, verify-linux and verify-windows passed; matrix Linux PASS, Windows FAIL (the drill), every other column UNTESTED (OC-8) |
| Candidate branch | `upstream/herdr-core-0.1.23-49880203109`, `[DRILL] upstream: herdr-core 0.1.23 compatibility (FAIL)`, 10 files, `gateway/src/core.rs` included (the step 1 fix holds) |
| Draft PR | **not opened by the run** (finding below); opened by hand as draft #270, closed without merge, branch deleted; its CI run (49909107168) cancelled. Every CI job pins core 0.1.22 inside `.github/workflows`, so the candidate never ran |
| Part B on the real branch | test merge `7e68fcfe`: lock names 0.1.23, `upstream-pins check` fails only on the `.github/workflows` pins; revert `2decb35b`: `upstream-pins check` PASS (55 rules), tree equals `main`, lock hash unchanged |
| After | `main` still `01724034`, lock `cc08f462…`, no `upstream/*` branch left, local test branch deleted |

**Finding:** the draft-pr job failed with "GitHub Actions is not permitted to create or approve pull
requests". The repository setting that allows it stays **off**, because it would also let the
workflow token approve pull requests. The step now prints a warning and, in the run summary, the
pushed branch, a compare link and the `gh pr create --draft` command; the owner opens the draft by
hand. Tested with a `gh` that refuses: exit 0, warning and summary written.

**Changed from 4.2 step 5:** the test branch was not pushed. A push to a branch other than `main`
starts no CI, and the JSON record holds both `upstream-pins` results, so the record replaces it.

Part C (reinstall the previous release) runs with the E2E-23 jobs (steps 3 to 5).

## 9. Step 3, E2E-23 Linux (2026-12-17): local and CI PASS, a T1 bug fixed

| File | Change |
|---|---|
| `scripts/m12/e2e23-upgrade.sh` (new) | `fetch` the latest release's deb (checked against its `SHA256SUMS.txt`), `run` the upgrade in a throwaway sandbox (the M09 S8 design: one device, private bus and keyring, the package replayed without root under bwrap, the window on a private Xvfb, a decoy `hc` first on PATH), `clean` |
| `docs/evidence/m12/e2e23/allowed-changes.json` (new) | the files that may differ, each with its reason: runtime state (connector lock, log, status, Hub lists; window view; release-notes record; hints seen; the core's terminal list) and the program's own copies (AGENTS.md, type declarations, frame mods, shipped mods while unedited, icon cache). No file the person writes is listed |
| `scripts/m09/upgrade.sh` | `build` bumps the tree's own version (not only 0.8.0) and the `opx` launcher crate, so a tree that still says the release's version builds as a test version (0.15.0-dev) |
| `scripts/m09/s8-hub.mjs` | the owner file may also live in `.tools/m12/e2e23/sb/` |
| `.github/workflows/ci.yml` | job `e2e23-linux` and bucket `e2e23`: by hand, pull requests to `main` from `release/` branches, and pull requests that change the harness; the evidence is uploaded either way |
| `connector/src/core_link.rs`, `connector/src/cli.rs` | **the T1 fix below** |

**T1 finding (a bug since M08, in 0.14.1 too):** the core server is often started by the connector
(`hc connect` at pairing, or the autostart entry at log-in, before any window), not by the window.
The window puts the bundled core first on PATH (`src/rea.rs`); the connector did not, so that core
and every terminal of it, the window's included, ran the first `hc` on the person's PATH. The run
showed it: the 0.14.1 connector's core had the decoy first and a new terminal ran `DECOY-HC`. The
connector now puts `<exe dir>/core` first on PATH at the top of `cli::main` (unit test
`the_bundled_core_goes_first_on_path_once`; connector suite 234 passed). A core already running
keeps its PATH until it restarts, so T1 is checked after a log-in (everything stopped, then the
autostart command); the old core's PATH is recorded as INFO.

**Local run** ([`local-linux.json`](../../evidence/m12/e2e23/local-linux.json), 0.14.1 -> 0.15.0-dev
built from this tree, core 0.1.22): **PASS, 24 passed, 0 failed, 1 INFO.** Config: 575 files, 6 changed,
all runtime state named in the allow-list; settings, keys, layout and the person's mod byte-identical.
T3: same address and pid, the 2,000 lines unchanged, still ticking. Connector: the 0.14.1 daemon
runs on after the package upgrade (the deb has no maintainer scripts); the new window starts the new
connector, online as the same machine, no new pairing, Secret Service items unchanged, Hub identity
unchanged. T1: after the log-in the core has `/opt/optermix/core` first and a new terminal runs the
bundled `hc` 0.1.22. Host: shell history, the person's core, app home and keyring unchanged; no
process left.

**Changed from 3.1 to 3.3:**
- The Hub in this job is this tree's Hub, a plain process; the previous Hub image, the Hub `.env`
  and `hub_id`/`hub.key` belong to the Hub part (step 5, `m10-upgrade-drill.sh`).
- "No `REA_*` value is lost" also moves to step 5: the desktop and the connector read no `REA_*`
  value (only the Hub does).
- The M12-S7 runtime settings have no file of their own (they are read from the build and the core).

**CI run of record** ([`ci-linux.json`](../../evidence/m12/e2e23/ci-linux.json), run 49926336520 on
PR #272, ubuntu-24.04, v0.14.1 -> 0.15.0-dev, core 0.1.22): **PASS, 24 passed, 0 failed, 1 INFO**,
the same result as the local run. The job's artifact is kept here as `ci-linux.json`,
`ci-config-hashes.json` and `ci-processes.txt`; the local run is the check before the push.

## 10. Step 4, E2E-23 Windows (2026-12-17): CI PASS, two Windows gaps and a connector race fixed

| File | Change |
|---|---|
| `scripts/m12/e2e23-upgrade.ps1` (new) | the Windows twin of the Linux harness: `fetch` the latest release's MSI (checked against `SHA256SUMS-windows.txt`), `bump` the tree's own version to a numeric test version above the release (an MSI needs x.y.z), `run` on a disposable runner only |
| `.github/workflows/ci.yml` | job `e2e23-windows` (`windows-2022`), the same bucket `e2e23`; the harness's `.ps1` joins the files that start it; the evidence is uploaded either way (artifact `e2e23-windows`) |
| `docs/evidence/m12/e2e23/allowed-changes.json` | the core's terminal list below `%LOCALAPPDATA%` or `%APPDATA%` (Windows) |

What `run` does, as on Linux: the previous MSI per user, the tree's Hub on 127.0.0.1, the previous
connector paired (Credential Manager, autostart on), the previous window, the person's files, a kept
terminal (2,000 marker lines, then a tick every 2 s) and a decoy `hc.cmd` first on PATH; every file
below `~/.config/optermix` and the app's and the core's local folders hashed; then the new MSI with
`/qb` over the running window, connector and core. Checks: config (the same allow-list; paths in
the Linux form), T3, the MSI (exit 0 or 3010, no restart request, no file of the install folder
left for the next restart, one Programs and Features entry, the old programs closed, the core not),
the connector (same machine, no new pairing, Credential Manager items, devices and Hub identity
unchanged, the Run value), T1 (after a log-in a new terminal finds the bundled `core\hc.exe`, not
the decoy, core 0.1.22; the previous core's finding is INFO).

Differences from Linux: the MSI closes the previous connector (the deb restarts nothing), so the
"old daemon runs on" check has no Windows form; a process's PATH cannot be read from outside on
Windows, so T1 is checked only by what a new terminal finds. This host has no PowerShell: the
script was read by a second reviewer before the push (two faults fixed: the core zip has no
`hc.exe`, and `Get-Command hc` found the script's own function); the first CI run is the test.

**First run (CI 49965035390, PR #273): FAIL, 17 passed, 7 failed, 3 INFO; two product findings.**
- **The MSI waited at a "files in use" box.** An upgrade of this product over its own running window
  and connector reached its InstallValidate with `optermix-desktop.exe` and `optermix-connector.exe`
  in use (message 1603 in the log); util:CloseApplication and StopConnector run later, inside the
  install script. With `/qb` the box waited until the harness ended msiexec after 300 s, then the
  install failed (1603) and 0.14.1 stayed. The 0.8.0 upgrade never met it (another folder).
  **Fix (owner, 2026-12-17):** an immediate action `CloseOursEarly` just before InstallValidate runs
  the connector's `stop`, closes the window with `taskkill` without `/F` (a normal close) and waits
  5 s. The core is never closed (its files do not change while the pinned core does not).
- **`hc` was "not recognized" in a Windows terminal** (0.14.1 and this tree): a Windows terminal
  gets the user's own PATH, not the connector's (the decoy on the harness's PATH was not seen
  either), and the core's folder is not on it. **Fix (owner, 2026-12-17):** `bin\hc.cmd`, a shim
  that runs `core\hc.exe`, in the `bin` folder the MSI already adds to the end of the user's PATH.
  The person's PATH order is kept, so T1 on Windows checks that `hc` is `bin\hc.cmd` and core
  0.1.22; a decoy put first on the user's PATH is recorded as INFO.
- Passed in that run: install, pairing, T3 (2,000 lines and ticks across the failed upgrade),
  Credential Manager, devices and Hub identity unchanged, config (579 files, 4 changed, all allowed).

**Second run (CI 49969360459, PR #273): `e2e23-windows` PASS, 24 passed, 0 failed, 2 INFO.** The MSI
ran in 8 s with exit 0 over the open window and connector; the new window started the 0.15.0
connector; T3 held; after a log-in `hc` in a new terminal was `bin\hc.cmd`, core 0.1.22; with a decoy
first on the user's PATH the decoy wins (INFO, the person's order kept). The same run's `Linux` job
failed in the connector test `every_command_answers_json_within_15s…` (SIGTERM right after start: no
graceful exit), as `main` did once at `bcd466e7`. Not a flake but a race in `daemon::run`: the lock
(`status` reads it as running) was taken before the signal handlers were registered, so an early
SIGTERM met the default action. Fixed: the handlers are registered before the lock. Connector suite
all pass locally, the `cli` test 9 times in a row.

**Run of record (CI 49975905881, PR #273, with the daemon fix): every job green.** `e2e23-windows`
PASS, 24 passed, 0 failed, 2 INFO ([`ci-windows.json`](../../evidence/m12/e2e23/ci-windows.json),
`ci-windows-config-hashes.json`, `ci-windows-terminals.txt`); `e2e23-linux` PASS, 24 passed, 0 failed,
1 INFO in the same run; the connector `cli` test passed.

## 11. Step 5, E2E-23 Hub part and E2E-24 part C (2026-12-17): PASS (Hub local, desktop CI)

**Hub** ([`e2e23-hub/drill.json`](../../evidence/m12/e2e23-hub/drill.json)): `scripts/m10-upgrade-drill.sh`
with the published `optermix-hub:0.14.1-uid1000` and this tree built as `optermix-hub:0.15.0-dev-uid1000`
(the manifests bumped in the working tree for the build only, restored after; `drill-build.json`),
settings under their `REA_*` names as the live tile has them, on throwaway data, 127.0.0.1:18896:
**24 pass, 0 fail.** The upgrade keeps `hub_id`, the Hub key fingerprint and `hub.key` byte for byte,
the owner's session stays valid, the database is not migrated, and `REA_HUB_NAME` is the setting in
effect (no `REA_*` value lost). Part C, both ways on the same volume: 0.14.1 answers on the data
0.15 ran on with the same identity and both sessions, and 0.15 again after it. The fixture and the
live container were not touched. The Hub `.env` is never written by an upgrade (only the image
changes); that is the tile's file, not part of the image.

**Desktop part C**, added to both harnesses as their last phase (`partC`): the core stopped, the
previous release reinstalled over this one (Linux: the deb replaced; Windows: OpTermix uninstalled,
the previous MSI installed, no file left for the next restart), then a log-in: the previous connector
online on the same Hub as the same machine without pairing again, devices and secrets unchanged, and
the kept terminal still listed by the core it started (a kept terminal comes back at the same address
when the core starts again). Local Linux run
([`local-linux-partc.json`](../../evidence/m12/e2e23/local-linux-partc.json)): **PASS, 28 passed,
0 failed**, the four part C checks included.

**CI run of record (49990577665, PR #274):** `e2e23-windows` **PASS 29/0/3** (part C: OpTermix
uninstalled and 0.14.1 installed again, both exit 0, no file left for the next restart, the 0.14.1
connector online as the same machine, credentials and devices unchanged, the kept terminal listed
at `t2`), `e2e23-linux` **PASS 28/0/1** ([`ci-windows-partc.json`](../../evidence/m12/e2e23/ci-windows-partc.json),
[`ci-linux-partc.json`](../../evidence/m12/e2e23/ci-linux-partc.json)). The same run's `desktop-linux`
job failed on a zig dependency download (`HttpConnectionClosing` from github.com) and passed on rerun.

T6 (state written by the newer core read by the older one) is met trivially while both sides ship
core 0.1.22; its real run belongs to M12-S4 staging (section 4.3).

## 12. Step 6, the release tree (2026-12-17): PASS on 0.1.22

The pull request of `release/0.15.0` (PR #275, the tree with version 0.15.0) ran both jobs against
the published 0.14.1 (CI run 50058773336, the merge ref `0beb5144`): `e2e23-linux` **PASS 28/0/1**
(`optermix_0.14.1_amd64.deb -> optermix_0.15.0_amd64.deb`, then 0.14.1 again),
`e2e23-windows` **PASS 29/0/3** (the 0.14.1 MSI, the 0.15.0 MSI over it, then uninstall and 0.14.1
again) ([`release-0150-linux.json`](../../evidence/m12/e2e23/release-0150-linux.json),
[`release-0150-windows.json`](../../evidence/m12/e2e23/release-0150-windows.json), with their config
hashes). The INFO lines are the same as on PR #274: the core started by 0.14.1 keeps its PATH while
it runs, a person's own `hc` earlier on PATH keeps its place, and the autostart Run value after the
reinstall. Every other job of the run was green (19 of 19).

Recorded as **PASS on 0.1.22; candidate run pending M12-S4** (core 0.1.23 never runs on a hosted
runner, OC-8).
