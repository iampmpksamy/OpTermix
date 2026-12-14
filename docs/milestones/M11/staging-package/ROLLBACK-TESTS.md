# Rollback tests: back to herdr-core 0.1.22

Written 2026-12-11. Not executed. 0.1.22 is the baseline; 0.1.23 may be adopted only if every
test here passes, because `hc update` cannot go back to an older version (it installs "at least"
the version asked for, `src/core_bin.rs:279-283`; upstream security notes, M11 scratchpad
`upstream-raw/core/docs-security-v0.1.23.md:90`). The way back is always to **replace the binary**
with the hash-checked 0.1.22 file (INTEGRITY.md section 2) or to restore an earlier image.

Common preconditions, evidence and cleanup: as TEST-PLAN.md ("Rules for every test").

## RB-0. Snapshot restore (the staging machine itself)

- **When:** after every test session, and at once after any unexpected behaviour.
- **Commands:** the hypervisor's or file system's restore of `STAGING_SNAPSHOT_ID`.
- **Expected:** after restore, `scripts/00-preflight.sh` passes and `$STAGING_WORKDIR` is in the
  state recorded before the tests (empty, or the prepared inputs only).
- **Evidence:** the operator's note: snapshot id, restore time (UTC), preflight output after it.

## RB-1. Core binary, Linux: 0.1.22 → 0.1.23 → 0.1.22 (also T3, T6)

- **Preconditions:** TEST-PLAN.md I1 PASS.
- **Fixtures:** created by the script: three kept terminals printing `RB-MARK-<n>` and 2000
  lines; `restore_screen = true`.
- **Commands:** `scripts/70-rollback.sh`
- **Expected:** the three terminal ids are equal in the three listings (before upgrade, after
  upgrade, after rollback); each kept terminal is back after each restart (as a shell, with the
  saved screen above it); 0.1.22 starts on the state 0.1.23 wrote, with no parse or schema error
  in `core.log`; the after-rollback snapshot lists any `resume-*.json` and `*.claim` files left by
  0.1.23 (to be removed by RB-4); `hc --version` prints 0.1.22 at the end.
- **Evidence:** `rollback-*.log` and the three `snapshot-rollback-*` files.
- **Cleanup:** the script stops its core; RB-0.

## RB-2. Hub image: 0.1.23 image → 0.1.22 image over the same volumes

- **Preconditions:** the two staging images of FIXTURES.md section 4; Docker; no network for the
  containers (`--network none`, or an internal network with only the test browser).
- **Commands (manual):**
  1. Create volumes `stg-data`, `stg-home`, `stg-ws`. Start the **0.1.22** image with them
     (the volume layout of `deployment/self-host/compose.yaml:59-62`: `/data`, `/home/rea`,
     `/workspace`), set it up, start two shell terminals and one agent-like terminal
     (`osc7577-report.sh` with mode `none`), record `hc ls --json` inside the container and the
     Hub's terminal list.
  2. `docker stop`; start the **0.1.23** image with the same volumes; record the same lists and
     `ls -la /home/rea/.local/state/herdr-core/*/`.
  3. Start a terminal with `osc7577-report.sh` mode `valid` (to make 0.1.23 write resume state);
     `docker stop`; start the **0.1.22** image again with the same volumes.
  4. Record the lists, `core.log`, the Hub's health (`/opt/optermix/optermix-hub healthcheck`),
     and the list of `resume-*.json` files.
- **Expected:** step 2 and 4: the Hub is healthy; terminal ids unchanged; the database
  (`/data/gateway.db`) opens; no program restarts by itself under 0.1.22; leftover `resume-*`
  files are listed (they are not used by 0.1.22).
- **Evidence:** the transcript; `docker inspect --format '{{.Image}}'` of each container.
- **Cleanup:** `docker rm -f` the containers this test created and `docker volume rm stg-data
  stg-home stg-ws` (names created by this test only); RB-0.

## RB-3. Desktop, Windows: bundled core swapped and restored

- **Preconditions:** Windows staging machine; OpTermix 0.12.0 installed from its MSI (which
  bundles 0.1.22 as `core\herdr-core.exe` and `core\hc.exe`,
  `packaging/windows/build-msi.ps1:19-20,54-55`); W1 PASS for both exes.
- **Commands (manual, PowerShell):**
  1. Record `Get-FileHash` of `core\herdr-core.exe` and `core\hc.exe` (expect `9ad0b288…070f7b`).
  2. Quit OpTermix; `hc server stop` with `HC_SESSION=herdr-rea`.
  3. Copy the 0.1.23 `herdr-core.exe` (hash `8694237a…d0a50a`) over both files; start OpTermix;
     open two terminals; quit; `hc server stop`.
  4. Repair the installation (`msiexec /fa <the 0.12.0 MSI>`), or copy the 0.1.22 exe back;
     record both hashes again; start OpTermix.
- **Expected:** after step 4 both files hash to `9ad0b288…070f7b`; the desktop connects; kept
  terminals come back; no Windows SmartScreen or Defender block for either signed exe (record any
  prompt).
- **Evidence:** the transcript and screenshots of any prompt.
- **Cleanup:** uninstall OpTermix; RB-0.

## RB-4. State written by 0.1.23, cleaned for 0.1.22

- **Preconditions:** RB-1 or RB-2 done; core stopped.
- **Commands:** list `resume-*.json` and `resume-*.claim` in the core state folder
  (`$XDG_STATE_HOME/herdr-core/<session>/`); move them into `$STAGING_WORKDIR/removed/` (never
  delete outside the work folder during the test); start 0.1.22; `hc ls --json`.
- **Expected:** 0.1.22 starts and lists the same terminals with or without those files; the
  files' names match `resume-<id>-<32 hex>.json` (`core@v0.1.23:crates/herdr-core/src/resume/launch.rs:33,49-58`).
  This gives the production rollback runbook its one extra step: remove launch records left by
  0.1.23 after the binary is back to 0.1.22.
- **Evidence:** the listings before and after.
- **Cleanup:** RB-0.

## Pass rule

0.1.23 may be proposed for adoption only when RB-1, RB-2 and RB-3 pass and RB-4 gives the cleanup
step. A failure of any of them means there is no tested way back, and 0.1.23 stays out.
