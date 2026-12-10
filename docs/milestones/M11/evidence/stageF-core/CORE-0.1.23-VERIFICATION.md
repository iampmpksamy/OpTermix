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

## Final validation (2026-12-11)

Written 2026-12-11 (local date); work ran 2026-12-10T21:33Z to 21:53Z (UTC). Owner's brief:
M11 final validation prompt, section 8. **0.1.22 stays the baseline.** **No herdr-core binary,
0.1.22 or 0.1.23, was executed**, by any means; every check below reads bytes only. No VM, no
container, no test of OpTermix. The staging scripts written for this section were only
syntax-checked (`bash -n`), never run. B1 (execution tests) and B2 (reproducible build) stay
**BLOCKED**: there is no staging machine.

Work folder: the M11 scratchpad `m11/final/core/` (called `final/` below; scratch, may be
cleared). Network reads made: PyPI (package metadata and six wheels), `www.microsoft.com` and
`crl.microsoft.com` (three root certificates, eight CRLs), and
`https://releases.herdr.dev/core/0.1.22/herdr-core-windows-x86_64.zip` (HTTP 200, 3953341 bytes,
2026-12-10T21:39:52Z). Nothing was written to GitHub.

New package: [../../staging-package/README.md](../../staging-package/README.md) (test plan,
fixtures, integrity values, rollback tests, guarded scripts).

### F0. Summary of changes to the results above

| # | Check | Before (stage F) | Now |
|---|---|---|---|
| 5b | Authenticode on 0.1.23 `herdr-core.exe` | PRESENT; validity NOT CONFIRMED | **PASS offline** (digest, signatures, chain, timestamp, CRL); Windows-native W1 still BLOCKED (F1) |
| 5b' | Authenticode on `conpty.dll`, `OpenConsole.exe` | PRESENT; validity NOT CONFIRMED | **PASS offline** (leaf CRL not fetched, F1) |
| new | 0.1.22 Windows archive and exe | not downloaded | archive and exe equal the repository pins (`.github/workflows/ci.yml:406-407`); exe **signed by the same validated identity**, PASS offline (F1) |
| 7b | Resume cannot be turned off | no switch | still no switch; a supported configuration (`shell`) plus a downstream adapter can keep it off; design and tests in F2 |
| 7a | PATH (R7) | explicit start proposed | explicit start confirmed as the fix, with one new condition: no SSH login variable in the start environment on Linux (F2) |
| 6b | Reproducible build | BLOCKED | still **BLOCKED** (B2); exact procedure written, Windows comparison method validated (F3) |
| new | Unverified install and update paths | listed in design | re-read with exact lines and the check M12 must add (F4) |

### F1. Windows Authenticode, offline

**Tools.** No Authenticode verifier was installed (`osslsigncode`, `signtool` absent). A Python
venv was made in `final/venv` with pinned, hash-checked wheels, installed with
`pip install --require-hashes --only-binary :all: --no-deps -r final/requirements.txt`
(2026-12-10T21:33:18Z). Hashes were taken from the PyPI JSON API
(`https://pypi.org/pypi/<name>/json`), the same origin as the files (trust on first use):

| Package | Version | Wheel SHA-256 | Source |
|---|---|---|---|
| signify | 0.9.3 | `c67f327e34e480e18ff7c4d56f48703dc40e12bd77a4cccfebc0fd0e1fd4e3da` | PyPI, uploaded 2026-10-11 |
| certvalidator | 0.11.1 | `77520b269f516d4fb0902998d5bd0eb3727fe153b659aa1cb828dcf12ea6b8de` | PyPI |
| asn1crypto | 1.5.1 | `db4e40728b728508912cbb3d44f19ce188f218e9eba635821bb4b68564f8fd67` | PyPI |
| oscrypto | 1.3.0 | `2b2f1d2d42ec152ca90ccb5682f3e051fb55986e1b170ebde472b133713e7085` | PyPI |
| mscerts | 2026.11.17 | `2615cb8c0109d96a52f879cab3b32aa519a39ff1b9f2e2167fee0334d0eede25` | PyPI (Microsoft trusted-root list as a bundle) |
| typing_extensions | 4.16.0 | `481caa481374e813c1b176ada14e97f1f67a4539ce9cfeb3f350d78d6370c2e8` | PyPI |

oscrypto 1.3.0 cannot parse the version string of OpenSSL 3.0.13 ("Error detecting the version of
libcrypto"). One local change was made inside the venv, the same regular-expression fix upstream
oscrypto made after 1.3.0: `\d\.\d\.\d` became `\d+\.\d+\.\d+` in
`oscrypto/_openssl/_libcrypto_ctypes.py:43` and `_libcrypto_cffi.py:40` (diff saved as
`final/oscrypto-local-patch.diff`). The installed package is therefore no longer byte-identical
to the hashed wheel; for that reason every signify result was cross-checked independently:

- a standard-library Python script written for this check (`final/authcheck.py`; its packaged
  copy is `../../staging-package/scripts/authenticode_check.py`) that computes the Authenticode
  PE digest (all bytes except the checksum field, the security directory entry and the
  certificate table), parses the PKCS#7 by hand, and writes the signed attributes, signatures and
  certificates to files;
- OpenSSL 3.0.13 for the RSA signatures (`openssl dgst -sha256 -verify`), the chains
  (`openssl verify -attime <timestamp> -CAfile <root fetched from Microsoft>`) and the CRLs.

Commands, in order (outputs in `final/signify-run.txt`, `final/signify-herdr-core-verbose.txt`,
`final/authcheck-run.txt`, `final/openssl-run.txt`, `final/openssl-0.1.22-run.txt`,
`final/crl-run.txt`):

```
venv/bin/python -I -m signify.authenticode.cli <exe|dll> ...          (21:33:50Z)
venv/bin/python -I -m signify.authenticode.cli -v herdr-core.exe
python3 -I authcheck.py <file> <out>                                    (per file)
openssl dgst -sha256 -verify leaf.pub -signature signature.bin signed-attrs.der
openssl verify -attime <genTime> -CAfile ms/root2020.pem -untrusted inter.pem -purpose any -show_chain leaf.pem
openssl verify -attime <genTime> -CAfile ms/root2020.pem -untrusted tsa-ca.pem -purpose timestampsign tsa-leaf.pem
openssl crl -inform DER -in <crl> -CAfile <issuer> -noout ; serial lookups   (21:36:01Z onward)
```

Trust anchors were **not** taken from inside the signature (it embeds a copy of its own root,
which proves nothing). Each root was downloaded from Microsoft over HTTPS and its SHA-256 was found
in the `mscerts` bundle (545 certificates):

| Root | SHA-256 | In `mscerts` |
|---|---|---|
| Microsoft Identity Verification Root Certificate Authority 2020 | `5367f20c7ade0e2bca790915056d086b720c33c1fa2a2661acf787e3292e1270` | yes; equals the copy embedded in the signature |
| Microsoft Root Certificate Authority 2011 | `847df6a78497943f27fc72eb93f9a637320a02b561d0a91b09e87a7807ed7c61` | yes |
| Microsoft Root Certificate Authority 2010 | `df545bf919a2439c36983b54cdfc903dfa4f37d3996d8d84b4c31eec6f3c163e` | yes |

Results:

| Check | 0.1.23 `herdr-core.exe` | 0.1.22 `herdr-core.exe` | `conpty.dll` / `OpenConsole.exe` (0.1.23 = 0.1.22) |
|---|---|---|---|
| signify `explain_verify()` | `OK` | `OK` | `OK` / `OK` |
| PE digest computed = digest in SpcIndirectDataContent | `59133693…2d7c51` = same: **match** | `e2d29824…e37434`: **match** | `336ccc3c…34898`, `c1af5f63…40ffb`: **match** |
| SHA-256 of SpcIndirectDataContent = signed `messageDigest` | `edf11c2b…51344e`: match | `d893e835…ca42697`: match | match / match |
| Signer RSA signature over the signed attributes (OpenSSL) | `Verified OK` | `Verified OK` | `Verified OK` |
| Signer | `CN=herdr, O=herdr, L=Wilmington, ST=Delaware, C=US`, serial `33000BA5…000BA5CB`, valid 2026-11-30 13:27:30 to 2026-12-03 13:27:30 GMT | same subject, serial `33000CD0…000CD089`, valid 2026-11-21 13:24:20 to 2026-11-24 13:24:20 GMT | `CN=Microsoft Corporation`, valid 2026-04-16 to 2027-04-15 |
| Chain | EOC CA 04 → ID Verified Code Signing PCA 2021 → Identity Verification Root 2020: `OK` at the timestamp; at the current time `certificate has expired` (expected) | AOC CA 03 → PCA 2021 → Root 2020: `OK` | Code Signing PCA 2024 → Root 2011: `OK` |
| Trusted root | yes (Microsoft root program, by fingerprint) | yes | yes |
| Signer EKU | Code Signing, `1.3.6.1.4.1.311.97.1.0`, identity OID `1.3.6.1.4.1.311.97.95465678.184910713.716478513.759137813` | **same three, same identity OID** | Code Signing, `1.3.6.1.4.1.311.76.8.1` |
| Timestamp (RFC 3161, Microsoft Public RSA Time Stamping Authority) | 2026-12-01T16:04:27.188Z, inside the signer's validity; TSA signature `Verified OK`; TSA chain to Root 2020 `OK` | 2026-11-22T20:13:38.629Z; `OK` | 2026-07-10T22:54:19Z (Microsoft Time-Stamp PCA 2010 → Root 2010): `OK` |
| Timestamp covers this signature (messageImprint = SHA-256 of the signature value) | match | match | match |
| Revocation (CRLs fetched 2026-12-10, issuer signatures `verify OK`) | signer not on EOC CA 04 CRL (1526th CRL, `lastUpdate` 2026-12-10 18:13 GMT, 540 entries going back to April 2026, so expired certificates stay listed); EOC CA 04 not on PCA 2021 CRL; PCA 2021 and the TSA CA not on Root 2020 CRL; TSA not on its CA's CRL | signer not on AOC CA 03 CRL | intermediates not on Root 2011 / Root 2010 CRLs; the leaf CRL (PCA 2024) was not fetched |
| OCSP | not queried | not queried | not queried |

The signing time fits the release: release commit 2026-12-01T15:41:42Z (section 1), signature
16:04:27Z, `latest.json` last-modified 16:05:20Z. The upstream workflow signs with Azure Artifact
Signing (`core@v0.1.23:.github/workflows/release.yml:164-171`, account `herdrsigning`, description
URL `https://herdr.dev`) and itself checks `Get-AuthenticodeSignature` = `Valid`
(`release.yml:172-176`).

**What this proves.** The Windows `herdr-core.exe` of 0.1.23 (and of 0.1.22) is unchanged since it
was signed by the holder of a Microsoft-identity-validated code-signing identity named "herdr"
(Wilmington, Delaware), and both releases were signed by the same validated identity. The
signer certificate is **not self-signed**: it is issued by Microsoft's ID Verified CA; only the
root, as every root is, signs itself, and that root was taken from Microsoft, not from the file.

**What it does not prove.** It does not show which source commit the exe was built from (only R1
can). It says nothing about the Linux binaries, which carry no signature. That the validated
"herdr" organization is the `herdrdev` GitHub organization is NOT CONFIRMED (the `herdr.dev` URL in
the signature is the signer's own claim). Upstream may also publish an **unsigned** Windows build:
signing runs only when a repository variable is set, and publishing accepts a skipped signing job
(`release.yml:132-140`, `:193-195`). An OpTermix pin must therefore require the signature, not
assume it.

**Status.** AU (offline Authenticode) executed: PASS for the four files. **W1** (the
Windows-native check, `Get-AuthenticodeSignature`, `signtool verify /pa`) remains **BLOCKED**
until a Windows staging machine exists (TEST-PLAN.md W1). OCSP and the ConPTY leaf CRL: NOT
CONFIRMED.

A method check made for R1: removing the signature from a copy of the published 0.1.23 exe
(security directory entry zeroed, certificate table cut) and hashing it gives exactly the signed
PE digest `5913369367585d8496a62100c73889d4bd766b6d60cad9bc1780f94bca2d7c51`; the copy was then
deleted. An unsigned rebuild can therefore be compared with the published signed exe by this
digest.

### F2. R6 and R7: resolutions without weaker permissions and without root

#### What 0.1.23 supports (read from tag `v0.1.23`)

- Configuration keys (`core@v0.1.23:crates/herdr-core/src/config.rs:11-37`): `shell`,
  `detach_key`, `wait_timeout`, `notes`, `notes_quiet`, `draft_wait`, `headless`, `history_mb`,
  `restore_screen`, `socket`, `machine_timeout`. **No resume key.**
- Environment the core reads (every `env::var` in `crates/`): `HC_*` timing and path inputs,
  `HERDR_RELEASES_URL`, `XDG_*`, `PATH`, `HOME`, `SHELL`, `PWD`, Windows profile variables.
  **No resume switch.** `OSC7577_TOKEN` set by a client is dropped (`api/run.rs:254`).
- CLI (`help.txt`): `hc keep <t> --off` exists (turns recovery off entirely for one terminal).
- Resume turns itself off only when the core runs as root or another effective user, or its state
  folder is not private (`resume.rs:19-33`, `platform/unix_resume.rs:10-24`): both are forbidden
  as measures by the owner.
- **Two supported levers found:**
  1. The token reaches a program only through the environment of the terminal's first process
     (`api/run.rs:209-226`, `kept.rs:114`). A report must carry `mac = SHA-256(body ":" token)`
     (`resume/protocol.rs:193-199`); without the token no report is accepted, so no resume record
     exists. A start command that unsets `OSC7577_TOKEN` before it runs the program therefore
     stops every cooperating program in that terminal from registering. The format and the MAC
     construction were checked here against upstream's own test vectors
     (`resume/protocol.rs` tests; `sha256sum` reproduces `c30603…7c93` and `35cb90…58e1`).
  2. The `shell` key ("overrides the shell for new terminals and keep recovery", `help.txt`;
     `config.rs:11-12,53-57`) decides what a recovered kept terminal runs (`kept.rs:63-70,111`).
     With `shell = ["/bin/sh", "-c", "unset OSC7577_TOKEN; exec \"${SHELL:-/bin/sh}\""]` the
     recovered shell has no token, and a resume launch cannot even be built:
     `resume_shell` accepts `sh`, `bash`, `zsh`, `dash`, `fish` only with `-l`/`-i` style
     arguments (`platform/unix_resume.rs:104-115`), so for this shell it returns nothing,
     `launch::prepare` fails (`resume/launch.rs:36-37`) and recovery starts the plain shell
     (`kept.rs:104-111`).

#### R6 options

| Option | Weakens permissions or needs root | Keeps kept-terminal recovery | Covers | Verdict |
|---|---|---|---|---|
| Run the core as root, or make its state folder group/other readable | **yes** | yes | all | **forbidden** by the owner |
| `keep: false` or `hc keep <t> --off` for Hub/connector terminals | no | **no** | all | rejected: loses recovery; the connector contract requires `keep:true` (`connector/src/core_link.rs:102-106`) |
| **A. Downstream adapter, layer 1:** every start command OpTermix builds begins with `unset OSC7577_TOKEN;` (the three `in_shell` copies: `gateway/src/registry.rs:75-91`, `connector/src/agents.rs:196-212`, `src/remote_shell.rs:15`; shell starts get an explicit argv with the same prefix instead of the core default) | no | yes | the started program and its children, on every machine incl. SSH targets (POSIX `sh`) | **recommended** |
| **B. Supported configuration, layer 2:** the Hub's own core gets the `shell` line above in its container-owned `~/.config/herdr-core/config.toml` (volume `home`, `deployment/self-host/compose.yaml:61`) | no | yes (as a shell) | recovered shells and any recovery of a seeded record, in the Hub | **recommended** for the Hub; for a desktop the file is the person's own and is not changed |
| **C. Detection, layer 3:** the Hub and connector report any `resume-*.json` in the core state folder and any resumed program (`restarted` event) as an audit event; never delete core state while the core runs | no | yes | evidence | **recommended** |
| **D. Upstream patch:** a `resume` config key and a per-run `resume:false` (draft below) | no | yes | all, incl. Windows | **recommended in parallel**; replaces A-B when released |

**Recommendation for R6:** A + B + C in M12, D proposed upstream. Proof: staging test T4
(`../../staging-package/TEST-PLAN.md` T4 and R6): on 0.1.23 the control case A resumes, the
adapter cases D (layer 1), E (layer 2 with a valid report from an unwrapped program) and F
(recovered shell has no token) do not; the Hub and connector rows show no restart with the
adapter and a restart without it.

Residual risks (for the owner to accept or not): any program running as the same user can read
the token from the core's private `terminals.json` (the `resume` field is serialized,
`terminals.rs:116-118`), so the adapter stops cooperating programs, not hostile same-user code
(which can persist in other ways anyway); a recovered shell of a connector-started terminal on a
desktop whose own config has no wrapper gets a fresh token; Windows (PowerShell) is covered by
neither layer 1 (`connector/src/agents.rs:229-231` passes Windows argv unchanged) nor layer 2 and
needs D or its own Windows design and test.

#### R7 options

| Option | Verdict |
|---|---|
| **Explicit start with a constructed environment:** the Hub (at container start, before its first `hc connect`), the connector and the desktop run `<absolute hc> server start` with an allow-listed environment and `PATH` = bundled core folder, then system folders. **New condition found here:** on Linux an explicit start keeps the caller's environment only when no SSH login variable (`SSH_CONNECTION`, `SSH_CLIENT`, `SSH_TTY`, `platform/mod.rs:395`) is present (`platform/unix_login.rs:46-48`); with one present it captures the login shell like an implicit start. The adapter must drop those three variables. On Windows an explicit start keeps the caller's environment (`platform/mod.rs:128-129`) | **recommended** (supported configuration, already in `design/architecture/EXECUTION-PLANE.md` 2.1) |
| Hub only: `PATH` in the `env` of each `terminal.run` it sends (client values override the base, `api/run.rs:239-254`; kept for recovery as `restart_env`, `kept.rs:92`) | **recommended** for the Hub; not for desktops (would replace the person's own `PATH`); the connector's `terminal.run` allow-list has no `env` (`connector/src/core_link.rs:60`) |
| OpTermix code never resolves `hc` through `PATH` (already true: `REA_GW_HC=/opt/optermix/core/hc`, `deployment/self-host/Dockerfile:56`; `hc.rs` takes a path, `protocol/rea-protocol/src/hc.rs:251`) | keep |
| A login-profile line | rejected (depends on the shell; `EXECUTION-PLANE.md` 2.1) |
| Upstream patch | not needed: the explicit start is supported; a documentation issue is optional (below) |

Also affected (new note): the desktop puts the connector's folder on `PATH` too, so a mod's
`exec("optermix-connector")` finds it (`src/rea.rs:182-191`); under an implicit 0.1.23 start that
folder also moves to the end. Agent starts run in the person's login shell (`-lic`,
`gateway/src/registry.rs:78-83`), whose profile can put another `hc` first with 0.1.22 as well;
T1 records this case.

**Recommendation for R7:** the explicit start with a constructed environment (SSH variables
removed), plus `PATH` in the Hub's own `terminal.run` calls. Proof: staging test T1
(`../../staging-package/TEST-PLAN.md` T1 and R7): with a decoy `hc` earlier on the login `PATH`,
`command -v hc` names the bundled core in the adapter case and after a kept recovery, on Linux, in
the Hub image and on Windows; a variable set only in the Hub's environment is absent in
terminals.

#### Upstream patch description (R6; not filed)

Goal: let an embedding application turn OSC 7577 resume off, per core and per terminal, without
running as root or loosening the state folder.

1. `crates/herdr-core/src/config.rs`: new key `resume: Option<bool>` (default on), documented in
   `help.txt` and `docs/commands.md` next to `restore_screen`.
2. `crates/herdr-core/src/api/run.rs:163`: create `Resume::new` only when the config allows it and
   the new `terminal.run` parameter `resume` (default `true`) is not `false`; store the choice on
   the terminal (`terminals.rs`, a persisted `resume_off: bool`), add it to
   `schema/hc.openrpc.json` and `hc run --no-resume`.
3. `crates/herdr-core/src/kept.rs:103`: skip `Resume::new` and `prepare` when the terminal or the
   config says off, so a recovered terminal gets neither a token nor a launch.
4. `crates/herdr-core/src/resume.rs:19-33`: when the config says off, take the existing
   "disabled" path (drop records, remove launch files) with the message "resume off by
   configuration".
5. Tests: no `OSC7577_TOKEN` in a terminal's environment when off; a kept terminal with a seeded
   record recovers to the shell when off; default behaviour unchanged.

#### Issue draft (R6; text for upstream, not filed)

> **Title:** Option to turn off OSC 7577 resume (config key and per-run flag)
>
> 0.1.23 brings kept terminals' programs back through OSC 7577 after a reboot, crash or core stop.
> We embed herdr-core in an application that starts kept terminals on behalf of remote users, and
> we need programs there to come back only when a person asks. Today resume turns off only when
> the core runs elevated or its state folder is not private, and we do not want either.
>
> Proposal: a `resume = false` key in `config.toml`, and a `resume: false` parameter on
> `terminal.run` (`hc run --no-resume`), stored with the terminal so keep recovery honours it.
> When off, no `OSC7577_TOKEN` is set in the terminal and recovery opens the configured shell.
> Default stays as today. We can send a pull request with tests if this direction is welcome.

#### Issue draft (R7; optional, not filed)

> **Title:** Document the PATH order of an implicitly started core
>
> Since 0.1.23 a core started by `hc connect` builds `PATH` from the login shell first and appends
> the caller's folders. An application that bundles `hc` and puts its folder first now sees
> another `hc` win. `hc server start` keeps the caller's environment, except on Linux when an SSH
> login variable is set. Could the docs state this order and the SSH exception, so embedders know
> to start the core explicitly?

### F3. Provenance and reproducible build

Still **BLOCKED** (B2): no build ran. The exact procedure is in
`../../staging-package/TEST-PLAN.md` R1 (toolchains in `FIXTURES.md` section 3). Facts added
today from the published binaries (`strings`, read only): crate sources are embedded as
`/home/runner/.cargo/registry/src/index.crates.io-1949cf8c6b5b557f/…` in both Linux binaries and
as `C:\Users\runneradmin\.cargo\registry\src\index.crates.io-…` in the Windows exe; workspace
paths are relative (`crates/herdr-core/src/…`, 51 strings in the x86-64 binary). The rebuild
therefore needs `CARGO_HOME` at those exact paths. Comparison: SHA-256 and GNU build ID for
Linux; for Windows the Authenticode PE digest of the unsigned rebuild against
`59133693…2d7c51` (method checked in F1). Upstream builds Windows release files with
`lto = "fat"`, `codegen-units = 1`, `strip = true` (`core@v0.1.23:Cargo.toml:11-14`).

### F4. Unverified install, update and WSL paths: what M12 must add

| # | Path (OpTermix code) | What runs | What is checked today | What M12 must add |
|---|---|---|---|---|
| 1 | Desktop "Install herdr-core", Linux: `src/core_bin.rs:241-258` (pipe at `:252`), trigger `src/setup.rs:163-165` | `curl -fsSL {releases}/core/install.sh \| sh`, latest | the upstream installer compares the archive with `latest.json` from the same server (`core@v0.1.23:distribution/install.sh:49,65`) | download the pinned archive by its versioned URL; SHA-256 of archive and binary compiled into the app from the upstream lock; extract by streaming; install into OpTermix's own folder; never pipe a script to a shell |
| 2 | Same, Windows: `src/core_bin.rs:246-249` | `irm {releases}/core/install.ps1 \| iex` | same server's manifest (`core@v0.1.23:distribution/install.ps1:48,62`); **no Authenticode check** | as 1, plus Authenticode: `Status = Valid`, signer subject `CN=herdr, O=herdr, L=Wilmington, ST=Delaware, C=US`, the identity EKU OID of F1, chain to Microsoft Identity Verification Root CA 2020, a timestamp; refuse an unsigned exe (upstream may publish one, F1) |
| 3 | Same, inside WSL: `src/wsl.rs:526-545` (pipe at `:531`), reached from `src/core_bin.rs:243-245` | `curl … install.sh \| sh` in the distro | as 1 | fetch and check the pinned Linux archive on the Windows side (hash), copy it into the distro, check `sha256sum` again inside WSL before the first run; no signature exists for Linux, so the binary hash pin is the check |
| 4 | Desktop "Update herdr-core": `src/core_bin.rs:275-300` (`hc update --json [--version X]` at `:281-285`); triggers `src/setup.rs:167-169`, `src/window.rs:4171-4177` (`app.update_core`), `src/update.rs:240-251` | upstream updater: newest of the generation, or "at least X" | archive vs the same server's manifest only (`core@v0.1.23:crates/herdr-core/src/releases.rs:110-125`); its signature step runs on macOS only (`releases.rs:103-104`, `platform/mod.rs:311-319`) | packaged builds: no network update of the core; the core changes only with an OpTermix release. If a button stays, it installs exactly the lock's file through the path of 1-2, or `hc update --from <file>` with a file OpTermix downloaded and verified first |
| 5 | Update after an app update: `src/update.rs:600-612`, called at start `src/main.rs:219-221` when the marker exists; target from `latest_core()` `src/update.rs:224-226` (`curl` at `:370-371`, unauthenticated `latest.json`) | `hc update --version <latest or minimum>` | as 4 | remove in packaged builds; the target comes from the compiled lock, never from `latest.json` |
| 6 | Update checks: `checks_core()` `src/update.rs:130-131` (on for builds with `HERDR_APP_RELEASE`, `scripts/package:57`, or when `HERDR_RELEASES_URL` is set); `HERDR_RELEASES_URL` honoured by install and bundle paths `src/core_bin.rs:242,334` | redirects every install and update to any server | none | ignore `HERDR_RELEASES_URL` in release builds; fail the release-validation job if a shipping build sets `HERDR_APP_RELEASE` without the pinned path |
| 7 | macOS bundle completion `src/core_bin.rs:301,321-352` | `curl … install.sh` then `sh` with `HC_BUNDLE_ONLY` | `codesign` of the existing binary only | not shipped (no macOS build); same pinning before any macOS build |
| 8 | Packaging: `.github/workflows/release-windows.yml:48-50`, `packaging/windows/build-msi.ps1:40-41,54-55` | Windows core bundled into the MSI and ZIP | archive SHA-256 only (the exe hash is checked in one CI job, `.github/workflows/ci.yml:533`) | check the exe SHA-256 (`9ad0b288…070f7b` for 0.1.22) and Authenticode as in 2 before packaging |
| 9 | Runtime, any terminal: a person or agent can run `hc update` (core CLI, `help.txt`) | upstream updater on the bundled core | as 4 | NOT CONFIRMED whether it can replace the bundled core (Hub image `/opt/optermix/core` is owned by root, `deployment/self-host/Dockerfile:37-39`; MSI install folder permissions): staging test to add in M12 |

### F5. NOT CONFIRMED after the final validation

- W1 (Windows-native Authenticode) and every execution test T1-T6: BLOCKED (B1).
- Reproducible build R1: BLOCKED (B2).
- OCSP status of the signer certificates; the ConPTY leaf CRL.
- That the Microsoft-validated "herdr" identity is the `herdrdev` GitHub organization.
- That the R6 adapter (layers A-B) and the R7 explicit start behave as read from source: only T4
  and T1 on a staging machine can show it. Windows coverage of R6.
- Whether the scripts' private `XDG_RUNTIME_DIR` keeps a staging core off the systemd path
  (`../../staging-package/FIXTURES.md` section 5).
- Whether `hc update` inside a terminal can replace the bundled core (F4 row 9).
- signify's own trust decision relies on a locally patched oscrypto; every signify result was
  repeated with the standard-library script and OpenSSL, which agree.
