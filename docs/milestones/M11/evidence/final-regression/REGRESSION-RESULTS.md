# Baseline regression results (M11 final validation, section 9)

Newly executed on 2026-12-10 between 21:40Z and 22:26:45 (UTC), on the homelab host,
for the owner's final-validation prompt section 9 ("Baseline Regression Validation"). Every result
below was run in this session and seen in its log. No historical result is reused as a new one;
where an earlier run is mentioned it is cited as "recorded".

## Summary

| | Count |
|---|---|
| Test runs that executed their tests | 37 (plus 3 builds: G2, C2, W2, all ok) |
| PASS | 34 (one of them, D1b, with the 5 failures CI allow-lists for the same code) |
| FAIL | 3: M1 (environmental, socket path length; rerun M1b PASS), C1 (one intermittent connector test; passed 3 of 3 alone and in CI on the same code), B1 (one Bun file could not load: missing root dev dependency `typescript`) |
| Did not execute (wrapper fault, build cache, refused root), each replaced by a run that did | 4: D1, AN1, BR1, BR2 |
| SKIPPED (section 6) | 2 of the 12 Hub suites (`ssh-e2e`, `agents-e2e`), browser specs that need a connector or the sshd fixture, GUI, device, Windows and upgrade-drill runs |

The twelve Hub suites that CI does not run: **10 run, 10 PASS, 0 FAIL, 2 SKIPPED**
(`m08-pairing` 72, `m08-sync` 47, `m08-connector` 54, `m08-security` 35 + 1 OBSERVED,
`m08-files` 40, `m08-machines` 40, `m08-migrate` 14, `m10-migrate` 8, `m10-mobile` 28,
`lifetime-e2e` 10). `crates/herdr-shell`, which has no recorded run before, passed 754 / 0.
No failure points at a product defect: one is a timing-sensitive test, two are this host's setup.

## 1. What was tested

- Tree: `<repo>` = the checkout of branch `milestone/m11-architecture` (HEAD `abfbe691`). Its
  product code is identical to `main` `01311af7` and to the 0.12.0 tag commit `4183ca9c`:
  `git diff --stat 01311af7 HEAD -- . ':!docs' ':!design'` lists only
  `scripts/name-check.allow.json` (72 added allow-list lines for the M11 documents). The working
  tree also had uncommitted M11 changes under `design/` and two untracked items
  (`design/system-map/build/`, `docs/milestones/M11/evidence/final-postgres/`) and an untracked
  `scripts/m11-export.sh`; none of them is product code. `name-check` ran on that working tree.
- So "does it also fail on main?" has one answer for every row: the code under test is the same
  code as `main`. For the failures, section 4 adds what CI recorded on `main` for the same code.

## 2. How it was run (isolation)

- **One job at a time.** Every build and test went through `scripts/heavy.sh <timeout> ...`
  (host lock, load and memory gate, 2 cargo jobs, `nice`, watchdog). Exit 75 never occurred.
- **Throwaway home.** Inside `heavy.sh`, every command ran under a wrapper `iso.sh` kept in the
  scratch folder (copy: [scripts/iso.sh](scripts/iso.sh) in this evidence folder, paths replaced
  by placeholders): a throwaway `HOME`,
  `XDG_CONFIG_HOME`, `XDG_DATA_HOME`, `XDG_STATE_HOME`, `XDG_CACHE_HOME`, `XDG_RUNTIME_DIR` (0700)
  and `TMPDIR` under `/tmp/m11fr/<id>` (rows NC1 to G1, and possibly G2, used a folder inside the scratch folder
  instead; the M1 failure is why it moved); `HISTFILE=` (empty); `DISPLAY`, `WAYLAND_DISPLAY`,
  `XAUTHORITY`, `DBUS_SESSION_BUS_ADDRESS`, `SSH_AUTH_SOCK`, `GNOME_KEYRING_CONTROL`, every `HC_*`,
  `CLAUDE*` and `CODEX_*` removed; the person's `~/.local/bin` (which holds an official herdr core)
  removed from `PATH`. `CARGO_HOME`, `RUSTUP_HOME` and (for Android) `GRADLE_USER_HOME` point at the
  existing caches so nothing is downloaded again. Why `/tmp` and not the scratch folder: Unix socket
  paths must stay under 108 bytes, and the scratch path alone is longer (see row M1).
- **No display.** No test opened a window: `DISPLAY` and `WAYLAND_DISPLAY` were unset for every
  run; Playwright runs headless.
- **Servers.** Every Hub, core and fixture listened on 127.0.0.1 only, on ports 18951-18974 and
  22313 (checked free before the run). The live Hub (container `herdr-rea-gateway`, port 8792,
  `/DATA/AppData`) was not touched. The Hub suites use the repository's own sandbox
  (`scripts/m08-sandbox.sh`: one folder per device under `<repo>/.tools/m08/<root>` or
  `.tools/m09/<root>`, own core session `rea-m08-<run>-<dev>`, own runtime folder) with
  `M08_SCOPE=0`, so no `systemd-run --user` scope was created in the person's user manager.
- **Build folders.** Existing ones only: `target/linux` (desktop, set by `scripts/rea-env.sh`),
  `gateway/target`, `connector/target`, `protocol/rea-protocol/target`, `web/node_modules`
  (no `npm install` or `npm ci`), `android/app/build`, `~/.gradle`. One new small folder:
  `<scratch>/target-migrate` for `crates/optermix-migrate` (it had none; std only, 13 MB; removed after the run).
- **Builds used.** The Hub suites use the debug Hub and connector (`gateway/target/debug/optermix-hub`,
  `connector/target/debug/optermix-connector`), rebuilt from this tree in rows G2 and C2. CI runs
  `e2e.mjs` and the browsers against the *release* Hub; here the debug Hub was used for those too
  (a deviation that saves a release build; the source is the same).
- **Logs.** Full logs stayed in the scratch folder. The trimmed copies in [logs/](logs/) keep the
  summary lines, every PASS/FAIL line and every failure block; the checkout path reads `<repo>`,
  the scratch path `<scratch>`, the home folder `~`, and IPv4 addresses other than 127.0.0.1 read
  `<ip>`. No keys, cookies, tokens or pairing codes are in them (the suites redact these
  themselves; checked with a keyword scan).
- **Command column.** Each command ran as
  `cd <workdir> && HEAVY_WAIT_LOCK=7200 <repo>/scripts/heavy.sh <timeout> <scratch>/iso.sh <command>`
  (the runner: [scripts/run.sh](scripts/run.sh) in this evidence folder). The wrappers named
  `<scratch>/*.sh` in the tables are copied, with placeholders, to [scripts/](scripts/).
  Durations include any wait for the host lock.

## 3. Results

Status words: **PASS** (ran, every check passed), **PASS (known)** (ran; the only failures are
the ones CI allow-lists for the same code), **FAIL** (ran, a check failed), **SKIPPED** (not run,
reason given), **BLOCKED** (could not run here, reason given).

All times are UTC on 2026-12-10. "Workdir" is relative to `<repo>`. Ports are on 127.0.0.1.
Counts are from the run's own summary lines.

### 3.1 Desktop, Rust crates and scripts

| ID | Area | Workdir and command | Start | End | Duration | Pass / fail / skip | Status | Log |
|---|---|---|---|---|---|---|---|---|
| NC1 | branding | `.`: `node --test scripts/name-check.test.mjs` | 21:40:06 | 21:40:07 | 1 s | 13 / 0 / 0 | PASS | [logs/NC1-name-check-tests.log](logs/NC1-name-check-tests.log) |
| NC2 | branding | `.`: `node scripts/name-check.mjs` | 21:40:07 | 21:40:07 | 0 s | "1293 files scanned, 0 text and 59 comment findings, 462 allowed, 89 in history; PASS" | PASS | [logs/NC2-name-check.log](logs/NC2-name-check.log) |
| P1 | protocol | `protocol/rea-protocol`: `cargo test --locked` | 21:40:07 | 21:40:27 | 20 s | 157 / 0 / 0 | PASS | [logs/P1-protocol-default.log](logs/P1-protocol-default.log) |
| P2 | protocol | `protocol/rea-protocol`: `cargo test --locked --all-features` | 21:40:27 | 21:41:00 | 33 s | 182 / 0 / 1 ignored (the real-core test, run in P3) | PASS | [logs/P2-protocol-all-features.log](logs/P2-protocol-all-features.log) |
| P3 | protocol, runtime | `.`: `M08_SANDBOX_ROOT=<repo>/.tools/m08/fhc M08_SCOPE=0 bash scripts/m08-sandbox.sh exec s3 hc cargo test --locked --manifest-path protocol/rea-protocol/Cargo.toml --features hc,crypto --test hc_core -- --ignored --test-threads=1`, then `core-stop` and `destroy` ([scripts/hc-core.sh](scripts/hc-core.sh)) | 22:26:14 | 22:26:24 | 10 s | 1 / 0 / 0 (hello, subscribe, doc CAS, attach and observe against a real sandbox herdr-core 0.1.22) | PASS | [logs/P3-protocol-hc-core-sandbox.log](logs/P3-protocol-hc-core-sandbox.log) |
| M1 | branding (home move) | `crates/optermix-migrate`: `CARGO_TARGET_DIR=<scratch>/target-migrate cargo test --locked` | 21:41:00 | 21:41:07 | 7 s | 35 / 1 / 0 | FAIL (environmental, section 4.1) | [logs/M1-optermix-migrate.log](logs/M1-optermix-migrate.log) |
| M1b | branding (home move) | same, with the short temporary folder | 21:51:05 | 21:51:06 | 1 s | 36 / 0 / 0 | PASS | [logs/M1b-optermix-migrate-rerun.log](logs/M1b-optermix-migrate-rerun.log) |
| G1 | Hub, authentication | `gateway`: `cargo test --locked` | 21:41:07 | 21:42:46 | 99 s | 219 / 0 / 0 | PASS | [logs/G1-gateway-unit.log](logs/G1-gateway-unit.log) |
| G2 | build | `gateway`: `cargo build --locked` (debug Hub for the suites) | 21:42:46 | 21:43:17 | 31 s | build ok | PASS | [logs/G2-gateway-build-debug.log](logs/G2-gateway-build-debug.log) |
| C1 | connector, pairing, branding | `connector`: `cargo test --locked --no-fail-fast` | 21:43:17 | 21:50:39 | 442 s | 231 / 1 / 4 ignored | FAIL (intermittent test, section 4.2) | [logs/C1-connector-tests.log](logs/C1-connector-tests.log) |
| C1b | connector | `connector`: the failed test alone, three times: `cargo test --locked --test files files_and_git_off_are_capability_disabled_and_a_commit_is_never_replayed` | 22:12:03 | 22:12:37 | 34 s | 3 / 0 / 0 (one per run) | PASS (rerun of one test; C1 stays FAIL) | [logs/C1b-connector-files-rerun.log](logs/C1b-connector-files-rerun.log) |
| C2 | build | `connector`: `cargo build --locked` (debug connector for the suites) | 21:50:39 | 21:51:02 | 23 s | build ok | PASS | [logs/C2-connector-build-debug.log](logs/C2-connector-build-debug.log) |
| D1 | desktop | `.`: `bash <scratch>/desktop.sh all` | 22:04:26 | 22:04:26 | 0 s | not started: `BLOCKED: Zig 0.16.0 required` | BLOCKED (fault in this run's wrapper, fixed in D1b) | [logs/D1-desktop-headless.log](logs/D1-desktop-headless.log) |
| D1b | desktop, terminal, runtime | `.`: `bash <scratch>/desktop.sh all` ([scripts/desktop.sh](scripts/desktop.sh)): the commands of `scripts/test-linux.sh` (`node --test scripts/delegate-plan.test.mjs`; `python3 -m unittest` of `test_linux_files.py` and `test_linux_packaging.py`; `cargo test --locked --release --target x86_64-unknown-linux-gnu --no-fail-fast` in `target/linux` with the vendored core first on PATH and `HC_SESSION=rea-m06-tests`), logs outside `docs/evidence/m06` | 22:05:09 | 22:09:29 | 260 s | delegate-plan 9 / 0; test_linux_files 9 / 0; test_linux_packaging 9 / 0 / 1 skipped; Rust: `src/main.rs` 734 / 5 / 2 ignored, `api_lock` 2 / 0 / 2, `colrv1` 26 / 0, `commands` 1 / 0 / 1, `kitchen_sink` 2 / 0, `notices` 2 / 0, `shot_pixels` 2 shots passed, `skill` 1 / 0 | PASS (known): the 5 failures are exactly the 5 that `scripts/test-linux.sh:44-49` and CI allow-list (section 4.3) | [logs/D1b-desktop-headless.log](logs/D1b-desktop-headless.log) |
| D2 | desktop (mod runtime) | `.`: `bash <scratch>/desktop.sh shell` = `cargo test --locked --release --target x86_64-unknown-linux-gnu -p herdr-shell --no-fail-fast` | 22:18:01 | 22:25:43 | 462 s | lib 746 / 0 / 1 ignored; `component_registry` 4 / 0; doc-tests 4 / 0 / 2 ignored; total 754 / 0 / 3 | PASS (first recorded run of this crate's tests; CI does not run them) | [logs/D2-herdr-shell-crate.log](logs/D2-herdr-shell-crate.log) |
| B1 | desktop (mods) | `.`: `.tools/bun/bin/bun test` with the 16 files `scripts/{agents,api-lock,changes,default-layout-storage,docs,ecosystem,files,machine-add,mod-storage,notes-media,palette,picker,settings,spaces,tabs,worktree}.test.ts` | 22:04:09 | 22:04:13 | 4 s | 245 / 1 / 0; the 1 is `api-lock.test.ts`, which could not load (section 4.4) | FAIL (environmental: a missing dev dependency) | [logs/B1-bun-script-tests.log](logs/B1-bun-script-tests.log) |
| PY1 | desktop packaging | `.`: `python3 -m unittest discover -s scripts -p test_distribution.py -v` | 22:04:13 | 22:04:23 | 10 s | 14 / 0 / 0 | PASS | [logs/PY1-test-distribution.log](logs/PY1-test-distribution.log) |
| PY2 | desktop | `.`: `python3 -m unittest discover -s scripts -p test_bench.py -v` | 22:04:23 | 22:04:23 | 0 s | 1 / 0 / 1 skipped ("native Windows process accounting") | PASS | [logs/PY2-test-bench.log](logs/PY2-test-bench.log) |
| N1 | terminal (replay) | `.`: `node --test scripts/m08/cutproxy.test.mjs` | 22:04:23 | 22:04:25 | 2 s | 8 / 0 / 0 | PASS | [logs/N1-cutproxy-test.log](logs/N1-cutproxy-test.log) |
| AN1 | Android | `android`: `ANDROID_HOME=<android-sdk> GRADLE_USER_HOME=~/.gradle ./gradlew --no-daemon --offline testDebugUnitTest` | 22:04:26 | 22:05:09 | 43 s | Gradle answered `testDebugUnitTest FROM-CACHE`: the tests did not execute | not counted (no execution; see AN1b) | [logs/AN1-android-unit.log](logs/AN1-android-unit.log) |
| AN1b | Android | `android`: same with `testDebugUnitTest --rerun` | 22:25:43 | 22:26:14 | 31 s | 35 / 0 / 0 (9 JUnit files, read from `app/build/test-results/testDebugUnitTest/*.xml` written by this run) | PASS | [logs/AN1b-android-unit-rerun.log](logs/AN1b-android-unit-rerun.log) |

### 3.2 Hub end-to-end suites (the twelve not in CI, the one in CI, and related)

| ID | Area | Workdir and command | Start | End | Duration | Pass / fail / other | Status | Log |
|---|---|---|---|---|---|---|---|---|
| SB0 | sandbox guards | `.`: `M08_SANDBOX_ROOT=<repo>/.tools/m08/fst M08_SCOPE=0 bash scripts/m08-sandbox.sh self-test st` | 21:51:06 | 21:51:08 | 2 s | 26 / 0 | PASS | [logs/SB0-sandbox-selftest.log](logs/SB0-sandbox-selftest.log) |
| E2E | runtime, auth, terminal (the CI suite) | `.`: [scripts/e2e-ci.sh](scripts/e2e-ci.sh): `REA_GW_GIT_WRITE=@hub REA_GW_BIN=gateway/target/debug/optermix-hub bash scripts/m07-gateway-run.sh start frci 18951`, then `node gateway/tests/e2e.mjs http://127.0.0.1:18951 .tools/m07/frci/data/setup-token .tools/m07/frci/ws <out>`, then `stop` | 21:51:08 | 21:52:17 | 69 s | 53 / 0 | PASS | [logs/E2E-ci-e2e-mjs.log](logs/E2E-ci-e2e-mjs.log) |
| CP | pairing | `.`: `M08_SANDBOX_ROOT=<repo>/.tools/m08/fgp M08_SCOPE=0 node connector/tests/gateway_pairing.mjs 18952 <out>` | 21:52:17 | 21:52:27 | 10 s | 18 / 0 | PASS | [logs/CP-connector-gateway-pairing.log](logs/CP-connector-gateway-pairing.log) |
| CH | pairing, terminal, revocation | `.`: `M08_SANDBOX_ROOT=<repo>/.tools/m08/fh M08_SCOPE=0 node scripts/ci/connector-harness.mjs --sandbox --run ci --port 18953 --require-take --hub-bin gateway/target/debug/optermix-hub --connector-bin connector/target/debug/optermix-connector --key-store file --environment "local homelab sandbox (M11 final regression)" --out <out> --logs <dir>` | 21:52:27 | 21:52:49 | 22 s | 35 PASS, 1 INFO, 1 SKIP (the `job` phase: Windows only) | PASS | [logs/CH-connector-harness.log](logs/CH-connector-harness.log) |
| S1 | pairing, auth | `.`: `M08_SANDBOX_ROOT=<repo>/.tools/m08/fp M08_SCOPE=0 node gateway/tests/m08-pairing.mjs 18954 18955 <out>` | 21:52:50 | 21:53:21 | 31 s | 72 / 0 | PASS | [logs/SEC-m08-pairing.log](logs/SEC-m08-pairing.log) |
| S2 | sync, registry, leases, session | `.`: `M08_SANDBOX_ROOT=<repo>/.tools/m08/fy M08_SCOPE=0 node gateway/tests/m08-sync.mjs 18956 <out>` | 21:53:21 | 21:54:25 | 64 s | 47 / 0 | PASS | [logs/SEC-m08-sync.log](logs/SEC-m08-sync.log) |
| S3 | connector protocol, revocation | `.`: `M08_SANDBOX_ROOT=<repo>/.tools/m08/fc M08_SCOPE=0 S7_LOG_DIR=<dir> node gateway/tests/m08-connector.mjs 18957 <out>` | 21:54:25 | 21:55:47 | 82 s | 54 / 0 | PASS | [logs/SEC-m08-connector.log](logs/SEC-m08-connector.log) |
| S4 | phones and tablets | `.`: `M08_SANDBOX_ROOT=<repo>/.tools/m08/fm M08_SCOPE=0 REA_GW_BIN=gateway/target/debug/optermix-hub node gateway/tests/m10-mobile.mjs 18958 <out>` | 21:55:47 | 21:56:43 | 56 s | 28 / 0 | PASS | [logs/SEC-m10-mobile.log](logs/SEC-m10-mobile.log) |
| S5 | database migration | `.`: `node gateway/tests/m08-migrate.mjs 18959 .tools/m08/s4/bin/herdr-rea-gateway-0.7.0 gateway/target/debug/optermix-hub /tmp/m11fr/m8w <out>` | 21:56:43 | 21:56:53 | 10 s | 14 / 0 | PASS | [logs/SEC-m08-migrate.log](logs/SEC-m08-migrate.log) |
| S6 | database migration | `.`: `node gateway/tests/m10-migrate.mjs 18960 .tools/m09/s8/new/optermix-hub gateway/target/debug/optermix-hub /tmp/m11fr/m10w <out>` (old Hub: the 0.9.0-dev build kept from M09 S8, the one the recorded M10 run used) | 21:56:53 | 21:56:56 | 3 s | 8 / 0 | PASS | [logs/SEC-m10-migrate.log](logs/SEC-m10-migrate.log) |
| S7 | files and Git | `.`: `M08_SANDBOX_ROOT=<repo>/.tools/m08/ff M08_SCOPE=0 node gateway/tests/m08-files.mjs 18961 <out>` (without the optional Hub-SSH leg) | 21:56:56 | 21:57:25 | 29 s | 40 / 0 | PASS | [logs/SEC-m08-files.log](logs/SEC-m08-files.log) |
| S8 | security pass (threat rows) | `.`: `M08_SANDBOX_ROOT=<repo>/.tools/m08/fx M08_SCOPE=0 SEC_LOG_DIR=<dir> node gateway/tests/m08-security.mjs 18962 <out>` | 21:57:25 | 21:59:54 | 149 s | 35 PASS, 1 OBSERVED (TM-30, accepted risk AR-2), 1 INFO, 0 FAIL | PASS | [logs/SEC-m08-security.log](logs/SEC-m08-security.log) |
| S9 | session lifecycle | `.`: [scripts/lifetime.sh](scripts/lifetime.sh): `bash scripts/m07-gateway-run.sh start frlt 18971`, `node gateway/tests/lifetime-e2e.mjs http://127.0.0.1:18971 .tools/m07/frlt/data/setup-token <repo>/.tools/m07/frlt rea-m07-frlt <repo>/.tools/vendor-core-linux/0.1.22/herdr-core <out>`, `stop` | 22:09:29 | 22:09:39 | 10 s | 10 / 0 | PASS | [logs/SEC-lifetime-e2e.log](logs/SEC-lifetime-e2e.log) |
| S10 | machine registry | `.`: `M08_SANDBOX_ROOT=<repo>/.tools/m08/fma HUB_PORT=18974 M08_SCOPE=0 bash scripts/m08/s13-machines-e2e.sh suite <out>` (one sshd fixture container `rea-m06-s13` on 127.0.0.1:22313 from the existing local image `rea-m06-sshd:1`; removed by the script's `down`) | 22:09:40 | 22:12:03 | 143 s | 40 / 0 | PASS | [logs/SEC-m08-machines.log](logs/SEC-m08-machines.log) |
| S11 | SSH machines (M07) | `gateway/tests/ssh-e2e.mjs` | | | | | SKIPPED (section 6) | |
| S12 | real coding agents (M07) | `gateway/tests/agents-e2e.mjs` | | | | | SKIPPED (section 6) | |
| BR1 | branding | `.`: `M08_SANDBOX_ROOT=<repo>/.tools/m09/fsi ... node scripts/m09-sandbox-isolation.mjs ...` | 22:09:39 | 22:09:39 | 0 s | refused: "M08_SANDBOX_ROOT must be <repo>/.tools/m09/s7i" | not run (wrong root; see BR1b) | [logs/BR1-m09-sandbox-isolation.log](logs/BR1-m09-sandbox-isolation.log) |
| BR1b | branding | `.`: `M08_SANDBOX_ROOT=<repo>/.tools/m09/s7i M08_SCOPE=0 node scripts/m09-sandbox-isolation.mjs 18972 connector/target/debug/optermix-connector gateway/target/debug/optermix-hub <out>` (private session bus and throwaway gnome-keyring inside the sandbox device) | 22:26:24 | 22:26:37 | 13 s | 6 / 0 | PASS | [logs/BR1b-m09-sandbox-isolation.log](logs/BR1b-m09-sandbox-isolation.log) |
| BR2 | branding | `.`: `M08_SANDBOX_ROOT=<repo>/.tools/m09/fhm ... node scripts/m09-s2-home-move.mjs ...` | 22:09:39 | 22:09:40 | 1 s | refused: "M08_SANDBOX_ROOT must be <repo>/.tools/m09/s2" | not run (wrong root; see BR2b) | [logs/BR2-m09-home-move.log](logs/BR2-m09-home-move.log) |
| BR2b | branding | `.`: `M08_SANDBOX_ROOT=<repo>/.tools/m09/s2 M08_SCOPE=0 node scripts/m09-s2-home-move.mjs 18973 .tools/m09/s2/ref/conn080 connector/target/debug/optermix-connector gateway/target/debug/optermix-hub <out>` (old connector: the 0.8.0-home-rule build kept from M09 S2) | 22:26:37 | 22:26:45 | 8 s | 10 / 0 | PASS | [logs/BR2b-m09-home-move.log](logs/BR2b-m09-home-move.log) |

### 3.3 Web

| ID | Area | Workdir and command | Start | End | Duration | Pass / fail / skip | Status | Log |
|---|---|---|---|---|---|---|---|---|
| W1 | web | `web`: `npx ng test --watch=false` (Vitest with jsdom; the existing `node_modules`) | 22:00:02 | 22:01:34 | 92 s | 141 / 0 / 0 in 20 files | PASS | [logs/W1-web-unit.log](logs/W1-web-unit.log) |
| W2 | web | `web`: `npx ng build` | 22:01:34 | 22:01:45 | 11 s | build ok | PASS | [logs/W2-web-build.log](logs/W2-web-build.log) |
| W3 | web, pairing, sync, terminal, branding | `.`: [scripts/web-e2e.sh](scripts/web-e2e.sh) `chrome`: CI's "Browsers" step: `REA_GW_GIT_WRITE=@hub REA_GW_BIN=gateway/target/debug/optermix-hub REA_GW_WEB=web/dist/web/browser REA_HUB_CONNECTORS=1 REA_HUB_MOBILE=1 bash scripts/m07-gateway-run.sh start frweb 18970`, then in `web`: `npx playwright test -c e2e --project=chrome --output=<dir>` (headless Google Chrome) | 22:01:45 | 22:04:09 | 144 s | 20 / 0 / 10 | PASS | [logs/W3-web-e2e-chrome.log](logs/W3-web-e2e-chrome.log) |
| W4 | web | same, `--project=firefox` (Playwright Firefox from `.tools/pw-browsers`) | 22:12:37 | 22:15:10 | 153 s | 19 / 0 / 11 | PASS | [logs/W4-web-e2e-firefox.log](logs/W4-web-e2e-firefox.log) |
| W5 | web | same, `--project=webkit` (Playwright WebKit) | 22:15:10 | 22:18:01 | 171 s | 19 / 0 / 11 | PASS | [logs/W5-web-e2e-webkit.log](logs/W5-web-e2e-webkit.log) |

The browser skips are the specs' own: eight need a sandbox connector or the sshd fixture
(`REA_PAIR_CMD`, `REA_PREFS_CMD`, `REA_FILES_CMD`, `REA_ANSWER_CMD`, `REA_SSH_TARGET`), one
(`m08-security` TM-15) needs the M08 sandbox runner `web/e2e/run-m08.sh`, one (`s19-pane-timing`)
is a measurement, and in Firefox and WebKit the TM-16 clipboard check needs Chromium. CI's
configuration skips the same ones (CI sets none of those variables, `.github/workflows/ci.yml:336-347`).


## 4. Failures, in full

Every failure below is reported, not fixed (Milestone 11 changes no product or test code).
"Same code as main" holds for all of them (section 1). CI facts are read-only `gh` reads:
run 48483364258 (push to `main` at `4183ca9c`, the 0.12.0 tag commit, same product code) was green
in every job it ran, including `desktop-linux`, `web-gateway` and the connector job
"Linux (GitHub-hosted runner, ubuntu-24.04)"; run 48496502587 (push of `01311af7`) ran only
`name-check`, `secrets-and-files` and `dependencies` (a docs-only change), all green.

### 4.1 M1: `optermix-migrate`, one test, socket path too long (environmental)

```
---- tests::unix_a_live_socket_defers_and_a_stale_one_does_not stdout ----
thread 'tests::unix_a_live_socket_defers_and_a_stale_one_does_not' panicked at src/tests.rs:472:80:
called `Result::unwrap()` on an `Err` value: Error { kind: InvalidInput, message: "path must be shorter than SUN_LEN" }
test result: FAILED. 35 passed; 1 failed; 0 ignored
```

- Cause: this run's throwaway `TMPDIR` was inside the scratch folder, whose path is longer than
  the 108 bytes a Unix socket path may have. The test binds a socket in `TMPDIR`.
- Environmental: yes. With `TMPDIR` under `/tmp/m11fr/` the same test passed (M1b, 36 / 0).
- On `main`: same code; the CI connector job, which runs this crate's tests
  (`.github/workflows/ci.yml:450-452`), was green on `4183ca9c`.

### 4.2 C1: one connector integration test failed once, passed three times alone

```
---- files_and_git_off_are_capability_disabled_and_a_commit_is_never_replayed stdout ----
thread 'files_and_git_off_are_capability_disabled_and_a_commit_is_never_replayed' panicked at tests/files.rs:1781:5:
assertion `left == right` failed: files and git never touch the core
  left: 5
 right: 4
test result: FAILED. 31 passed; 1 failed; 0 ignored   (tests/files.rs, 280 s)
```

- What the check does: it counts the fake core's calls before three refused requests and expects
  the same count after (`connector/tests/files.rs:1772-1781`). One extra core call arrived in
  between.
- Likely cause (an inference from the code, not proven): the test takes its starting count right
  after going online without waiting for `Env::arbiter_settled`, which the helper's own comment
  asks for (`connector/tests/common/mod.rs:139-140`: "A test that takes `n` right after going
  online waits for `Env::arbiter_settled` first"). A late background call from the connector then
  lands inside the measured window. The host's 1-minute load was about 5 to 6 at the time.
- Reruns: the same test alone, three times in a row (C1b): 3 / 0.
- Environmental: timing-dependent, not a missing tool or setting. Classified as an intermittent
  (flaky) test, not a product failure. A product fault would need the extra call to be a files or
  git request reaching the core, which the three reruns and the CI run do not show. NOT CONFIRMED
  which call it was (the test does not print the method names).
- On `main`: same code; the CI connector job on `4183ca9c` was green, so the test passed there.
- Suggested follow-up (M12, test code only): wait for `arbiter_settled` before taking `before`,
  and print `methods_since(before)` on failure.

### 4.3 D1b: the five allow-listed desktop layout tests (known)

```
test terminal::tests::each_terminal_keeps_its_find_bar_inside_its_own_pane ... FAILED
test terminal::tests::find_bar_chevrons_step_older_up_and_newer_down ... FAILED
test terminal::tests::shipped_find_binding_opens_search_but_ctrl_f_reaches_the_program ... FAILED
test window::tests::fitted_popups_use_their_rendered_size_at_the_window_edge ... FAILED
test window::tests::popup_at_right_edge_snaps_inside ... FAILED
test result: FAILED. 734 passed; 5 failed; 2 ignored
```

- These five names are exactly the allow-list in `scripts/test-linux.sh:44-49` (and the Windows
  job's, `.github/workflows/ci.yml:252-267`). The script's rule (exit 0 when the only failures are
  these five) gives PASS; that is the status reported. No other test failed. Both platforms show the same five
  (`docs/CROSS-PLATFORM-COMPATIBILITY.md:33`); the M11 audit records that they also fail on
  unmodified upstream (`design/audit/CODEBASE-AUDIT.md` section 9, row 1).
- `third_party_notices_are_current_and_complete`, which failed in an older local log the audit
  mentions (`design/audit/CODEBASE-AUDIT.md`, row "Desktop unit tests"), passed here
  (`tests/notices.rs`: 2 / 0).
- Side effect, as the script's own comment warns (`scripts/test-linux.sh:33-36`): `cargo test
  --release` re-linked `target/linux/x86_64-unknown-linux-gnu/release/herdr-app` with the
  test-support features. Run `scripts/build-linux.sh` again before packaging from `target/linux`.

### 4.4 B1: `scripts/api-lock.test.ts` could not load (environmental)

```
scripts/api-lock.test.ts:
# Unhandled error between tests
error: Cannot find package 'typescript' from '<repo>/scripts/api-lock.ts'
 245 pass
 1 fail
Ran 246 tests across 16 files.
```

- Cause: `scripts/api-lock.ts` imports `typescript`, a dev dependency of the root
  `package.json` (`"typescript": "5.9.3"`, locked in `bun.lock`). This checkout has no root
  `node_modules`, so the file's tests never started. The other 15 files ran: 245 pass, 0 fail.
- Environmental: yes (a missing install). Not fixed: installing the root dev dependencies
  (`bun install`) was outside this task's allowance (no installs). The same `api_lock` checks have
  a Rust side that passed in D1b (`tests/api_lock.rs`, 2 / 0 / 2 ignored).
- On `main`: same code; no workflow runs the Bun tests, so CI has no result for it
  (`design/audit/CODEBASE-AUDIT.md` section 8.2).

### 4.5 Runs that did not execute their tests (not failures of the product)

| ID | What happened | What replaced it |
|---|---|---|
| D1 | this run's wrapper put the throwaway `HOME` before sourcing `.tools/env.sh`, whose `PATH` entry is written with `$HOME`, so `zig` was not found and `scripts/rea-env.sh` stopped with `BLOCKED: Zig 0.16.0 required` | D1b, with the tool folder on `PATH` explicitly |
| AN1 | Gradle restored `testDebugUnitTest` from its build cache (`org.gradle.caching=true` in `android/gradle.properties`), so no test ran; its "BUILD SUCCESSFUL" is not counted as a pass | AN1b with `--rerun`: the task ran (`> Task :app:testDebugUnitTest`), 35 / 0 |
| BR1, BR2 | the two M09 scripts accept only their own sandbox roots (`scripts/m09-sandbox-isolation.mjs:31`, `scripts/m09-s2-home-move.mjs:38`) and refused the new ones | BR1b, BR2b with the required roots; each script creates and destroys only its run folder `a` there, so earlier evidence in `.tools/m09/s2` was not touched |


## 5. Coverage of the section 9 areas

| Area (prompt section 9) | Runs that cover it (this session) | Result |
|---|---|---|
| Existing runtime behavior | D1b (desktop app, 770 Rust tests incl. the integration tests), D2 (mod runtime, 754), P3 (protocol client against a real core), E2E (Hub against a real core, 53 checks), S9 (gateway and core restarts) | PASS (D1b with the 5 known) |
| Branding compatibility proofs | NC1/NC2 (old product name only where reviewed), M1b (one-time home move `herdr-rea` to `optermix`, pinned key-store tag, failure paths: 36), C1 `tests/autostart_legacy.rs` (the 0.8.0 unit and desktop file replaced after the move: 4 / 0), BR2b (a real 0.8.0-layout home moved by the new connector, same device, key-store items unchanged: 10 / 0), BR1b (explicit `--home` sandboxes never migrate; a 0.8.0 default home beside them byte-identical: 6 / 0), W3-W5 `m09-brand.spec.ts` (OpTermix text; "cookie and storage keys kept"), S5/S6 (databases of 0.7.0 and 0.9.0-dev Hubs migrated and rolled back). Old environment variable names: the `REA_*`, `HERDR_*` and `HC_SESSION` names are unchanged by design (`docs/MILESTONE-09-PLAN.md` M7), and every Hub suite above starts the Hub with `REA_GW_*` and the desktop with `HERDR_APP_HOME`, so they were exercised; no `OPTERMIX_*` alias exists to test | PASS |
| Shared protocol compatibility (`rea-*.v1/v2`) | P1, P2, P3 (`rea-protocol`, fixtures, wire types, real core); S3 (`rea-connector.v1`, 54); S2 (`rea-sync.v1`, `rea-terminal.v1/v2` leases, 47); S4 (mobile wire, 28); AN1b (`SyncTest`, `WireTest`, `ProofTest` read the contract's fixtures); E2E (`rea-terminal.v1`) | PASS |
| Authentication | G1 (219 Hub unit tests incl. CSRF on every declared mutation), S1 (step-up, sign-in limits, trusted proxy, password change: 72), S8 (TM-12 cookie, stored hash only, revoked session; TM-13 Origin: 35), S4 (signed phone requests, G3/G4/G11), E2E (setup token, wrong password, session) | PASS |
| Device pairing | S1 (72), CP (connector CLI against a real Hub: 18), CH (pairing, approval, online, take, revocation: 35), S4 (phone pairing), W3-W5 `m10-phone.spec.ts` (pair a phone in the browser) | PASS; the browser's desktop-pairing spec `m08-pair` was skipped (needs `REA_PAIR_CMD`) |
| Machine registry | S2 (registry, watcher), S10 (`m08-machines`: import, duplicates, host-key confirmation, review, changed key: 40), S7 (files on a desktop machine) | PASS; the browser `m08-machines` specs were skipped (need the sshd fixture through `run-m08.sh`) |
| Synchronization | S2 (47), S3 (54), W3-W5 `m08-sync.spec.ts` (a second browser sees spaces and renames live), AN1b `SyncTest` | PASS; `m08-prefs` (shared preferences) browser spec skipped |
| Session lifecycle | S9 (gateway restart keeps the program and the session; core restart ends it, nothing re-run: 10), S2 (Hub restart and SIGKILL), S8 (revoked session 401), W3-W5 `workspace.spec.ts` ("sign out leaves nothing cached") | PASS |
| Existing terminal behavior | D1b (`terminal::tests`, 5 known layout failures), N1 (cut proxy: 8), W3-W5 `m08-lease`, `m08-replay` (TM-23 counted marker), `m08-security` TM-16 (OSC 52/8/0/2; Chrome), E2E (real shell, attach, observe) | PASS (D1b with the 5 known) |
| Existing desktop functionality | D1b, D2, B1 (mod scripts: 245 / 1, the 1 a file that could not load), PY1, PY2, D1b's Python and delegate-plan tests | PASS except B1 (FAIL, environmental) |
| Existing web functionality | W1 (141), W2 (build), W3-W5 (Chrome 20, Firefox 19, WebKit 19 pass; 0 fail) | PASS |
| Android (not in the list, included for completeness) | AN1b (JVM unit tests: 35) | PASS; device tests not run (section 6) |


## 6. Not run (SKIPPED or BLOCKED)

| What | Status | Reason |
|---|---|---|
| `gateway/tests/ssh-e2e.mjs` (S11) | SKIPPED | needs two sshd fixture containers at the same time (`rea-m06-a` on 2222 and `rea-m06-c` on 2224) and a gateway started with `REA_SSH_FIXTURE=1`; it adds machines through the M07 `/api/v1` routes, which skip step-up (open item 26(f), `docs/evidence/m08/open-items.md`). M08 skipped it for the same two-container reason (`docs/MILESTONE-08-TEST-REPORT.md:508`). Its last recorded result is 20/20 (recorded 2026-11-25, `docs/MILESTONE-07-TEST-REPORT.md:26`). The machine-registry area is covered by S10 |
| `gateway/tests/agents-e2e.mjs` (S12) | SKIPPED | runs real coding-agent CLIs (Claude Code, Antigravity) that are signed in to the person's accounts, in a folder the agent already trusts; not a sandbox. Last recorded 9/9 (recorded 2026-11-25, `docs/MILESTONE-07-TEST-REPORT.md:27`) |
| Browser specs needing a sandbox connector or the sshd fixture (`m08-pair`, `m08-prefs`, `m08-files`, `m08-answer`, `m08-machines` x4, `m08-security` TM-15) and the `s19-pane-timing` measurement | SKIPPED (by the specs) | the run used CI's setup, which sets none of their variables; running them needs `web/e2e/run-m08.sh` with sandbox connectors (and a test-adapters connector build for `m08-answer`), not attempted in this pass. The Hub side of the same flows ran in S1, S2, S7, S10 and CH |
| `m08-files` Hub-SSH leg | SKIPPED | optional leg (`REA_S14_SSH_*`); not set |
| `connector/tests/keystore.rs` (2 ignored tests) | SKIPPED | need the sandbox keyring (`scripts/m08-sandbox.sh keyring`); the same Secret Service path ran in BR1b and BR2b |
| Desktop GUI suites (`scripts/m06-gui.sh`, `scripts/m06_terminal_test.py`, `scripts/m06-display-matrix.sh`, `scripts/ecosystem-gui.mjs`, `scripts/m08/s19-pane-run.sh`) | SKIPPED | they drive the real desktop window (a display or a private Xvfb inside a sandbox device). The task allows only headless runs; a private-Xvfb run was not attempted in this pass |
| Android device tests (`connectedDebugAndroidTest`) and `android/native/selftest.sh` | SKIPPED | need the owner's phone or tablet over adb; no emulator on this host (no VMs) |
| Windows tests (`connector/tests/windows.rs`, desktop `--bins` on Windows, the Windows harness `job` phase) | SKIPPED | Linux host; CI runs them on `windows-2022` |
| Upgrade drills (`scripts/m09/upgrade.sh`, `scripts/m10-upgrade-drill.sh`) and the self-host image smoke test | SKIPPED | they install packages (`apt` needs root) or build and run Hub images; outside "non-destructive tests" on a host shared with the live Hub |
| Dependency audits (`cargo audit`, `npm audit`) | SKIPPED | not a regression test; CI's `dependencies` job ran them green on `01311af7` (run 48496502587) |


## 7. Side effects and clean-up

- Removed after the runs: the throwaway homes `/tmp/m11fr/` (all), the sandbox roots this run made
  (`.tools/m08/{fst,fgp,fh,fp,fy,fc,fm,ff,fx,fma,fhc}`), the M07 sandboxes `frci`, `frweb`, `frlt`
  (removed by the wrappers), and `<scratch>/target-migrate`. The sshd fixture container and its
  key volume were removed by `s13-machines-e2e.sh down`; `.tools/ssh-test/config` was restored by
  the same step. `.tools/m09/s7i` (empty before the run) was removed by mistake during clean-up and
  re-created empty at once.
- Stopped after the runs (all started by this run, identified by their throwaway
  `XDG_RUNTIME_DIR`): one vendored core (`HC_SESSION=rea-m06-tests`) left running by the desktop
  tests (CI runners leave it too; an older one from 2026-12-09 belongs to an earlier run and was not
  touched), and four programs the browser and e2e specs started inside sandbox terminals
  (one `bash`, three `sleep 100000`) that stayed alive after `scripts/m07-gateway-run.sh stop`
  stopped their core. Observation: that `stop` leaves programs of the sandbox terminals running.
- Rebuilt in place (ignored build output, no tracked file changed): `gateway/target/debug`,
  `connector/target/debug`, `protocol/rea-protocol/target`, `target/linux` (see 4.3), `web/dist`,
  `android/app/build/test-results`. `.tools/test-core-bin/{hc,herdr-core}` were re-pointed to the
  same vendored core they already named. `.tools/m08/heavy.log` has this run's start and end lines.
- Not touched: the live Hub container and `/DATA/AppData`; `~/.ssh`, `~/.gitconfig`, the login
  keyring (the two M09 proofs used a throwaway gnome-keyring on a private session bus inside their
  sandbox device); `~/.bash_history` (modified time still 2026-12-04); `~/.config/herdr-rea` and
  `~/.config/optermix` do not exist on this host. No `npm install`, `npm ci`, `bun install`, global
  install or `sudo`. `git status` shows no change outside this evidence folder from this run.


## 8. NOT CONFIRMED

- Which extra core call made C1 fail (4.2): the test does not log the method; the race explanation
  is an inference from the code.
- `api-lock.test.ts` (4.4): no result; it needs the root dev dependencies installed.
- The release-build Hub: CI runs `e2e.mjs` and the browsers against `gateway/target/release`; this
  run used the debug build. Same source; a release-only difference was not tested.
- The twelve-suite claim "same result on a GitHub-hosted runner": not run there (see
  [SECURITY-SUITES-CI-PLAN.md](SECURITY-SUITES-CI-PLAN.md)).
- The self-checks inside BR1b and BR2b ("the person's core, keyrings, home folder and shell history
  unchanged") compared the throwaway `HOME` of this run, not the real home folder. The real
  `~/.bash_history` modified time was checked separately (unchanged).
- Windows, Android device, GUI and upgrade-drill results: not run (section 6); their last recorded
  results stand as recorded, not as new.

