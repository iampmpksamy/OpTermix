# SEC-12 (#104): blocking dependency scanning and an SBOM for every shipped artifact

**Status: IMPLEMENTED on branch `milestone/m12-supply-chain` (part 1 2026-12-14, part 2 2026-12-15). Not merged.**
Done: blocking scan of every shipped lockfile, known-vulnerable fixtures, SBOMs for the deb,
tar.gz, MSI, ZIP and Hub image with a content check, build-provenance attestation in the Windows
release. Not done (below): Android Gradle lockfile, scan and SBOM of the APK; scan of the built
Hub image's OS packages; base images by digest.

Owner decisions of 2026-12-14 (recorded in the plan): scanner **OSV-Scanner**, SBOM format
**CycloneDX**, workflow permissions `id-token: write` and `attestations: write` for the release
attestation, and the 12 scan exceptions below.

## Dependency scan

| Item | What |
|---|---|
| `scripts/dependency-scan <osv-scanner>` | scans the 7 shipped lockfiles (desktop, connector, Hub, protocol, migration crate, web, bun) with `security/osv-scanner.toml`; any advisory not listed there fails. Then scans each known-vulnerable fixture and fails unless each one is found (a scanner that finds nothing cannot pass) |
| `security/fixtures/*.fixture` | Cargo (smallvec 1.6.0, RUSTSEC-2021-0003), npm (lodash 4.17.15), bun (minimist 1.2.5). Named `.fixture` so no build or dependency graph reads them as real lockfiles |
| CI job `dependency-scan` | every change and the daily schedule (a new advisory against an unchanged lockfile fails too); OSV-Scanner 2.7.1 fetched by URL and checked by SHA-256 `fb7dab19…f6ee8` |
| Fixed now | `p521` 0.14.0 → 0.14.1 (RUSTSEC-2026-0662, with `elliptic-curve` 0.14.1 → 0.14.3; desktop `Cargo.lock`), `css-what` 8.0.0 → 8.1.0 (three GHSA advisories; web build tool, `web/package-lock.json`) |
| Exceptions (owner approved 2026-12-14, expiry 2027-06-14) | 11 unmaintained-crate notices (bincode, chrono, instant, paste, rustls-pemfile, rustybuzz, ttf-parser, unsafe-libyaml, zbus_names, zvariant, zvariant_derive) and rsa 0.10.0-rc.18 (Marvin, RUSTSEC-2023-0071 / GHSA-c38w-74pg-36hr), all pulled in by upstream crates (gpui, quickjs-jit, syntect, zbus, llrt_crypto); each entry names its path and reason |

The existing `cargo audit` steps of the `dependencies` job stay as they were (the desktop step
reports only); the OSV job is the blocking gate for the desktop lockfile.

## SBOM

`scripts/sbom make` writes a CycloneDX 1.5 JSON whose subject is the artifact (name, version,
SHA-256), listing every package of the given lockfiles with its version (purl `pkg:cargo` /
`pkg:npm`; npm dev-only packages left out) and the bundled herdr-core with the lock's version,
binary SHA-256 and pinned archive. `scripts/sbom check` is the content check of the acceptance.
A lockfile lists packages for every platform, so a list may name more than one build uses, never
fewer.

| Artifact | Where | SBOM inputs |
|---|---|---|
| deb, tar.gz | `ci.yml` desktop-linux, beside the packages in `dist/linux/` | `Cargo.lock`, `connector/Cargo.lock`, core linux-x86_64 |
| MSI, ZIP | `release-windows.yml` draft-release, attached to the draft release | `Cargo.lock`, `connector/Cargo.lock`, core windows-x86_64 |
| Hub image | `ci.yml` self-host-image (subject: the image id) | `gateway/Cargo.lock`, `web/package-lock.json`, core linux-x86_64 |
| APK | **not yet**: Android has no Gradle lockfile (M12-SCOPE priority 3) | — |

## Build provenance

`release-windows.yml` draft-release attests the MSI, the ZIP and their SBOMs with
`actions/attest-build-provenance` (pinned by commit, v4.2.2). Verify a downloaded file with
`gh attestation verify <file> --repo iampmpksamy/OpTermix`. Linux packages are built in CI but not
published from it (NOT CONFIRMED whether they ever are), so they get no attestation yet; the release
validation of M12-S3 (#98) is where a missing SBOM or attestation fails a release.

## Not done in this slice

| Item | Why |
|---|---|
| Android: Gradle lockfile, `verification-metadata.xml`, scan, APK SBOM | needs Gradle runs with the Android SDK (heavy); separate step |
| OS packages of the built Hub image | OSV-Scanner's image scan lists Debian packages with no fix; needs its own exception policy |
| Base images by digest (`Dockerfile`, `compose.yaml`) | belongs with the upstream monitor that reports new digests (M12-S3) |
| Attestation and SBOM run in `release-windows.yml` | runs only when a release is started by hand; not exercised by this branch's CI |

## Results (local, Linux, 2026-12-14)

| Check | Result |
|---|---|
| `scripts/dependency-scan` with OSV-Scanner 2.7.1 (SHA-256 checked) | PASS: 7 lockfiles, no advisory outside the exceptions; the 3 fixtures each fail the scan |
| Before the fixes and exceptions | 19 findings (desktop 13, connector 3, web 3), as listed above |
| `python3 -I scripts/sbom.test.py` | 2 tests OK (lists and checks; a missing package, a missing core and another artifact each fail) |
| `scripts/sbom` on the real lockfiles | MSI-style SBOM 1037 components, Hub-style 604, both pass `check` |
| Desktop tests after the `p521` update (`cargo test --release --bin herdr-app`, through `scripts/heavy.sh`) | 740 passed; only the 5 known upstream GPUI failures |
| `scripts/upstream-pins check`, `node scripts/name-check.mjs` | PASS |
| Workflows parse (PyYAML) | `ci.yml`, `release-windows.yml` |
| TM-26 secret scan of the added lines | 0 secrets (the only hits are the permission name `id-token: write`) |

## Threat review (what this slice adds)

| Threat | Assessment |
|---|---|
| A tampered scanner binary in CI | fetched over https and checked against a pinned SHA-256 before it runs |
| A scanner that silently scans nothing passes | the fixtures must each fail; zero findings on them fails the job |
| Exceptions hide new problems | each entry is one advisory id with an expiry; a new advisory, or the same crate with another id, still fails |
| SBOM lists less than ships | the check fails on any lockfile package missing and on a wrong core version or hash |
| New workflow permissions | only on the release's draft-release job (started by hand), as approved: `id-token: write`, `attestations: write`; every other job keeps `contents: read` |
| TM-26 secret scan | no store, log or API answer added; the new files hold package names, advisory ids, URLs and hashes only; scan below |

## Rollback

Revert the commit: the scan job, SBOM steps and attestation go away; `p521` and `css-what` return to
their old versions (both advisories open again).

## Part 2 (2026-12-15): Android, the Hub image, base images

Owner decisions of 2026-12-15: the Hub image's OS packages block only when a **Debian 12 (bookworm)
fix exists**; Android Lint's build-time tool libraries go to the exception list (2027-06-14).

| Item | What |
|---|---|
| Android lockfile | `dependencyLocking { lockAllConfigurations() }`; `android/app/gradle.lockfile` (284 entries, 152 in `releaseRuntimeClasspath`) and `android/settings-gradle.lockfile`, written by the CI tasks with `--write-locks` |
| Android checksums | `android/gradle/verification-metadata.xml` (SHA-256 of every artifact Gradle downloads, 425+ components); the CI build then fails on any artifact that differs or is unknown. A full rebuild with verification on passed (135 tasks) |
| Android scan | `android/app/gradle.lockfile` joins `scripts/dependency-scan` (8 lockfiles); a Gradle fixture (log4j-core 2.14.1) must fail. Shipped fix: guava 33.3.1-android → **33.7.2-android** (GHSA-xxph-c9ww-hj94), forced by a constraint. Exceptions (owner approved): GHSA-xxph-c9ww-hj94 (guava-jre), GHSA-j288-q9x7-2f5v (commons-lang3), GHSA-7r82-7xv7-xcpj (httpclient), GHSA-wg6q-6289-32hp (bcpkix), GHSA-9pwp-9qqc-pr26 and GHSA-qp49-qgx5-5m26 (bcprov): all only in `androidLintTool`, never in the APK |
| APK SBOM | `scripts/sbom --gradle` lists the `releaseRuntimeClasspath` libraries (`pkg:maven`); CI android job makes and checks it for `app-release-unsigned.apk` (152 components locally) |
| Hub image OS scan | `scripts/image-scan` (OSV-Scanner `scan image`), CI self-host-image job: blocking = a bookworm-fixed finding (fixed version `+deb12uN`) or a fixable non-Debian package; the rest reported (summary + 14-day artifact). Measured: live Hub 0.12.0 image 726 findings, 73 blocking; today's pinned `debian:bookworm-slim` base 258, 63 blocking. So the runtime stage now runs `apt-get -y upgrade` (bookworm's security updates over the pinned base) |
| Base images by digest | `node`, `rust`, `debian` (2 stages) in the Hub Dockerfile and `caddy` in `compose.yaml` pinned `tag@sha256:…`; recorded as `[[base_image]]` in `upstream/upstream-lock.toml`; 4 new `upstream-pins` rules (55 in all); `upstream-monitor` reports a new registry digest for a pinned tag (live check 2026-12-15: none) |

Tests: `sbom.test.py` 3, `image-scan.test.py` 3, `upstream-monitor.test.py` 5 (new: digest change is a
finding), `upstream-pins` check and tests, `dependency-scan` (4 fixtures). The image scan's first
real run on a fresh image is CI's self-host-image job (no image is built on this host).

Not done here: the live Hub still runs the 0.12.0 image (73 bookworm-fixable findings); updating it
is an owner step after the next release.

First CI run of part 2 (`5c8f2276`): the Android build passed with checksum verification on; three
findings, fixed in the next commit:
- the in-app list of third-party software was out of date after the guava update, and
  `scripts/android-notices.py` could not read the locked form `g:a:{strictly 1.2.3} -> 1.2.3`
  (it would have written `{strictly` as a version): parser fixed, list regenerated (152 libraries;
  guava 33.7.2-android and its updated helpers; checker-qual no longer used);
- the fresh Hub image's scan left 1 blocking finding, zlib DEBIAN-CVE-2023-45853, whose listed
  bookworm "fix" (`1.1-8+deb12u1`) is older than the installed `1:1.2.13.dfsg-1+deb12u1`: the
  policy now compares versions as dpkg does and blocks only when a newer bookworm build exists
  (that image: 0 blocking; the live 0.12.0 image: 72);
- `hub-suites` lifetime (see M12-S8 report).

## Later advisories

- 2026-12-23: the scan began to fail on unchanged lockfiles. `domutils` 4.0.2 (six advisories, only
  through `@angular/build`, not in the shipped web app) is updated to 4.1.2. GHSA-cggx-vw4r-j93f
  (bcprov-jdk18on 1.80.2, fixed in 1.85) is only in `androidLintTool`, never in the APK: exception until
  2027-06-14, owner approved 2026-12-23, like the two bcprov exceptions before it.
