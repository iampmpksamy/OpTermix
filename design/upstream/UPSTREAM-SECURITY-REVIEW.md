# Upstream security review (Milestone 11)

Written 2026-12-10. Read-only. **No binary was downloaded or run, and nothing was tested.** Upstream
facts are GitHub API answers and text files from `releases.herdr.dev`, saved in the M11 scratchpad
folder `m11/upstream-raw/` (called `raw/`; a scratch folder that may be cleared; the commands are in
`raw/recheck/commands.txt`). Repository paths are relative to the root at `01311af7` (v0.12.0).
This document extends `design/audit/SECURITY-GAP-ANALYSIS.md` threats 11 and 12 and section 4; it
does not repeat them.

**Updated 2026-12-11 (M11 final validation; no binary executed):** the Authenticode signatures of
the 0.1.23 and 0.1.22 Windows `herdr-core.exe` were validated offline (digest, signatures, chain
to a Microsoft root, timestamp, CRLs); upstream's updater checks a signature on macOS only; the
risks U13 and U14 are added; the R6 measure is designed. Details:
[../../docs/milestones/M11/evidence/stageF-core/CORE-0.1.23-VERIFICATION.md](../../docs/milestones/M11/evidence/stageF-core/CORE-0.1.23-VERIFICATION.md),
section "Final validation" (F1 to F5). Staging tests:
[../../docs/milestones/M11/staging-package/TEST-PLAN.md](../../docs/milestones/M11/staging-package/TEST-PLAN.md).

## 1. Verification at each acquisition path today

"Integrity" means a hash matches; "origin" means a signature or attestation proves who made it.

| Path | What is checked | Hash comes from | Origin checked | Evidence |
|---|---|---|---|---|
| Hub image, `core` stage | archive SHA-256 and binary SHA-256 | this repository (pinned literal) | no | `deployment/self-host/Dockerfile:24-29` |
| CI Linux jobs | archive and binary SHA-256 | this repository | no | `.github/workflows/ci.yml:319-325` (and the steps in `design/audit/DEPENDENCY-INVENTORY.md:300`) |
| CI Windows jobs | zip SHA-256; `herdr-core.exe` SHA-256 in two jobs | this repository | no | `.github/workflows/ci.yml:407,497,527-536` |
| Windows release (MSI, ZIP) | zip SHA-256 only; the exe inside is not hashed | this repository | no | `.github/workflows/release-windows.yml:44-50`, `packaging/windows/build-msi.ps1:19-20,40-41` |
| Linux deb and tar.gz | binary SHA-256 given on the command line, and `--version` | the command line (CI passes the pinned value) | no | `scripts/package-linux.py:143-160`, `.github/workflows/ci.yml:134-137` |
| Desktop start: which core runs | version, generation and method list from the core's hello; nothing about the file | n/a | no | `src/hc.rs:306-316` |
| Desktop: core lookup order | a `core` path in settings.json wins over the bundled core; then the bundled `core/`; then `PATH`, usual folders, the login shell's `PATH` | n/a | no | `src/core_bin.rs:141-158` |
| Desktop "install it for me" | nothing by OpTermix: `curl -fsSL …/core/install.sh \| sh` (Windows `irm …/install.ps1 \| iex`) | the installer checks the archive against `core/latest.json` from the same server (`raw/core/install-v0.1.23.sh:42-65`) | no | `src/core_bin.rs:239-258` |
| Desktop in WSL | the same pipe inside the distro | same | no | `src/wsl.rs:526-545` |
| Desktop "Update herdr-core" | nothing by OpTermix: `hc update --json` | the core's updater checks the archive against the manifest (`raw/core/docs-security-v0.1.23.md:94-97`) | no | `src/core_bin.rs:272-300` |
| Connector | version ≥ 0.1.22 only for a `PATH` core; the bundled `core/hc` is not checked | n/a | no | `connector/src/core_link.rs:452-473` |
| Hub at connect | minimum version, required methods, allowed session name | n/a | no | `gateway/src/core.rs:16-45` |
| herdr-app source | Git commit recorded; imported as files by a three-way patch | Git | no (tags are not signed, section 2) | `docs/UPSTREAM-SYNC.md:3-7`, `scripts/upstream-sync.ps1:20-21` |

The pinned literals agree with what upstream publishes today: the 0.1.22 manifest lists Linux
`3054ec39…` and Windows `37cae9d6…` (`raw/releases/releases.herdr.dev_core_0.1.22_manifest.json`),
the same values as `Dockerfile:27` and `release-windows.yml:49`.

## 2. What upstream publishes for verification

Found on 2026-12-10:

| Item | Found | Evidence |
|---|---|---|
| Per-version manifest with one SHA-256 per archive | yes: `https://releases.herdr.dev/core/<v>/manifest.json`, served with `cache-control: public, max-age=31536000, immutable` | `raw/releases/_headers.txt`, `raw/releases/releases.herdr.dev_core_0.1.23_manifest.json` |
| Moving pointer | `core/latest.json` and `app/latest.json`, `cache-control: no-cache` | `raw/releases/_headers.txt` |
| Hash of the binary inside the archive | not published | manifests list archives only |
| `SHA256SUMS` or similar file | **no**: `SHA256SUMS`, `SHA256SUMS.txt`, `checksums.txt`, `sha256sums.txt`, per-file `.sha256` all 404 for 0.1.22 and 0.1.23 | `raw/releases/_index.txt` |
| Signature of manifest or archive | **no**: `.sig`, `.minisig`, `.asc` all 404. Upstream says: "a checksum is not an independently signed release manifest. The manifest is not verified with a separate signing key." | `raw/releases/_index.txt`; `raw/core/docs-security-v0.1.23.md:94-97` |
| Windows code signing | conditional: signed with Azure Artifact Signing only when the signing profile is configured; "Do not assume every downloaded build is signed." | `raw/core/docs-security-v0.1.23.md:99-102`; `raw/core/release-workflow-v0.1.23.yml:132-141` |
| macOS code signing | the installer and updater check `codesign` for Herdr's Apple team (not used by OpTermix: no macOS build) | `raw/core/docs-security-v0.1.23.md:107-111` |
| SBOM | **no**: `sbom.json`, `sbom.spdx.json`, `sbom.cdx.json`, `bom.json` 404; `gh api repos/herdrdev/herdr-core/dependency-graph/sbom` answered `HTTP 404 Not Found` | `raw/releases/_index.txt`; `raw/recheck/sbom-core.err` |
| Build provenance or attestation | **no**: `provenance.json`, `attestation.json` 404; `gh api repos/herdrdev/herdr-core/attestations/sha256:<archive>` answered `HTTP 404 Not Found` for the 0.1.22 and 0.1.23 Linux archives | `raw/releases/_index.txt`; `raw/recheck/attest-core-*.err` |
| Licence and notices inside archives | `LICENSE` and `THIRD-PARTY-NOTICES` are inside the core archive (OpTermix requires them: `scripts/package-linux.py:150-152`); not published beside it (404) | `raw/releases/_index.txt` |
| Dependency policy | `cargo deny` in upstream CI: known vulnerabilities fail, licence allow-list, crates.io only (core); herdr-app added the same in 0.1.21 | `raw/core/deny-v0.1.23.toml:1-3`; `HERDR-DESKTOP-COMPARISON.md` 2.1 |
| Signed tags or commits | release commits of core 0.1.22 and 0.1.23 and app 0.1.20 and 0.1.21: `verified: false, reason: unsigned` | `raw/commit-herdr-core-v0.1.2{2,3}.json`, `raw/commit-herdr-app-v0.1.2{0,1}.json` |
| Release order | versioned files uploaded first, `core/latest.json` last | `raw/core/release-workflow-v0.1.23.yml:4` |
| Security advisories | none published for `herdr-core`, `herdr-app` or `herdr` (`[]`) | `raw/core/advisories-core.json`, `raw/recheck/advisories-herdr-app.json`, `raw/recheck/advisories-herdr.json` |
| Supported versions | "Only the latest release is supported" (core and app) | `raw/core/SECURITY-v0.1.23.md:7`, `raw/app/SECURITY-v0.1.21.md:7` |
| TUI releases | GitHub release assets with GitHub-computed `sha256:` digests | `raw/tui/release-latest.json` |

So for herdr-core, upstream offers **integrity from the same origin only**. An OpTermix pin in the
repository protects against a later swap of a published file; nothing protects against a bad file
published at release time except reading the source and building it.

## 3. Licences

| Component | Licence | Where read |
|---|---|---|
| herdr-core | Apache-2.0 | GitHub licence field (`raw/repo-herdr-core.json`); `LICENSE` at v0.1.23 (`raw/core/LICENSE-v0.1.23`, byte-identical to this repository's `LICENSE`); OpenRPC `info.license` "Apache-2.0" (`schema/hc.openrpc.json` diff); this repository: `NOTICE.md:14` |
| ConPTY (inside the Windows core) | MIT | this repository: `NOTICE.md:15` (from the core's `THIRD-PARTY-NOTICES`) |
| herdr-app | Apache-2.0 | GitHub licence field (`raw/repo-herdr-app.json`); `LICENSE` at v0.1.21; `Cargo.toml` at v0.1.21 (`raw/app/Cargo-v0.1.21.toml:8`); this repository: `NOTICE.md:12`, `LICENSE` |
| herdr (TUI) | Apache-2.0 | GitHub licence field (`raw/repo-herdr.json`); `raw/tui/LICENSE-master`; `raw/tui/Cargo-master.toml:7` |

No upstream repository has a `NOTICE` file at its root (root listings `raw/tree-herdr-*-root.json`),
so Apache-2.0 section 4(d) adds no notice text to carry. OpTermix states its modifications under
section 4(b) in `NOTICE.md:22-26`.

## 4. Security-relevant upstream changes

| Change | Where | Effect for OpTermix |
|---|---|---|
| **Environment isolation** (core 0.1.23): a self-started core no longer passes the starting program's variables to every terminal | `raw/core/CHANGELOG-v0.1.23.md:10`, commit `c0a21b93` | Good: tokens or agent variables in the desktop's or Hub's environment no longer leak into terminals. Needs the `PATH` fix (`HERDR-CORE-COMPARISON.md` 3.2) |
| **OSC 7577 resume** (core 0.1.23): a program can register a command that the core runs again after a reboot, crash or core stop | `raw/core/CHANGELOG-v0.1.23.md:6`, `raw/core/resume-v0.1.23.rs` | New persistence path. Reports are authenticated with a per-terminal token (`OSC7577_TOKEN` in the terminal's environment) and a SHA-256 MAC, accepted within ±60 s (`raw/core/resume-protocol-v0.1.23.rs` tests); resume is off when the core runs elevated or the state folder is not private (`resume-v0.1.23.rs:19-31`). Any program in the terminal can read the token, so this protects against other accounts, not against the terminal's own programs. For terminals started from the Hub on another person's machine, the machine's policy should decide whether resume is allowed (`connector/src/policy.rs`) |
| Core state is private but not encrypted; saved screens and history may hold secrets | `raw/core/docs-security-v0.1.23.md:79-81` | unchanged; resume adds launch records to the same folder |
| `HERDR_RELEASES_URL` is kept across the clean start (in `CORE_INPUTS`) and redirects install and update; "that service … is trusted as it is" | `platform/mod.rs` diff in `raw/core/commit-c0a21b9387-env.json`; `raw/core/docs-security-v0.1.23.md:111` | the desktop also honours it (`src/core_bin.rs:242`): an environment variable can change where the core comes from |
| Second core with another state folder no longer takes over a running core (core 0.1.22, #200) | `raw/core/CHANGELOG-v0.1.23.md:29` | already in the pinned 0.1.22; not in cores 0.1.11 to 0.1.21 that the desktop still accepts |
| `cargo deny` added to herdr-app (0.1.21) | `HERDR-DESKTOP-COMPARISON.md` 2.1 | ADOPT: OpTermix's desktop audit only warns (`.github/workflows/ci.yml:651-656`) |
| Unreleased: admin-device networks, hosted relays, invites, sandbox TCP/proxy/CA (core `master`); sandbox refuses a git checkout (app `master`) | `raw/core/compare-v0.1.23-master.json`, `raw/app/compare-v0.1.21-master.json` | DEFER; new trust surface that overlaps the Hub. Review before any release that contains it |

No change in 0.1.23 is labelled a security fix by upstream, and no advisory exists.

## 5. Risks of the current paths

| # | Risk | Severity | Evidence | Fix (in `UPSTREAM-INTEGRATION-PLAN.md`) |
|---|---|---|---|---|
| U1 | "Install it for me" runs an unpinned script from the network in a shell and installs the latest core; the hash it checks comes from the same server | High | `src/core_bin.rs:241-258` | section 5: pinned archive, hash compiled in |
| U2 | Same in WSL | High | `src/wsl.rs:526-545` | section 5 |
| U3 | "Update herdr-core" moves to the newest core of generation 1; `--version` means "at least" | High | `src/core_bin.rs:272-300`; `raw/core/docs-security-v0.1.23.md:90` | section 5 |
| U4 | The installer writes to `~/.local/bin` (or `HC_INSTALL_DIR`), where an official Herdr's core also lives, although OpTermix promises not to change an installed official Herdr | Medium | `src/core_bin.rs:259-266`; `NOTICE.md:29-31` | install into OpTermix's own core folder |
| U5 | `HERDR_RELEASES_URL` (environment) redirects install and update in release builds | Medium | `src/core_bin.rs:242` | ignore in release builds |
| U6 | A `core` path in settings.json, or any core from 0.1.11 found on disk, is run without a hash check | Medium | `src/core_bin.rs:141-158`, `src/hc.rs:291-294` | raise the minimum to the pin; mark a core that does not match the lock in Settings |
| U7 | Upstream publishes no signature, SBOM or provenance; OpTermix can prove integrity against its pin but not origin | Medium | section 2 | keep pins in the lock; record "none published"; ask upstream; consider building the core from the tagged source |
| U8 | Upstream supports only its latest release and publishes no advisories; a pinned older core gets no fixes and no warning | Medium | `raw/core/SECURITY-v0.1.23.md:7`; advisories `[]` | daily monitor (`UPSTREAM-INTEGRATION-PLAN.md` 4.1) |
| U9 | The Windows release hashes the zip but not `herdr-core.exe` | Low | `.github/workflows/release-windows.yml:44-50` | release-validation hashes the bundled exe |
| U10 | The `core` build stage uses the moving `debian:bookworm-slim` tag; the core hash check still holds | Low | `deployment/self-host/Dockerfile:24` | image by digest (stage A H4) |
| U11 | Upstream tags are mutable and unsigned; a sync by tag name could take different code | Low | section 2 | the lock records the commit, and sync checks it |
| U12 | After a core update to 0.1.23, kept terminals started remotely could restart programs by themselves after a reboot | Medium (new) | section 4 | policy decision before adopting 0.1.23 |
| U13 | Upstream may publish an **unsigned** Windows core: signing runs only when a repository variable is set, and publishing accepts a skipped signing job; no OpTermix path checks Authenticode today (added 2026-12-11) | Medium | `core@v0.1.23:.github/workflows/release.yml:132-140,193-195`; final validation F1, F4 rows 2 and 8 | require `Status = Valid`, the pinned signer identity and a timestamp before bundling or installing a Windows core |
| U14 | Upstream's updater (`hc update`) verifies the archive against the same server's manifest; its signature check runs on macOS only (added 2026-12-11) | Medium | `core@v0.1.23:crates/herdr-core/src/releases.rs:103-104,110-125`, `platform/mod.rs:311-319` | no network core update in packaged builds (`UPSTREAM-INTEGRATION-PLAN.md` section 5); final validation F4 |

## NOT CONFIRMED or not reached

- **Resolved offline 2026-12-11 (final validation F1):** both the 0.1.23 and the 0.1.22 `herdr-core.exe` carry a valid Authenticode signature (PE digest match, RSA signatures, chain to Microsoft Identity Verification Root CA 2020 taken from Microsoft, RFC 3161 timestamp inside the signer's validity, no certificate on the fetched CRLs), by the same Microsoft-validated identity "herdr". Still open: the Windows-native check W1, OCSP, and whether that identity is the `herdrdev` GitHub organization. The text below is the stage F state.
- Whether the Authenticode signature of the Windows `herdr-core.exe` 0.1.23 is valid: it **carries** one (signer `CN=herdr`, Microsoft ID Verified CS chain, timestamped), found by a static parse in stage F ([../../docs/milestones/M11/evidence/stageF-core/CORE-0.1.23-VERIFICATION.md](../../docs/milestones/M11/evidence/stageF-core/CORE-0.1.23-VERIFICATION.md)); validity (digest, chain, revocation) is not checked (test W1, BLOCKED: needs a VM or a Windows host). Whether 0.1.22's exe is signed: not checked
  binary was downloaded.
- Whether the `HTTP 404` answers of the attestation and SBOM endpoints mean "none exists" or "not
  available to this account".
- What `hc update` verifies beyond the manifest hash, read only from upstream's documentation, not
  from its updater code. (2026-12-11: read in code: archive SHA-256 against the manifest, `releases.rs:110-125`, and a
  signature check on macOS only, `platform/mod.rs:311-319`; risk U14.)
- Upstream's build runners for Linux use `ubuntu-latest` (`raw/core/release-workflow-v0.1.23.yml:32`);
  whether builds are reproducible: not checked. (2026-12-11: still not checked, blocker B2; the exact procedure is TEST-PLAN.md R1 of the
  staging package.)
- herdr.dev has no separate security or release-notes page: `/security`, `/releases`, `/changelog`
  return the home page (`raw/site/_index.txt`).
