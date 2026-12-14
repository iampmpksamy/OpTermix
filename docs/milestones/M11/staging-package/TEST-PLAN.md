# Staging test plan: herdr-core 0.1.23 against the 0.1.22 baseline

Written 2026-12-11. **Nothing here has been executed.** Every test is BLOCKED until a dedicated
staging machine exists (README.md). Source of the expectations: the stage F static checks and the
final validation in
[../evidence/stageF-core/CORE-0.1.23-VERIFICATION.md](../evidence/stageF-core/CORE-0.1.23-VERIFICATION.md)
(called "VERIFICATION" below). Upstream paths `core@v0.1.23:<path>:<line>` are under
`crates/herdr-core/src/` of tag `v0.1.23` (commit `d2148434…`) unless they name another folder.

## Rules for every test

- Preconditions common to all: README.md requirements met; `scripts/00-preflight.sh` PASS;
  `scripts/10-verify-integrity.sh` PASS in this session; snapshot taken and its id in
  `STAGING_SNAPSHOT_ID`; networking off (except the preparation phase and R1's fetch step).
- Evidence common to all: the evidence file the script prints (`$STAGING_WORKDIR/evidence/…`),
  with UTC time, host, snapshot id, core binary SHA-256, commands, exit codes and output. For a
  manual step, a shell transcript (`script -q -c bash <file>`, `HISTFILE=` set) with the same
  facts.
- Result words: PASS only when the test ran and its expected result was seen; FAIL when it ran and
  did not; BLOCKED when it could not run; NOT CONFIRMED for anything only reasoned about.
- Cleanup common to all: `hc server stop` for every `staging-*` session the test started; copy
  `$STAGING_WORKDIR/evidence/` off the machine; restore the snapshot (or destroy the machine).
  Never delete anything outside `STAGING_WORKDIR`.

## Summary

| Id | What | Gate for adopting 0.1.23 | Script | Platform |
|---|---|---|---|---|
| G0 | The guard refuses outside staging | yes (package sanity) | any script | Linux |
| I1 | Integrity of archives and binaries | yes | `10-verify-integrity.sh` | Linux |
| AU | Authenticode, offline | yes | `20-verify-authenticode.sh` | Linux |
| W1 | Authenticode, Windows-native | yes | manual | Windows |
| T1 | PATH order and `hc` resolution (R7) | **yes** | `30-t1-path-order.sh` + manual | Linux, Hub image, Windows |
| T2 | Process lifecycle | yes | manual + `snapshot-state.sh` | Linux |
| T3 | Session continuity across the upgrade | yes | manual + `snapshot-state.sh` | Linux, Hub image |
| T4 | Resume off by default (R6) | **yes** | `40-t4-resume.sh` + manual | Linux, Hub image, connector |
| T5 | Protocol compatibility with OpTermix 0.12.0 | yes | manual (existing suites) | Linux, Windows |
| T6 / RB | Rollback to 0.1.22 | yes | `70-rollback.sh` + ROLLBACK-TESTS.md | Linux, Hub image, Windows |
| R6 | Acceptance of the R6 adapter | **yes** | T4 cases D-F + Hub/connector rows | Linux, Hub image |
| R7 | Acceptance of the R7 adapter | **yes** | T1 cases + Hub/desktop rows | Linux, Hub image, Windows |
| R1 | Reproducible build | provenance (owner decides) | manual build + `60-repro-compare.sh` | Linux x86-64, Linux aarch64, Windows |

---

## G0. Guard self-test

- **Preconditions:** the package copied to the staging machine.
- **Commands:** `env -u STAGING_CONFIRMED scripts/00-preflight.sh; echo "exit $?"`, then
  `STAGING_CONFIRMED=1 STAGING_HOSTNAME=not-this-host scripts/00-preflight.sh; echo "exit $?"`,
  then `STAGING_CONFIRMED=1 STAGING_HOSTNAME="$(uname -n)" STAGING_DENY_HOSTNAMES="$(uname -n)" scripts/00-preflight.sh; echo "exit $?"`.
- **Expected:** each prints `REFUSED: …` and exits 3; no file is written.
- **Evidence:** the transcript. **Cleanup:** none.

## I1. Integrity

- **Preconditions:** FIXTURES.md section 1 in place.
- **Fixtures:** `STAGING_ARTIFACTS`.
- **Commands:** `scripts/10-verify-integrity.sh`
- **Expected:** every line `PASS`; `find … -perm /111` prints nothing; the script ends
  `PASS: integrity`. Any `FAIL` is a stop for every later test.
- **Evidence:** the `integrity-*.log`. **Cleanup:** none (the extracted copies stay in the work
  folder for later tests).

## AU. Authenticode, offline (Linux)

Already executed once on the development host on 2026-12-10 (VERIFICATION, "Final validation",
section F1) without running any file; repeat here so the result does not depend on that host.

- **Preconditions:** I1 PASS.
- **Fixtures:** FIXTURES.md section 2 (three roots, current CRLs).
- **Commands:** `scripts/20-verify-authenticode.sh`
- **Expected:** for 0.1.23 `herdr-core.exe`, 0.1.22 `herdr-core.exe`, `conpty.dll` and
  `OpenConsole.exe`: PE digest match, messageDigest match, signer and TSA RSA signatures `Verified
  OK`, chain `OK` at the timestamp time to the fixture root, Code Signing EKU present, signer
  serial on no fixture CRL; `RESULT: PASS`. Signed digests and signing times as INTEGRITY.md
  section 3.
- **Evidence:** the `authenticode-*.log` and `$STAGING_WORKDIR/authenticode/`.
- **Cleanup:** none.

## W1. Authenticode, Windows-native

- **Preconditions:** Windows 11 x86-64 staging machine; the two Windows zips checked with
  `Get-FileHash -Algorithm SHA256` against INTEGRITY.md; extracted with `Expand-Archive` into
  `C:\stg\0.1.23` and `C:\stg\0.1.22`. Nothing is started.
- **Commands (PowerShell, not elevated):**
  ```powershell
  foreach ($f in 'C:\stg\0.1.23\herdr-core.exe','C:\stg\0.1.22\herdr-core.exe',
                 'C:\stg\0.1.23\conpty\conpty.dll','C:\stg\0.1.23\conpty\x64\OpenConsole.exe') {
    Get-AuthenticodeSignature $f | Format-List Path, Status, StatusMessage, SignatureType,
      SignerCertificate, TimeStamperCertificate
  }
  signtool verify /pa /all /v /tw C:\stg\0.1.23\herdr-core.exe     # Windows SDK, if present
  ```
- **Expected:** `Status : Valid` for all four; signer `CN=herdr, O=herdr, L=Wilmington,
  ST=Delaware, C=US` for both `herdr-core.exe`; a `TimeStamperCertificate` present (the signer
  certificates expired 2026-12-03 and 2026-11-24, so validity rests on the timestamp);
  `signtool` reports the timestamp and no warning from `/tw`.
- **Evidence:** the PowerShell transcript (`Start-Transcript`).
- **Cleanup:** `Remove-Item -Recurse C:\stg`; restore the Windows snapshot.

## T1. PATH order and `hc` resolution (R7)

Why: an implicitly started 0.1.23 core puts the login shell's `PATH` first and appends the
caller's folders (`core@v0.1.23:platform/unix_login.rs:43-159`, final order at `:139-157`); on
Windows it drops the caller's `PATH` (`platform/mod.rs:128-169`). An explicit start keeps the
caller's environment on Linux unless an SSH login variable is present
(`unix_login.rs:46-48`), and on Windows always (`platform/mod.rs:128-129`: the rebuild runs only when implicit).

- **Preconditions:** I1 PASS. A Linux test user with `/bin/bash`.
- **Fixtures:** created by the script (decoy `hc`, fake home, fake `.profile`), FIXTURES.md 6.
- **Commands:**
  1. `CORE_VERSION=0.1.22 scripts/30-t1-path-order.sh` (baseline)
  2. `CORE_VERSION=0.1.23 scripts/30-t1-path-order.sh`
  3. `T1_SSH_VARS=1 CORE_VERSION=0.1.23 scripts/30-t1-path-order.sh` (explicit start with an SSH
     login variable present)
  4. Hub image (manual): `docker run -d --name stg-hub-023 --network none optermix-hub:stg-0.1.23`
     (FIXTURES.md 4), open a shell terminal through its API or web page, run
     `printf '%s\n' "$PATH"; command -v hc; hc --version`; then
     `docker exec stg-hub-023 sh -c 'tr "\0" "\n" < /proc/$(pgrep -f "herdr-core serve" | head -1)/environ | grep ^PATH='`.
     Repeat with `optermix-hub:stg-0.1.22`.
  5. Windows (manual): with 0.1.23 in a folder not on the registry `PATH`, from a PowerShell
     whose `$env:PATH` starts with that folder, run `hc run --bg --keep "where.exe hc; $env:PATH"`
     then `hc read <t>`; then `hc server stop`, and repeat after `hc server start` (explicit).
- **Expected (0.1.23, from source):**

  | Case | `PATH` in the terminal | `command -v hc` |
  |---|---|---|
  | Linux implicit (`hc run` with no core running) | login `PATH` first (fake `~/.local/bin` first), the bundled folder last | the decoy (`DECOY-HC`) |
  | Linux explicit (`hc server start` first) | exactly the caller's `PATH` | the bundled `hc` |
  | Linux adapter (explicit start, constructed environment) and after a kept recovery | exactly the constructed `PATH` | the bundled `hc` |
  | Linux explicit with `SSH_CONNECTION` set | login-shell capture applies; order NOT CONFIRMED | record |
  | Hub image | NOT CONFIRMED from source (login shell of user `rea`); record | must be `/opt/optermix/core/hc` for R7 PASS |
  | Windows implicit | registry `PATH` only; bundled folder absent | `where hc` finds no bundled `hc` |
  | Windows explicit | the caller's `PATH` | the bundled `hc` |
  | 0.1.22, every case | the caller's `PATH` | the bundled `hc` |

- **Evidence:** the `t1-*.log` files; the Hub and Windows transcripts.
- **Cleanup:** the script stops its cores; `docker rm -f stg-hub-023 stg-hub-022` (containers the
  test created, by name only).

## T2. Process lifecycle

- **Preconditions:** I1 PASS.
- **Fixtures:** none beyond the core.
- **Commands (manual, in one shell; `BUNDLE` = a folder with the 0.1.23 `hc`, as in
  `30-t1-path-order.sh`; `core_env t2-0.1.23` from `scripts/guard.sh` sets the session):**
  1. `hc server start`; five kept terminals: `hc run --bg --keep vim`, `hc run --bg --keep top`,
     three `hc run --bg --keep "sleep 100000"`.
  2. `scripts/snapshot-state.sh after-start t2-0.1.23`
  3. `hc kill <vim terminal>`; snapshot `after-kill`.
  4. `hc server stop`; snapshot `after-stop`; `hc server start`; snapshot `after-restart`.
  5. `kill -9 <the core's pid>` (from `hc server status --json` or `pgrep -f "$BUNDLE/herdr-core serve"`,
     never any other process); snapshot `after-sigkill`; `hc server start`; snapshot.
  6. Reboot the staging machine; log in; `hc server start`; snapshot `after-reboot`.
- **Expected:** no process in state `T` or `Z` after any step; the killed `vim` stays gone
  (upstream #387); after `kill -9` `core.log` names the lost holder and the number of terminals
  (`core@v0.1.23:runtime/holder_log.rs`); after `hc server stop` no core process remains; kept
  terminals come back as shells after restart and reboot.
- **Evidence:** the six snapshots. **Cleanup:** `hc server stop`.

## T3. Session continuity across the upgrade

- **Preconditions:** I1 PASS; T2 done.
- **Commands:** `scripts/70-rollback.sh` covers the binary swap 0.1.22 → 0.1.23 → 0.1.22 with
  three kept terminals and `restore_screen = true`. In addition (manual), with 0.1.23 running:
  attach two viewers to one terminal (`hc attach <t>` in two shells) and run
  `head -c 50000000 /dev/urandom | base64 | awk '{print "\033[3" NR%8 "m" $0}'` in it; afterwards
  compare the bytes each viewer received (`script` logs of both viewers, `wc -c`).
- **Expected:** terminal ids unchanged across the swap; screens and scrollback back; both viewers
  end with the same byte count (upstream #403). Hub image: same with the container restarted on
  the 0.1.23 image over the 0.1.22 volumes (ROLLBACK-TESTS.md RB-2).
- **Evidence:** `rollback-*.log`, the snapshots, the two viewer logs.
- **Cleanup:** `hc server stop`.

## T4. Resume off by default (R6)

Why: 0.1.23 brings a kept terminal's program back when it registered itself with an
authenticated OSC 7577 report (`core@v0.1.23:resume.rs`, `kept.rs:103-111`); there is no
configuration key or environment switch to turn it off (VERIFICATION 7.2). Every terminal the Hub
and connector start is kept (`gateway/src/api.rs:483`, `gateway/src/workspace_ops.rs:496`,
`connector/src/workspace.rs:96`; the connector refuses `keep` other than `true`,
`connector/src/core_link.rs:102-106`).

- **Preconditions:** I1 PASS. A Linux test user.
- **Fixtures:** `scripts/osc7577-report.sh`; the two adapter fixtures (FIXTURES.md 6).
- **Commands:**
  1. `CORE_VERSION=0.1.23 scripts/40-t4-resume.sh`
  2. `CORE_VERSION=0.1.22 scripts/40-t4-resume.sh` (baseline)
  3. Optional: `T4_NEGATIVE_CONTROLS=1 CORE_VERSION=0.1.23 scripts/40-t4-resume.sh` (case H).
  4. Hub image (manual): start the 0.1.23 image with a prototype of the adapter (a core
     `config.toml` with the `shell` line of FIXTURES.md 6 in the container user's
     `~/.config/herdr-core/`, mounted read-only), start an agent terminal through the Hub API
     whose argv is the prototype launch (`sh -c 'unset OSC7577_TOKEN; …'`) running
     `osc7577-report.sh`; `docker restart`; check the marker log and `hc ls` inside the container.
     Repeat without the adapter as the control.
  5. Connector (manual): a staging desktop with the connector paired to the staging Hub; start an
     agent terminal from the Hub page with the prototype prefix; stop and start the desktop's
     core; check the marker log.
- **Expected (0.1.23):** case A resumes (two `started` lines; the harness is void otherwise);
  B, C, D, E do not resume; F shows `AFTER-RECOVERY TOKEN=` (empty) and G
  `AFTER-RECOVERY TOKEN=present`; H prints `OSC 7577 resume disabled`. Hub and connector: with the
  adapter no program restarts by itself; without it the control restarts. 0.1.22: nothing resumes.
- **Evidence:** the `t4-*.log` files; Hub and connector transcripts; `ls -la` of the state folder
  showing any `resume-*.json`.
- **Cleanup:** the script stops its cores; `docker rm -f` the containers it named.

## T5. Protocol compatibility with OpTermix 0.12.0

- **Preconditions:** I1 PASS; OpTermix source and toolchains (FIXTURES.md 4); a copy of the
  0.1.23 binary made executable inside the work folder:
  `install -m 0700 "$STAGING_WORKDIR/bin/0.1.23-linux-x86_64/herdr-core" "$STAGING_WORKDIR/core-0.1.23/herdr-core" && ln -s herdr-core "$STAGING_WORKDIR/core-0.1.23/hc"`.
- **Commands** (as CI runs them, `.github/workflows/ci.yml:323-333,445-465`, with the core
  swapped):
  ```sh
  (cd protocol/rea-protocol && cargo test --locked --offline && cargo test --locked --offline --all-features)
  (cd connector && cargo test --locked --offline --no-fail-fast)
  (cd gateway && cargo test --locked --offline && cargo build --locked --offline --release)
  REA_CORE=$STAGING_WORKDIR/core-0.1.23/herdr-core REA_GW_GIT_WRITE=@hub \
    REA_GW_BIN=$PWD/gateway/target/release/optermix-hub bash scripts/m07-gateway-run.sh start stg 18787
  node gateway/tests/e2e.mjs http://127.0.0.1:18787 .tools/m07/stg/data/setup-token .tools/m07/stg/ws e2e-0.1.23.json
  node scripts/ci/connector-harness.mjs --self --root "$STAGING_WORKDIR/rh" --run stg --port 18917 --require-take \
    --hub-bin gateway/target/debug/optermix-hub --connector-bin connector/target/debug/optermix-connector \
    --hc "$STAGING_WORKDIR/core-0.1.23/hc" --key-store file --environment "staging Linux" \
    --out "$STAGING_WORKDIR/evidence/connector-harness-0.1.23.json" --logs "$STAGING_WORKDIR/evidence/harness-logs"
  ```
  Windows: the same harness with the 0.1.23 Windows `hc` (`ci.yml:576-580`). Then check the hello:
  version `0.1.23`, generation 1, every method of `gateway/src/core.rs:16-33` present.
- **Expected:** all suites pass unchanged; `MIN_CORE_VERSION` `0.1.22`
  (`protocol/rea-protocol/src/wire_connector.rs:576`) accepts 0.1.23; status events of a
  terminal on an SSH machine carry `status_ms` through connector and Hub
  (`wire_connector.rs:963-1027`). Run the same commands with 0.1.22 as the control.
- **Evidence:** the test logs, `e2e-0.1.23.json`, the harness JSON.
- **Cleanup:** `bash scripts/m07-gateway-run.sh stop stg` (`scripts/m07-gateway-run.sh:5`); its
  sandbox lives under `.tools/m07/stg/` of the staging checkout.

## T6 and RB. Rollback to 0.1.22

See [ROLLBACK-TESTS.md](ROLLBACK-TESTS.md) (RB-1 to RB-4). `scripts/70-rollback.sh` is RB-1.

## R6. Acceptance of the R6 adapter

The design (VERIFICATION, "Final validation" section F2): layer 1, every start command the Hub,
connector and desktop build for an agent begins with `unset OSC7577_TOKEN;` (the three `in_shell`
copies: `gateway/src/registry.rs:75-91`, `connector/src/agents.rs:196-212`,
`src/remote_shell.rs:15`); shell starts get an explicit argv with the same prefix; layer 2, the
Hub's own core gets `shell = ["/bin/sh", "-c", "unset OSC7577_TOKEN; exec \"${SHELL:-/bin/sh}\""]`
in its container-owned `config.toml`, which removes the token from recovered shells and makes a
resume launch impossible (`core@v0.1.23:platform/unix_resume.rs:104-115`: `sh` with an argument
other than `-l`/`-i` gives no resume shell, so `kept.rs:103-111` starts the plain shell); layer 3,
the Hub reports any `resume-*.json` in its core's state folder and any resumed program as an
audit event.

- **PASS when:** T4 cases D, E, F give the expected results on 0.1.23; the Hub row of T4 shows no
  restart with the adapter and a restart without it; the connector row shows no restart of the
  started agent; T1 still passes with the layer-2 shell (the wrapper must not change `PATH`).
- **Not covered (residual, recorded as accepted or not by the owner):** a recovered shell of a
  connector-started terminal on a desktop whose own `config.toml` has no wrapper gets a fresh
  token; any program running as the same user can read the token from the core's private
  `terminals.json` (`core@v0.1.23:terminals.rs:116-118`, serialized `resume` field) and so is
  not stopped by the adapter; Windows (PowerShell) is not covered by layer 2 and needs its own
  test.

## R7. Acceptance of the R7 adapter

The design (VERIFICATION, "Final validation" section F2): the Hub, connector and desktop start
their core **explicitly** (`<absolute hc> server start`) before the first `hc connect`, with a
constructed environment (allow-list; `PATH` = bundled core folder, then the system folders) from
which `SSH_CONNECTION`, `SSH_CLIENT` and `SSH_TTY` are removed (`core@v0.1.23:platform/mod.rs:395`);
OpTermix code keeps calling `hc` by absolute path (`deployment/self-host/Dockerfile:56`,
`protocol/rea-protocol/src/hc.rs:251`); the Hub passes `PATH` in the `env` of its own
`terminal.run` calls (client values override, `core@v0.1.23:api/run.rs:239-254`, and are kept
for recovery as `restart_env`, `kept.rs:92`).

- **PASS when:** T1 adapter and after-recovery rows name the bundled `hc` on Linux, in the Hub
  image and on Windows; a variable set only in the Hub's own environment (for example
  `STG_SECRET=1`) is absent inside a terminal; T5 passes with the adapter in place.

## R1. Reproducible build (provenance)

Goal: show that the published binaries were built from commit
`d21484342a1431b018f41e753b328ad049983649`. Upstream's recipe:
`core@v0.1.23:.github/workflows/release.yml:23-70` (Rust 1.95.0, Zig 0.16.0,
`cargo build --release --locked --target <target> -p herdr-core`), release profile `lto = "fat"`,
`codegen-units = 1`, `strip = true` (`core@v0.1.23:Cargo.toml:11-14`), Windows `+crt-static`
(`core@v0.1.23:.cargo/config.toml:3-4`).

- **Preconditions:** a build machine per target (x86-64 Linux; aarch64 Linux, since upstream
  builds natively on `ubuntu-22.04-arm`, `release.yml:33`; Windows Server 2022 or Windows 11 with
  MSVC 14.44); FIXTURES.md section 3 fetched while the network was on; then network off.
- **Path facts that must match** (read from the published binaries, 2026-12-10): crate paths are
  embedded as `/home/runner/.cargo/registry/src/index.crates.io-1949cf8c6b5b557f/…` (Linux) and
  `C:\Users\runneradmin\.cargo\registry\src\index.crates.io-…` (Windows); workspace paths are
  relative (`crates/herdr-core/src/…`); the standard library is `/rustc/59807616…`. So the build
  runs with `CARGO_HOME=/home/runner/.cargo` (Linux; a user `runner` or that folder created for
  the build user during preparation) and `CARGO_HOME=C:\Users\runneradmin\.cargo` (Windows), and
  the checkout at `/home/runner/work/herdr-core/herdr-core` to stay close to upstream.
- **Commands (Linux x86-64; aarch64 the same with its target):**
  ```sh
  export HISTFILE= CARGO_HOME=/home/runner/.cargo
  unset RUSTFLAGS CARGO_BUILD_RUSTFLAGS CARGO_ENCODED_RUSTFLAGS
  cd /home/runner/work/herdr-core/herdr-core
  git rev-parse HEAD                                   # d21484342a1431b018f41e753b328ad049983649
  git -C vendor/ghostty rev-parse HEAD                 # 1e5cdb865807abc990181efb8ebfa9122955cce2
  git status --porcelain                               # empty
  rustc +1.95.0 -vV                                    # record; commit-hash 59807616e1fa2540724bfbac14d7976d7e4a3860
  zig version                                          # 0.16.0
  cargo +1.95.0 build --release --locked --offline --target x86_64-unknown-linux-musl -p herdr-core
  sha256sum target/x86_64-unknown-linux-musl/release/herdr-core
  scripts/60-repro-compare.sh linux-x86_64 target/x86_64-unknown-linux-musl/release/herdr-core
  ```
  Then a second build in a fresh clone at another path, compared with the first, as the control
  for the build's own determinism.
- **Commands (Windows, PowerShell, not elevated):**
  ```powershell
  $env:CARGO_HOME = 'C:\Users\runneradmin\.cargo'
  cargo +1.95.0 build --release --locked --offline --target x86_64-pc-windows-msvc -p herdr-core
  Get-FileHash target\x86_64-pc-windows-msvc\release\herdr-core.exe
  ```
  Copy the rebuilt (unsigned) exe to the Linux staging machine and run
  `scripts/60-repro-compare.sh windows-x86_64 <file>`. The published exe is signed, so the
  comparison is the Authenticode PE digest: it covers every byte except the checksum field, the
  security directory entry and the signature. The method was checked on 2026-12-10 by stripping
  the signature from the published 0.1.23 exe: the stripped file gives exactly the signed digest
  `5913369367585d8496a62100c73889d4bd766b6d60cad9bc1780f94bca2d7c51`.
- **Expected:** Linux binaries bit-for-bit equal (`10efdba0…eedbee`, `87417ce9…203054`); the
  Windows rebuild has PE digest `59133693…7c51`.
- **If they differ:** the result is NOT CONFIRMED, not "tampered". Record `readelf -n` build IDs,
  `readelf -S` / `objdump -h` section sizes and a `diffoscope` report, the full `rustc -vV`,
  `cargo -V`, `zig version`, linker versions and environment. Known risks (NOT CONFIRMED until
  tried): no `SOURCE_DATE_EPOCH` or `--remap-path-prefix` upstream; the runner image
  (`ubuntu-latest`) is not pinned; the Zig cache content.
- **Evidence:** `repro-*.log`, the build transcripts, the two control hashes.
- **Cleanup:** remove the build folders created for the test; restore the snapshot.
