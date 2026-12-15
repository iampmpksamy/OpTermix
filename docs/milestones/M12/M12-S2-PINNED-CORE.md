# M12-S2 (#97): pinned core install and update paths

**Status: IMPLEMENTED on branch `milestone/m12-supply-chain`, 2026-12-14. Not merged.** The
Windows-native signature check runs for the first time in CI (desktop-windows job).

Scope: [../M11/M12-SCOPE.md](../M11/M12-SCOPE.md) section 3, priority 1 (the nine paths of
CORE-0.1.23-VERIFICATION.md F4). Lock: `upstream/upstream-lock.toml` (M12-S1, #96).

## What changed, path by path

| # | Path | Before | Now |
|---|---|---|---|
| 1 | Desktop "Install it for me", Linux | `curl … /core/install.sh \| sh` (whatever is latest) into `~/.local/bin` | `core_pin::install`: downloads the lock's versioned archive (`curl --proto =https --tlsv1.2`), checks the archive SHA-256, unpacks it in a work folder, checks the binary SHA-256, then moves the folder in as `~/.local/share/optermix/core/0.1.22/` and checks it says `hc 0.1.22` |
| 2 | Same, Windows | `irm … /core/install.ps1 \| iex` | as 1 into `%LOCALAPPDATA%\OpTermix\core\0.1.22\`, plus Authenticode: status Valid, signer exactly `CN=herdr, O=herdr, L=Wilmington, ST=Delaware, C=US`, chain root `Microsoft Identity Verification Root Certificate Authority 2020`, a timestamp. An unsigned exe, a broken signature or another signer is refused |
| 3 | Same, inside WSL | `curl … install.sh \| sh` inside the distribution | the Linux archive is fetched and checked on the Windows side; the binary is copied into the distribution and its SHA-256 checked again there (`sha256sum -c`) before it first runs; installed as `~/.local/share/optermix/core/0.1.22/herdr-core` |
| 4 | "Update herdr-core" (setup screen, Settings, `app.update_core`) | `hc update --json` (latest of the generation) | the pinned binary, checked as in 1-3, handed to `hc update --from <file> --json`: the core swaps itself and restarts, terminals keep running, and the core downloads nothing |
| 5 | Core update after an app update; `check_core` | target from an unauthenticated `core/latest.json` | no request at all: the only target is the pinned version, and only when the running core is older |
| 6 | `HERDR_RELEASES_URL` | honoured by install, the core check and the app updater | not read by any core path; the app updater ignores it in a release build (`HERDR_APP_RELEASE`) |
| 7 | macOS bundle completion | upstream installer script | unchanged for macOS source builds (OpTermix ships no macOS build); a release build refuses it. Marked `upstream-pins: allow (…)` |
| 8 | Windows packaging (`build-msi.ps1`) | zip SHA-256 only | also the exe SHA-256 (lock `binary_sha256`) and the Authenticode checks of path 2 before packaging |
| 9 | `hc update` typed in a terminal | not confirmed | unchanged: a staging test (priority 8, M12-S4), not this slice |

Also: `distribution/core-version` (desktop minimum, lock `desktop_min_supported`) is raised from
0.1.11 to **0.1.22**, as S1 recorded; the setup screens no longer show the core's installer
command, they say which pinned version is installed and that it is checked by SHA-256.
`find-core.sh` (WSL) and `core_bin::find_host` also look in OpTermix's own core folder.

## Release validation

`scripts/upstream-pins check` (CI job `upstream-pins`) now also fails on a floating core source in
code that ships (`src/`, `connector/src/`, `gateway/src/`, `protocol/optermix-protocol/src/`,
`packaging/`, the Hub Dockerfile, the package scripts, the release workflows): `core/latest.json`,
an installer script piped to a shell, `| iex`, `curl … | sh`, or `hc update` without `--from` or
an exact `--version`. A line passes only with `upstream-pins: allow (<reason>)` on it or above it;
there is one, the macOS bundle completion (path 7). New pin rules: the seven values in
`src/core_pin.rs` and `$coreExeSha` in `build-msi.ps1` (49 rules in all).

## Tests

| Test | What it proves |
|---|---|
| `core_pin::tests::installs_the_pinned_archive_into_its_version_folder` | a pinned archive installs into `<root>/<version>/`, runs as that version, is not downloaded again, and leaves no work folder |
| `core_pin::tests::a_tampered_archive_or_binary_installs_nothing` | a wrong archive hash, a wrong binary hash or a missing binary fails and the core folder stays empty (acceptance 2) |
| `core_pin::tests::a_different_core_in_the_version_folder_is_replaced_only_by_a_checked_one` | a failed check keeps what was there |
| `core_pin::tests::only_a_valid_timestamped_signature_by_the_pinned_signer_passes` | unsigned, broken, other signer, lookalike signer, other root and missing timestamp are refused (acceptance 3, decision logic) |
| `core_pin::tests::the_pinned_windows_core_installs_and_other_signatures_are_refused` | Windows-native, CI only (`--ignored`): the real 0.1.22 zip installs through every check; an unsigned exe and a Microsoft-signed exe are refused |
| `core_pin::tests::the_pins_are_https_and_sha256` | every pin is a versioned https URL with lower-case SHA-256, and the desktop minimum equals the pinned version |
| `wsl::tests::the_wsl_pinned_install_checks_the_copy_and_leaves_nothing_on_a_mismatch` | the scripts that run inside WSL: a mismatched copy installs nothing and leaves nothing; a good copy installs with mode 755 |
| `update::tests::the_only_core_target_is_the_pinned_one` | older cores move to the pinned one; the pinned and newer cores are left alone |
| `update::tests::managed_cores_report_new_releases_without_running_updates` | updated: package-manager cores are offered the pinned version and never updated |
| `scripts/upstream-pins.test.py` (9 tests) | adds: each form of floating source fails; `--from`, an exact `--version`, an allow marker and an unshipped file pass |

## Results (local, Linux, 2026-12-14)

| Check | Result |
|---|---|
| `cargo test --locked --release --bin herdr-app` (through `scripts/heavy.sh`) | 740 passed, 5 failed, 2 ignored: the 5 are the known upstream GPUI failures (find bar x3, popup edge x2) that CI allow-lists. `hc::tests::cores_without_the_new_child_lifetime_default_can_still_serve_the_app` was updated for the raised minimum (0.1.22) and passes |
| `--test commands --test notices --test skill` | all pass |
| New tests above (Linux) | all pass; the Windows-native test runs in CI only |
| `scripts/upstream-pins check` | PASS (49 rules, no floating source in shipping code) |
| `python3 -I scripts/upstream-pins.test.py` | 9 tests OK |
| `node scripts/name-check.mjs` | PASS |
| `ci.yml` parses (PyYAML) | yes |
| TM-26 secret scan of the added lines (token, key and password patterns, private hosts and addresses) | 0 hits |

CI, first run (`edbdffb4`, 2026-12-14): 13 of 14 jobs green. The MSI build (Windows upgrade job,
`build-msi.ps1` under pwsh) checked the real 0.1.22 exe's SHA-256, signer (exactly the five
pinned parts), timestamp and root, and built the MSI: the signer format is confirmed on Windows.
desktop-windows failed only the new Windows-native test: the app's `powershell` (5.1) child
inherited PowerShell 7's `PSModulePath` from the CI step and could not load
`Get-AuthenticodeSignature` (status empty). Fixed: the child runs without `PSModulePath` (5.1 then
uses its own default), and its error output is now part of the message.

CI, second run (`a4e4b3a2`): **14 of 14 jobs green**. desktop-windows ran
`core_pin::tests::the_pinned_windows_core_installs_and_other_signatures_are_refused`: the real
0.1.22 zip installed through every check on a fresh Windows runner, and an unsigned exe and an
exe of another signer were refused (acceptance 2 and 3 on Windows).

Not run here: the Windows build and the MSI script (no Windows machine on this host; the
desktop-windows, Windows upgrade and release jobs run them), and a clean-VM install (acceptance 1,
"install on a clean VM uses the pinned hash"): the host has no VM; the unit tests install from a
local archive, and CI's Windows job installs the real archive on a fresh runner.

## Threat review (what this slice adds)

| Threat | Assessment |
|---|---|
| A compromised or changed release server serves another core | refused: the archive and binary SHA-256 are compiled in from the lock; on Windows the signer, root and timestamp are checked too. A failed check installs nothing |
| A downgrade or a "latest" swap by the core's own updater | the app never asks the core to download (`hc update --from` a checked file only); the only target is the pinned version, and only upward |
| `HERDR_RELEASES_URL` set in a person's environment (redirect to another server) | no core path reads it; a release build's app updater ignores it |
| TLS downgrade, redirect to http | `--proto =https --proto-redir =https --tlsv1.2` (the `file` scheme only in test builds) |
| Archive path tricks (`..`, links) | the archive is hashed before it is unpacked, so only the published archive's members are unpacked, into a fresh work folder; the binary must be a plain file (no link) and match its own hash |
| A copy changed between the Windows side and WSL | the binary's SHA-256 is checked again inside the distribution before it first runs |
| Partial install after a failure | the work folder removes itself; the version folder is replaced by one rename only after every check, and put back if that rename fails |
| PowerShell injection through the file path | the path reaches the signature script through an environment variable, never the command line |
| Authenticode subject format differs on Windows (`S=` and `ST=`) | both read as the state; the subject must hold exactly the five pinned parts, no more |
| `hc update` typed by a person or an agent in a terminal (path 9) | not covered here: staging test of M12-S4 |
| TM-26 secret scan | no new store, log, API answer or export; the new code and files hold only public URLs, hashes and certificate names; scan below |

## Rollback

Revert the slice's commit: the old install, update and WSL paths come back and the desktop minimum
returns to 0.1.11. Cores installed in OpTermix's own folder stay where they are and keep working
(the reverted app still finds them through settings or PATH); they can be removed by deleting
`~/.local/share/optermix/core` (Linux, WSL) or `%LOCALAPPDATA%\OpTermix\core` (Windows).
