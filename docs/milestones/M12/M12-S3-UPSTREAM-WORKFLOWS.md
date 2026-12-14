# M12-S3 (#98): upstream monitor, compatibility, core-integration and release-validation workflows

**Status: IMPLEMENTED on branch `milestone/m12-supply-chain`, 2026-12-14. Not merged.** The two
workflows started by hand (`upstream-compatibility`, `release-validation` for a tag) and the daily
monitor run only from `main`, so their first real runs come after the merge; their scripts are tested
offline in CI on every change.

Design: [../../../design/upstream/UPSTREAM-INTEGRATION-PLAN.md](../../../design/upstream/UPSTREAM-INTEGRATION-PLAN.md)
section 4. Owner decisions of 2026-12-14: `issues: write` for the monitor, the protected environment
`upstream-compatibility` (created 2026-12-14: required reviewer iampmpksamy, deployments from `main`
only). All actions pinned by commit; every workflow's default token is `contents: read`.

## What was added

| File | What |
|---|---|
| `.github/workflows/upstream-monitor.yml` + `scripts/upstream-monitor` | daily (04:17 UTC) and by hand. Reads the lock; compares the pinned core's versioned manifest (archive URL and SHA-256 per target: a difference is an ALARM), the release server's `core/latest.json` (detection only; a new protocol generation is an ALARM), the newest stable tag of herdr-core, herdr-app and the herdr reference, and their published GitHub advisories since `last_checked`. Report as a job summary and artifact; on a finding or alarm it opens or comments on ONE issue `[UPSTREAM] Upstream monitor findings`; an alarm also fails the run. Never writes the lock or a branch |
| `.github/workflows/upstream-compatibility.yml` | owner dispatch (`component`, exact `version`), behind the environment. Reads the versioned manifest twice (must agree), calls `core-integration-tests.yml`, writes `upstream/reports/<date>-<component>-<version>.md` and `…-compatibility-matrix.json` (`scripts/compat-matrix`), and opens a **draft** PR from `upstream/<component>-<version>-<run>`. For a version other than the pinned one it also rewrites the lock (`scripts/upstream-lock-set`) and the pins (`scripts/upstream-pins write`) on that branch, except inside `.github/workflows` (the workflow token cannot change workflow files; the PR says so and its pin check stays red until the owner writes them) |
| `.github/workflows/core-integration-tests.yml` | reusable. Linux and Windows cells: download over https, check the archive SHA-256 before unpacking, record the binary SHA-256; Windows: Authenticode status, the exact pinned signer, root and timestamp (the rule of `src/core_pin.rs`). OC-8: a candidate is never run on a hosted runner, so its run-time columns stay UNTESTED; for the pinned version the Linux cell also checks `--version` |
| `.github/workflows/release-validation.yml` + `scripts/release-validate` | on a published release and by hand for a tag; the same script runs inside `release-windows.yml` before the draft is created. Fails unless every deb, tar.gz and ZIP bundles the lock's core binary, every artifact has a passing SBOM and a build-provenance attestation of this repository, the manifests name the lock, and `scripts/upstream-pins check` passes (pins and floating sources) |
| `scripts/upstream-lock-set` | sets the pinned herdr-core (version, tag commit, manifest, URLs, archive and binary hashes, Authenticode note) in the lock's first herdr-core block only |
| `.github/workflows/ci.yml` (job `upstream-pins`) | runs the three script test files offline on every change |

## Acceptance of #98

| Item | State |
|---|---|
| Release validation fails when a shipped artifact lacks its SBOM or attestation | **met** (`release-validate.test.py`: missing SBOM fails; attestation by `gh attestation verify`, tested in the first real release) |
| A dispatched compatibility run on the pinned version produces a matrix and a draft PR | **after merge**: dispatch needs the workflow on `main` and the environment allows `main` only. The matrix step is tested locally on sample cells |
| Release validation fails on a planted floating source | **met** (`release-validate.test.py::test_a_planted_floating_source_fails`) |
| Threat review and TM-26 scan | below |

## Results (local, 2026-12-14)

| Check | Result |
|---|---|
| `scripts/upstream-monitor` against the real sources (read-only) | pinned 0.1.22 manifest matches the lock; 3 INFO: herdr-core 0.1.23 and herdr-app 0.1.21 are the recorded candidates; no alarm |
| `upstream-monitor.test.py` | 4 tests OK (nothing new; changed pinned archive = alarm, exit 2; new generation = alarm, new version = finding; new advisory = finding) |
| `upstream-lock-set.test.py` | 3 tests OK (pinned values change only the date; a new version reaches every pin after `write`; bad input refused) |
| `release-validate.test.py` | 5 tests OK (good release passes; missing SBOM, another core, a planted floating source, an empty release fail) |
| `scripts/compat-matrix` on sample cells | matrix and report written |
| All workflows parse (PyYAML) and every bash step passes `bash -n` | yes |
| `scripts/upstream-pins check`, `node scripts/name-check.mjs` | PASS |
| Environment `upstream-compatibility` | created: required reviewer iampmpksamy, branch policy `main` |

## Threat review (what this slice adds)

| Threat | Assessment |
|---|---|
| The monitor follows `latest` | it reads `latest.json` only to report; nothing is downloaded from it, installed or written |
| A changed archive under the pinned version | the monitor raises an alarm and fails its run |
| A candidate executed on a shared hosted runner | never: verification cells only hash, unpack and read the signature (OC-8) |
| A compatibility run changes `main` or merges itself | it writes only its own branch and opens a draft PR; the environment needs the owner's approval for each run and accepts `main` only |
| Manifest swapped between reads | read twice, must be byte-identical; archive hashes then checked against it |
| Broader token rights | `issues: write` (monitor), `contents: write` + `pull-requests: write` (compatibility's last job only, after the owner's approval); default `contents: read` everywhere |
| Workflow injection through inputs | inputs reach scripts only through `env`, and are checked (x.y.z, https URL under releases.herdr.dev/core/<version>/) before use |
| TM-26 secret scan | no store, log or API answer added; the files hold URLs, hashes and certificate names only; scan below |

## Rollback

Disable or delete the workflows (no code depends on them); remove the environment in the repository
settings. `release-windows.yml` loses its validation step with the revert.
