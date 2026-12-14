# Milestone 12 scope: Runtime Supply Chain Security, Upstream Integration & Backend Namespace Migration

**Status: PREPARED, NOT STARTED.** Written 2026-12-11 (local date; 2026-12-10T23:46Z UTC) for
section 14 of the owner's M11 final-validation prompt. Branch `milestone/m11-architecture`, read at
`75924e2f`. Nothing in this file authorizes work: M12 starts only on the owner's separate word.
No code was written and no test was run for this file. Every "Acceptance" and "Tests" line is a
requirement, not a result. Where a recorded result is cited, its date and source are given.

**Updated 2026-12-11 with the owner's M11 closure decisions** (owner decision, 2026-12-11): the
roadmap is the accepted development baseline (OC-19); M11 is accepted as PARTIALLY COMPLETE
(OC-5); B1 and B2 stay BLOCKED as M12-S4 release gates with the staging rules of OC-7 and OC-8;
the branding compatibility proofs run in M12 (OC-6); herdr-app 0.1.21 integration stays optional
(OC-17); upstream issue drafts are for review only (OC-18); build provenance and SBOM are part of
the canonical roadmap M12 text (correction item 8). Status stays **PREPARED, NOT STARTED**: M12
starts only after the M11 pull request is merged and the owner separately authorizes M12. The
decisions are listed in section 8; the starting checklist is in section 1.1.

The owner's decisions OD-1 to OD-12 are fixed inputs
([../../../design/ARCHITECTURE-DECISIONS.md](../../../design/ARCHITECTURE-DECISIONS.md):68-81).
The owner choices this scope depends on are listed in
[OWNER-DECISIONS-PENDING.md](OWNER-DECISIONS-PENDING.md) and cited here by their ids (Q, AR, OC).
Those that touch M12 were decided by the owner on 2026-12-11 (section 8); the ones still open are
marked "open" where they appear.

## 1. Starting conditions

| Condition | State on 2026-12-11 | Source |
|---|---|---|
| M11 accepted by the owner and merged by pull request | accepted as PARTIALLY COMPLETE (OC-5, 2026-12-11); one push and one pull request authorized (OC-4); **merge open**, never automatic | [ROADMAP-v2.md](../../../design/ROADMAP-v2.md):111 |
| The owner says "start M12" | not given; the final-validation prompt says "do not start M12 automatically"; the closure instructions (2026-12-11) keep M12 PREPARED, NOT STARTED until the owner separately authorizes it | prompt section 14; closure instructions section 10 |
| herdr-core **0.1.22** is the baseline | yes: pinned by archive and binary SHA-256 in the Hub image, CI and packaging | [MILESTONE-11-UPSTREAM-REPORT.md](MILESTONE-11-UPSTREAM-REPORT.md):14, :23-32 |
| B1 (0.1.23 execution tests) and B2 (reproducible build) | **BLOCKED**: no staging machine. Owner, 2026-12-11: both are **M12-S4 release gates**; B1 runs only in dedicated disposable Linux and Windows staging environments; B2 may run in ephemeral, secret-free CI (source build and provenance); a normal hosted runner is not approved staging for executing the candidate; B2 provenance is not waived (OC-7, OC-8) | [MILESTONE-11-BLOCKERS.md](MILESTONE-11-BLOCKERS.md):10-11 |
| Staging package for B1/B2 | written, never run (scripts only `bash -n` checked) | [staging-package/README.md](staging-package/README.md):3-9 |

M12 can start and ship on the 0.1.22 lock without B1 and B2. Only the adoption of 0.1.23 waits for
them (ROADMAP-v2.md:113-114, :169-170).

### 1.1 Starting checklist (owner decisions of 2026-12-11)

M12 starts only when every box below is ticked and recorded in the repository. None is ticked
on 2026-12-11.

- [ ] The M11 pull request is merged to `main` by the owner (OC-4, OC-5; never merged
      automatically).
- [ ] The owner separately authorizes the start of M12 in writing (closure instructions
      section 10).
- [ ] Root disk free space is rechecked on the build host before the first M12 heavy build, and
      again before each heavy build that follows (owner, storage decisions OC-9 to OC-15). Heavy
      jobs run one at a time through `scripts/heavy.sh`.
- [ ] herdr-core **0.1.22** is still the pinned, shipped baseline (archive and binary SHA-256 in the
      Hub image, CI and packaging; recorded on 2026-12-11 in
      [MILESTONE-11-UPSTREAM-REPORT.md](MILESTONE-11-UPSTREAM-REPORT.md):14, :23-32), re-read on the
      start day.
- [ ] Nothing adopts or executes herdr-core 0.1.23 on the production host. B1 and B2 stay BLOCKED
      and gate only M12-S4 (OC-7, OC-8).
- [ ] The existing stack is kept: Angular, Rust, GPUI, Kotlin, Ghostty, xterm.js, existing users,
      devices, sessions, machine identities, data and backward-compatible wire protocols
      (closure instructions section 10).

Not start conditions, but needed before specific M12 work: the owner's approval of the release
workflow permission change for provenance attestations (priority 4); the protected environment
for compatibility runs (priority 3); each release that changes a name (priorities 5, 6); dedicated
staging for B1 and an ephemeral, secret-free CI job for B2 (priority 8); the GitHub plan is applied
only after the M11 merge and the owner's separate apply authorization (OC-2).

## 2. Relation to ROADMAP-v2.md M12

The roadmap defines M12 at [ROADMAP-v2.md](../../../design/ROADMAP-v2.md):146-194 ("Upstream
runtime integration, backend rebranding and compatibility migration"), with slices M12-S1 to S8,
SEC-12, SEC-13 and the tests E2E-23 to E2E-25 ([GITHUB-PLAN.md](GITHUB-PLAN.md):118-130;
[GITHUB-DRY-RUN.md](GITHUB-DRY-RUN.md) section 2.5, M12 rows).

### 2.1 The nine priorities against the roadmap slices

| # | Owner's priority (prompt section 14) | Roadmap slice(s) |
|---|---|---|
| 1 | Secure all runtime acquisition paths | M12-S2 |
| 2 | Establish the upstream lock manifest | M12-S1 |
| 3 | Checksum verification and dependency scanning | M12-S3 (workflows), SEC-12 (scans) |
| 4 | SBOM and provenance records | SEC-12 (SBOM); provenance: in the roadmap's M12 scope, security and acceptance criteria since 2026-12-11 (correction item 8; ROADMAP-v2.md:156, :160, :168); see 2.2 row 2 |
| 5 | Backward-compatible `OPTERMIX_*` environment variables | M12-S5 (release R1, G4 step 1), M12-S6 (R2, G4 step 3) |
| 6 | User-facing backend branding | M12-S5 (G1, G10), M12-S6 (G2, `opx`) |
| 7 | Preserve protocol, pairing, session and installer compatibility | E2E-23, E2E-24, E2E-25; #27 desktop checks |
| 8 | Test the core candidate only in approved staging | M12-S4 (gated by B1 and B2 as release gates, OWN-05; staging rules of OC-7, OC-8) |
| 9 | Keep 0.1.22 until upgrade requirements pass | M12-S4 gate; "M12 can ship on 0.1.22" (ROADMAP-v2.md:113) |

### 2.2 Differences between this scope and ROADMAP-v2.md M12

| # | Difference | This scope | Roadmap |
|---|---|---|---|
| 1 | Title | the owner's title above | "Upstream runtime integration, backend rebranding and compatibility migration" (:146) |
| 2 | Provenance | build-provenance attestations for OpTermix's own release artifacts, and an upstream provenance record per pinned version (priority 4) | **Reconciled 2026-12-11 (correction item 8):** the roadmap's M12 scope, security and design acceptance criteria now carry SBOM and build provenance (:156, :160, :168); signing stays M30 (:801). The security gap file already says a provenance attestation "need not wait" for M30 ([SECURITY-GAP-ANALYSIS.md](../../../design/audit/SECURITY-GAP-ANALYSIS.md):383-384) |
| 3 | Order | acquisition paths first (owner's priority 1) | lock first (M12-S1), install paths depend on it (M12-S2). **Build order stays lock → paths**: the paths need the lock's hashes compiled in. The order of priorities is the order of importance, not of commits |
| 4 | Windows signature requirement | every Windows core OpTermix bundles or installs must carry a valid Authenticode signature of the pinned identity, besides the SHA-256 pins | not in the M12 text; added by the final validation ([EXECUTION-PLANE.md](../../../design/architecture/EXECUTION-PLANE.md) section 13; [UPSTREAM-INTEGRATION-PLAN.md](../../../design/upstream/UPSTREAM-INTEGRATION-PLAN.md):260-267) |
| 5 | R6 and R7 measures | concrete adapters: `unset OSC7577_TOKEN` in the three start builders, a wrapping `shell` setting for the Hub's core, audit of resume records; explicit core start without SSH login variables | "an OpTermix measure or an upstream change" (:116-117) |
| 6 | Environment variable fallback | `OPTERMIX_*` read first; the old `REA_*` names stay readable (Hub, Compose); `HERDR_*` stay read **unchanged** because upstream owns them; optional `OPTERMIX_HOME` alias of `HERDR_APP_HOME`. Exception for security: `HERDR_RELEASES_URL` is ignored in release builds (priority 1) | "`OPTERMIX_*` first with `REA_*` fallback" (:162-163); no mention of the `HERDR_RELEASES_URL` exception |
| 7 | herdr-app 0.1.21 sync | optional M12 work (OC-17, decided 2026-12-11): on an isolated branch, only after verifying the actual upstream version and establishing the upstream lock; OpTermix-specific updater restrictions kept | **Reconciled 2026-12-11:** listed in the roadmap M12 scope (:156) and section 10.2 |
| 8 | Unverified-path test | new staging test: can `hc update` inside a terminal replace the bundled core? ([CORE-0.1.23-VERIFICATION.md](evidence/stageF-core/CORE-0.1.23-VERIFICATION.md):657) | not listed |
| 9 | Roadmap items not among the nine priorities | kept as supporting work (section 4): M12-S7 Settings page, M12-S8 hand-run suites in CI, SEC-13, #27 | in scope (:151-156) |
| 10 | Branding compatibility proofs skipped in M11 | run in M12 (OC-6, decided 2026-12-11): E2E-25 and the group proofs of BRAND-MIGRATION-PLAN.md section 3 (priority 7) | **Reconciled 2026-12-11:** in the roadmap M12 design acceptance criteria (:168) |
| 11 | B2 waiver | B2 provenance is not waived (owner, 2026-12-11) | **Reconciled 2026-12-11:** the route "or the owner accepts it UNTESTED in writing" no longer applies to B2 (:114, :170) |

No roadmap item is dropped. No milestone is renumbered.

## 3. The nine priorities

Code locations are the lines read on 2026-12-11. Re-read each before editing; line numbers move.

### Priority 1. Secure all runtime acquisition paths

**Goal.** No OpTermix path installs, updates or bundles a herdr-core that OpTermix has not pinned
and verified. No script is piped to a shell. No floating `latest`.

**Work items** (the nine paths of [CORE-0.1.23-VERIFICATION.md](evidence/stageF-core/CORE-0.1.23-VERIFICATION.md) section F4, :645-657):

| # | Path and where it is today | Change |
|---|---|---|
| 1 | Desktop "Install herdr-core", Linux: `curl … install.sh \| sh` at `src/core_bin.rs:252` (function `:241-258`), triggered from `src/setup.rs:163-165` | download the lock's archive by its versioned URL; check archive and binary SHA-256 compiled in from the lock; extract by streaming; install into OpTermix's own folder |
| 2 | Same, Windows: `irm … install.ps1 \| iex` at `src/core_bin.rs:246-249` | as 1, plus Authenticode: status valid, signer `CN=herdr, O=herdr, L=Wilmington, ST=Delaware, C=US`, the identity EKU, chain to Microsoft Identity Verification Root CA 2020, a timestamp; refuse an unsigned exe (upstream may publish one) |
| 3 | Same, inside WSL: `src/wsl.rs:526-545` (pipe at `:531`), reached from `src/core_bin.rs:243-245` | fetch and check the pinned Linux archive on the Windows side, copy it into the distro, check `sha256sum` again inside WSL before the first run (Linux binaries carry no signature, so the hash pin is the check) |
| 4 | Desktop "Update herdr-core": `hc update --json [--version X]` at `src/core_bin.rs:281-285` (function `:275-300`); triggers `src/setup.rs:167-169`, `src/window.rs:4171-4177`, `src/update.rs:240-251` | packaged builds: no network update of the core; the core changes only with an OpTermix release. If a button stays, it installs exactly the lock's file through paths 1-2 |
| 5 | Core update after an app update: `src/update.rs:600-612`, called at start from `src/main.rs:217-221`; target from `latest_core()` reading an unauthenticated `latest.json` (`src/update.rs:224-226`, `curl` at `:368-371`) | remove in packaged builds; the target comes from the compiled lock, never from `latest.json` |
| 6 | `checks_core()` at `src/update.rs:130-131`; `HERDR_RELEASES_URL` honoured at `src/core_bin.rs:242` and `:334` | ignore `HERDR_RELEASES_URL` in release builds; release validation fails if a shipping build sets `HERDR_APP_RELEASE` without the pinned path |
| 7 | macOS bundle completion `src/core_bin.rs:301`, `:321-352` | not shipped (no macOS build); the same pinning before any macOS build |
| 8 | Windows packaging: `.github/workflows/release-windows.yml:44-50`, `packaging/windows/build-msi.ps1:40-41`, `:54-55` check the zip hash only | add the exe SHA-256 (0.1.22: `9ad0b288…070f7b`) and the Authenticode check of path 2 before packaging |
| 9 | Any terminal: a person or agent runs `hc update` against the bundled core | NOT CONFIRMED whether it can replace the bundled core (Hub image folder owned by root, `deployment/self-host/Dockerfile:37-39`; MSI folder permissions). Add a staging test (priority 8) |

**Acceptance.**
1. Release validation ([UPSTREAM-INTEGRATION-PLAN.md](../../../design/upstream/UPSTREAM-INTEGRATION-PLAN.md):215-226 items 1-4) fails on any floating source in shipping code: `/core/latest.json`, `install.sh | sh`, `install.ps1 | iex`, `hc update` without an exact version.
2. Paths 1-3 refuse a tampered archive and a tampered binary and leave nothing in the core folder.
3. Path 2 and packaging refuse an exe with no signature, a broken signature, or another signer.
4. A packaged build makes no network request for a core update.
5. `HERDR_RELEASES_URL` has no effect in a release build.

**Tests** (all with 0.1.22 artifacts; no 0.1.23 needed). Unit tests for the verifier (good hash,
bad archive hash, bad binary hash, truncated archive, path traversal in the archive). An
integration test with a local fixture server that serves a tampered archive. A Windows CI test of
the Authenticode check on the pinned 0.1.22 `herdr-core.exe`, which is signed by the same
validated identity (recorded 2026-12-10 UTC, CORE-0.1.23-VERIFICATION.md F0, :400), and on a copy
with the signature removed (method recorded in F1). A release-validation job run on a draft.

**Rollback.** Revert the change and reinstall the previous OpTermix release; no persistent state
changes. A core already installed in the person's folder by an earlier release is still found on
disk (`src/hc.rs:291-294` reads a minimum; see priority 2 for the new minimum).

**Depends on.** Priority 2 (the lock's hashes). Owner choice: keep or remove the desktop's
"Update herdr-core" button in packaged builds (F4 row 4; recommended: remove). Not on B1 or B2.

### Priority 2. Establish the upstream lock manifest

**Goal.** One file, `upstream/upstream-lock.toml`, is the only source of every upstream version,
commit, hash and signature requirement. Everything else is generated from it or checked against it.

**Work items.**

| Item | Where it is today | Change |
|---|---|---|
| Lock file and layout | does not exist (`upstream/` absent) | create as designed: [UPSTREAM-INTEGRATION-PLAN.md](../../../design/upstream/UPSTREAM-INTEGRATION-PLAN.md) sections 2-3 (:32-141): per target the versioned URL, archive and binary SHA-256, upstream commit, `api_generation`, `min_supported`, signature requirement (Windows: Authenticode identity; Linux: "unsigned"), provenance status (reproducible build: not done), herdr-app fork base `4db83ff8…` (`NOTICE.md:12`), `last_checked` |
| `scripts/upstream-pins write` / `check` | does not exist | generate or check every shipping pin |
| Core version literals | `0.1.22` appears in 65 tracked files outside `docs/`, `design/`, `vendor/`, `CHANGELOG.md` (`git grep -c`, 2026-12-11); shipping pins: `deployment/self-host/Dockerfile:26-29`; `.github/workflows/ci.yml:107-115` and the other fetch steps ([TECHNICAL-DEBT.md](../../../design/audit/TECHNICAL-DEBT.md):154); `.github/workflows/release-windows.yml:44-50`; `packaging/windows/build-msi.ps1:19-20`; `scripts/package-linux.py` (`CORE_VERSION`); `protocol/rea-protocol/src/wire_connector.rs:576` (`MIN_CORE_VERSION`) | generated by or checked against the lock (Dockerfile `ARG`, workflow `env`, script variables). Test data that names `0.1.22` may stay literal |
| Desktop minimum | `distribution/core-version` says `0.1.11`, read at `src/hc.rs:291-294` | generated from the lock's `min_supported` (0.1.22), the same as Hub and connector |
| Hand-written upstream records | `docs/UPSTREAM-SYNC.md:3-5`, `NOTICE.md:12-14`, `packaging/windows/build-msi.ps1:112-118` | generated or checked |

**Acceptance.** `scripts/upstream-pins check` runs in CI and fails when any shipping pin differs
from the lock (test: change one literal on a branch, the job fails). The lock changes only by a
reviewed pull request (UPSTREAM-INTEGRATION-PLAN.md:229-235).

**Tests.** CI job for the check; a negative test per generated file kind.

**Rollback.** The lock is data; revert the commit. `scripts/upstream-pins check` proves every pin
is back (UPSTREAM-INTEGRATION-PLAN.md:242).

**Depends on.** Nothing blocked. Compatibility note: raising the desktop minimum from 0.1.11 to
0.1.22 makes a desktop refuse an older core it finds on disk; the desktop must then offer the
pinned install of priority 1. The matrix lists cores 0.1.11-0.1.21 as UNTESTED on the desktop
([MILESTONE-11-UPSTREAM-REPORT.md](MILESTONE-11-UPSTREAM-REPORT.md):89).

### Priority 3. Checksum verification and dependency scanning

**Goal.** Every upstream download is verified against the lock in every workflow; upstream changes
are detected daily (OD-10, ARCHITECTURE-DECISIONS.md:79); every dependency ecosystem is scanned
with a failing gate.

**Work items.**

| Item | Today | Change |
|---|---|---|
| Upstream workflows | none (`.github/workflows/` holds `ci.yml`, `release-windows.yml`) | `upstream-monitor.yml` (daily, read-only, opens one issue), `upstream-compatibility.yml` (owner dispatch, protected environment, draft PR), `core-integration-tests.yml` (reusable), `release-validation.yml` (UPSTREAM-INTEGRATION-PLAN.md:142-226). Actions pinned by commit SHA as today, token `contents: read` by default |
| Archive and binary checks in CI | archive and binary in most jobs (`ci.yml:112-115`, `:530-533`); Windows release checks the zip only (`release-windows.yml:48-49`) | archive **and** binary everywhere, values from the lock; Windows exe also Authenticode |
| Desktop Rust lockfile audit | warning only (`ci.yml:652-657`); 19 advisories recorded 2026-11-28 ([SECURITY-GAP-ANALYSIS.md](../../../design/audit/SECURITY-GAP-ANALYSIS.md):374) | blocking, with a written exception list (each entry: advisory, reason, expiry, owner approval) |
| Hub, connector, protocol lockfiles; web | blocking `cargo audit` (`ci.yml:636-650`); `npm audit --audit-level=high` (`ci.yml:659`) | keep |
| `bun.lock`, Android, OS packages, built image | no scan (SGA:374); Android has no Gradle lockfile or verification metadata (SGA:365) | add scans; add a Gradle lockfile and `verification-metadata.xml`; scan the built Hub image. The scanner is **not chosen** (none present today, SGA:374): a choice for M12 |
| Base images | pinned by tag, not digest: `deployment/self-host/Dockerfile:6,13,24,31`; `deployment/self-host/compose.yaml:77` | pin by digest; the monitor reports new digests |

**Acceptance.** A known-vulnerable fixture fails the gate of each ecosystem
([THREAT-MODEL.md](../../../design/security/THREAT-MODEL.md) section 8, dependency row); the monitor
raises an alarm when a published manifest for the pinned version no longer matches the lock
(UPSTREAM-INTEGRATION-PLAN.md:154-155); images by digest.

**Tests.** CI runs on fixtures; one dry dispatch of the monitor; the compatibility workflow run on
a test branch with a candidate that fails one cell (E2E-24, ROADMAP-v2.md:180-186).

**Rollback.** Workflows can be disabled without a code rollback. A wrong block becomes an exception
entry with an expiry, approved by the owner. Compatibility runs never touch `main` (draft PR only).

**Depends on.** Priority 2. Owner: approve the protected environment for compatibility runs
(UPSTREAM-INTEGRATION-PLAN.md:229-235). OC-8 (decided 2026-12-11): a normal hosted runner is not
approved staging for executing a candidate; hosted jobs only verify, never execute it.
Not on B1/B2 for 0.1.22.

### Priority 4. SBOM and provenance records

**Goal.** Every shipped artifact has an SBOM and a verifiable statement of where and from what it
was built; every pinned upstream version has a provenance record that says honestly what is and
is not proven.

**Work items.**

| Item | Today | Change |
|---|---|---|
| SBOM (canonical roadmap M12 text since 2026-12-11, correction item 8) | none (SGA:376; only `THIRD-PARTY-NOTICES`) | one SBOM per shipped artifact: MSI, ZIP, deb, tar.gz, APK, Hub image (SGA:380-381). Format (CycloneDX or SPDX) to be chosen |
| OpTermix build provenance | none; no attestation step (SGA:377); releases unsigned, `SHA256SUMS` on the same page proves integrity only (SGA:375) | a build-provenance attestation per artifact in the release workflows. Needs extra workflow permissions (today `release-windows.yml:12-13` `contents: read`, `:80-81` `contents: write` for the draft): owner approval. Linux packages are built in `ci.yml:134-150`; whether they are published from CI is NOT CONFIRMED |
| Upstream provenance record | prose in reports | per pinned version, in the lock and `upstream/reports/`: archive and binary hashes; Windows Authenticode result (0.1.22 and 0.1.23 exe: PASS offline, recorded 2026-12-10 UTC, CORE-0.1.23-VERIFICATION.md:396-404); Linux: no signature exists; upstream SBOM or attestation: none found (404; meaning NOT CONFIRMED); reproducible build: BLOCKED (B2) |
| Reproducible build of the candidate | BLOCKED (B2) | procedure ready ([staging-package/TEST-PLAN.md](staging-package/TEST-PLAN.md) R1, :278 onwards; comparison by SHA-256 and GNU build id on Linux, by the Authenticode PE digest on Windows) |

**Acceptance.** Release validation fails when any artifact lacks its SBOM or attestation; the
attestation verifies with a documented command against the release's commit; the upstream record
for 0.1.22 states each item as proven, not proven, or blocked. Signing stays M30 (ROADMAP-v2.md:801).

**Tests.** Release-validation run on a draft release; SBOM content check (the bundled core and the
lockfile packages appear with versions).

**Rollback.** Remove the steps; artifacts are unchanged.

**Depends on.** Priority 3 (release validation). Owner: the workflow permission change. B2 only for
the 0.1.23 record: it may run in ephemeral, secret-free CI (source build and provenance
verification, OC-7 and OC-8, decided 2026-12-11); B2 provenance is not waived, so there is no
written-acceptance route for an unproven origin.

### Priority 5. Backward-compatible `OPTERMIX_*` environment variables

**Goal.** New `OPTERMIX_*` names work everywhere a setting is read today, and every existing
`.env`, CasaOS file and script keeps working unchanged.

**Work items** ([BRAND-MIGRATION-PLAN.md](../../../design/branding/BRAND-MIGRATION-PLAN.md) G4, :70-86;
inventory [BRAND-NAMESPACE-INVENTORY.md](../../../design/branding/BRAND-NAMESPACE-INVENTORY.md) section 7):

| Step | Release | Where | What |
|---|---|---|---|
| 1 | R1 | the helper `env()` at `gateway/src/config.rs:61`, used by 17 of the 20 Hub settings (`config.rs:147-180`); three direct reads at `gateway/src/main.rs:196` (`REA_GW_LOG`), `:221` (`REA_GW_ALLOW_ROOT`), `:245` (`REA_GW_LOG_SETUP_TOKEN`) | read `OPTERMIX_HUB_<X>` first, then `REA_GW_<X>` / `REA_HUB_<X>`; both set and different: refuse to start naming both; log once which was used; error texts name the new variable "(or the old …)"; the web hint "Set by REA_HUB_NAME" (`web/src/app/pages/settings.html:88`) names the one used |
| 2 | R1 | Compose files | keep `REA_*`; nested defaults like `${OPTERMIX_UID:-${REA_UID:-10001}}`: NOT CONFIRMED, test on the pinned Compose version first |
| 3 | R2 | docs, `.env.example`, `compose.yaml`, CasaOS file, `install.sh` | switch to `OPTERMIX_*`; `install.sh` offers to rewrite an existing `.env`, with a backup copy, never without asking |
| — | R1 (optional) | `crates/optermix-migrate/src/lib.rs:77` reads `HERDR_APP_HOME` (desktop and connector) | add `OPTERMIX_HOME` as an alias with the same both-set rule |
| — | — | `HC_*` (core's) and `HERDR_*` (upstream's) | **kept and read as today** (owner decision 6 of M09, BRAND-NAMESPACE-INVENTORY.md:126-128); exception: `HERDR_RELEASES_URL` ignored in release builds (priority 1) |

**Acceptance.** G4 proofs (BRAND-MIGRATION-PLAN.md:160): Hub unit tests for only old, only new,
both equal, both different (refusal); the upgrade drill with a `.env` holding only `REA_*` (the
live tile's state), only `OPTERMIX_*`, and both: same `hub_id`, same settings in effect.

**Tests.** `gateway/src/config.rs` tests; an environment option added to
`scripts/m10-upgrade-drill.sh`, run on a copied fixture, never the live Hub.

**Rollback.** Old names stay readable, so reverting R1 leaves every `REA_*` setup working. Risk on
rollback after R2: a `.env` already rewritten to `OPTERMIX_*` is ignored by a pre-R1 release; the
backup copy that step 3 keeps restores it. The release notes must say so.

**Depends on.** Owner approval of each release that changes a name (BRAND-MIGRATION-PLAN.md:28-29).
Owner choices for later: `REA_*` removal (not before 1.0) and "new settings only as
`OPTERMIX_HUB_*`" (OC-20). Not on B1/B2.

### Priority 6. User-facing backend branding

**Goal.** What people and agents read says OpTermix; upstream credits stay where provenance and
licence need them.

**Work items** (BRAND-MIGRATION-PLAN.md G1, G2, G10; inventory section 16):

| Item | Where today | Release |
|---|---|---|
| CLI help that names `herdr-app` | `src/main.rs:51-65` | R1 (with G1) |
| CLI and agent messages that say "Herdr" for this app | `src/control.rs:55,141,144`; `src/commands.rs:102`; `src/wsl/write-text.sh:19` | R1 |
| Agent guide written into the person's home | `defaults/AGENTS.md` (title "# Herdr app", line 1) | R1, where it means this app |
| Notices title "Herdr third-party notices" | `scripts/notices.ts:48`; checked by `tests/notices.rs:91-92` | R1, file regenerated |
| About screens and notices | per [LICENSE-ATTRIBUTION.md](../../../design/branding/LICENSE-ATTRIBUTION.md) | R1 |
| Name check for plain "Herdr" in user-visible strings, with an allow-list for upstream credits | `scripts/name-check.mjs` (old-name pattern at `:30`) | R1 |
| Internal crate and package renames (no persisted state) | G1 | R1 |
| Program names `optermix-desktop` with the `optermix` link, and the `opx` CLI | G2 | R2 |
| Kept on purpose | upstream credits (`defaults/frame/settings/main.js:1080-1082`, "Not an official … release"), layout names, updater toasts of the disabled updater | — |

**Acceptance.** G2 proofs (BRAND-MIGRATION-PLAN.md:158): after upgrading, old and new program names
start the same build; `--version` parsers accept both prefixes; the extended name check passes;
the notices test passes on the regenerated file.

**Tests.** Existing CI jobs build every workspace with `--locked` (G1); `scripts/test_linux_packaging.py`;
the M09 harnesses (priority 7).

**Rollback.** Text changes revert cleanly; renamed programs keep their old names as links until
1.0 (G3), so a revert leaves both working.

**Depends on.** Owner approval per release; priority 7's harness extensions.

### Priority 7. Preserve protocol, pairing, session and installer compatibility

**Goal.** No existing installation, paired device, key, session or volume breaks because of M12.

**Never renamed for branding** (BRAND-MIGRATION-PLAN.md rule 3, :16-20; G7-G9): subprotocols
`rea-connector.v1`, `rea-sync.v1`, `rea-terminal.v2`, `rea-mobile.v1` (announced in
`GET /api/v2/hub`, `gateway/src/api_v2.rs:266`); signed-string contexts; auth schemes; the session
cookie; browser storage keys; key-store attributes; core session names; the Hub's data files and
identity key; the MSI UpgradeCode (`packaging/windows/OpTermix.wxs:24`); the Android application
id; the CasaOS app id, Compose project and volume names (kept unless the owner runs the G7 drill,
OC-20); the container user and its home volume (`deployment/self-host/compose.yaml:61`). The
connector's minimum core stays 0.1.22 (`protocol/rea-protocol/src/wire_connector.rs:576`).

**Work items.** Extend the existing harnesses per group (BRAND-MIGRATION-PLAN.md:154-164):
`scripts/m09/upgrade.sh` (Linux), `scripts/m09/upgrade.ps1` (Windows), the CI upgrade jobs
(`.github/workflows/ci.yml:661-886`), `scripts/m10-upgrade-drill.sh` (Hub image on a copied
fixture). The harness version patterns accept only `0.x` (`scripts/m09/upgrade.sh:63`,
`scripts/m09/upgrade.ps1:44`, `ci.yml:722`, `:863`): fix before any release named 1.0.

**Acceptance.** The backend branding compatibility proofs skipped in M11 run and pass here (OC-6,
decided 2026-12-11): E2E-25 and the group proofs of
[BRAND-MIGRATION-PLAN.md](../../../design/branding/BRAND-MIGRATION-PLAN.md) section 3.
E2E-23, E2E-24, E2E-25 as written in ROADMAP-v2.md:172-194: settings files
byte-identical except named fields; kept terminals survive; same `hub_id` and identity-key bytes;
owner session valid; paired desktop and phone reconnect without re-pairing; one installed product
entry (MSI and Linux); old and new program names start the same build.

**Tests.** The harnesses above, from 0.8.0 and from 0.12.x installs, in their own sandboxes.
Last recorded outcomes: `upgrade.sh` 93/0 and `upgrade.ps1` 26/0 (recorded 2026-12-08),
`m10-upgrade-drill.sh` 23/0 for 0.11.0 → 0.12.0 (recorded 2026-12-10)
(BRAND-MIGRATION-PLAN.md section 3). None was run for this file.

**Rollback.** Reinstall the previous release (the 0.11.0 ↔ 0.12.0 drill recorded both directions,
2026-12-10, `docs/MILESTONE-10-PLAN.md:893`); for the Hub, the previous image, which `install.sh`
never overwrites (UPSTREAM-INTEGRATION-PLAN.md:244).

**Depends on.** No owner decision beyond each release's approval; not on B1/B2. A new protocol
version is not planned in M12; if one became necessary, the G9 old/new matrix applies.

### Priority 8. Test the core candidate only in approved staging

**Goal.** herdr-core 0.1.23 (or any later candidate) is executed only on a dedicated staging
machine (OD-12), never on the production host, and adopted only when its tests pass.

**Work items.**

| Item | Where | State |
|---|---|---|
| Staging package: G0, I1, AU, W1, T1-T6, R6, R7, R1, rollback RB-0 to RB-4 | [staging-package/](staging-package/README.md), [TEST-PLAN.md](staging-package/TEST-PLAN.md):25-43, [ROLLBACK-TESTS.md](staging-package/ROLLBACK-TESTS.md) | written; scripts guarded (`scripts/guard.sh`: `STAGING_CONFIRMED=1`, hostname deny list, refuses uid 0 and production paths); never run |
| R6 adapter, layer A: start commands begin with `unset OSC7577_TOKEN;` | the three `in_shell` builders: `gateway/src/registry.rs:75`, `connector/src/agents.rs:196`, `src/remote_shell.rs:15` | design ([EXECUTION-PLANE.md](../../../design/architecture/EXECUTION-PLANE.md) section 13) |
| R6 adapter, layer B: a wrapping `shell` setting in the Hub core's own config | the Hub's `home` volume (`deployment/self-host/compose.yaml:61`) | design; whether 0.1.22 accepts the same `shell` key is NOT CONFIRMED (the key was read from the 0.1.23 source) |
| R6 adapter, layer C: audit events for resume records and resumed programs | Hub and connector | design |
| R7 adapter: explicit `<absolute hc> server start` with an allow-listed environment, `SSH_CONNECTION`, `SSH_CLIENT`, `SSH_TTY` removed; the Hub passes `PATH` in its own `terminal.run` | Hub start, connector, desktop | design (CORE-0.1.23-VERIFICATION.md:566-587) |
| New staging test: can `hc update` in a terminal replace the bundled core? | add to TEST-PLAN.md | from F4 row 9 |
| Upstream issues for an R6 switch and the R7 start behaviour | drafts at CORE-0.1.23-VERIFICATION.md:608-630 | OC-18 (decided 2026-12-11): drafts prepared for the owner's review; never published automatically |

**Acceptance.** [EXECUTION-PLANE.md](../../../design/architecture/EXECUTION-PLANE.md):252-257 items 1-2
(T1: bundled `hc` wins against a decoy on desktop Linux, desktop Windows and the Hub image; T4:
resume off for Hub- and connector-started programs); every row marked "gate" in TEST-PLAN.md:27-43
PASS on the staging machine with evidence copied off before the snapshot is restored; the owner
accepts the results. Before 0.1.23 ships: B2 closed (provenance not waived, owner 2026-12-11);
R6 resume safety and R7 executable resolution passed as mandatory gates; the R6 residual risk and
AR-6 decided with test evidence (OWNER-DECISIONS-PENDING.md Part 2; architecture approval is not
risk acceptance).

**Tests.** The staging package, run only in the dedicated disposable Linux and Windows staging
environments (OC-7), plus `core-integration-tests.yml` jobs on hosted runners only for steps that
do not execute the candidate (OC-8, decided 2026-12-11). The adapter code itself is regression-tested on 0.1.22 in CI (layer A
is a no-op there; the explicit start must not change today's behaviour).

**Rollback.** Snapshot restore of the staging machine (RB-0); core binary, Hub image, desktop and
state rollback to 0.1.22 (RB-1 to RB-4). In the product: the lock goes back to 0.1.22 by a revert.

**Depends on.** **B1** (dedicated disposable Linux and Windows staging, OC-7, OWN-05), **B2**
(ephemeral, secret-free CI allowed; not waived; OC-7, OC-8), R6 and R7 as mandatory gates, the R6
residual decision, AR-6. Windows: layer A and B do not cover PowerShell
(CORE-0.1.23-VERIFICATION.md:561-563), so 0.1.23 on Windows also needs the upstream switch or its
own design.

### Priority 9. Keep the 0.1.22 runtime until the upgrade requirements pass

**Goal.** Every M12 release and the live Hub keep herdr-core 0.1.22 until priority 8 is complete
and the owner approves the change.

**Work items.** The lock pins 0.1.22 (priority 2). Release validation asserts that every artifact
bundles the 0.1.22 binary (Linux `b8a6ed37…f619f`, `deployment/self-host/Dockerfile:29`; Windows exe
`9ad0b288…070f7b`, CORE-0.1.23-VERIFICATION.md:656). The compatibility matrix keeps 0.1.22 COMPATIBLE
on recorded results and 0.1.23 UNTESTED until staging results exist
([MILESTONE-11-UPSTREAM-REPORT.md](MILESTONE-11-UPSTREAM-REPORT.md):85-95). No live Hub upgrade
from M12 without the owner's separate go-ahead after tests and a backup
(UPSTREAM-INTEGRATION-PLAN.md:229-235).

**Acceptance.** Release validation green on every M12 release with the 0.1.22 hashes. No path of
priority 1 can fetch another version.

**Tests.** The release-validation job; E2E-23 (upgrade without destructive changes) run on 0.1.22
across an OpTermix version change.

**Rollback.** Not applicable: this priority is the rollback position.

**Depends on.** Nothing blocked.

## 4. Supporting work from the roadmap (not among the nine priorities)

| Work | Source | Note |
|---|---|---|
| M12-S7 Settings › Updates › Runtime & Dependencies | UPSTREAM-INTEGRATION-PLAN.md section 6 (:269-291); boards `V2-Admin-Updates`, `V2-Win-Settings-Updates` | reads the lock and OpTermix's own published matrix; never contacts upstream servers |
| M12-S8 hand-run Hub and desktop suites into CI | [evidence/final-regression/SECURITY-SUITES-CI-PLAN.md](evidence/final-regression/SECURITY-SUITES-CI-PLAN.md) section 4 (:147-153) | ten of the twelve Hub suites ran PASS on 2026-12-10 UTC (recorded, REGRESSION-RESULTS.md:18-21); `ssh-e2e` and `agents-e2e` need a decision (OC-20) |
| Test fixes found by the regression run | REGRESSION-RESULTS.md:204; SECURITY-SUITES-CI-PLAN.md:137 | the timing-sensitive connector test waits for `arbiter_settled`; `scripts/api-lock.test.ts` needs its dev dependency (REGRESSION-RESULTS.md section 4.4) |
| SEC-13 decision on open item 27(h) | SECURITY-GAP-ANALYSIS.md:64; `docs/MILESTONE-08-SECURITY-REPORT.md:323` | a repository's config can run a program at a non-dot path when Files and Git are both on |
| #27 uninstall, DPI and reboot checks | GITHUB-PLAN.md:48 | touched by the program renames of R1 and R2 |
| herdr-app 0.1.21 integration (optional) | HERDR-DESKTOP-COMPARISON.md:102-110 | OC-17 (decided 2026-12-11): on an isolated branch, only after verifying the actual upstream version (tag, not `master`) and establishing the upstream lock (priority 2); OpTermix-specific updater restrictions kept (disabled updater) |
| R6 and R7 upstream issue drafts | CORE-0.1.23-VERIFICATION.md:608-630 | OC-18 (decided 2026-12-11): prepared for the owner's review; never published automatically |
| Build provenance and SBOM | priority 4; ROADMAP-v2.md M12 (:156, :160, :168) | canonical roadmap M12 work since 2026-12-11 (correction item 8) |

## 5. What could start while B1 and B2 stay blocked

Every row below still needs the owner's **separate** approval to start M12 (prompt section 14;
ROADMAP-v2.md:111). "Can start" means: no dependency on B1, B2 or on executing an unsigned upstream
binary.

| Can start after a separate owner approval | Must wait |
|---|---|
| Priority 2: the lock file and `scripts/upstream-pins` | adopting 0.1.23 in the lock (M12-S4): B1, T1/T4/W1 PASS, R6 residual and AR-6 decided |
| Priority 1: pinned install, update, WSL and packaging paths with 0.1.22, including the Authenticode check tested on the signed 0.1.22 exe | shipping 0.1.23: B2 closed (provenance not waived, owner 2026-12-11) |
| Priority 3: monitor (read-only), release validation, checksum steps, dependency scans, image digests | compatibility runs that **execute** a candidate: never on a normal hosted runner (OC-8, decided 2026-12-11); only in the dedicated staging of OC-7 |
| Priority 4: SBOMs and OpTermix provenance attestations (after the owner approves the workflow permission change); the 0.1.22 provenance record | the 0.1.23 reproducible build record (B2; it may run in ephemeral, secret-free CI, OC-7 and OC-8, decided 2026-12-11) |
| Priority 5: `OPTERMIX_*` reading in the Hub (R1) with tests and the drill on a fixture | R2 template switch: after R1 shipped and the owner approves R2 |
| Priority 6: R1 text, notices, About screens, name-check extension, internal renames | R2 program renames and `opx`: after R1 |
| Priority 7: harness extensions and E2E-25 in sandboxes (the branding proofs of OC-6) | any live CasaOS or Hub change: separate owner go-ahead each time |
| Priority 8: R6 layer A and C code and the R7 explicit-start code, regression-tested on 0.1.22; adding the F4 row 9 test to the staging plan | every execution test T1-T6, W1 and the F4 row 9 test: dedicated staging machine (B1) |
| Priority 9: release validation pinned to 0.1.22 | live Hub upgrade to any new core: owner, after tests and a backup |
| M12-S7, M12-S8, SEC-13, #27, test fixes; the R6 and R7 upstream issue drafts for review (OC-18) | publishing upstream issues: never automatically (OC-18); herdr-app 0.1.21 integration: after the upstream version check and the lock (OC-17); GitHub issue creation: after the M11 merge and separate apply authorization (OC-2) |

## 6. Out of scope for M12

PostgreSQL, tenants and roles (M13-M14); the vault (M15); connector relay and headless agents
(M16); anything recorded (M19); store signing (M30). Nothing in M12 changes the live Hub's data.

## 7. Operating rules carried into M12

- One heavy build or test at a time on the homelab host, through `scripts/heavy.sh`; test shells
  with `HISTFILE=` set; sandboxes never touch the live Hub, its data folder or its container.
- No unsigned upstream binary runs on the production host (OD-12); 0.1.23 is not adopted or
  executed on the production host (owner, 2026-12-11).
- Root disk free space is rechecked before each heavy build (owner, 2026-12-11).
- Fix first, push once: every push starts all CI workflows.
- Each release that changes a name, each live change and each GitHub write needs the owner's word.

## 8. Owner decisions of 2026-12-11 applied in this scope

Source: owner decision, 2026-12-11 (M11 closure instructions, sections 1, 4, 6, 7 and 10). Written
as decided.

| Id | Decision | Where in this file |
|---|---|---|
| OC-19 | ROADMAP-v2 is accepted as the development baseline, subject to the owner's corrections (applied 2026-12-11) | header; section 2 |
| OC-5, OC-4 | M11 accepted as PARTIALLY COMPLETE; one controlled push and one pull request; the pull request is not merged automatically | section 1, 1.1 |
| OC-6 | the new backend branding compatibility proofs, SKIPPED in M11, run in M12 | priority 7; section 2.2 row 10; section 5 |
| OC-7, OC-8 | B1 needs dedicated disposable Linux and Windows staging environments; ephemeral, secret-free CI may perform the B2 source build and provenance verification; a normal hosted runner is not approved staging for executing the candidate; B2 provenance is not waived; R6 resume safety and R7 executable resolution remain mandatory gates. B1 and B2 stay BLOCKED and are M12-S4 release gates | section 1; priorities 3, 4, 8; section 5 |
| OC-17 | herdr-app 0.1.21 integration stays optional M12 work on an isolated branch, after verifying the actual upstream version and establishing the upstream lock; OpTermix-specific updater restrictions are kept | section 2.2 row 7; section 4 |
| OC-18 | the upstream R6 and R7 issue drafts are prepared for review; they are not published automatically | priority 8; sections 4, 5 |
| Correction item 8 | M12 build provenance and SBOM requirements are part of the canonical roadmap | sections 2.1, 2.2; priority 4; section 4 |
| Storage (OC-9 to OC-15) | root disk usage is rechecked before M12 heavy builds; no destructive cleanup without separate approval | section 1.1; section 7 |
| Closure section 10 | M12 stays PREPARED, NOT STARTED; this file is the initial implementation specification after M11 is merged and the owner separately authorizes M12; the pinned 0.1.22 runtime stays until every candidate upgrade requirement is met | header; section 1.1; priority 9 |

## 9. NOT CONFIRMED

- Whether 0.1.22 accepts the `shell` configuration key used by R6 layer B.
- Whether `hc update` inside a terminal can replace the bundled core (F4 row 9).
- Whether Compose supports nested defaults for the `OPTERMIX_*`/`REA_*` fallback (G4 step 2).
- Whether Linux packages are published from CI (they are built in `ci.yml:134-150`).
- Which scanner and SBOM format M12 will use: not chosen.
- Whether a 404 for upstream attestations and SBOMs means none exist.
- Every 0.1.23 runtime behaviour: nothing was executed (B1).
- Whether dedicated disposable Linux and Windows staging environments (B1) and an ephemeral,
  secret-free CI job for B2 will be available when M12 starts.
- Whether the actual upstream herdr-app version is 0.1.21 when OC-17 work starts: to be verified
  first, as OC-17 requires.
