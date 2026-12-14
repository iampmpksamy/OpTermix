# Milestone 11: upstream report

Herdr upstream against OpTermix 0.12.0: installed versions, repository pins, latest candidates,
compatibility, and the integration decision. Upstream was read on 2026-12-10 (stage B) and
re-checked from 2026-12-10T19:17Z (stage F). **No 0.1.23 binary was executed; the pinned 0.1.22
core ran only inside the repository's own sandboxed tests (section 10).** Detail: the five files in
[design/upstream/](../../../design/upstream/) and
[evidence/stageF-core/CORE-0.1.23-VERIFICATION.md](evidence/stageF-core/CORE-0.1.23-VERIFICATION.md).

## 1. Versions

| Component | In OpTermix 0.12.0 | Latest upstream stable | Evidence |
|---|---|---|---|
| herdr-core | **0.1.22** (tag `6e298462…`, 2026-11-22), pinned by archive and binary SHA-256 in the Hub image, CI and packaging | **0.1.23**, 2026-12-01, tag `v0.1.23` = commit `d2148434…` (unsigned); API generation 1 unchanged; `master` 29 commits ahead, unreleased | [HERDR-CORE-COMPARISON.md](../../../design/upstream/HERDR-CORE-COMPARISON.md):21-66 |
| herdr-app (desktop fork base) | **0.1.20** (`4db83ff8`) plus OpTermix changes | **0.1.21**, 2026-12-08, `4e6c8b3b…` (unsigned); 15 commits, 53 files since 0.1.20 | [HERDR-DESKTOP-COMPARISON.md](../../../design/upstream/HERDR-DESKTOP-COMPARISON.md):38-48 |
| Herdr TUI | not in any OpTermix product | 0.9.5, 2026-10-14 | same, section 5 |

Neither herdr-core nor herdr-app publishes GitHub releases; releases live only on the upstream
release server (HERDR-CORE-COMPARISON.md:53; HERDR-DESKTOP-COMPARISON.md:45).

## 2. How OpTermix obtains herdr-core today

| Path | Version | Checked by OpTermix |
|---|---|---|
| Hub image `core` stage | 0.1.22 | archive and binary SHA-256 (`deployment/self-host/Dockerfile:24-29`) |
| CI Linux and Windows jobs | 0.1.22 | archive SHA-256; binary SHA-256 in most jobs (`.github/workflows/ci.yml`, seven steps) |
| Windows release MSI and ZIP | 0.1.22 | zip SHA-256 only (`.github/workflows/release-windows.yml:44-50`) |
| Linux deb and tar.gz | 0.1.22 | binary SHA-256 and `--version` (`scripts/package-linux.py:143-160`) |
| Desktop, core found on disk | any from 0.1.11 | none (`src/hc.rs:291-294`) |
| Desktop "install it for me", and in WSL | **latest** | none by OpTermix (`src/core_bin.rs:239-258`, `src/wsl.rs:526-545`) |
| Desktop "Update herdr-core" | **latest** of generation 1 | none by OpTermix (`src/core_bin.rs:272-300`) |
| Hub and connector minimum | 0.1.22 | refuse older (`protocol/rea-protocol/src/wire_connector.rs:576`) |

Source: HERDR-CORE-COMPARISON.md:21-37. The three "latest" paths are the main upstream risk today.

## 3. herdr-core 0.1.22 → 0.1.23

20 commits, 71 files. Decisions over all change rows: 16 ADOPT, 8 ADAPT, 3 DEFER, 3 ALREADY PRESENT,
2 NOT APPLICABLE (HERDR-CORE-COMPARISON.md section 3; all twelve topics of master prompt section 7
covered in 3.1-3.12). Two ADAPT items block adoption:

| Change | Decision | Why it blocks | Proof needed |
|---|---|---|---|
| Kept terminals bring their program back through OSC 7577 resume after a reboot, crash or core stop; **no switch turns it off** (R6) | ADAPT (blocking) | every terminal the Hub and connector start is kept; OD-12 wants resume off by default | an OpTermix measure, test T4 |
| An implicitly started core builds PATH with the login shell's PATH first and the caller's folders last; on Windows the caller's PATH is dropped (R7) | ADAPT (blocking) | the bundled `hc` may lose to another `hc` on PATH | explicit start with an allow-listed environment, test T1 |

Security-relevant: environment isolation (removes a variable leak path) and the authenticated
resume report (token and SHA-256 MAC, 60 s window); no upstream security advisory is published
(HERDR-CORE-COMPARISON.md:157-166). Unreleased `master` work (size control, admin device network
with hosted relays, sandbox proxy) is DEFER until released; its relay work overlaps OpTermix's Hub
design and must be read again then (:168-177).

## 4. Integrity and origin of 0.1.23 (stage F, newly executed)

| Check | Result |
|---|---|
| Latest stable still 0.1.23 | PASS |
| SHA-256 of four archives (0.1.23 Linux x86-64, aarch64, Windows x86-64; 0.1.22 Linux x86-64) against the manifests | PASS |
| 0.1.22 archive and binary against the repository pins | PASS |
| Archive members safe; static file facts | PASS |
| Source tarball of `v0.1.23` names the tag commit | PASS |
| Signature, attestation, SBOM or provenance | none published: **FAIL as an origin check** |
| Authenticode on Windows `herdr-core.exe` | present (signer certificate valid 2026-11-30 to 2026-12-03, timestamp present); validity NOT CONFIRMED |
| Reproducible build comparison | **BLOCKED** (B2) |
| Execution tests T1-T6, W1 | **BLOCKED** (B1) |

Source: CORE-0.1.23-VERIFICATION.md:20-39. No binary was executed by any means (:7-10).

## 5. herdr-app 0.1.20 → 0.1.21

Decisions: 4 ADOPT, 2 ADAPT, 7 DEFER, 2 ALREADY PRESENT, 5 NOT APPLICABLE
(HERDR-DESKTOP-COMPARISON.md section 2.1). Notable: adopt the cargo-deny policy and two terminal
fixes; keep OpTermix's disabled updater (upstream's update modes are NOT APPLICABLE); DEFER the
size-control code, which needs a core feature only on unreleased core `master` and must be
reconciled with OpTermix's control lease. Expected conflicts are high in `src/terminal.rs`,
`src/window.rs`, `src/update.rs` and the built-in Settings screens (section 3); the last sync saw 39
conflicted files. Recommended: sync tag `v0.1.21`, not `master`, on an isolated branch after the
owner approves (section 4).

## 6. Compatibility matrix

From [UPSTREAM-COMPATIBILITY-MATRIX.md](../../../design/upstream/UPSTREAM-COMPATIBILITY-MATRIX.md)
section 1. COMPATIBLE only where a result is recorded or CI runs it.

| Upstream | Hub | Connector | Desktop Windows | Desktop Linux | Android | Web |
|---|---|---|---|---|---|---|
| core 0.1.22 (pinned) | COMPATIBLE | COMPATIBLE | COMPATIBLE | COMPATIBLE | COMPATIBLE | COMPATIBLE |
| core 0.1.23 (candidate) | UNTESTED | UNTESTED | UNTESTED | UNTESTED | UNTESTED | UNTESTED |
| core 0.1.11-0.1.21 | INCOMPATIBLE | INCOMPATIBLE | UNTESTED | UNTESTED | INCOMPATIBLE | INCOMPATIBLE |
| app 0.1.20 (fork base) | COMPATIBLE | COMPATIBLE | COMPATIBLE | COMPATIBLE | COMPATIBLE | COMPATIBLE |
| app 0.1.21 (candidate) | UNTESTED | UNTESTED | UNTESTED | UNTESTED | UNTESTED | UNTESTED |

The COMPATIBLE cells rest on recorded results of 2026-12-09 and 2026-12-10 (matrix section 2), not
on anything run in M11. On paper 0.1.23 keeps the protocol (same generation, same methods, one
optional event field `status_ms`); that is a reading of the diff, not a result.

## 7. Integration plan and decision

[UPSTREAM-INTEGRATION-PLAN.md](../../../design/upstream/UPSTREAM-INTEGRATION-PLAN.md) (design only):
one lock file `upstream/upstream-lock.toml` as the only source of upstream versions and hashes,
checked by `scripts/upstream-pins check` in CI; four workflows (daily monitor, owner-dispatched
compatibility run, reusable core integration tests, release validation); no floating `latest` in
any path (section 5); owner approval for every adoption, merge, release and live Hub upgrade
(section 4.5); rollback per failure point (section 4.6); a Settings › Updates › Runtime &
Dependencies page (section 6, board `V2-Admin-Updates`, `V2-Win-Settings-Updates`).

**Decision for M12:** keep herdr-core **0.1.22** as the shipped version. Build the lock, the
pinned install and update paths and the workflows first (M12-S1 to S3). Adopt 0.1.23 (M12-S4) only
after B1 is closed and T1, T4 and W1 pass with the chosen R6 and R7 measures; ship it only after B2
or the owner's written acceptance of an unverified origin
([ROADMAP-v2.md](../../../design/ROADMAP-v2.md):146-194). herdr-app 0.1.21: sync the tag on an
isolated branch after the owner's go-ahead, keeping the disabled updater.

## 8. Licences

herdr-core is public under Apache-2.0 (corrected from stage A's "closed"); the redistribution and
attribution obligations for renamed binaries and the About screens are in
[design/branding/LICENSE-ATTRIBUTION.md](../../../design/branding/LICENSE-ATTRIBUTION.md) sections
2-6. 0.1.23 archives carry `LICENSE` and `THIRD-PARTY-NOTICES` (CORE-0.1.23-VERIFICATION.md:124-127).

## 9. NOT CONFIRMED

- Every runtime behaviour of 0.1.23 (nothing executed).
- Validity of the Authenticode signatures; whether the 0.1.22 Windows exe is signed.
- Whether 404 answers for attestations and SBOM mean "none exists" or "not visible".
- Whether a rebuild of `v0.1.23` reproduces the published binaries.
- Which OpTermix measure keeps resume off by default.
- The PATH the Hub container's login shell gives its user, so whether `hc` in Hub terminals
  still resolves to the bundled core under 0.1.23 (CORE-0.1.23-VERIFICATION.md:361-374).

## 10. Final validation (2026-12-11)

Appended 2026-12-11 (local date; work 2026-12-10T21:33Z-22:26Z UTC) at branch HEAD `87eb49b4`.
**herdr-core 0.1.22 stays the baseline; 0.1.23 is not adopted.** No 0.1.23 binary was executed.
Sources: [CORE-0.1.23-VERIFICATION.md](evidence/stageF-core/CORE-0.1.23-VERIFICATION.md) section
"Final validation" (F0-F5), [staging-package/](staging-package/README.md),
[evidence/final-regression/REGRESSION-RESULTS.md](evidence/final-regression/REGRESSION-RESULTS.md).

### 10.1 What changed in the upstream picture

| Item | Before | Now |
|---|---|---|
| Authenticode of 0.1.23 `herdr-core.exe`, `conpty.dll`, `OpenConsole.exe` | present, validity NOT CONFIRMED | **valid**, checked offline three ways (signify, a standard-library script, OpenSSL): digest, signer signature, chain to the Microsoft Identity Verification root, timestamp, CRLs; signer `CN=herdr` |
| 0.1.22 Windows archive and exe | not downloaded | equal to the repository pins; the exe is signed by the same validated identity |
| Origin | hashes only | Windows files: a verified signing identity (that it is the upstream GitHub organization: NOT CONFIRMED); Linux files: still hashes only; reproducible build still **BLOCKED** (B2), procedure written |
| R6 (resume cannot be disabled) | no switch | still no switch in 0.1.23; resolution designed: the supported `shell` configuration plus a downstream adapter that keeps the resume token empty, without weaker directory permissions and without root; upstream patch description and issue draft written, **not filed** (owner choice OC-18); untested (T4) |
| R7 (PATH order) | explicit start proposed | confirmed as the resolution, with no SSH login variable in the start environment on Linux; untested (T1) |
| Unverified install, update and WSL paths | listed | nine paths re-read with exact lines and the check M12 must add to each (F4), including the Windows Authenticode check and ignoring `HERDR_RELEASES_URL` in release builds |
| Staging validation | plan only | portable package: test plan (T1-T6, W1, R6, R7, R1, Authenticode, rollback to 0.1.22), fixtures, integrity values, rollback tests, scripts guarded against the production host; never run |

### 10.2 Compatibility evidence for the pinned 0.1.22 (newly executed 2026-12-10, sandboxes)

The matrix of section 6 rested on recorded results. The final validation re-ran the
repository's own suites on the 0.12.0 code with the pinned 0.1.22 core:

| Component | Runs (REGRESSION-RESULTS.md section 3) | Result |
|---|---|---|
| Shared protocol against a real sandbox core 0.1.22 | P1, P2, P3 | PASS |
| Hub with its core | G1, E2E (53), S1-S10, S9 `lifetime-e2e` (gateway and core restarts) | PASS |
| Connector | C1 (one intermittent test FAIL, passes alone and in CI), CP, CH | PASS except C1 as recorded |
| Desktop Linux (vendored core first on PATH) | D1b (5 allow-listed failures), D2 | PASS (known) |
| Web | W1-W5 | PASS |
| Android | AN1b (JVM) | PASS; device tests not run |
| Desktop Windows | not run here (Linux host) | recorded CI result only |

So the "core 0.1.22 (pinned)" row of section 6 is now backed by results executed on 2026-12-10 for
Hub, connector, desktop Linux, web and Android JVM; the Windows column stays a recorded CI result.
The 0.1.23 row stays UNTESTED (execution BLOCKED, B1).

### 10.3 Decision

Unchanged from section 7: keep 0.1.22; build the lock, pinned paths and workflows first; adopt
0.1.23 only after B1 is closed and T1, T4 and W1 pass with the R6 and R7 measures, and ship it only
after B2 or the owner's written acceptance. The prepared M12 scope is
[M12-SCOPE.md](M12-SCOPE.md) (not started); the owner choices on staging (OC-7, OC-8), upstream
issues (OC-18) and the herdr-app 0.1.21 sync (OC-17) are in
[OWNER-DECISIONS-PENDING.md](OWNER-DECISIONS-PENDING.md) Part 3.

### 10.4 NOT CONFIRMED (updated)

- Every runtime behaviour of 0.1.23 (B1); Windows-native W1.
- Whether a rebuild of `v0.1.23` reproduces the published binaries (B2).
- OCSP status of the signer certificates; the ConPTY leaf CRL.
- That the validated "herdr" signing identity is the upstream GitHub organization.
- That the R6 adapter and the R7 explicit start behave as read from source; Windows coverage of R6.
- Whether `hc update` inside a terminal can replace the bundled core (F4 row 9).
- Resolved since section 9: the Authenticode signatures are valid (offline), and the 0.1.22
  Windows exe is signed.

## Closure (2026-12-11)

Owner decisions of 2026-12-11, given after reviewing the export at `3246d9c1`, are recorded in
[OWNER-DECISIONS-PENDING.md](OWNER-DECISIONS-PENDING.md) Part 5. M11 is accepted as **PARTIALLY
COMPLETE** (OC-5), not COMPLETE AND VERIFIED. Gates: **31 MET, 2 PARTIALLY MET** (4, 24), after the
owner accepted the new-name branding proofs as SKIPPED for M11 (OC-6;
[MILESTONE-11-ACCEPTANCE.md](MILESTONE-11-ACCEPTANCE.md) section "Closure"). B1 and B2 stay
BLOCKED and are M12-S4 release gates; B3 is CLOSED for the 39 rendered diagrams. No product code
changed; no test of the product was re-run for the closure. M12 is PREPARED, NOT STARTED.

Upstream decisions of 2026-12-11: herdr-core **0.1.22** stays the shipped baseline; 0.1.23 is not
adopted and is not executed on the production homelab. B1 needs dedicated disposable Linux and
Windows staging; B2 may run in ephemeral, secret-free CI and its provenance requirement is not
waived; a normal hosted runner is not approved staging for executing the candidate. R6 resume
safety and R7 executable resolution are mandatory gates. herdr-app 0.1.21 integration is optional
M12 work on an isolated branch after verifying the actual upstream version and establishing the
upstream lock, keeping OpTermix's updater restrictions (OC-17). R6 and R7 upstream issue drafts
for `herdrdev/herdr-core` are prepared for review and not filed ([upstream-issue-drafts/](upstream-issue-drafts/README.md));
the closure re-read upstream `master` (read-only): still no resume switch and no change to how
PATH is built.
