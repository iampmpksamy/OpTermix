# M12-S6 (#101): the `opx` command line

The second part of M12-S6, after R2 ([M12-S6-R2.md](M12-S6-R2.md)). Plan decision Q3
([M12-S5-R2-PLAN.md](M12-S5-R2-PLAN.md)) left `opx` for a later slice until a clash with another
program was checked. Checked 2026-12-16; the owner kept the name ("opx-aave podu", 2026-12-16).

## The name

| Where | `opx` found |
|---|---|
| Ubuntu 24.04 (noble), all packages, exact file name | none |
| Arch Linux packages | none |
| Homebrew formulae | none |
| crates.io | `opx`, a helper for 1Password secrets (`cargo install opx` puts it in `~/.cargo/bin`) |
| PyPI | `opx`, an old OpenSwitch development tool |
| npm | `opx`, a template engine plugin with no program |

Nothing installs another `opx` by itself; a person can. So the packages never put ours ahead of
one already on PATH: the deb installs `/usr/bin/opx`, which `~/.cargo/bin` and `/usr/local/bin`
come before; the MSI adds its folder at the end of the user's PATH. `opx --version` says
`opx <version> (OpTermix)`, so which one runs is easy to see.

## What it does (this slice)

A launcher, as the brand plan (G2) describes it. Its own commands (signed requests to a Hub,
tokens never in shell history) are M24-S4.

| Command | Runs |
|---|---|
| `opx`, `opx --help` (`-h`, `help`) | prints its usage |
| `opx --version` (`-V`, `version`) | prints `opx <version> (OpTermix)` |
| `opx connector <args>` | `optermix-connector <args>` |
| `opx desktop <args>` | `optermix-desktop <args>` (`opx desktop` alone opens the window) |
| `opx <anything else> <args>` | `optermix-desktop <anything else> <args>` (`opx ls`, `opx status`, `opx do …`) |

Only the first argument is read; the rest pass unchanged. The programs are looked up beside the
real file of `opx` (links followed), then one folder up. On Linux the program replaces `opx`
(`exec`): signals, the terminal and the exit status are its own. On Windows `opx.exe` is a console
program; it waits for the program and returns its exit code, and leaves Ctrl+C to it.

| Package | Where |
|---|---|
| deb | `/opt/optermix/opx`, and `/usr/bin/opx` a link to it |
| tar.gz | `opx` beside `optermix-desktop` |
| MSI and ZIP | `bin\opx.exe`; the MSI adds `bin` (and only it) to the end of the user's PATH and removes it on uninstall |

Code: `crates/optermix-launcher/src/opx.rs` (a second program of the launcher crate; each program
gets its own Windows file details). Packaging: `scripts/build-linux.sh`,
`scripts/package-linux.py`, `packaging/windows/build-msi.ps1`, `packaging/windows/OpTermix.wxs`.

## Checks

| Check | Where | State |
|---|---|---|
| Arguments routed, programs found beside or one folder up | `cargo test -p optermix-launcher` (2 tests) | **PASS** here |
| `opx --version`; `opx desktop --version` through a link equals `optermix-desktop --version`; `opx connector version --json`; exit code 2 passed through; no program beside it: a message and exit 1 | the 0.14.1 tar.gz's programs with this `opx`, here | **PASS** |
| `package-linux.py` with `opx`: deb file and link, tar.gz file, version probe in the manifest, INSTALL.txt | here, with the 0.14.1 release programs | **PASS** |
| The same in CI (`desktop-linux`: deb contents, tar.gz, a link to `opx`, versions, exit code) | `ci.yml` | on the PR |
| `opx.exe` in `bin\`: its version, `opx desktop --version` equals `optermix-desktop.exe --version`, exit code 2 | `ci.yml` `desktop-windows` | on the PR |
| After the MSI install: `bin\opx.exe` gives the version, its folder once on the user's PATH; after uninstall: gone from PATH | `scripts/m09/upgrade.ps1` (`Windows upgrade`) | when that job runs |
| The Linux package upgrade: `/opt/optermix/opx` is the new version and runs the new connector | `scripts/m09/upgrade.sh` (`Linux upgrade`) | when that job runs |
| `cargo clippy -p optermix-launcher --all-targets -D warnings`; Windows target type-checks | here | **PASS** |

## Threat review (what this adds)

| Addition | Assessment |
|---|---|
| `opx` program | runs only `optermix-desktop` or `optermix-connector`, found by fixed names beside its own resolved file or one folder up, with the arguments as given (no shell, no parsing beyond the first word, no environment read). It reads and writes nothing. Whoever can change those folders (root-owned `/opt/optermix`; the user's own `%LOCALAPPDATA%\Programs\OpTermix`) could already replace the programs: nothing new |
| `/usr/bin/opx` link | inside a root-owned path; no maintainer scripts (still checked in CI) |
| PATH entry (Windows, per user) | only `bin`, holding only `opx.exe`, appended after the person's own entries, so nothing they have is shadowed and no other OpTermix file becomes a command; removed on uninstall (`Permanent="no"`) |
| Another `opx` on the system | ours never replaces or hides it (above); `opx --version` names OpTermix |

## TM-26 secret scan

Every added line on this branch was searched for tokens, keys, passwords, private addresses, the
owner's paths and e-mail: nothing found. The two hits are not secrets: a CI test that points
`HOME` at a scratch folder, and the word "1Password" in the notes on the name.
