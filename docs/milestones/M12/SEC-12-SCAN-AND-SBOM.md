# SEC-12 (#104): blocking dependency scanning and an SBOM for every shipped artifact

**Status: PARTLY IMPLEMENTED on branch `milestone/m12-supply-chain`, 2026-12-14. Not merged.**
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
