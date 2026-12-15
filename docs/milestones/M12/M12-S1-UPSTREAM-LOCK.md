# M12-S1 (#96): upstream lock file and pin check

**Status: IMPLEMENTED on branch `milestone/m12-supply-chain`, 2026-12-14. Not merged.** CI proof is
pending until the branch runs in a pull request.

## What was added

| File | What |
|---|---|
| `upstream/upstream-lock.toml` | the only upstream pin: herdr-core 0.1.22 (tag commit, source reference, Linux and Windows archive and binary SHA-256, Authenticode note, `min_supported` 0.1.22, `desktop_min_supported` 0.1.11), the 0.1.23 candidate (UNTESTED; B1/B2 blocked), herdr-app 0.1.20 base `4db83ff8…`, the 0.1.21 candidate, the ghostty submodule commit, the herdr TUI reference. Layout from design/upstream/UPSTREAM-INTEGRATION-PLAN.md sections 2-3 |
| `scripts/upstream-pins` | `check` / `write` / `list`: 41 rules over 12 shipping files; each rule has a pattern, the lock value and the exact number of pins, so a changed **or deleted** pin fails. Also compares the `vendor/ghostty` gitlink with the lock. Python 3.11+, standard library only |
| `scripts/upstream-pins.test.py` | 7 tests in a temporary copy (the tree is never changed): the tree passes; **one negative test per rule** (41 sub-tests: a changed literal fails and `write` restores it); a deleted pin fails; a missing file fails; a lock change fails until `write` regenerates every pin; `write` on a clean tree changes nothing; bad usage exits 2 |
| `.github/workflows/ci.yml` | job `upstream-pins` (runs on every change, like name-check): the tests, then the check |
| `scripts/package-linux.py` | the "pinned version" error message uses `CORE_VERSION` instead of a second literal |

Shipping pins covered: Hub image (`deployment/self-host/Dockerfile`), CI fetch steps and `env`
(`ci.yml`), Windows release (`release-windows.yml`), MSI build and its manifest record
(`build-msi.ps1`), Linux packaging (`package-linux.py`), Hub and connector minimum
(`wire_connector.rs` `MIN_CORE_VERSION`, used by the gateway and connector), desktop minimum
(`distribution/core-version`), and the hand-written records in `NOTICE.md`,
`docs/ARCHITECTURE.md` and the newest row of `docs/UPSTREAM-SYNC.md`. Test data and fixtures that
name 0.1.22 as data are not shipping pins and stay literal (design section 5).

## Deliberate difference from the scope

`distribution/core-version` stays **0.1.11** (lock key `desktop_min_supported`). The scope says the
desktop minimum is generated from `min_supported` (0.1.22), but raising it makes a desktop refuse an
older core it finds on disk, and the pinned install that would then replace it is M12-S2 (#97).
The value is now pinned and checked; S2 raises it together with the pinned install.

## Results (local, 2026-12-14)

| Check | Result |
|---|---|
| `scripts/upstream-pins check` on the tree | PASS (41 rules) |
| `python3 -I scripts/upstream-pins.test.py` | 7 tests OK (incl. 41 per-rule negative sub-tests) |
| `node scripts/name-check.mjs` | PASS |
| `ci.yml` parses (PyYAML) | yes |
| Secret scan of the new files (the CI history regexes, plus `password`/`token`/`secret`) | 0 hits |
| Private host strings in the new files | 0 |

Acceptance of #96: "check fails on a changed literal and passes on the tree" **met locally**;
"every shipped artifact names the lock's version" **met** for the files above (CI run pending).

## Threat review (what this slice adds)

| Threat | Assessment |
|---|---|
| A pin is changed in one place only (wrong binary shipped, or a check silently loosened) | mitigated: any differing or missing pin fails CI; the lock changes only by a reviewed PR |
| The lock itself is edited to a malicious version or hash | not prevented by this slice (a reviewed PR is the control, UPSTREAM-INTEGRATION-PLAN.md:229-235). The fetch steps still verify archive and binary SHA-256, so a hash change is visible in the diff of the lock and of every pin `write` regenerates |
| The script runs untrusted input | it reads only tracked files of the checkout and the lock; no network, no shell, no `eval`; `write` writes only the files its rules name |
| CI job permissions | checkout with `persist-credentials: false`; the workflow's read-only token; no secrets; action pinned by commit SHA |
| Floating "latest" paths (install, update, WSL) | **not covered here**: that is M12-S2 (#97) |
| TM-26 secret scan | no new store, log, API answer or export is added; the new files hold only public URLs, hashes and commit ids; scan above: 0 hits |

## Rollback

Revert the commit. `scripts/upstream-pins check` on the reverted tree is not needed (the script is
removed with it); the pins themselves were not changed by this slice.
