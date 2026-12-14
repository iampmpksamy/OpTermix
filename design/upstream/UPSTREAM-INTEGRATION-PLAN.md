# Upstream integration plan (Milestone 11, design only)

Written 2026-12-10. **DESIGN ONLY: nothing in this document exists yet** and nothing was built or
tested. It answers `M11-MASTER-PROMPT.md` section 9. Values in the example lock file are real values
found on 2026-12-10 (sources in `HERDR-CORE-COMPARISON.md` and `HERDR-DESKTOP-COMPARISON.md`; raw
answers in the M11 scratchpad folder `m11/upstream-raw/`, called `raw/`). Repository paths are
relative to the root at `01311af7` (v0.12.0).

**Corrected 2026-12-11** with the stage F checks of the 0.1.23 candidate (no binary executed;
[../../docs/milestones/M11/evidence/stageF-core/CORE-0.1.23-VERIFICATION.md](../../docs/milestones/M11/evidence/stageF-core/CORE-0.1.23-VERIFICATION.md),
"stage F core checks") and risks R6, R7 of
[../../docs/milestones/M11/MILESTONE-11-BLOCKERS.md](../../docs/milestones/M11/MILESTONE-11-BLOCKERS.md):
the candidate entry of section 2, the version-specific checks of section 4.3, and the
NOT CONFIRMED list.

**Updated 2026-12-11 (M11 final validation; no binary executed):** the `authenticode` values of
section 2, the R6/R7/W1 items of section 4.3, a note to section 5 (exact checks M12 must add) and
the NOT CONFIRMED list. Source: "Final validation" section (F1-F5) of the stage F core checks;
staging tests in
[../../docs/milestones/M11/staging-package/TEST-PLAN.md](../../docs/milestones/M11/staging-package/TEST-PLAN.md).

## 1. Problems this plan fixes

| Today | Evidence |
|---|---|
| The core version is a literal in many places: 165 occurrences of `0.1.22` in 65 tracked files outside `docs/`, `design/`, `vendor/` and `CHANGELOG.md` (`git grep -c`, this pass) | e.g. `deployment/self-host/Dockerfile:26`, `.github/workflows/release-windows.yml:44-50`, `protocol/rea-protocol/src/wire_connector.rs:576` |
| Three desktop paths install or update to whatever upstream serves | `src/core_bin.rs:239-258` (`curl … \| sh`, `irm … \| iex`), `src/wsl.rs:526-545` (same in WSL), `src/core_bin.rs:272-300` (`hc update`) |
| The desktop's minimum (0.1.11) is below the Hub and connector minimum (0.1.22) | `distribution/core-version`, `src/hc.rs:291-294`; `wire_connector.rs:576` |
| No record of upstream state beyond prose: the base is written in three places by hand | `docs/UPSTREAM-SYNC.md:3-5`, `NOTICE.md:12-14`, `packaging/windows/build-msi.ps1:112-118` |
| No upstream monitoring; sync is a manual script | `scripts/upstream-sync.ps1:1-21` |

## 2. Example `upstream/upstream-lock.toml`

One file is the only source of every upstream pin. Hashes are lower-case SHA-256. "measured by
OpTermix" means the value is not published by upstream but checked by OpTermix today.

```toml
# upstream/upstream-lock.toml: the only place upstream versions are pinned.
# Generated files must match it (scripts/upstream-pins check, run in CI).
schema = 1

[[component]]
name = "herdr-core"
role = "runtime binary, bundled unmodified"
repo = "https://github.com/herdrdev/herdr-core"
version = "0.1.22"
tag = "v0.1.22"
commit = "6e2984629fcd600b0165f69b2e5b0bda5985ec1c"   # tag commit, 2026-11-22, not GPG-signed
api_generation = 1
manifest = "https://releases.herdr.dev/core/0.1.22/manifest.json"
license = "Apache-2.0"                  # repo LICENSE; GitHub licence field
signature = "none published"            # manifest unsigned; no .sig/.minisig/.asc; no GitHub attestation (404)
compatibility = "COMPATIBLE"            # UPSTREAM-COMPATIBILITY-MATRIX.md E1-E8
min_supported = "0.1.22"                # Hub, connector, and (after this plan) the desktop
last_checked = 2026-12-10
last_integrated = 2026-11-24            # first bundled, docs/MILESTONE-02-RELEASE.md:3
downstream_patches = []                 # the binary is used as published

  [component.artifact.linux-x86_64]
  url = "https://releases.herdr.dev/core/0.1.22/herdr-core-linux-x86_64.tar.gz"
  sha256 = "3054ec3992ce80c5715d721caa9dcefa6056721d15dc113f4750afce763ba5df"       # published in manifest
  binary_sha256 = "b8a6ed378e1c8be04452aa23cf12ddec87f1479627d6b4f9ed7ab65abe8f619f" # measured by OpTermix
  used_by = ["hub-image", "deb", "tar.gz", "ci"]

  [component.artifact.windows-x86_64]
  url = "https://releases.herdr.dev/core/0.1.22/herdr-core-windows-x86_64.zip"
  sha256 = "37cae9d6c522e205efcdb55a42d354285f41b8cbb4c6e60fb505b73b151966c9"       # published in manifest
  binary_sha256 = "9ad0b288251befa6ec6000fbc27e46073af5f9f19717be3bf762e9b876070f7b" # measured by OpTermix
  authenticode = "valid offline 2026-12-11: signer CN=herdr (Microsoft ID Verified), timestamp 2026-11-22T20:13:38Z; W1 pending"
                                         # upstream signs Windows builds only when its signing profile is set
  used_by = ["msi", "zip", "ci"]

[[candidate]]
name = "herdr-core"
version = "0.1.23"
tag = "v0.1.23"
commit = "d21484342a1431b018f41e753b328ad049983649"   # 2026-12-01, not GPG-signed
api_generation = 1
manifest = "https://releases.herdr.dev/core/0.1.23/manifest.json"
linux-x86_64.sha256 = "c2779a183d8dae5183e08a3492b7fcb24e95d5da26386428365a884a9c02066d"
windows-x86_64.sha256 = "453e31fdb4827b087ae0e8e596e73882fe66be0d6c9e9d27afe4a90f8b31d723"
windows-x86_64.authenticode = "valid offline: signer CN=herdr (Microsoft ID Verified CS EOC CA 04), timestamp 2026-12-01T16:04:27Z, PE digest 5913369367585d8496a62100c73889d4bd766b6d60cad9bc1780f94bca2d7c51; Windows-native W1 pending"  # final validation, 2026-12-11
windows-x86_64.binary_sha256 = "8694237ae5e205e4c625aa1dbb8d3eb232f4d14e8b718ef7015f276c53d0a50a"  # measured by OpTermix, stage F
binary_sha256 = "not published"          # to be measured by upstream-compatibility
signature = "none published"             # Linux archives and manifest; see authenticode above for the Windows exe
license = "Apache-2.0"
compatibility = "UNTESTED"               # known risks: R7 PATH order on an implicit start, R6 no switch to turn
                                         # OSC 7577 resume off (HERDR-CORE-COMPARISON.md 3.1, 3.2); tests T1, T4
last_checked = 2026-12-10

[[component]]
name = "herdr-app"
role = "desktop source, imported as files with HERDR REA changes"
repo = "https://github.com/herdrdev/herdr-app"
version = "0.1.20"
tag = "v0.1.20"
commit = "4db83ff8e282aa4fb2fbfb35b7b3b9b302dd525e"
artifact = "source only"                 # published app archives are not used
sha256 = "not applicable"                # integrity is the Git commit
signature = "none (tag commit not signed)"
license = "Apache-2.0"
compatibility = "COMPATIBLE"
last_checked = 2026-12-10
last_integrated = 2026-12-08             # 0.9.1, docs/UPSTREAM-SYNC.md:13
downstream_patches = "HERDR REA markers: 291 in 142 files outside docs/design/vendor; ledger docs/UPSTREAM-SYNC.md"

[[candidate]]
name = "herdr-app"
version = "0.1.21"
tag = "v0.1.21"
commit = "4e6c8b3b3a146925aeae9069d4c06d328c2c44a1"   # 2026-12-08, not GPG-signed
compatibility = "UNTESTED"
last_checked = 2026-12-10

[[reference]]
name = "herdr"                            # original TUI: read for ideas, not built
repo = "https://github.com/herdrdev/herdr"
recorded = "e8d7d9705a7a2c89cef4dd42079379f05685af87"   # build-msi.ps1:116
latest_stable = { tag = "v0.9.5", commit = "2ecf19a92fc3a7fff75b6ce3655ef04f4625ec01", date = 2026-10-14 }
license = "Apache-2.0"
last_checked = 2026-12-10
```

The Ghostty submodule (`291fd050…`, `.gitmodules`) could be a fourth entry; it is outside this task.

## 3. Directory layout

```text
upstream/
├── upstream-lock.toml          # section 2; changed only by an approved PR
├── compatibility-matrix.json   # written by upstream-compatibility; mirrors UPSTREAM-COMPATIBILITY-MATRIX.md
├── patches/                    # herdr-app: one file per OpTermix area with its HERDR REA reasons (ledger, not applied patches)
└── reports/                    # one Markdown report per candidate: YYYY-MM-DD-<component>-<version>.md
scripts/upstream-pins           # reads the lock; writes or checks every generated pin (section 5)
.github/workflows/
├── upstream-monitor.yml
├── upstream-compatibility.yml
├── core-integration-tests.yml
└── release-validation.yml
```

## 4. Workflows

All four: actions pinned by commit SHA as today (`design/audit/SECURITY-GAP-ANALYSIS.md` section 4),
default token `contents: read`, no secrets beyond `GITHUB_TOKEN`, never auto-merge.

### 4.1 `upstream-monitor.yml`: daily and on manual dispatch

1. Trigger: `schedule` once a day, and `workflow_dispatch`.
2. Read `upstream/upstream-lock.toml`.
3. Ask GitHub for tags of the three repositories and their security advisories (read-only REST).
4. Fetch `https://releases.herdr.dev/core/latest.json` and `/app/latest.json` (text only), then the
   versioned `manifest.json` of any newer version. Never follow `latest` for anything but detection.
5. Compare with the lock: new stable version, new advisory, changed `api_generation`, or a published
   manifest for the pinned version whose hash no longer matches the lock (an alarm, not an update).
6. For a new version: read the changelog at the tag, diff `schema/hc.openrpc.json` and
   `schema/released.openrpc.json` between the two tags, list changed files that OpTermix code reads
   (for the app: files with `HERDR REA` markers).
7. Write `upstream/reports/<date>-<component>-<version>.md` as a workflow artifact and open or update
   one GitHub issue. It does not create a branch.
8. Permissions: `contents: read`, `issues: write`.

### 4.2 `upstream-compatibility.yml`: after the owner asks

1. Trigger: `workflow_dispatch` with `component` and `version`, started by the owner (the
   "authorization" of section 9 item 7). Runs in a GitHub environment that needs the owner's approval.
2. Create branch `upstream/<component>-<version>` from `main`.
3. Core: download the archive named in the versioned manifest, check its SHA-256 against the
   manifest fetched twice (two requests, must agree), unpack, record `binary_sha256`, run
   `--version` and compare. On Windows, read the Authenticode signature and record the result.
4. App: run `scripts/upstream-sync.ps1 -Target v<version> -Apply` (`docs/UPSTREAM-SYNC.md:18-22`);
   stop and report on conflicts; check no `HERDR REA` marker was lost.
5. Update the lock and run `scripts/upstream-pins write`.
6. Call `core-integration-tests.yml` (core) or the desktop suites (app).
7. Write `compatibility-matrix.json` and the report; open a **draft** pull request.
8. Permissions: `contents: write` (branch), `pull-requests: write`.

### 4.3 `core-integration-tests.yml`: reusable (`workflow_call`), inputs version and hashes

Jobs, each in a fresh runner with scratch `XDG_*` folders:
1. Hub: image build with the candidate, Compose smoke test, `gateway/tests/e2e.mjs`, M08 and M10
   Hub suites (`.github/workflows/ci.yml:304-389`).
2. Connector: `scripts/ci/connector-harness.mjs` on Linux and Windows.
3. Desktop Linux and Windows: build, suites, and "`hc` in a new terminal is the bundled core".
4. Web: `web/e2e` in three browsers against the candidate Hub.
5. Core swap: a running pinned core with live terminals is replaced by the candidate, then the
   pinned binary is put back (`hc update` cannot downgrade, `raw/core/docs-security-v0.1.23.md:90`).
6. Version-specific checks from the report (for 0.1.23: OSC 7577 resume, high-output viewer,
   remote `status_ms`, environment isolation; see `HERDR-CORE-COMPARISON.md` section 5 and the
   test plan T1 to T6, W1 of the stage F core checks, section 9.1). For 0.1.23 two of them gate
   adoption:
   - **T1, `PATH` (R7).** On an implicit start (`hc connect`) the core puts the login shell's
     `PATH` first and the caller's folders last on Linux, and drops the caller's `PATH` on
     Windows (`core@v0.1.23:crates/herdr-core/src/platform/unix_login.rs:92`, `:139-157`;
     `platform/mod.rs:128-169`). The bundled `hc` can lose to another `hc` earlier on `PATH`.
     OpTermix starts the core explicitly with an allow-listed environment
     (`../architecture/EXECUTION-PLANE.md` section 2.1); T1 must show the bundled core wins
     against a decoy on Linux, Windows and the Hub image.
   - **T4, resume (R6).** 0.1.23 has no switch to turn OSC 7577 resume off
     (`core@v0.1.23:crates/herdr-core/src/resume.rs:19-33`, `kept.rs:103-108`). How OpTermix
     keeps resume off by default for Hub- and connector-started terminals must be proven by T4
     in a VM **before M12 ships 0.1.23**; without a working measure 0.1.23 is not adopted.
     2026-12-11: the measure is designed (start commands unset `OSC7577_TOKEN`; the Hub's core
     gets a wrapping `shell` setting that also prevents resume launches; audit of resume
     records), with an upstream switch drafted; T4 cases D-F prove it or not.
   - **W1, Windows signature.** Verify the Authenticode signature of `herdr-core.exe`
     (`Get-AuthenticodeSignature`, `signtool verify /pa`), since the signer certificate expired
     2026-12-03 and validity depends on the timestamp. 2026-12-11: valid offline (digest, chain,
     timestamp, CRLs); the Windows-native run stays required. The pin must **require** a valid
     signature by the pinned identity: upstream can publish an unsigned Windows build
     (`core@v0.1.23:.github/workflows/release.yml:132-140,193-195`).
   These jobs run only in an isolated runner or VM, never on the production host (OD-12).
7. Output: one result per matrix cell with the run id as evidence.

### 4.4 `release-validation.yml`: on a release draft or tag

1. Unpack every artifact (MSI, ZIP, deb, tar.gz, Hub image) and hash the bundled `herdr-core`;
   it must equal the lock's `binary_sha256` for that target.
2. `NOTICE.md`, `build-manifest.json` (`packaging/windows/build-msi.ps1:112-118`) and the Linux
   manifest must name the lock's commits and version.
3. Fail on any floating source: `/core/latest.json`, `install.sh | sh`, `install.ps1 | iex`,
   `hc update` without an exact version, in code that ships.
4. Fail if `scripts/upstream-pins check` fails.
5. Publishing stays a person's step (today a draft release, `.github/workflows/release-windows.yml:77-95`),
   behind a protected environment.

### 4.5 What needs the owner's approval

| Step | Approval |
|---|---|
| Starting `upstream-compatibility` (branch and downloads) | owner dispatches it |
| Merging the update pull request | owner review; no auto-merge |
| Publishing a release that carries a new upstream version | owner, as today (draft release) |
| Upgrading the live Hub | owner, after the tests and a backup (practice recorded 2026-12-10, `docs/MILESTONE-10-PLAN.md:894`) |
| Accepting an upstream version marked UNTESTED or INCOMPATIBLE in any column | owner, in writing in the report |

### 4.6 Rollback of a failed update

| Where it failed | Rollback |
|---|---|
| Before merge | close the pull request, delete the branch; `main` and the lock are untouched |
| After merge, before release | revert the one merge commit; `scripts/upstream-pins check` proves every pin is back |
| Released desktop | the previous release stays published; reinstall it (the 0.11.0 ↔ 0.12.0 drill recorded both directions, `docs/MILESTONE-10-PLAN.md:893`). The bundled core goes back with the package |
| Hub | apply the previous image, which `deployment/self-host/install.sh:6-14` never overwrites; the core is inside the image. Core state written by the newer core must be tested for the older one (4.3 item 5) before release |
| Upstream pulls or changes a published version | the lock's hashes keep builds failing closed; the monitor raises an alarm (4.1 item 5) |

## 5. No floating `latest`

| Path | Today | Change |
|---|---|---|
| Desktop "install it for me" | `curl -fsSL {releases}/core/install.sh \| sh`, latest (`src/core_bin.rs:241-258`) | Download the lock's archive for this target from the versioned URL, check the archive SHA-256 compiled into the app from the lock, unpack, check `binary_sha256` and `--version`, install into OpTermix's own core folder. No script is piped to a shell. The installer's `HC_VERSION` variable (`raw/core/install-v0.1.23.sh:43`) pins the version but still runs an unpinned script, so it is only a stop-gap |
| Desktop in WSL | same pipe inside the distro (`src/wsl.rs:526-545`) | same pinned download, run inside WSL |
| Desktop "Update herdr-core" | `hc update` to the newest of generation 1; `--version X` means "at least X" (`src/core_bin.rs:272-300`; `raw/core/docs-security-v0.1.23.md:90`) | In packaged builds the core changes only with an OpTermix release. Hide the button, or let it install exactly the lock's version by the pinned path above |
| `HERDR_RELEASES_URL` | any value redirects install and update (`src/core_bin.rs:242`) | ignored in release builds, allowed in test builds only |
| Desktop minimum | 0.1.11 (`distribution/core-version`) | generated from the lock's `min_supported` (0.1.22), same as Hub and connector |
| Docker, CI, packaging, notices | literals | generated or checked by `scripts/upstream-pins` (Dockerfile `ARG`, workflow `env`, `build-msi.ps1` `$coreVersion`/`$coreZipSha`, `package-linux.py` `CORE_VERSION`, `MIN_CORE_VERSION`, `NOTICE.md` row) |

Tests and fixtures that name `0.1.22` as data can stay literal; the check covers shipping pins.

2026-12-11 (final validation F4): the exact lines and checks are listed per path, including two
not in the table above: the core update after an app update (`src/update.rs:600-612`, target from
an unauthenticated `latest.json`, `src/update.rs:224-226`) and packaging (`packaging/windows/build-msi.ps1:40-41,54-55`
checks only the zip). For every Windows core OpTermix bundles or installs, M12 adds an
Authenticode check (`Status = Valid`, signer `CN=herdr, O=herdr, L=Wilmington, ST=Delaware,
C=US`, the identity EKU OID, chain to Microsoft Identity Verification Root CA 2020, a timestamp)
next to the SHA-256 pin. Upstream's updater checks signatures on macOS only
(`core@v0.1.23:crates/herdr-core/src/platform/mod.rs:311-319`).

## 6. Settings › Updates › Runtime & Dependencies

Today the desktop's Settings › Updates has three groups: OpTermix, herdr-core, OpTermix releases
(`defaults/frame/settings/main.js:1190-1220`). The new screen extends it. Rule kept from
`docs/UPDATE-ARCHITECTURE.md:3-7`: the app does not contact Herdr's servers; it reads OpTermix's
own published records, and only when the person presses Check.

| Field | Meaning | Source of the value |
|---|---|---|
| Installed OpTermix version | this app | the build's version (`u.app.version`, `main.js:1203`; Cargo `version`) |
| Installed core version | the core this app talks to | the core's hello `version` (`src/hc.rs:307-311`); Hub: `gateway/src/corewatch.rs:719`; each connector's core: `gateway/src/link.rs:1250` |
| Pinned core | what this release was built and tested with | the lock, compiled in at build time |
| Core matches the pin | yes / other version / other binary | version compare, and the bundled binary's SHA-256 against the lock (measured once per start) |
| Upstream candidate | newer upstream version under review, if any | OpTermix's published `compatibility-matrix.json` (fetched on Check from OpTermix's GitHub release or repository) |
| Last checked | when this screen last fetched that file; when upstream was last checked | local time of the press; the lock's `last_checked` |
| Compatibility results | per platform: COMPATIBLE / UNTESTED / INCOMPATIBLE | `compatibility-matrix.json`, the row for the candidate |
| Release notes | what the candidate changes and OpTermix's decisions | `upstream/reports/<…>.md` (link); OpTermix's own notes via "What's new" (`main.js:1204`) |
| Update availability | an OpTermix release that carries the candidate | the existing GitHub releases check (`main.js:1211-1216`, `docs/UPDATE-ARCHITECTURE.md:9-14`) |
| Rollback availability | the previous OpTermix release can be reinstalled | the same releases list (previous published version); Hub: whether the previous image is kept is NOT CONFIRMED from inside the container, so the web screen shows it only when `install.sh` records it (design) |
| Staging status | none / under review / tests passed / approved / released | `compatibility-matrix.json` and the pull request state recorded in it |

The web app shows the same fields for the Hub and for each connected machine (values from the Hub's
records above); Android shows the Hub's row read-only.

## NOT CONFIRMED or not reached

- 2026-12-11: the Authenticode signatures of the 0.1.23 and 0.1.22 `herdr-core.exe` are **valid
  offline** (final validation F1); open: the Windows-native W1, OCSP, and whether the validated
  "herdr" identity is the `herdrdev` GitHub organization. The R6 and R7 measures are designed
  (F2) but not tested. The stage F text follows.
- Windows Authenticode: the 0.1.23 `herdr-core.exe` **carries an Authenticode block** (signer
  `CN=herdr`, timestamp countersignature present; read with `objdump` and `openssl` without running
  the file, stage F core checks section 5). Its **validity was not checked** (test W1). Whether the
  0.1.22 exe is signed: not checked (not downloaded).
- Which OpTermix measure keeps OSC 7577 resume off by default in 0.1.23 (R6, test T4), and the
  real `PATH` order in Hub and desktop terminals (R7, test T1): nothing was executed.
- Whether GitHub's attestation and SBOM endpoints returned 404 because nothing exists or because of
  access: the answer was `HTTP 404 Not Found` (`raw/recheck/commands.txt`).
- Whether a desktop downgrade over an MSI is allowed by the installer outside the recorded drill.
- How the Hub could learn that a previous image exists (section 6).
