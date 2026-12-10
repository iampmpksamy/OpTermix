# Fixtures: what the staging machine needs

Everything is brought in during the **preparation phase** (network allowed, no upstream binary
executed yet), checked, and then the snapshot is taken and networking is switched off. Bring
inputs on a read-only medium or a read-only share; never mount a production disk or share.

## 1. Upstream artifacts (`STAGING_ARTIFACTS`)

Fetch from the official URLs (INTEGRITY.md section 1) on the staging machine or on any machine
without production credentials, then check with `sha256sum -c` (INTEGRITY.md section 4) before
anything else. Layout expected by `scripts/10-verify-integrity.sh`:

```
$STAGING_ARTIFACTS/
  0.1.23/manifest.json
  0.1.23/herdr-core-linux-x86_64.tar.gz
  0.1.23/herdr-core-linux-aarch64.tar.gz
  0.1.23/herdr-core-windows-x86_64.zip
  0.1.22/manifest.json
  0.1.22/herdr-core-linux-x86_64.tar.gz
  0.1.22/herdr-core-windows-x86_64.zip
  src/herdr-core-v0.1.23.tar.gz          (optional; gh api repos/herdrdev/herdr-core/tarball/v0.1.23)
```

## 2. Certificate fixtures (`STAGING_FIXTURES`)

```
$STAGING_FIXTURES/
  roots/root2020.crt   Microsoft Identity Verification Root Certificate Authority 2020 (DER)
  roots/root2011.crt   Microsoft Root Certificate Authority 2011 (DER)
  roots/root2010.crt   Microsoft Root Certificate Authority 2010 (DER)
  crl/*.crl            current CRLs (DER), fetched the day of the test
```

Roots: the URLs and SHA-256 values are in INTEGRITY.md section 3; the script refuses a root
whose hash differs. CRLs, from the `CRL Distribution Points` of the certificates:

| CRL | URL |
|---|---|
| Microsoft ID Verified CS EOC CA 04 (0.1.23 signer) | `https://www.microsoft.com/pkiops/crl/Microsoft%20ID%20Verified%20CS%20EOC%20CA%2004.crl` |
| Microsoft ID Verified CS AOC CA 03 (0.1.22 signer) | `https://www.microsoft.com/pkiops/crl/Microsoft%20ID%20Verified%20CS%20AOC%20CA%2003.crl` |
| Microsoft ID Verified Code Signing PCA 2021 | `https://www.microsoft.com/pkiops/crl/Microsoft%20ID%20Verified%20Code%20Signing%20PCA%202021.crl` |
| Microsoft Identity Verification Root CA 2020 | `https://www.microsoft.com/pkiops/crl/Microsoft%20Identity%20Verification%20Root%20Certificate%20Authority%202020.crl` |
| Microsoft Public RSA Timestamping CA 2020 | `https://www.microsoft.com/pkiops/crl/Microsoft%20Public%20RSA%20Timestamping%20CA%202020.crl` |

Record the fetch time; a CRL proves nothing after its `nextUpdate`.

## 3. Source and toolchains for the reproducible build (R1)

Fetched in the preparation phase, so the build itself can run offline:

| Item | Exact version | How |
|---|---|---|
| herdr-core source | tag `v0.1.23` = commit `d21484342a1431b018f41e753b328ad049983649` | `git clone https://github.com/herdrdev/herdr-core && git -C herdr-core checkout --detach d21484342a1431b018f41e753b328ad049983649 && git -C herdr-core submodule update --init` |
| `vendor/ghostty` submodule | commit `1e5cdb865807abc990181efb8ebfa9122955cce2` | from the step above; check `git -C herdr-core/vendor/ghostty rev-parse HEAD` (the GitHub tarball does **not** contain it) |
| Rust | `1.95.0` (`core@v0.1.23:.github/workflows/release.yml:23`), targets `x86_64-unknown-linux-musl`, `aarch64-unknown-linux-musl`, `x86_64-pc-windows-msvc` | `rustup toolchain install 1.95.0 --profile minimal`, `rustup target add …`; record `rustc -vV` (its commit-hash must be `59807616e1fa2540724bfbac14d7976d7e4a3860`, the one inside the published binaries) |
| Zig | `0.16.0` (`release.yml:54-56`) | the official tarball for the host, checked against the published minisign signature or checksum of ziglang.org |
| Crates | from `Cargo.lock` of the tag | `cargo fetch --locked` (fills `CARGO_HOME`) |
| Zig packages of ghostty | from `vendor/ghostty/build.zig.zon` | one online `cargo build` warms the Zig cache, or `zig build --fetch` in `vendor/ghostty`; NOT CONFIRMED which is enough |
| Windows | Windows Server 2022 or Windows 11 with Visual Studio 2022 Build Tools (MSVC linker 14.44, the linker version recorded in the exe, stage F section 4.2) | record `link.exe` version |

## 4. OpTermix inputs

| Item | Where from |
|---|---|
| OpTermix source at the M11 handover commit | a `git bundle` of branch `milestone/m11-architecture` (no remote credentials on staging) |
| Hub image with 0.1.22 (the baseline) | `docker build -f deployment/self-host/Dockerfile -t optermix-hub:stg-0.1.22 .` in the preparation phase (it downloads and hash-checks 0.1.22, `deployment/self-host/Dockerfile:25-29`) |
| Hub image with 0.1.23 | derived from the baseline image: copy the hash-checked 0.1.23 `herdr-core` over `/opt/optermix/core/herdr-core` and check `sha256sum` = `10efdba0…eedbee` inside the image (a two-line Dockerfile `FROM optermix-hub:stg-0.1.22` / `COPY --chmod=0755 herdr-core /opt/optermix/core/herdr-core`, built offline) |
| Node 22 and the Rust toolchain for the OpTermix suites | same versions as CI (`.github/workflows/ci.yml`); `cargo fetch --locked` and `npm ci` done online |
| Windows: OpTermix 0.12.0 MSI | the published release asset, checked against its `SHA256SUMS-windows.txt` |
| Windows: `signtool.exe` | Windows SDK; or PowerShell `Get-AuthenticodeSignature` only |

## 5. Machine set-up

- A dedicated unprivileged user (for example `stg`), login shell `/bin/bash`, empty `~/.ssh`,
  no keyring entries, no `~/.config/herdr-rea`, `~/.config/optermix` or `~/.config/herdr-core`.
- `STAGING_WORKDIR` short (for example `/srv/stg`), owned by that user, mode 0700. The scripts set
  each core's `XDG_RUNTIME_DIR` under it; the socket path must stay under the system limit.
- `HISTFILE=` in every test shell.
- Tools: `bash`, `sha256sum`, `tar`, `unzip`, `openssl` (3.x), `python3` (3.9+), `readelf`,
  `pgrep`, `base64`; `docker` for the Hub rows; optional `osslsigncode`, `diffoscope`,
  `shellcheck`.
- No systemd user session is needed. Where a user manager runs, the core may be started as a
  transient systemd unit (`core@v0.1.23:crates/herdr-core/src/client.rs:238`), which builds the
  environment its own way and sets `XDG_RUNTIME_DIR` to the manager's folder
  (`platform/systemd.rs:88-102`). Whether the scripts' private `XDG_RUNTIME_DIR` avoids that path:
  NOT CONFIRMED. Run each test case twice where it matters (T1, T4): once in a session without a
  user manager (for example a console login with lingering off) and once in a desktop session,
  and record which path the core took (`ps -o pid,ppid,cmd`, a `hc-serve-…` unit in
  `systemctl --user list-units`, `core.log`).

## 6. Fixture programs and files (created by the scripts)

| Fixture | Made by | Purpose |
|---|---|---|
| Decoy `hc` in `<fake home>/.local/bin` that prints `DECOY-HC` | `30-t1-path-order.sh` | an `hc` earlier on the login `PATH` (T1, R7) |
| `<fake home>/.profile` putting `~/.local/bin` first | `30-t1-path-order.sh` | what a stock profile does |
| `osc7577-report.sh` | shipped in `scripts/` | a program that registers itself for resume with a valid, wrong-token or late report (T4, R6) |
| Core `config.toml` with `shell = ["/bin/sh", "-c", "unset OSC7577_TOKEN; exec \"${SHELL:-/bin/sh}\""]` | `40-t4-resume.sh` cases E and F | the proposed R6 adapter, layer 2 |
| Start command prefix `unset OSC7577_TOKEN;` | `40-t4-resume.sh` case D | the proposed R6 adapter, layer 1 |
| Core `config.toml` with `restore_screen = true` | `70-rollback.sh` | screens shown after recovery |
| Three kept terminals printing `RB-MARK-<n>` and 2000 lines | `70-rollback.sh` | screen and id continuity |
