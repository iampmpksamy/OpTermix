# herdr-core 0.1.23: integrity checks (Milestone 11, stage F)

Written 2026-12-11. Checks ran from 2026-12-10T19:17:20Z (UTC). Repository: branch
`milestone/m11-architecture`, OpTermix 0.12.0 (`Cargo.toml:13`, `gateway/Cargo.toml:3`,
`connector/Cargo.toml:3`).

**No downloaded binary was executed, by any means.** No `--version`, no `ldd`, no container, no
`chmod +x`, no emulator. Each archive member was extracted by streaming it into a new file
(`tar -xzOf`, `unzip -p`), so no extracted file ever had an execute bit
(`find x -type f -perm /111` found none). No test of OpTermix was run for this document.

Work folder: the M11 scratchpad folder `m11/stageF-core/`, called `work/` below. It is scratch and
may be cleared. `work/raw/` holds API and HTTP answers, `work/dl/<version>/` the downloads,
`work/x/` the extracted members, `work/sig/` the Windows certificate data, `work/src/` the source
tarball. Nothing downloaded was copied into this repository.

Upstream paths are written `core@v0.1.23:<path>:<line>`. They refer to the source tarball of tag
`v0.1.23` (section 6), unpacked in `work/src/tree/`.

## Summary

| # | Check | Result |
|---|---|---|
| 1 | Latest stable is still 0.1.23, tag `v0.1.23`, commit `d2148434…` | PASS |
| 2 | Downloads: Linux x86-64, Linux aarch64, Windows x86-64 of 0.1.23; Linux x86-64 of 0.1.22; both manifests | PASS |
| 3a | Each archive SHA-256 equals its manifest entry (4 archives) | PASS |
| 3b | 0.1.22 Linux archive equals the repository pin (`Dockerfile`, `ci.yml`) | PASS |
| 3c | 0.1.22 Linux binary inside the archive equals the repository's binary pin | PASS |
| 3d | Manifests equal stage B's saved copies; `latest.json` equals the 0.1.23 manifest | PASS |
| 4a | Archive members safe (no absolute path, no `..`, no link, no device) | PASS |
| 4b | Static file facts (type, architecture, interpreter, libraries, version string) | PASS (recorded) |
| 5a | Signature for manifest or archives | NOT PUBLISHED (FAIL as an origin check) |
| 5b | Authenticode signature on Windows `herdr-core.exe` | PRESENT; validity NOT CONFIRMED |
| 5c | GitHub attestations, SBOM, provenance | NOT FOUND |
| 6a | Source tarball of `v0.1.23` names commit `d2148434…` | PASS |
| 6b | Reproducible build comparison | BLOCKED here (no build in M11); possible later, section 6 |
| 7a | PATH reset (stage B) confirmed in source | PASS, with a correction (section 7.1) |
| 7b | OSC 7577 resume mechanism read in source | PASS (section 7.2); no switch to turn it off |
| 8 | All execution tests | **BLOCKED** (section 9) |

## 1. Upstream recheck

Commands (read-only) and answers. Raw answers: `work/raw/`.

| Command | Answer |
|---|---|
| `curl -s -D latest.headers https://releases.herdr.dev/core/latest.json` (twice) | `"version": "0.1.23"`, `"generation": 1`; both answers byte-identical; `cache-control: no-cache`, `last-modified: Tue, 01 Dec 2026 16:05:20 GMT` |
| `gh release list -R herdrdev/herdr-core` | exit 0, no output (no GitHub releases) |
| `gh api repos/herdrdev/herdr-core/releases` | `[]` |
| `gh api 'repos/herdrdev/herdr-core/tags?per_page=5'` | `v0.1.23 d21484342a1431b018f41e753b328ad049983649`, `v0.1.22 6e2984629fcd600b0165f69b2e5b0bda5985ec1c`, then `v0.1.21`, `v0.1.20`, `v0.1.19` |
| `gh api repos/herdrdev/herdr-core/git/ref/tags/v0.1.23` | `"object":{"sha":"d21484342a1431b018f41e753b328ad049983649","type":"commit"}`: a lightweight tag, no tag object, so nothing to sign |
| `gh api repos/herdrdev/herdr-core/commits/v0.1.23` | `d2148434…`, committer date `2026-12-01T15:41:42Z`, message "chore: release 0.1.23", `verification: {verified: false, reason: unsigned}` |
| `gh api repos/herdrdev/herdr-core/commits/v0.1.22` | `6e298462…`, `2026-11-22T19:10:27Z`, "chore: release 0.1.22", `verified: false` |

Result: latest stable herdr-core is **0.1.23**, tag `v0.1.23`, commit
`d21484342a1431b018f41e753b328ad049983649`, dated 2026-12-01. Same as stage B
(`design/upstream/HERDR-CORE-COMPARISON.md:36-44`). **PASS.**

## 2. Downloads

Official URLs only (`https://releases.herdr.dev/core/<version>/…`, the URLs inside the manifests).
`curl -s -f -w "%{http_code} %{size_download}"`.

| File | URL | HTTP | Bytes |
|---|---|---|---|
| 0.1.23 manifest | `https://releases.herdr.dev/core/0.1.23/manifest.json` | 200 | 1302 |
| 0.1.23 Linux x86-64 | `https://releases.herdr.dev/core/0.1.23/herdr-core-linux-x86_64.tar.gz` | 200 | 3407044 |
| 0.1.23 Linux aarch64 | `https://releases.herdr.dev/core/0.1.23/herdr-core-linux-aarch64.tar.gz` | 200 | 3132165 |
| 0.1.23 Windows x86-64 | `https://releases.herdr.dev/core/0.1.23/herdr-core-windows-x86_64.zip` | 200 | 4055642 |
| 0.1.22 manifest | `https://releases.herdr.dev/core/0.1.22/manifest.json` | 200 | 1632 |
| 0.1.22 Linux x86-64 | `https://releases.herdr.dev/core/0.1.22/herdr-core-linux-x86_64.tar.gz` | 200 | 3298845 |

The manifests also list macOS targets; they were not downloaded (OpTermix ships no macOS build).

## 3. Hash verification

Command: `sha256sum` of each archive, compared with `targets.<target>.sha256` of the manifest from
the same version folder.

| Archive | SHA-256 measured | Manifest | Result |
|---|---|---|---|
| 0.1.23 Linux x86-64 | `c2779a183d8dae5183e08a3492b7fcb24e95d5da26386428365a884a9c02066d` | same | PASS |
| 0.1.23 Linux aarch64 | `7ea2d4a3ed1d5b8b93331f72666aabf6e219dc73c1791a84ab4ff4a6ef93483d` | same | PASS |
| 0.1.23 Windows x86-64 | `453e31fdb4827b087ae0e8e596e73882fe66be0d6c9e9d27afe4a90f8b31d723` | same | PASS |
| 0.1.22 Linux x86-64 | `3054ec3992ce80c5715d721caa9dcefa6056721d15dc113f4750afce763ba5df` | same | PASS |

Against the repository pins:

| Pin | Where | Measured | Result |
|---|---|---|---|
| 0.1.22 Linux archive `3054ec39…ba5df` | `deployment/self-host/Dockerfile:27`; `.github/workflows/ci.yml:113,323,403,493,812` | `3054ec39…ba5df` | PASS |
| 0.1.22 Linux binary `b8a6ed37…f619f` | `deployment/self-host/Dockerfile:29`; `.github/workflows/ci.yml:115,138,325,404,494,814` | `b8a6ed378e1c8be04452aa23cf12ddec87f1479627d6b4f9ed7ab65abe8f619f` | PASS |

Other checks:

- Each manifest was fetched twice; the two answers were byte-identical (0.1.23 manifest SHA-256
  `01c2465d…14da3`, 0.1.22 `9779fcb2…b3a7b`). PASS.
- Both manifests are byte-identical to the copies stage B saved on 2026-12-10
  (`m11/upstream-raw/releases/releases.herdr.dev_core_0.1.2{2,3}_manifest.json`). PASS.
- `core/latest.json` is byte-identical to the 0.1.23 manifest. PASS.
- The 0.1.23 hashes equal the candidate entry in the plan
  (`design/upstream/UPSTREAM-INTEGRATION-PLAN.md:66-67`). PASS.

Binary hashes measured here (upstream publishes none; first measurement for 0.1.23):

| File | SHA-256 |
|---|---|
| 0.1.23 Linux x86-64 `herdr-core` | `10efdba04b80f46be9c13a68fc28f9293084456f778f60c49f1ed0e4e6eedbee` |
| 0.1.23 Linux aarch64 `herdr-core` | `87417ce9148f3d6fe9e9da0db11e8f43281d5b4e7ec499cb23a940b16d203054` |
| 0.1.23 Windows `herdr-core.exe` | `8694237ae5e205e4c625aa1dbb8d3eb232f4d14e8b718ef7015f276c53d0a50a` |
| 0.1.23 Windows `conpty/conpty.dll` | `39fba2713e2495117b1591ae8c32a3b904bea7aa66069cf7815e2844c76d75d8` |
| 0.1.23 Windows `conpty/x64/OpenConsole.exe` | `b7fd936c2668b87b9ecf7b3366dc6568afc1c6f981874cba3e955a1c35cf8160` |

## 4. Archive contents and static file facts

### 4.1 Members before extraction

Commands: `tar -tvzf <archive>`, `unzip -l` and `unzip -Z -l`, plus a filter that rejects any member
that is not a regular file or folder, any absolute name, any `..` part, and (zip) any backslash or
link mode.

| Archive | Members | Safety |
|---|---|---|
| 0.1.23 Linux x86-64 | `herdr-core` (8598744, 0755), `LICENSE` (11357), `THIRD-PARTY-NOTICES` (1026166); owner `runner/runner` | PASS |
| 0.1.23 Linux aarch64 | `herdr-core` (7324336), `LICENSE` (11357), `THIRD-PARTY-NOTICES` (1026166) | PASS |
| 0.1.22 Linux x86-64 | `herdr-core` (8279256), `LICENSE` (11357), `THIRD-PARTY-NOTICES` (928919) | PASS |
| 0.1.23 Windows x86-64 | `herdr-core.exe` (9798944), `conpty/conpty.dll` (109920), `conpty/x64/OpenConsole.exe` (1066296), `LICENSE` (11558), `THIRD-PARTY-NOTICES/herdr-core.txt`, `…/Microsoft.Windows.Console.ConPTY-LICENSE.txt`, `…/Microsoft.Windows.Console.ConPTY-NOTICE.md`, 3 folders; 10 entries | PASS |

The Linux archives have no folder: members land at the top level, which is what
`Dockerfile:28-29` and `ci.yml:324-325` expect (`/core/herdr-core`, `$dir/0.1.22/herdr-core`).

### 4.2 Static facts

Commands: `file`, `readelf -h`, `readelf -l` (interpreter), `readelf -d`, `readelf -n`,
`objdump -p` (Windows), and `strings` filtered to version and toolchain strings.

| File | Type and architecture | Interpreter | Needed libraries | Build ID / link time |
|---|---|---|---|---|
| 0.1.23 Linux x86-64 | ELF64 PIE, x86-64, `static-pie linked`, stripped | none | none (`readelf -d`: only `FLAGS BIND_NOW`, `FLAGS_1 NOW PIE`) | GNU build ID `7c1a75c677717ddbef3c34fdc90e092a54fc3fa3` |
| 0.1.23 Linux aarch64 | ELF64 EXEC, AArch64, `statically linked`, stripped | none | none (no dynamic section entries) | `0e73951c0c510b167cc165c4e200eb887dd910e4` |
| 0.1.22 Linux x86-64 | ELF64 PIE, x86-64, `static-pie linked`, stripped | none | none | `51d45eb6ed178c03ff921f6a207ba27a7166fdd4` |
| 0.1.23 `herdr-core.exe` | PE32+ console, x86-64 | n/a | `advapi32`, `bcrypt`, `bcryptprimitives`, `kernel32`, `ntdll`, `shell32`, `user32`, `userenv`, `wtsapi32`, `api-ms-win-core-synch-l1-2-0` (no Visual C++ runtime) | PE time `Tue Dec 1 21:28:06 2026` (host local time); linker 14.44 |
| `conpty.dll`, `OpenConsole.exe` | PE32+ DLL and GUI exe, x86-64 | n/a | Windows API sets | PE time 2026-07-11; Microsoft binaries (section 5) |

All three ELF files have a non-executable stack (`GNU_STACK` flags `RW`) and a `GNU_RELRO` segment.

Embedded strings (`strings | grep`):

| File | Version string found | Toolchain strings |
|---|---|---|
| 0.1.23 Linux x86-64 | `Copy this hc (0.1.23) there? [Y/n]`; `0.1.23` twice | `/rustc/59807616e1fa2540724bfbac14d7976d7e4a3860`, `GCC: (GNU) 9.4.0`, `musl` |
| 0.1.23 Linux aarch64 | `0.1.23` twice | same rustc commit, `GCC: (GNU) 9.4.0`, `musl` |
| 0.1.23 Windows exe | `0.1.23` twice, same prompt text | same rustc commit; source paths with `crates\herdr-core\src\…` |
| 0.1.22 Linux x86-64 | `Copy this hc (0.1.22) there? [Y/n]` | same rustc commit |

The rustc commit is the same in 0.1.22 and 0.1.23. `gh api repos/rust-lang/rust/commits/59807616…`
answers a stable-branch merge ("[stable] Revert …"). The upstream release workflow pins
`RUST_TOOLCHAIN: 1.95.0` (`core@v0.1.23:.github/workflows/release.yml:23`). That this commit is
exactly rustc 1.95.0: NOT CONFIRMED.

Licence files: the Linux `LICENSE` (`c71d239d…`) is byte-identical to this repository's `LICENSE`
and to `LICENSE` in the source tarball; the Linux `THIRD-PARTY-NOTICES` (`57e9c8a2…`) equals
`core@v0.1.23:crates/herdr-core/THIRD-PARTY-NOTICES`. The Windows copies differ only in line endings
(equal after removing carriage returns); the two ConPTY notice files equal
`core@v0.1.23:distribution/windows/*`.

## 5. Signatures, attestations, SBOM, provenance

| Item | Request | Answer | Result |
|---|---|---|---|
| Signature next to manifest or archive | `curl -s -o /dev/null -w '%{http_code}'` for `manifest.json.sig`, `.minisig`, `.asc`, `manifest.sig`, `SHA256SUMS`, `SHA256SUMS.sig`, `<archive>.sig`, `.minisig`, `.asc`, `.sha256`, `.intoto.jsonl`, `.sigstore.json` under `core/0.1.23/` and `core/0.1.22/` | all 404 (38 of 38 requests, `work/raw/sigprobe.txt`) | NOT FOUND |
| Provenance / attestation files | same probe: `provenance.json`, `attestation.json`, `multiple.intoto.jsonl` | 404 | NOT FOUND |
| SBOM files | same probe: `sbom.json`, `sbom.spdx.json`, `sbom.cdx.json`, `bom.json` | 404 | NOT FOUND |
| GitHub attestations, repository | `gh api repos/herdrdev/herdr-core/attestations/sha256:<h>` for the 0.1.23 Linux x86-64, aarch64 and Windows archives and the Linux x86-64 binary | `{"message":"Not Found",…,"status":"404"}` for all four | NOT FOUND |
| GitHub attestations, organization | `gh api orgs/herdrdev/attestations/sha256:c2779a18…` | `404 Not Found` | NOT FOUND |
| `gh attestation verify` | `gh attestation verify <archive> --repo herdrdev/herdr-core` | `unknown command "attestation" for "gh"` (installed gh 2.45.0 has no such command) | NOT RUN; the API answers above cover it |
| GitHub SBOM | `gh api repos/herdrdev/herdr-core/dependency-graph/sbom` | `404 Not Found` | NOT FOUND |
| Signed release commit or tag | section 1 | commit `verified: false, reason: unsigned`; tag is lightweight | NOT SIGNED |
| Authenticode on `herdr-core.exe` | `objdump -p`: data directory entry 4 "Security Directory" at file offset `0x954800`, size `0x3d20` (15648 bytes, ends at end of file). The block was copied out (`dd`) and its PKCS#7 data parsed with `openssl pkcs7 -print_certs` and `openssl x509` (parsing data only; the exe was not run) | signer `CN=herdr, O=herdr, L=Wilmington, ST=Delaware, C=US`, issued by `Microsoft ID Verified CS EOC CA 04` → `Microsoft ID Verified Code Signing PCA 2021` → `Microsoft Identity Verification Root Certificate Authority 2020`; signer certificate valid `2026-11-30 13:27:30` to `2026-12-03 13:27:30` GMT (3 days, short-lived); digest algorithm SHA-256; a timestamp countersignature object (`1.3.6.1.4.1.311.3.3.1`) is present | PRESENT; **validity NOT CONFIRMED** |
| Authenticode on `conpty.dll`, `OpenConsole.exe` | same method | signer `CN=Microsoft Corporation`, issuer `Microsoft Code Signing PCA 2024` | PRESENT; validity NOT CONFIRMED |

This settles one open item of stage B (`design/upstream/UPSTREAM-SECURITY-REVIEW.md:107-108`,
`design/upstream/UPSTREAM-INTEGRATION-PLAN.md:246`): the 0.1.23 Windows `herdr-core.exe` carries an
Authenticode signature block naming `herdr` as signer. The upstream workflow signs with Azure
Artifact Signing only when its signing profile is set
(`core@v0.1.23:.github/workflows/release.yml:132-141,164-175`). What was **not** checked: that the
signed digest matches the file, that the chain and timestamp verify, and revocation. No
Authenticode verifier (`osslsigncode`, `signtool`) is installed here; this belongs to the Windows VM
test W1 (section 9). Whether the 0.1.22 exe is signed: not checked (not downloaded).

## 6. Source-based verification

| Step | Command | Result |
|---|---|---|
| Fetch source of the tag | `gh api repos/herdrdev/herdr-core/tarball/v0.1.23 > herdr-core-v0.1.23.tar.gz` | 622814 bytes, SHA-256 `b33962af7a7e76dfba22d2fdcc28f28ea775bee153e160e1df988ebd391eaabe`; 227 entries under `herdrdev-herdr-core-d214843/`; member filter as in 4.1: no link, no absolute name, no `..` |
| Commit inside the tarball | `gzip -dc … \| git get-tar-commit-id` | `d21484342a1431b018f41e753b328ad049983649` = the tag's commit. **PASS** |
| Version in the source | `core@v0.1.23:crates/herdr-core/Cargo.toml:3` | `version = "0.1.23"` |
| Packaged notices equal the source | section 4.2 | PASS |

The GitHub tarball is made by GitHub from the same repository, so it proves which commit the tag
names, not that the published binaries came from it.

**Reproducible build comparison: BLOCKED here** (Milestone 11 allows no builds, `AGENT-RULES` 3;
and a build of this size is heavy for this host). What it would need, from the source:

- Toolchain: Rust `1.95.0` (`release.yml:23`), targets `x86_64-unknown-linux-musl` and
  `aarch64-unknown-linux-musl` (`release.yml:32-33`), Zig `0.16.0` (`release.yml:54-56`), command
  `cargo build --release --locked --target <target> -p herdr-core` (`release.yml:70`), the Windows
  `+crt-static` flag (`core@v0.1.23:.cargo/config.toml`).
- The `vendor/ghostty` submodule at commit `1e5cdb865807abc990181efb8ebfa9122955cce2`
  (`gh api 'repos/herdrdev/herdr-core/contents/vendor/ghostty?ref=v0.1.23'`). The GitHub tarball
  does **not** contain it (`vendor/ghostty` is empty, 0 files), so a build needs a Git clone with
  submodules.
- Compare the **binary** hashes (section 3 table), not the archive hashes: the archive is made with
  plain `tar -czf` (`core@v0.1.23:scripts/package:25`), which records the runner's user and the
  build time, so archive bytes cannot match.
- Expected obstacles (NOT CONFIRMED until tried): upstream builds on `ubuntu-latest` and
  `ubuntu-22.04-arm` runners (`release.yml:32-33`); no `SOURCE_DATE_EPOCH` or path remapping is set
  in the workflow; build paths may be embedded (the Windows exe contains `crates\herdr-core\src\…`
  paths). A bit-for-bit match is therefore uncertain; a mismatch would need a diff of sections, not
  a verdict.
- The Windows build cannot be compared for signed bytes: the signature changes the file. Compare
  after stripping the signature, or compare unsigned sections.
- Where: a disposable build VM, not this host.

## 7. Static confirmation of two behaviour changes

### 7.1 Environment reset on an implicit core start (stage B 3.2)

Call chain, all at tag `v0.1.23` under `crates/herdr-core/src/`:

1. `hc connect` (what the Hub and the connector run: `protocol/rea-protocol/src/hc.rs:251-265`,
   `connector/src/core_link.rs:397-398`) goes to `cli.rs:526-535` → `connect`, `cli.rs:721-722` →
   `platform/mod.rs:247-253` (`connect_for_app`, on Linux and Windows `client::connect_or_start`) →
   `client.rs:77-78` → `connect_starting(paths, false)` → `client.rs:98` `spawn_core(paths, false)`.
2. Only `hc server start` and `hc server restart --fresh` start the core explicitly
   (`cli.rs:572`, `client.rs:81-83`).
3. `client.rs:227-229`: for a core start without a restart hand-off,
   `platform::core_environment(&mut cmd, &paths.state, !explicit)`, so `implicit = true`.
4. Unix, `platform/unix_login.rs:50-94`: the new environment starts **empty** and copies only
   `HOME USER LOGNAME SHELL LANG LC_*` (`:56-67`), the core inputs (`:70`, list at
   `platform/mod.rs:76-99`, including `HC_SESSION`, `HC_SOCKET`, `HC_INSTALL_DIR`,
   `HERDR_RELEASES_URL`, `XDG_*`), SSH login variables (`:71`) and the systemd session set (`:73`);
   then **`PATH` is set to the system path** (`:92`; value at `:35-39`:
   `/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin`) and `TMPDIR` (`:93`).
5. `unix_login.rs:111-112`: the login shell (`$SHELL`, else `/bin/sh`) is run to capture its
   environment.
6. `unix_login.rs:139-157`: the final `PATH` is the **login shell's `PATH` first**, then every
   directory of the caller's `PATH` that is not already present is **appended at the end**.
7. `platform/unix.rs:287-291`: when the start is clean, the launcher's environment is cleared
   (`env_clear`) before the new one is applied. The systemd path does the same
   (`platform/systemd.rs:88,102`).
8. Windows, `platform/mod.rs:128-169`: the environment is cleared and rebuilt from the user's
   registry environment (`platform/windows_env.rs:14-38`, `CreateEnvironmentBlock`), plus the core
   inputs and `USERPROFILE LOCALAPPDATA APPDATA USERNAME`. The caller's `PATH` is **not** appended
   on Windows.

**Result: PASS, with a correction to stage B.** Stage B says a fresh core "resets `PATH`, so
terminals would no longer find the bundled `hc` first" (`HERDR-CORE-COMPARISON.md:72`). The code
shows:

- Linux and the Hub container: the caller's `PATH` entries are kept but moved **after** the login
  shell's `PATH`. The bundled folder (`/opt/optermix/core`, `Dockerfile:51`; the desktop's folder,
  `src/rea.rs:177-192`) is still on `PATH`, but last. `hc` in a terminal resolves to the bundled core
  only if no other `hc` comes earlier, for example an official Herdr in `~/.local/bin`. Stage B's
  "no longer first" is right; "no longer found" is not.
- Windows: the caller's `PATH` is dropped. The desktop's bundled core folder is not on a terminal's
  `PATH` unless it is in the registry `PATH`.
- Both: environment variables set by OpTermix for its own process no longer reach terminals,
  except the listed core inputs. `HC_SESSION` survives (`platform/mod.rs:77`).

What `PATH` the Hub container's login shell produces for user `rea`: NOT CONFIRMED (needs
execution, test T1).

### 7.2 OSC 7577 resume

All at tag `v0.1.23` under `crates/herdr-core/src/`:

| Part | Where | What the code does |
|---|---|---|
| Token | `resume.rs:15`, `resume.rs:77-89`, `api/run.rs:163,218-224` | every new terminal gets a random token (`platform::random_hex`) in `OSC7577_TOKEN` in its environment |
| Client cannot set the token | `api/run.rs:289-296` (test) | a `terminal.run` environment override of `OSC7577_TOKEN` is dropped |
| Token kept out of other processes | `client.rs:234`, `cli.rs:357` | a core or holder started from inside a terminal does not inherit it |
| Frame | `resume/protocol.rs:108-109` | `ESC ] 7577 ;` … BEL or `ESC \`, at most 8192 bytes |
| Authentication | `resume/protocol.rs:193-199`, `:214-228` | `mac = SHA-256(body ":" token)`, compared in constant time; report time must be within 60 s of the core's clock (`:223`) |
| Who may report | `resume.rs:109-132` | the reporting pid must be alive, owned by the same user, and a descendant of the terminal's root process |
| Report limits | `resume.rs:141-147`; `resume/protocol.rs:99-101` (test) | at most 256 tracked pids per terminal; at most 64 arguments |
| Off when unsafe | `resume.rs:19-33`; `platform/unix_resume.rs:10-15` | resume is switched off for all terminals when the core runs as root or with a different effective user, or when the state folder is not owned by the user or has any group/other permission bit (`mode & 0o077`) |
| When it runs | `kept.rs:103-108` | when a **kept** terminal is recovered, the last accepted report is turned into a launch record and run instead of a bare shell; if the reporting program is still alive, nothing is launched (`resume.rs:196-198`) |
| Launch record | `resume/launch.rs:16-47` | a private file `resume-<id>-<32 hex>.json` in the state folder, holding argv, folder and shell; a missing reported folder cancels the launch (`:25-28`) |
| Rapid loss | `resume.rs:16-17,169-175` | a resumed program that is lost again within 10 s loses its record |
| Configuration | `config.rs` has no resume key; no environment switch found (`grep -i resume` over `crates/herdr-core/src`, `docs/`) | **resume cannot be turned off** by configuration in 0.1.23 |
| OpenRPC | `core@v0.1.23:schema/hc.openrpc.json:847,1335,1856,1861` | `keep`: "Recover a lost terminal in place using its OSC 7577 resume command, if available, or a shell" |

**Result: PASS** (mechanism confirmed as stage B described,
`UPSTREAM-SECURITY-REVIEW.md:79`). New for OpTermix: since the core has no switch, "resume off by
default" for Hub-started terminals cannot be done in core configuration. OpTermix would need its own
measure, for example not keeping such terminals, or a core change upstream. Which measure works:
NOT CONFIRMED; it is a decision input for test T4.

The MAC is a plain SHA-256 over body and token, not HMAC. With the secret at the end, the
length-extension weakness of plain SHA-256 does not apply in the usual way; any program inside the
terminal can read the token anyway (`UPSTREAM-SECURITY-REVIEW.md:79`). No further finding.

## 8. What these checks prove, and what they do not

- The manifest and the archives come from the **same server**, `releases.herdr.dev`. A matching
  hash proves the archive was not changed **in transit** and matches what that server published. It
  does **not** prove who built it or from which source: anyone who can write to that server can
  publish a matching pair.
- The repository pin for 0.1.22 adds one thing: the 0.1.22 file has not changed since OpTermix
  pinned it.
- No independent origin proof exists for the Linux archives: no signature, no attestation, no
  provenance, no signed commit or tag (section 5).
- The Windows `herdr-core.exe` carries an Authenticode block naming `herdr`; once verified (W1) it
  would be the only origin evidence, and only for Windows.
- The source tarball proves which commit the tag names (section 6). Linking the binaries to that
  commit needs the reproducible build comparison, which was not done.

## 9. Execution tests: BLOCKED

All tests that run herdr-core 0.1.23 are **BLOCKED** on this host:

- This host is the production homelab and has no isolated VM.
- Owner decision OD-12 (`design/ARCHITECTURE-DECISIONS.md:81`): "An unsigned upstream binary is
  never executed on the production host: herdr-core 0.1.23 runs only in a disposable VM or an
  independently isolated staging system, with networking off during the tests; otherwise its
  execution tests are BLOCKED."

No execution outcome exists for 0.1.23 with OpTermix: no recorded outcome.

### 9.1 Plan to run them later in a VM

Preparation (done once, before networking is switched off):

1. A disposable VM on a machine other than the production host (Linux x86-64; a second Windows 11
   x86-64 VM for W-tests). Take a snapshot before the tests; destroy the VM afterwards.
2. Bring in, read-only (ISO or read-only share): the four archives and two manifests of section 2;
   the OpTermix 0.12.0 source at the M11 branch; a Hub image of 0.12.0 built beforehand; Node 22 and
   the Rust toolchain for the suites. Inside the VM, check every archive with `sha256sum -c` against
   section 3 and every binary against the binary table. Stop on any mismatch.
3. Switch networking off (OD-12). Test shells use an empty `HISTFILE`. A dedicated unprivileged
   test user with a private state folder (`chmod 700`).
4. Record for each test: date, VM image id, core binary hash, commands, output, PASS/FAIL.

| # | Test | Steps | Pass criterion |
|---|---|---|---|
| T1 | PATH reset | (a) Put a decoy script named `hc` in `~/.local/bin` that only prints `DECOY`. Start the core implicitly as the desktop and Hub do: `HC_SESSION=t1 PATH=/opt/optermix/core:/usr/bin:/bin hc connect` with 0.1.23 installed at `/opt/optermix/core`. In a new terminal: `echo "$PATH"`, `command -v hc`, `hc --version`. (b) Same with `hc server start` first (explicit start). (c) Hub image with 0.1.23 swapped in: same three commands inside a Hub-started terminal. (d) Windows VM: desktop-bundled core, `where hc` in a new terminal. | Records the real order. Expected from 7.1: (a) login `PATH` first, `/opt/optermix/core` last, decoy wins; (b) caller's `PATH` kept, bundled `hc` wins; (c) bundled `hc` resolves only if nothing earlier; (d) bundled folder absent. The OpTermix fix (explicit start or profile line) passes only if `command -v hc` names the bundled core in (a), (c) and (d) |
| T2 | Process lifecycle | Start the core; open 5 kept terminals (one running `vim`, one `top`); close the `vim` terminal; `hc server stop`, then start; kill the core process with `SIGKILL`; reboot the VM. After each step: `ps -eo pid,ppid,stat,cmd` for stopped or zombie processes, `core.log` holder lines (`runtime/holder_log.rs`) | no stopped (`T`) or zombie process left; the closed `vim` is gone (#387); `core.log` names the lost holder after the kill; no core left running after stop |
| T3 | Session continuity | With **0.1.22** running, create kept terminals with known screen text and scrollback; stop; replace the binary with 0.1.23 (hash-checked); start; then attach two viewers to a terminal printing 50 MB of coloured text | every terminal back with its screen and scrollback; terminal ids unchanged; both viewers end with identical byte counts (#403) |
| T4 | Agent recovery, resume off by default | (a) In a kept terminal, run a test program that sends a valid OSC 7577 report (token from its environment, current time); kill the core; start it; record whether the program restarts. (b) Repeat with: wrong token; time 61 s off; report from a process outside the terminal's tree; state folder `chmod 755`; core run as root. (c) Repeat (a) for a terminal started through the Hub (`terminal.run` with `keep:true`, `gateway/src/api.rs:483`) and through the connector (`connector/src/core_link.rs:102-105`). (d) Apply the OpTermix measure chosen for "off by default" and repeat (c) | (a) restarts (confirms 7.2); (b) never restarts, and `core: OSC 7577 resume disabled` is printed for the last two; (d) **no program restarts by itself** for Hub- or connector-started terminals unless the machine policy allows it. Without a working measure, 0.1.23 is not adopted (risk U12, `UPSTREAM-SECURITY-REVIEW.md:103`) |
| T5 | Protocol compatibility with OpTermix 0.12.0 | `cargo test` for gateway, connector and `rea-protocol`; `node gateway/tests/e2e.mjs` with `REA_GW_HC` pointing at 0.1.23 (as `.github/workflows/ci.yml:326-333`); `scripts/ci/connector-harness.mjs` on Linux and Windows; check the hello: version `0.1.23`, generation 1, all methods of `gateway/src/core.rs:16-33` present; status events for a terminal on an SSH machine carry `status_ms` through connector and Hub (`protocol/rea-protocol/src/wire_connector.rs:963-1027`) | all suites pass unchanged; `MIN_CORE_VERSION` `0.1.22` (`wire_connector.rs:576`) accepts 0.1.23; no method missing |
| T6 | Rollback to 0.1.22 | After T3 and T4: stop 0.1.23; put back the 0.1.22 binary (`b8a6ed37…`; `hc update` cannot downgrade, `HERDR-CORE-COMPARISON.md:169-171`); start; attach the Hub; read `core.log` | kept terminals and screens back under 0.1.22; state written by 0.1.23 (new holder fields, `resume-*.json` records) does not stop 0.1.22 from starting; Hub and connector reconnect; leftover `resume-*.json` files listed for cleanup |
| W1 | Windows signature | In the Windows VM: `Get-AuthenticodeSignature herdr-core.exe \| Format-List Status, StatusMessage, SignerCertificate, TimeStamperCertificate` and `signtool verify /pa /v herdr-core.exe`; same for `conpty.dll` and `OpenConsole.exe` | `Status: Valid`, signer `CN=herdr`, timestamp present (the signer certificate expired 2026-12-03, so validity depends on the timestamp) |
| R1 | Reproducible build (optional) | In a separate build VM, section 6 recipe | binary hashes equal section 3, or a recorded section-level diff |

After the tests: restore the snapshot or destroy the VM; remove only the named test files; record
results in this folder as a new dated file. Adopting 0.1.23 remains the owner's decision
(`UPSTREAM-INTEGRATION-PLAN.md`, approval table section 4.5).

## NOT CONFIRMED

- Validity of the Authenticode signatures on `herdr-core.exe`, `conpty.dll` and `OpenConsole.exe`
  (digest, chain, timestamp, revocation): presence and certificate names only (section 5; test W1).
- Whether the 0.1.22 Windows exe is signed: not downloaded.
- Whether the `404` answers for attestations and SBOM mean "none exists" or "not visible to this
  account" (same caveat as `UPSTREAM-SECURITY-REVIEW.md:109-110`).
- That rustc commit `59807616…` is exactly Rust 1.95.0 (section 4.2).
- Whether a rebuild from `v0.1.23` reproduces the published binaries (section 6).
- The `PATH` the Hub container's login shell gives user `rea`, and so whether `hc` in Hub
  terminals still resolves to `/opt/optermix/core/hc` (section 7.1; test T1).
- Which OpTermix measure can keep OSC 7577 resume off by default, given the core has no switch
  (section 7.2; test T4).
- Every runtime behaviour of 0.1.23: nothing was executed.
