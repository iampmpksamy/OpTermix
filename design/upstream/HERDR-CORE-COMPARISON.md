# herdr-core: pinned 0.1.22 against upstream (Milestone 11)

Written 2026-12-10. Read-only. **Nothing was built, installed, run or tested for this document.**
No herdr-core binary was downloaded. Every upstream fact comes from the GitHub API or from text
files on `releases.herdr.dev`, saved in the M11 scratchpad folder `m11/upstream-raw/` (called
`raw/` below; it is a scratch folder and may be cleared). Repository paths are relative to the
repository root at commit `01311af7` (v0.12.0, branch `milestone/m11-architecture`).

**Corrected 2026-12-11** with the stage F checks of 0.1.23 (archives downloaded and hashed,
source of tag `v0.1.23` read; no binary executed):
[../../docs/milestones/M11/evidence/stageF-core/CORE-0.1.23-VERIFICATION.md](../../docs/milestones/M11/evidence/stageF-core/CORE-0.1.23-VERIFICATION.md)
("stage F core checks"), risks R6 and R7 of
[../../docs/milestones/M11/MILESTONE-11-BLOCKERS.md](../../docs/milestones/M11/MILESTONE-11-BLOCKERS.md).
Changed: section 3.1 (no resume switch), 3.2 (`PATH` order), section 2 (Windows signature),
section 5 (tests T1 to T6, W1). Paths `core@v0.1.23:<path>:<line>` are under
`crates/herdr-core/src/` of that tag.

**Updated 2026-12-11 (M11 final validation; no binary executed):** section 2 (Authenticode
validated offline, 0.1.22 exe signed by the same identity), 3.1 (R6 measure designed), 3.2 (R7:
an SSH login variable changes the explicit start on Linux), 5 (staging package), and the NOT
CONFIRMED list. Source: "Final validation" section of
[../../docs/milestones/M11/evidence/stageF-core/CORE-0.1.23-VERIFICATION.md](../../docs/milestones/M11/evidence/stageF-core/CORE-0.1.23-VERIFICATION.md).

Decision labels: ADOPT (take as is with the core update), ADAPT (take, but OpTermix code must
change), DEFER (not now), ALREADY PRESENT, NOT APPLICABLE.

## 1. What OpTermix pins today

Stage A found these (not redone here): `design/audit/DEPENDENCY-INVENTORY.md:300-304`,
`design/audit/CODEBASE-AUDIT.md` section 6.4 (lines 285-314).

| Acquisition path | Version | Checked by OpTermix | Evidence |
|---|---|---|---|
| Hub image (`core` stage) | 0.1.22 | archive and binary SHA-256 | `deployment/self-host/Dockerfile:24-29` |
| CI Linux jobs | 0.1.22 | archive and binary SHA-256 | `.github/workflows/ci.yml:319-325` (and the other steps listed in `DEPENDENCY-INVENTORY.md:300`) |
| CI Windows jobs | 0.1.22 | zip SHA-256; `herdr-core.exe` SHA-256 in `connector-windows` | `.github/workflows/ci.yml:407,527-536` |
| Windows release (MSI, ZIP) | 0.1.22 | zip SHA-256 only | `.github/workflows/release-windows.yml:44-50`, `packaging/windows/build-msi.ps1:19-20,40-41` |
| Linux deb and tar.gz | 0.1.22 | binary SHA-256 and `--version` | `scripts/package-linux.py:143-160` |
| Desktop: core found on disk | any version from **0.1.11** | none | `src/hc.rs:291-294`, `distribution/core-version` |
| Desktop: "install it for me" | **latest** | none by OpTermix | `src/core_bin.rs:239-258`, `src/setup.rs:23-28` |
| Desktop on Windows with WSL: install in the distro | **latest** | none by OpTermix | `src/wsl.rs:526-545` (found in this pass; not in the stage A table) |
| Desktop "Update herdr-core" | latest of generation 1 | none by OpTermix | `src/core_bin.rs:272-300` |
| Hub and connector minimum | 0.1.22 | refuse older | `protocol/rea-protocol/src/wire_connector.rs:576`, `gateway/src/core.rs:36-42`, `connector/src/core_link.rs:452-473` |

The published 0.1.22 manifest gives the same archive hashes OpTermix pins: Linux x86-64
`3054ec39…` and Windows `37cae9d6…` (`raw/releases/releases.herdr.dev_core_0.1.22_manifest.json`
against `deployment/self-host/Dockerfile:27` and `.github/workflows/release-windows.yml:49`).

## 2. Latest upstream stable herdr-core

| Field | Value | Source |
|---|---|---|
| Version | **0.1.23** | `https://releases.herdr.dev/core/latest.json` (fetched twice on 2026-12-10, identical: `raw/releases/releases.herdr.dev_core_latest.json`, `raw/recheck/core-latest.json`) |
| Release date | 2026-12-01 | changelog heading `raw/core/CHANGELOG-v0.1.23.md:3`; release commit date 2026-12-01T15:41:42Z |
| Tag | `v0.1.23` | `gh api repos/herdrdev/herdr-core/tags` (`raw/recheck/tags-herdr-core.json`) |
| Commit | `d21484342a1431b018f41e753b328ad049983649` ("chore: release 0.1.23", not signed) | `raw/commit-herdr-core-v0.1.23.json` |
| API generation | 1 (same as 0.1.22; the desktop speaks generation 1, `src/hc.rs:257`) | both manifests (`raw/releases/…0.1.22_manifest.json`, `…0.1.23_manifest.json`) |
| Repository | `herdrdev/herdr-core`, public, Apache-2.0 | `raw/repo-herdr-core.json` |
| GitHub releases | none: `gh release list -R herdrdev/herdr-core` prints nothing; releases live only on `releases.herdr.dev` | `raw/recheck/gh-release-list-herdr-core.txt`, `raw/releases-herdr-core.json` (`[]`) |
| After 0.1.23 | `master` is 29 commits ahead (head `659a7547…`, 2026-12-09), **unreleased** | `raw/core/compare-v0.1.23-master.json`, `raw/commit-herdr-core-master.json` |

**Signatures (stage F core checks section 5).** The 0.1.23 manifest and archives have no
signature, attestation, SBOM or provenance file (all probes 404), and the tag and release commit
are unsigned. The Windows `herdr-core.exe` 0.1.23 **carries an Authenticode block**: signer
`CN=herdr`, issued under Microsoft ID Verified CS EOC CA 04, certificate valid 2026-11-30 to
2026-12-03, a timestamp countersignature present. Only presence and certificate names were read;
**validity (digest, chain, timestamp, revocation) was not checked** (test W1 in a Windows VM).
Whether the 0.1.22 exe is signed: not checked.

**Final validation (2026-12-11), offline, no file run:** the signature is **valid**: the
Authenticode PE digest matches (`59133693…2d7c51`), the signer and timestamp RSA signatures
verify, the chain reaches Microsoft Identity Verification Root CA 2020 (root fetched from
Microsoft, found in the Microsoft trusted-root list), the RFC 3161 timestamp is
2026-12-01T16:04:27Z (inside the signer's three-day validity), and no certificate of the chain is
on the CRLs fetched on 2026-12-10. The **0.1.22 exe is signed too**, by the same validated
identity (same identity EKU OID), timestamp 2026-11-22T20:13:38Z; its archive and exe equal
OpTermix's pins. This is origin evidence for the Windows exe only; it does not link the exe to a
source commit, and the Linux binaries stay unsigned. The Windows-native check W1 is still BLOCKED.

The 0.1.22 tag is `6e2984629fcd600b0165f69b2e5b0bda5985ec1c` (2026-11-22). The "herdr-core
(source reference)" OpTermix records, `300a455b…` (`packaging/windows/build-msi.ps1:115`), is the
first commit after that tag ("docs: correct the 0.1.22 notes", `raw/commit-herdr-core-300a455b8cfa.json`).

Correction to stage A: `CODEBASE-AUDIT.md:287` calls herdr-core "closed-to-this-repository". Its
source is public under Apache-2.0 (`raw/repo-herdr-core.json`, `raw/core/LICENSE-v0.1.23`); it is
external to this repository, not closed.

## 3. What changed from 0.1.22 to 0.1.23

Sources: the 0.1.23 changelog (`raw/core/CHANGELOG-v0.1.23.md:3-19`) and the GitHub compare
`v0.1.22...v0.1.23`: 20 commits, 71 files (`raw/core/compare-v0.1.22-v0.1.23.json`). Commit ids are
the first 10 characters. Nothing below was tried against OpTermix.

### 3.1 Program resume and recovery

| Change | Decision | Reason | OpTermix code it touches |
|---|---|---|---|
| Kept terminals bring their program back: a program that reports a resume command with OSC 7577 restarts in its folder after a reboot, crash or core stop, instead of a bare shell (#429, #433; `1f903917`, `2e8043a2`; new `crates/herdr-core/src/resume.rs`, `resume/launch.rs`, `resume/protocol.rs`) | ADAPT | Every terminal the Hub and the connector start is kept (`gateway/src/api.rs:483`, `gateway/src/agents.rs:397`, `gateway/src/workspace_ops.rs:496`; the connector refuses a run without `keep:true`, `connector/src/core_link.rs:104-105`), so after a reboot a program may restart by itself. The desktop's lost-program report and the Hub's notion of "lost" must expect a resumed program. The `keep` description changed to "Recover a lost terminal in place using its OSC 7577 resume command, if available, or a shell" (`raw/core/compare-v0.1.22-v0.1.23.json`, `schema/hc.openrpc.json` and `api/types.rs` patches) | Hub `gateway/src/corewatch.rs` and the lost/finished event handling in `protocol/rea-protocol/src/wire_connector.rs` (projection near line 1002); desktop lost-program report (M05, `docs/MASTER-ROADMAP.md:52`); docs |
| Resume is switched off when the core runs elevated or its state folder is not private (`raw/core/resume-v0.1.23.rs:19-31`) | ADOPT | The Hub image runs as user `rea` (`deployment/self-host/Dockerfile:36,58`), so resume would be on in the Hub | none; record in docs |
| **No switch turns resume off** (R6, added 2026-12-11): no `config.toml` key and no environment switch; resume runs whenever a kept terminal is recovered and is disabled only when the core runs as root or another effective user, or its state folder is not private (`core@v0.1.23:resume.rs:19-33`, `kept.rs:103-108`, `platform/unix_resume.rs:10-15`; stage F core checks section 7.2). A client override of `OSC7577_TOKEN` through `terminal.run` is dropped (`core@v0.1.23:api/run.rs:289-296`) | **ADAPT (blocking)** | OpTermix wants resume off by default for Hub- and connector-started terminals (`../architecture/EXECUTION-PLANE.md` section 2.2). That cannot be done in core configuration: OpTermix needs its own measure (for example not keeping such terminals, or an environment that leaves the token empty inside the terminal) or an upstream change. Which measure works is NOT CONFIRMED; it must be **proven by test T4 in a VM before M12 ships 0.1.23** | Hub and connector terminal start (`gateway/src/api.rs:483`, `connector/src/core_link.rs:102-105`), `connector/src/policy.rs` |

**R6 measure, final validation (2026-12-11):** designed, not tested. Layer 1: every start command
OpTermix builds begins with `unset OSC7577_TOKEN;`, so no cooperating program can send an
authenticated report. Layer 2 (Hub): the Hub's own core gets the supported `shell` setting
`["/bin/sh", "-c", "unset OSC7577_TOKEN; exec \"${SHELL:-/bin/sh}\""]`, so recovered shells have no
token and a resume launch cannot be built (`core@v0.1.23:platform/unix_resume.rs:104-115`,
`kept.rs:103-111`). Layer 3: resume records and resumed programs are audited. An upstream
`resume` switch is drafted (not filed). Proof: staging test T4 cases D-F and the Hub and connector
rows. Residual: same-user code can read the token from `terminals.json`; Windows is not covered.
Correction: `gateway/src/agents.rs:397` cited in the row above is test data, not a `terminal.run`
call; the desktop's own call is `src/hc.rs:575` (also `keep: true`).

### 3.2 Environment isolation

| Change | Decision | Reason | OpTermix code it touches |
|---|---|---|---|
| A core that starts by itself (for example from `hc connect`) no longer inherits the caller's environment. On Unix it starts from a clean set (home, user, shell, locale, the `HC_*` inputs, SSH and session variables), sets `PATH` to the system path, then reads the login shell's environment. On Windows it takes the user and system environment from the registry plus the `HC_*` inputs (#86; commit `c0a21b93`, `raw/core/commit-c0a21b9387-env.json`; `raw/core/unix_login-v0.1.23.rs:42-90`) | **ADAPT (blocking)** | OpTermix relies on the inherited `PATH`. The desktop puts the bundled core folder first on `PATH` "so `hc` in its terminals and agents is the same core" (`src/rea.rs:173-190`). The Hub image sets `PATH=/opt/optermix/core:…` (`deployment/self-host/Dockerfile:50-51`). **Corrected 2026-12-11 (R7, stage F core checks section 7.1):** with 0.1.23 an implicitly started core (`hc connect` → `core@v0.1.23:client.rs:77-78`, `:98`, `:227-229`) on Unix builds `PATH` as **the login shell's `PATH` first, then the caller's folders not already present, appended last** (`core@v0.1.23:platform/unix_login.rs:92`, `:139-157`). So the bundled folder is still on `PATH` but last: terminals no longer find the bundled `hc` **first**, and another `hc` earlier on the login `PATH` (for example `~/.local/bin`) wins. The earlier wording "resets `PATH`" was right about the order, wrong about "no longer found". On Windows the environment is rebuilt from the registry and **the caller's `PATH` is dropped** (`core@v0.1.23:platform/mod.rs:128-169`). `HC_SESSION` is in the kept list (`core@v0.1.23:platform/mod.rs:77`), so the session choice survives. Fix options: start the core explicitly with `hc server start` (explicit start keeps the caller's environment, `core@v0.1.23:cli.rs:572`, `client.rs:81-83`) with an allow-listed environment (`../architecture/EXECUTION-PLANE.md` section 2.1), or ship a profile line; to be proven by test T1 | `src/rea.rs:177-190`, `src/core_bin.rs`, `protocol/rea-protocol/src/hc.rs:243-290`, `deployment/self-host/Dockerfile:50-56` |
| `hc server restart --fresh` and `hc server start` keep taking the caller's environment (`raw/core/commit-c0a21b9387-env.json`, `cli/server.rs` patch) | ADOPT | gives OpTermix the explicit path above | as above |

**R7, final validation (2026-12-11):** an explicit start keeps the caller's environment on Linux
only when none of `SSH_CONNECTION`, `SSH_CLIENT`, `SSH_TTY` is set
(`core@v0.1.23:platform/unix_login.rs:46-48`, list at `platform/mod.rs:395`); with one set it
captures the login shell as an implicit start does. The OpTermix start must remove them. On
Windows an explicit start keeps the caller's environment (`platform/mod.rs:128-129`). The
connector's folder that the desktop puts on `PATH` (`src/rea.rs:182-191`) is affected the same
way as the core's. Proof: staging test T1.

### 3.3 Unexpected termination

| Change | Decision | Reason | OpTermix code it touches |
|---|---|---|---|
| When terminals end unexpectedly, `core.log` names the holder that went away and how many terminals it took (`9b1208b5`; new `runtime/holder_log.rs`) | ADOPT | better evidence for OpTermix's lost-program reports; no interface change | none; support docs could point at `core.log` |
| `hc wait` and the sweep: retry an empty first process scan (`329cb66e`) | ADOPT | internal fix | none |

### 3.4 Terminal screen recovery

| Change | Decision | Reason | OpTermix code it touches |
|---|---|---|---|
| A core crash right after a restart no longer loses the terminal's earlier screen (#329, `3407043e`). The core-to-holder hello gains `tail_offsets` and the held terminal gains `raw_offset`, `saved_offset`, all with serde defaults so older holders still work (`holder_proto.rs` patch) | ADOPT | internal to the core and its holders; OpTermix never speaks the holder protocol | none; the upgrade test must swap the core while terminals run (section 5) |
| `restore_screen` doc text: the saved screen shows above "its replacement" (a resumed program or a shell) (`config.rs` patch) | ALREADY PRESENT | the option itself is 0.1.21 (`raw/core/CHANGELOG-v0.1.23.md:39`); OpTermix sets no core `config.toml` (no match for `restore_screen` in `src`, `gateway/src`, `connector/src`) | none |

### 3.5 High-volume output

| Change | Decision | Reason | OpTermix code it touches |
|---|---|---|---|
| A viewer of a terminal that prints a lot of coloured text no longer loses output (#403, `a62bb799`) | ADOPT | the Hub attaches as a viewer for every browser and phone (`gateway/src/attach_v2.rs:1-20`); loss there would show in web and Android | none |
| Fair output scheduling across terminals (#577, `8519dde1`) | DEFER | only on `master`, not in a release (`raw/core/compare-v0.1.23-master.json`) | none |

### 3.6 Reconnection

| Change | Decision | Reason | OpTermix code it touches |
|---|---|---|---|
| When a machine's line drops, the reconnect notice no longer pushes the screen into scrollback (#356, `779b8639`) | ADOPT | the Hub reaches SSH machines through the core (`gateway/src/machines.rs`) | none |

### 3.7 Remote machine state

| Change | Decision | Reason | OpTermix code it touches |
|---|---|---|---|
| Subscriptions report the same status time as `hc get` for terminals on other machines (#350, `5fa2b61f`); the `status` event data now carries `status_ms` (`schema/README.md` patch: "keeping the last known timestamp for older peers that omit it") | ADAPT (small) | The connector stamps status events from `terminal.get` because 0.1.22 sends no `status_ms` (`protocol/rea-protocol/src/wire_connector.rs:963-966`), and skips the stamp for terminals on another machine (`wire_connector.rs:1021-1027`). The projection already keeps a `status_ms` the core sends (`wire_connector.rs:977-983`), so nothing breaks; the comment and the extra `terminal.get` can be revisited | `protocol/rea-protocol/src/wire_connector.rs:963-1027` |

### 3.8 Agent delegation

| Change | Decision | Reason | OpTermix code it touches |
|---|---|---|---|
| `hc send` no longer waits 60 s when a program's reply to the terminal was taken for typing (#374, `52edd217`) | ADOPT | agents in OpTermix terminals use `hc send`; the Hub itself does not call `terminal.send` (`gateway/src/core.rs:16-33`) | none |
| Agent skill text: one `hc wait` per tool call, never in a loop (`742ac3e6`; `crates/herdr-core/src/SKILL.md`) | ADOPT | documentation that agents read through `hc --skill` | none |

### 3.9 Session lifecycle

| Change | Decision | Reason | OpTermix code it touches |
|---|---|---|---|
| Closing a terminal no longer leaves a full-screen program frozen in the background: hang-up and wake of the stopped foreground group (#387, `59dfb26a`) | ADOPT | affects the Hub's and desktop's close actions | none |
| A terminal shown in several windows answers an image query once (`bcd1a976`) | ADOPT | the desktop and the Hub can show one terminal in several viewers | none |
| Terminals report the bundled Ghostty version in `TERM_PROGRAM_VERSION` (`04b6df69`) | ADOPT | cosmetic | none |
| `hc ls --format table` (#363, `7cb4de47`) | NOT APPLICABLE | command-line output only; OpTermix calls JSON-RPC | none |

### 3.10 Protocol compatibility

| Change | Decision | Reason | OpTermix code it touches |
|---|---|---|---|
| OpenRPC schema: only the `keep` descriptions and the version string change (`schema/hc.openrpc.json` patch, 5 lines); no method added or removed | ALREADY PRESENT | the 16 methods the Hub needs (`gateway/src/core.rs:16-33`) and the 9 the desktop needs (`src/hc.rs:259`) are unchanged; generation stays 1 | none |
| `status` event: new optional `status_ms` | ADAPT (small) | see 3.7; additive | `protocol/rea-protocol/src/wire_connector.rs` |
| Stream framing: new internal `relayed` flag and `repaints` marker (`wire.rs` patch); no new frame type | ADOPT | internal; the new size-control frame (type 7) is on `master` only | none |

### 3.11 Configuration compatibility

| Change | Decision | Reason | OpTermix code it touches |
|---|---|---|---|
| No new `config.toml` key; only doc text (`config.rs` patch). New variables: `OSC7577_TOKEN` in each terminal, `HC_LOGIN_CAPTURE` while starting (`raw/core/resume-v0.1.23.rs:15`, `platform/mod.rs` patch) | ADOPT | OpTermix writes no core config; `OSC7577_TOKEN` must not be logged or forwarded | `scripts/name-check.mjs` allow-list only if a test names it |
| Kept-input list (`CORE_INPUTS`) includes `HERDR_RELEASES_URL` and `HC_INSTALL_DIR` | ADOPT | the desktop reads `HERDR_RELEASES_URL` too (`src/core_bin.rs:242`) | none |

### 3.12 Security fixes

No GitHub security advisory is published for herdr-core (`gh api …/security-advisories` = `[]`,
`raw/core/advisories-core.json`). The changelog marks nothing as a security fix. Two changes are
security-relevant; detail in `UPSTREAM-SECURITY-REVIEW.md` section 4.

| Change | Decision | Reason | OpTermix code it touches |
|---|---|---|---|
| Environment isolation (3.2): variables of the program that started the core no longer reach every terminal | ADAPT | removes a leak path, but needs the `PATH` fix above | as in 3.2 |
| OSC 7577 resume reports are authenticated with a per-terminal token and SHA-256 MAC, accepted within 60 s (`raw/core/resume-protocol-v0.1.23.rs` tests; `sha2` added to `crates/herdr-core/Cargo.toml`) | ADAPT | new code path that starts a program without a user action after a reboot; for remotely started terminals the Hub's policy must decide whether that is allowed | Hub policy (`connector/src/policy.rs`), docs |

## 4. Unreleased upstream work (after 0.1.23)

`master` adds, among 29 commits (`raw/core/compare-v0.1.23-master.json`): streamed terminal size and
control changes (`469c7c30`, the `size_control` feature the upstream desktop 0.1.21 already asks
for), a "herdr home" and then a network of admin devices with hosted relays and invites
(`0b968a2f`, `a3e16bbc`, `4d737f52`, …), sandbox TCP/proxy/CA support (`e2feb90e`), `hc ls --on`
(`f35a668b`), fair holder output (#577). Decision for all: **DEFER** until a release ships them.
The network and relay work overlaps OpTermix's Hub and connector design and should be read again
when it is released.

## 5. Tests that would turn this into evidence

Nothing above was tested. Before any change to the pin, in an isolated sandbox (test shells with an
empty `HISTFILE`), each of these needs a recorded result:

1. Hub `cargo test` and `gateway/tests/e2e.mjs` with core 0.1.23 (`.github/workflows/ci.yml:326-333`).
2. Connector harness `scripts/ci/connector-harness.mjs` on Linux and Windows with 0.1.23.
3. Desktop Linux and Windows suites, and a check that `hc` inside a new terminal resolves to the
   bundled core (3.2) for desktop Linux, desktop Windows and the Hub image.
4. Core swap with live terminals: 0.1.22 running, update to 0.1.23, terminals and screens kept;
   then back to 0.1.22 (`hc update --version` cannot downgrade, `raw/core/docs-security-v0.1.23.md:90`,
   so the way back is replacing the binary).
5. A kept terminal with an OSC 7577 program across a container restart (Hub) and a reboot (desktop).
6. Status events for a terminal on an SSH machine carry `status_ms` through connector and Hub.

Stage F turned these into the VM test plan T1 to T6 and W1, with steps and pass criteria (stage F
core checks section 9.1): T1 `PATH` order with a decoy `hc` (R7; item 3 here), T2 process
lifecycle, T3 session continuity (item 4), T4 resume off by default (R6; item 5), T5 protocol
compatibility (items 1, 2, 6), T6 rollback to 0.1.22, W1 Authenticode validity. All are
**BLOCKED** on this host (OD-12: an unsigned upstream binary runs only in a disposable VM;
blocker B1); no recorded outcome exists. T1 and T4 must pass before M12 ships 0.1.23.

The portable staging package (2026-12-11) turns this plan into runnable, guarded scripts with
expected results, fixtures, integrity values and rollback tests:
[../../docs/milestones/M11/staging-package/README.md](../../docs/milestones/M11/staging-package/README.md).

## NOT CONFIRMED or not reached

- Behaviour of 0.1.23 with OpTermix: nothing was run (stage F did not execute the binary either).
  Every decision is from source and notes.
- Whether anything run inside Hub terminals needs `/opt/optermix/core` on `PATH` (3.2).
- Whether a login-shell capture works in the Hub container on first start (user `rea`, `/bin/bash`),
  and which `PATH` it gives, so whether `hc` in Hub terminals still resolves to the bundled core
  (test T1).
- Which OpTermix measure keeps OSC 7577 resume off by default, since 0.1.23 has no switch (3.1, R6;
  test T4). 2026-12-11: a measure is designed (3.1); that it works is NOT CONFIRMED until T4 runs.
- Validity of the Authenticode signature on the 0.1.23 Windows `herdr-core.exe` (section 2; test W1).
  2026-12-11: valid offline (section 2); the Windows-native W1 and OCSP remain open.
- Release notes page: `https://herdr.dev/changelog` and `https://herdr.dev/core/changelog` return
  the home page (`raw/site/_index.txt`); no notes file under `releases.herdr.dev/core/0.1.23/`
  (404, `raw/releases/_index.txt`). The changelog in the repository was used instead.
- Exact effect of the `keep` change on the desktop's lost-program report: not traced in code.
