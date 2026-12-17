# Milestone 12 plan: Runtime supply-chain security, upstream integration and backend namespace migration

**Status: STARTED 2026-12-14 (planning).** The owner authorized the start of M12 on 2026-12-14
(answer "M12 தொடங்கு", scope: plan and branch first). Branch `milestone/m12-supply-chain` from
`main` `2a88a760` (M11 merge `3e304513` plus the OA-8 cleanup, PR #256). The full specification is [../M11/M12-SCOPE.md](../M11/M12-SCOPE.md); this file
records the start, the checklist and the working order. No code was changed for this file.

## 1. Starting checklist (M12-SCOPE.md section 1.1), checked 2026-12-14

| Condition | Result | Evidence |
|---|---|---|
| M11 pull request merged to `main` by the owner | **met** | PR #76, merge commit `3e304513`, 2026-12-14; `main` CI green |
| Owner authorizes the start of M12 in writing | **met** | owner answer of 2026-12-14 (start M12: plan and branch first) |
| Root disk free space rechecked before the first heavy build | **met for planning** (171 GB free on `/`, 61 % used; developer SSD 181 GB free). Recheck again before each heavy build; heavy jobs only through `scripts/heavy.sh` | `df -h`, 2026-12-14 |
| herdr-core **0.1.22** still the pinned baseline | **met** | `deployment/self-host/Dockerfile:26`, `.github/workflows/ci.yml` (all core fetch steps name 0.1.22), `.github/workflows/release-windows.yml:44`; no 0.1.23 reference in `deployment`, `.github`, `packaging` |
| Nothing adopts or executes 0.1.23 on the production host | **met** | B1, B2 stay BLOCKED; they gate only M12-S4 (#99, OWN-05 #241) |
| Existing stack, users, devices, sessions, identities, data and wire protocols kept | **rule for all of M12** | M12-SCOPE.md section 7 |

GitHub plan applied 2026-12-14 (OC-2): M12 issues exist and are the tracking cards below.

## 2. Slices and issues

| Slice | Issue | Can start now? |
|---|---|---|
| Milestone | #78 | — |
| M12-S1 Upstream lock file and pin check (priority 2) | #96 | **implemented 2026-12-14** ([M12-S1-UPSTREAM-LOCK.md](M12-S1-UPSTREAM-LOCK.md)); CI green on PR #257 (`0a31bea4`) |
| M12-S2 Pinned core install and update paths (priority 1) | #97 | **implemented 2026-12-14** ([M12-S2-PINNED-CORE.md](M12-S2-PINNED-CORE.md)); local checks pass, Windows-native check pending CI |
| M12-S3 Monitor, compatibility, core-integration and release-validation workflows (priority 3) | #98 | **implemented 2026-12-14** ([M12-S3-UPSTREAM-WORKFLOWS.md](M12-S3-UPSTREAM-WORKFLOWS.md)); first dispatch after merge; a candidate never runs on hosted runners (OC-8) |
| SEC-12 Dependency scanning and SBOM (priorities 3, 4) | #104 | **implemented 2026-12-14/15** ([SEC-12-SCAN-AND-SBOM.md](SEC-12-SCAN-AND-SBOM.md)); permissions and policies approved by the owner |
| M12-S5 Backend rebranding release R1 (priorities 5, 6) | #100 | **part 1 implemented 2026-12-14** ([M12-S5-R1-PART1.md](M12-S5-R1-PART1.md)); the release needs the owner's word |
| M12-S6 Release R2 and `opx` | #101 | R2 released in 0.14.0 ([M12-S6-R2.md](M12-S6-R2.md)); **`opx` implemented 2026-12-16** ([M12-S6-OPX.md](M12-S6-OPX.md)), name kept by the owner |
| M12-S7 Settings > Updates > Runtime & Dependencies | #102 | **implemented 2026-12-14** ([M12-S7-RUNTIME-SETTINGS.md](M12-S7-RUNTIME-SETTINGS.md)) |
| M12-S8 Hand-run Hub and desktop suites in CI | #103 | **implemented 2026-12-14** ([M12-S8-HUB-SUITES-CI.md](M12-S8-HUB-SUITES-CI.md)); OC-20 decided 2026-12-15: fake-agent suite in CI, `ssh-e2e` retired ([OC-20-AGENT-AND-SSH-SUITES.md](OC-20-AGENT-AND-SSH-SUITES.md)) |
| SEC-13 Decide open item 27(h) | #105 | **decided and implemented 2026-12-15: Git safe mode** ([SEC-13-GIT-SAFE-MODE.md](SEC-13-GIT-SAFE-MODE.md)) |
| #27 Uninstall, DPI and reboot checks | #27 | with R1/R2 renames |
| E2E-23, E2E-24, E2E-25 (priority 7) | #232, #233, #234 | in sandboxes; never the live Hub. E2E-23 and E2E-24 **planned 2026-12-16 on GitHub-hosted runners** ([E2E-23-24-PLAN.md](E2E-23-24-PLAN.md)); the 0.1.23 run of E2E-23 waits for M12-S4 |
| M12-S4 Adopt herdr-core 0.1.23 behind T1-T6, W1 (priorities 8, 9) | #99 | **BLOCKED** by B1, B2 (OWN-05 #241) |

## 3. Working order

1. **M12-S1 (#96):** the upstream lock file (herdr-core 0.1.22, herdr-app base, toolchains) with
   archive and binary SHA-256, and a pin check script that CI runs. Nothing changes the pinned
   versions.
2. **M12-S2 (#97):** every install, update, WSL and packaging path reads the lock; no floating
   "latest"; Authenticode check on the signed 0.1.22 exe.
3. **M12-S3 read-only parts and SEC-12 (#98, #104):** monitor, checksum steps, dependency scans,
   SBOMs.
4. **M12-S5 R1 (#100)** with E2E-25 (#234) in sandboxes.
5. **M12-S7, M12-S8 (#102, #103)**, then the rest as the owner decides.

Rules (M12-SCOPE.md section 7): one heavy job at a time through `scripts/heavy.sh`; test shells
with `HISTFILE=`; no unsigned upstream binary on the production host; fix first, push once; each
release that changes a name, each live change and each GitHub write needs the owner's word.

## 4. Progress

- 2026-12-14: M12-S1 (#96) implemented on this branch; local checks pass; CI run pending.
- 2026-12-14: M12-S1 CI green on draft PR #257 (14/14 jobs, commit `0a31bea4`).
- 2026-12-14: M12-S2 (#97) implemented on this branch: pinned install (Linux, Windows, WSL),
  update by `hc update --from` a checked file, no `latest.json`, `HERDR_RELEASES_URL` ignored in
  release builds, exe hash and Authenticode in the MSI build, release-validation scan in
  `scripts/upstream-pins`; desktop minimum 0.1.22. Local checks pass; CI run pending.
- 2026-12-14: owner decisions for M12-S3 and SEC-12: scanner OSV-Scanner, SBOM CycloneDX,
  `id-token`/`attestations: write` for release provenance and `issues: write` for the upstream
  monitor approved, protected environment `upstream-compatibility` approved; 12 scan exceptions
  approved until 2027-06-14 (`security/osv-scanner.toml`).
- 2026-12-14: SEC-12 (#104) partly implemented ([SEC-12-SCAN-AND-SBOM.md](SEC-12-SCAN-AND-SBOM.md)):
  blocking OSV scan with fixtures, SBOMs for deb, tar.gz, MSI, ZIP and the Hub image, release
  provenance attestation. Open: Android lockfile and APK SBOM, Hub image OS scan, base-image digests.
- 2026-12-14: M12-S2 CI green (14/14, `a4e4b3a2`), Windows-native signature test included.
- 2026-12-14: M12-S3 (#98) implemented: upstream-monitor, upstream-compatibility (environment
  `upstream-compatibility` created), core-integration-tests, release-validation; scripts tested
  offline in CI.
- 2026-12-14: M12-S5 (#100) part 1: G1 crate rename, G2 parsers, G4 step 1, G9 alias, G10 text and
  the plain-name check. Open: the rest of AGENTS.md, the mod typings, the G4 Hub drill, E2E-25.
- 2026-12-14: S5 part 2 (agent guide and skill text) and the connector test fix (no git
  auto-maintenance in fixture repos): CI on `7ae7604b` **15/15 green**.
- 2026-12-14: M12-S7 (#102) implemented: desktop Runtime & Dependencies group, web card
  (`GET /api/v2/runtime`), Android "Hub runtime" row; Check reads only OpTermix's repository.
- 2026-12-14: M12-S8 (#103): `hub-suites` CI job and `scripts/ci/hub-suites.sh` (12 suites); 11 pass
  locally, the machine-registry suite runs in CI only.
- 2026-12-15: `hub-suites` 12 / 12 PASS in CI on `54616c2d` (whole run 16 / 16), after three fixes
  found by its first runs (self-test on a runner without a person's core, lifetime typing before the
  shell reads, one timing re-run rule).
- 2026-12-15: SEC-12 part 2: Android lockfile, checksums, scan and APK SBOM; Hub image OS scan
  (bookworm-fixable blocks, owner decision) with `apt-get upgrade`; base images by digest, watched by
  the monitor. Live Hub image: 73 bookworm-fixable findings, to be fixed by the next Hub upgrade.
- 2026-12-15: SEC-13 (#105): owner chose Git safe mode; hooks never run from the Hub's git, a
  repository whose settings run a program Files could write is refused, and Files never writes such a
  program (connector and Hub).
- 2026-12-15: M12-S5 (#100) part 3: the G4 Hub drill with old, new and both env names (24, 24, 25
  pass, 0 fail); E2E-25 (#234) recorded: 5 of 6 results PASS (the phone drill on the owner's
  tablet: 15 pass, 0 fail); the two program names wait for R2 ([M12-S5-R1-PART3.md](M12-S5-R1-PART3.md)).
- 2026-12-15: OC-20 (owner decision): `agents-suite` CI job runs the fake-agent suite (local 15 / 0);
  the real-agent suite stays a manual release check; `ssh-e2e.mjs` retired, its missing checks added to
  `m08-machines`.
- 2026-12-15: 0.13.0 (R1) prepared on this branch: version, deployment files, changelog, migration guide; owner's go-ahead for merge and release.
- 2026-12-15: **0.13.0 (R1) released** ([RELEASE-0.13.0.md](RELEASE-0.13.0.md)); the live Hub is not upgraded yet (the owner's step).
- 2026-12-15: M12-S6 (#101): R2 merged (#258); checks, threat review and secret scan recorded ([M12-S6-R2.md](M12-S6-R2.md)); the R2 release waits for the owner.
- 2026-12-15: 0.14.0 (R2) prepared on `release/0.14.0`: version, deployment files, changelog, migration guide; owner's go-ahead ("3-um pannu") for the release, the live Hub upgrade and the APK installs.
- 2026-12-15: 0.14.1 prepared on `release/0.14.1`: the Hub image starts terminals and agents in bash (#263, found by the tablet suite); owner's go-ahead ("Sari pannu") for the release and the live Hub upgrade.
- 2026-12-16: M12-S6 `opx` (#101) on `milestone/m12-s6-opx`: name checked and kept by the owner ("opx-aave podu"); a launcher in the deb, tar.gz and MSI (user PATH); ships in the next release.
- 2026-12-16: E2E-23 (#232) and E2E-24 (#233) planned ([E2E-23-24-PLAN.md](E2E-23-24-PLAN.md)): GitHub-hosted
  runners instead of homelab VMs (owner); E2E-24 uses a `drill` input (A1); E2E-23 records "PASS on 0.1.22" until M12-S4.
- 2026-12-16: E2E-24 (#233) parts A and B PASS (run 49880203109, draft #270 closed, revert drill on the real 0.1.23 branch; [E2E-23-24-PLAN.md](E2E-23-24-PLAN.md) section 8). Actions may not open pull requests here (setting kept off): the workflow now says how to open the draft by hand. Part C waits for the E2E-23 jobs.
- 2026-12-17: E2E-23 (#232) Linux job (`scripts/m12/e2e23-upgrade.sh`, CI `e2e23-linux`): local run 0.14.1 -> 0.15.0-dev PASS; it found that the connector started the core without the bundled core first on PATH (T1), fixed in the connector ([E2E-23-24-PLAN.md](E2E-23-24-PLAN.md) section 9).
- 2026-12-17: E2E-23 Linux CI run PASS (PR #272, merged `bcd466e7`). Windows job `e2e23-windows` (`scripts/m12/e2e23-upgrade.ps1`) implemented; its first run is on the pull request ([E2E-23-24-PLAN.md](E2E-23-24-PLAN.md) section 10).
- 2026-12-17: E2E-23 Windows PASS 24/0/2 (PR #273, merged `d52c4e3c`; MSI files-in-use box, `hc` on Windows and a connector signal race fixed). Step 5: Hub drill 0.14.1 <-> 0.15.0-dev PASS 24/0 and part C (reinstall the previous release) added to both harnesses, local Linux PASS 28/0 ([E2E-23-24-PLAN.md](E2E-23-24-PLAN.md) section 11).
- 2026-12-17: 0.15.0 prepared on `release/0.15.0`: `opx`, `hc` from the bundled core (T1 and Windows), the MSI files-in-use fix and the connector signal fix; the Hub image changes only its version; owner's go-ahead ("Okay pannu") for the release prep. E2E-23 step 6 runs on its pull request.
