# OpTermix dependency inventory (Milestone 11)

Written 2026-12-10 from a read-only pass over the repository at commit `01311af7` (branch
`milestone/m11-architecture`, release v0.12.0). Nothing was built, installed or fetched: every
version comes from a manifest, a lock file, a workflow, a build script or a tracked generated file.
Paths are relative to the repository root.

Sections: 1 method, 2 direct dependencies, 3 toolchains, 4 external artifacts, 5 the owner's stack
list, 6 licences and notices, 7 NOT CONFIRMED.

## 1. Method

- Rust: each `Cargo.toml` was read with Python `tomllib` (normal, build, dev and target-specific
  tables) and each dependency looked up by its real package name in the same workspace's
  `Cargo.lock`. When the lock holds several versions of a crate (a transitive dependency needs
  another major), all are listed; the direct one is the one that matches the requirement.
- Web: `web/package.json` against `web/package-lock.json` (lockfile version 3), entry
  `node_modules/<name>`.
- Android: `android/gradle/libs.versions.toml` and `android/app/build.gradle.kts`. There is no
  Gradle lock file and no dependency verification file (`git ls-files android` lists neither). The
  resolved versions come from `android/app/src/main/assets/third-party-notices.txt`, which
  `scripts/android-notices.py` writes from the release runtime classpath and CI checks
  (`.github/workflows/ci.yml:942-946`).
- "Note" column: **exact** = `=x.y.z`; **caret** = a full `x.y.z` (Cargo reads it as `^x.y.z`:
  any later compatible version); **range** = a short requirement such as `1` or `0.25` (any
  version of that major, or minor for 0.x); **path** = a local crate; git rows give the pinned
  revision. Every build in CI and in the Dockerfile uses `--locked` or `npm ci`, so a range only
  matters when a lock file is updated.

## 2. Direct dependencies

### 2.1 Rust: five workspaces

| Workspace | Manifest | Lock | External packages in lock | Direct dependencies |
|---|---|---|---|---|
| Root (desktop app, `herdr-shell`, `ghostty-sys`) | `Cargo.toml` (members `crates/ghostty-sys`, `crates/herdr-shell`) | `Cargo.lock` | 966 | tables below |
| Hub | `gateway/Cargo.toml` | `gateway/Cargo.lock` | 170 | below |
| Connector | `connector/Cargo.toml` | `connector/Cargo.lock` | 194 | below |
| Shared protocol | `protocol/rea-protocol/Cargo.toml` | `protocol/rea-protocol/Cargo.lock` | 73 | below |
| Home migration | `crates/optermix-migrate/Cargo.toml` | `crates/optermix-migrate/Cargo.lock` | 0 | none: "std only" (`crates/optermix-migrate/Cargo.toml:11-14`) |

"External packages" counts lock entries with a `source` (registry or git).

Root patches (`Cargo.toml:82-102`): `gpui-pre`, `gpui-pre-wgpu`, `gpui-pre-apple`,
`gpui-pre-macos`, `gpui-pre-linux`, `gpui-pre-windows`, `zed-xim`, `xim-ctext` are replaced by
copies under `vendor/`; `rquickjs` by `crates/herdr-shell/rquickjs-compat`; `quickjs-jit-runtime`
by `vendor/quickjs-jit-runtime`. The lock shows these as local (no `source`). The other
`gpui-pre-*` crates (for example `gpui-pre-platform`, `gpui-pre-util`) come from crates.io at
0.3.14.

#### Hub (`gateway/Cargo.toml`, lock `gateway/Cargo.lock`)

| Crate | Kind | Manifest | Lock | Note |
|---|---|---|---|---|
| anyhow | normal | 1.0.105 | 1.0.105 | caret |
| argon2 | normal | 0.6.0 | 0.6.0 | caret |
| axum | normal | 0.8.9 | 0.8.9 | caret |
| base64 | normal | 0.23.1 | 0.22.1, 0.23.1 | caret |
| futures-util | normal | 0.3.34 | 0.3.34 | caret |
| hex | normal | 0.4.3 | 0.4.3 | caret |
| hyper | normal | 1.13.0 | 1.13.0 | caret |
| hyper-util | normal | 0.1.21 | 0.1.21 | caret |
| rand | normal | 0.10.4 | 0.10.4, 0.9.5 | caret |
| rea-protocol | normal | - | 0.12.0 | path ../protocol/rea-protocol |
| rusqlite | normal | 0.43.0 | 0.43.0 | caret |
| serde | normal | 1.0.229 | 1.0.229 | caret |
| serde_json | normal | 1.0.154 | 1.0.157 | caret |
| sha2 | normal | 0.11.1 | 0.11.1 | caret |
| tokio | normal | 1.54.1 | 1.54.1 | caret |
| tokio-tungstenite | normal | 0.29.0 | 0.29.0 | caret |
| tower-http | normal | 0.7.1 | 0.7.1 | caret |
| tracing | normal | 0.1.44 | 0.1.44 | caret |
| tracing-subscriber | normal | 0.3.23 | 0.3.23 | caret |
| tower | dev | 0.5.3 | 0.5.3 | caret |

#### Connector (`connector/Cargo.toml`, lock `connector/Cargo.lock`)

| Crate | Kind | Manifest | Lock | Note |
|---|---|---|---|---|
| rea-protocol | normal | - | 0.12.0 | path ../protocol/rea-protocol |
| optermix-migrate | normal | - | 0.12.0 | path ../crates/optermix-migrate |
| anyhow | normal | 1.0.105 | 1.0.105 | caret |
| serde | normal | 1.0.229 | 1.0.229 | caret |
| serde_json | normal | 1.0.154 | 1.0.157 | caret |
| rand | normal | 0.10.4 | 0.10.4, 0.9.5 | caret |
| httparse | normal | 1.10.1 | 1.10.1 | caret |
| futures-util | normal | 0.3.34 | 0.3.34 | caret |
| zeroize | normal | 1.9.2 | 1.9.2 | caret |
| tokio | normal | 1.54.1 | 1.54.1 | caret |
| tokio-tungstenite | normal | 0.29.0 | 0.29.0 | caret |
| rustls | normal | 0.23.46 | 0.23.46 | caret |
| rustls-pki-types | normal | 1.16.0 | 1.16.0 | caret |
| rustls-platform-verifier | normal | 0.7.1 | 0.7.1 | caret |
| tokio-rustls | normal | 0.26.6 | 0.26.6 | caret |
| tokio | dev | 1.54.1 | 1.54.1 | caret |
| libc | normal unix | 0.2.191 | 0.2.191 | caret |
| oo7 | normal linux | 0.6.0 | 0.6.0 | caret |
| rustix | normal linux | 1.1.6 | 1.1.6 | caret |
| windows-sys | normal windows | 0.61.2 | 0.52.0, 0.61.2 | caret |

#### Shared protocol (`protocol/rea-protocol/Cargo.toml`, lock `protocol/rea-protocol/Cargo.lock`)

| Crate | Kind | Manifest | Lock | Note |
|---|---|---|---|---|
| serde | normal | 1.0.229 | 1.0.229 | caret |
| serde_json | normal | 1.0.154 | 1.0.157 | caret |
| sha2 | normal | 0.11.1 | 0.11.3 | caret |
| thiserror | normal | 2.0.21 | 2.0.21 | caret |
| ed25519-dalek | normal | 3.0.0 | 3.0.0 | caret; optional |
| rand | normal | 0.10.4 | 0.10.4 | caret; optional |
| p256 | normal | 0.14.0 | 0.14.0 | caret; optional |
| tokio | normal | 1.54.1 | 1.54.1 | caret; optional |
| anyhow | normal | 1.0.105 | 1.0.105 | caret; optional |

#### Desktop app, root package `herdr-app` (`Cargo.toml`, lock `Cargo.lock`)

| Crate | Kind | Manifest | Lock | Note |
|---|---|---|---|---|
| ghostty-sys | normal | - | 0.0.0 | path crates/ghostty-sys |
| optermix-migrate | normal | - | 0.12.0 | path crates/optermix-migrate |
| gpui (`gpui-pre`) | normal | =0.3.14 | 0.3.14 | exact |
| gpui_platform (`gpui-pre-platform`) | normal | =0.3.14 | 0.3.14 | exact |
| herdr-shell | normal | - | 0.7.1 | path crates/herdr-shell |
| gpui-base | normal | - | 0.11.0 | path vendor/gpui-kit/crates/base |
| anyhow | normal | 1 | 1.0.104 | **range** |
| async-channel | normal | 2 | 2.5.0 | **range** |
| base64 | normal | 0.22 | 0.22.1 | **range** |
| image | normal | 0.25 | 0.25.10 | **range** |
| png | normal | 0.17 | 0.17.16, 0.18.1 | **range** |
| ttf-parser | normal | 0.25 | 0.25.1 | **range** |
| smallvec | normal | 1 | 1.15.2 | **range** |
| serde | normal | 1 | 1.0.229 | **range** |
| serde_json | normal | 1 | 1.0.157 | **range** |
| tracing | normal | 0.1 | 0.1.44 | **range** |
| tracing-subscriber | normal | 0.3 | 0.3.23 | **range** |
| unicode-bidi | normal | 0.3.18 | 0.3.18 | caret |
| fancy-regex | normal | 0.19 | 0.16.2, 0.19.2 | **range** |
| regex | normal | 1 | 1.13.1 | **range** |
| notify | normal | 7 | 7.0.0 | **range** |
| sha2 | normal | 0.10 | 0.10.9, 0.11.0 | **range** |
| gpui_platform (`gpui-pre-platform`) | dev | =0.3.14 | 0.3.14 | exact |
| gpui (`gpui-pre`) | dev | =0.3.14 | 0.3.14 | exact |
| herdr-shell | dev | - | 0.7.1 | path crates/herdr-shell |
| gpui_linux (`gpui-pre-linux`) | normal linux | =0.3.14 | 0.3.14 | exact |
| gpui_wgpu (`gpui-pre-wgpu`) | dev linux | - | 0.3.14 | path vendor/gpui-pre-wgpu |
| skrifa | dev linux | =0.44.0 | 0.40.0, 0.44.0 | exact |
| swash | dev linux | =0.2.10 | 0.2.10 | exact |
| tiny-skia | dev linux | =0.11.4 | 0.11.4 | exact |
| libc | normal unix | 0.2 | 0.2.189 | **range** |
| gpui_macos (`gpui-pre-macos`) | normal macos | =0.3.14 | 0.3.14 | exact |
| objc2 | normal macos | 0.6 | 0.5.2, 0.6.4 | **range** |
| objc2-app-kit | normal macos | 0.3.2 | 0.2.2, 0.3.2 | caret |
| objc2-foundation | normal macos | 0.3.2 | 0.2.2, 0.3.2 | caret |
| gpui_windows (`gpui-pre-windows`) | normal windows | =0.3.14 | 0.3.14 | exact |
| uds_windows | normal windows | 1.2 | 1.2.1 | **range** |
| raw-window-handle | normal windows | 0.6 | 0.6.2 | **range** |
| windows-sys | normal windows | 0.61 | 0.48.0, 0.52.0, 0.59.0, 0.61.2 | **range** |
| winresource | build windows | 0.1 | 0.1.34 | **range** |

#### Mod runtime `herdr-shell` (root workspace member) (`crates/herdr-shell/Cargo.toml`, lock `Cargo.lock`)

| Crate | Kind | Manifest | Lock | Note |
|---|---|---|---|---|
| gpui (`gpui-pre`) | normal | =0.3.14 | 0.3.14 | exact |
| gpui_platform (`gpui-pre-platform`) | normal | =0.3.14 | 0.3.14 | exact |
| gpui-base | normal | 0.11.0 | 0.11.0 | path ../../vendor/gpui-kit/crates/base |
| gpui-fps | normal | 0.11.0 | 0.11.0 | path ../../vendor/gpui-kit/crates/fps |
| rquickjs (`quickjs-jit`) | normal | 0.12.11 | 0.12.11 | caret; git quickjs-jit @96593cd7; optional |
| rquickjs-jit (`quickjs-jit-runtime`) | normal | 0.12.11 | 0.12.11 | caret; git quickjs-jit @96593cd7; optional |
| quickjs-jit-stdlib | normal | 0.12.7 | 0.12.7 | caret; git quickjs-jit @605da483; optional |
| jiff | normal | 1.0 | 1.0.3 | **range** |
| cap-std | normal | 4.0.3 | 4.0.3 | caret |
| async-channel | normal | 2.5 | 2.5.0 | **range** |
| fs2 | normal | 0.4 | 0.4.3 | **range** |
| sha2 | normal | 0.10 | 0.10.9, 0.11.0 | **range** |
| wait-timeout | normal | 0.2 | 0.2.1 | **range** |
| reqwest (`gpui-pre-reqwest`) | normal | =0.12.15 | 0.12.15 | exact; optional |
| tungstenite | normal | 0.29 | 0.29.0 | **range**; optional |
| anyhow | normal | 1 | 1.0.104 | **range** |
| instant | normal | 0.1 | 0.1.13 | **range** |
| image | normal | 0.25 | 0.25.10 | **range** |
| schemars | normal | 1 | 1.2.2 | **range** |
| semver | normal | 1 | 1.0.28 | **range** |
| serde | normal | 1.0.219 | 1.0.229 | caret |
| serde_json | normal | 1 | 1.0.157 | **range** |
| smallvec | normal | 1 | 1.15.2 | **range** |
| syntect | normal | 5.3.0 | 5.3.0 | caret |
| smol | normal | 2 | 2.0.2 | **range** |
| usvg | normal | 0.46 | 0.46.0 | **range** |
| tracing | normal | 0.1.41 | 0.1.44 | caret |
| tempfile | dev | 3 | 3.27.0 | **range** |
| gpui (`gpui-pre`) | dev | =0.3.14 | 0.3.14 | exact |
| libc | normal unix | 0.2 | 0.2.189 | **range** |
| windows | normal windows | 0.58.0 | 0.54.0, 0.58.0, 0.61.3, 0.62.2 | caret |

#### `ghostty-sys` (root workspace member) (`crates/ghostty-sys/Cargo.toml`, lock `Cargo.lock`)

| Crate | Kind | Manifest | Lock | Note |
|---|---|---|---|---|
| bindgen | build | 0.72 | 0.72.1 | **range** |

### 2.2 The same crate in different Rust lock files

The five lock files are resolved separately, so a shared crate can differ.

| Crate | Root | Hub | Connector | Protocol |
|---|---|---|---|---|
| tokio | 1.54.1 | 1.54.1 | 1.54.1 | 1.54.1 |
| serde / serde_json | 1.0.229 / 1.0.157 | same | same | same |
| ed25519-dalek | 3.0.0 (through QuickJS's `llrt_crypto`) | 3.0.0 | 3.0.0 | 3.0.0 |
| p256 | 0.14.0 | 0.14.0 | not used | 0.14.0 |
| sha2 (0.11 line) | 0.11.0 | **0.11.1** | **0.11.3** | **0.11.3** |
| rustls | 0.23.48 | not used | **0.23.46** | not used |
| hyper | 1.11.1 | **1.13.0** | not used | not used |
| anyhow | **1.0.104** | 1.0.105 | 1.0.105 | 1.0.105 |
| tungstenite | 0.29.0 | 0.29.0 | 0.29.0 | not used |

The Hub and the connector compile `rea-protocol` from source against their own locks, so the
protocol crate is built with `sha2` 0.11.1 in the Hub and 0.11.3 in the connector. No functional
effect is known; it is drift, not a defect. The Hub has no TLS stack: it serves plain HTTP behind a
proxy or tunnel (`CODEBASE-AUDIT.md` section 3.1).

### 2.3 Web (`web/package.json`, `web/package-lock.json`)

| Package | Kind | Manifest | Lock | Note |
|---|---|---|---|---|
| @angular/common, compiler, core, forms, platform-browser, router, service-worker | normal | ^22.3.0 | 22.3.0 | **range** |
| @xterm/xterm | normal | 6.0.0 | 6.0.0 | exact |
| @xterm/addon-fit | normal | 0.11.0 | 0.11.0 | exact |
| @xterm/addon-search | normal | 0.16.0 | 0.16.0 | exact |
| @xterm/addon-unicode11 | normal | 0.9.0 | 0.9.0 | exact |
| qrcode-generator | normal | 2.0.4 | 2.0.4 | exact |
| rxjs | normal | ~7.8.0 | 7.8.2 | **range** (patch) |
| tslib | normal | ^2.3.0 | 2.9.1 | **range** |
| @angular/build, @angular/cli, @angular/compiler-cli | dev | ^22.3.0 | 22.3.0 | **range** |
| @playwright/test | dev | 1.65.1 | 1.65.1 | exact |
| jsdom | dev | ^31.0.0 | 31.0.1 | **range** |
| jsqr | dev | 1.4.0 | 1.4.0 | exact |
| prettier | dev | ^3.8.1 | 3.10.1 | **range** |
| typescript | dev | ~6.0.2 | 6.0.3 | **range** (patch) |
| vitest | dev | ^5.0.0 | 5.1.1 | **range** |

Evidence: `web/package.json:13-39`. `packageManager` is `npm@10.9.9` (`web/package.json:12`); no
`engines` field. No `zone.js` entry in the lock. The repository root also has a `package.json` for
the Bun script tests with `typescript` 5.9.3 (`package.json:7-9`): a second TypeScript version, used
only by `scripts/`.

### 2.4 Android (`android/gradle/libs.versions.toml`, `android/app/build.gradle.kts:84-103`)

All catalogue versions are exact strings; Gradle has no lock file here, so a transitive version is
whatever Gradle resolves on the day. The "Resolved" column is from the generated notices file
(`android/app/src/main/assets/third-party-notices.txt`, line numbers given).

| Library | Use | Catalogue | Resolved |
|---|---|---|---|
| androidx.core:core-ktx | implementation | 1.19.1 | 1.19.1 (`:76`) |
| androidx.activity:activity-compose | implementation | 1.13.0 | 1.13.0 (`:13`) |
| androidx.compose:compose-bom | platform | 2026.12.00 | 2026.12.00; gives `compose.ui` 1.13.1 (`:58`), `material3` 1.5.0 (`:46`) |
| compose ui, material3, ui-tooling-preview | implementation | from the BOM | 1.13.1, 1.5.0, 1.13.1 (`:58,46,66`) |
| androidx.lifecycle: viewmodel-compose, runtime-compose | implementation | 2.11.1 | 2.11.1 (`:98,104`) |
| com.squareup.okhttp3:okhttp | implementation | 5.5.1 | 5.5.1 (`:145`) |
| com.google.crypto.tink:tink-android | implementation (Ed25519 checks of the Hub) | 1.24.0 | 1.24.0 (`:137`) |
| androidx.camera: camera2, lifecycle, view | implementation | 1.7.0 | 1.7.0 (`:23,27,29`) |
| com.google.zxing:core | implementation | 3.5.4 | 3.5.4 (`:144`) |
| junit:junit | test | 4.13.2 | not in the release classpath |
| org.json:json | test | 20260814 | not in the release classpath |
| compose ui-test-junit4, androidx.test runner 1.7.0, ext junit 1.3.0 | androidTest | BOM / exact | not in the release classpath |
| Kotlin stdlib | (plugin) | Kotlin 2.5.0 | 2.5.0 (`:153`) |

The notices file lists 152 Apache-2.0 libraries and one MIT library in the release APK
(`third-party-notices.txt:10,165`), plus libghostty-vt (MIT, `:7-8`).

## 3. Toolchains

| Tool | Where it is stated | Value | Agree? |
|---|---|---|---|
| Rust | CI jobs that install it (`ci.yml:97,194,315,395,485,677,766`), `release-windows.yml:16`, Dockerfile Hub stage (`deployment/self-host/Dockerfile:13`), `rust-version` in `connector/Cargo.toml:5`, `protocol/rea-protocol/Cargo.toml:5`, `crates/optermix-migrate/Cargo.toml:5`; `docs/RELEASE.md:73` | 1.95.0 (manifests say `1.95`) | yes. Gaps: no `rust-toolchain` file is tracked (the CI path filter names one, `ci.yml:73`); the root and `gateway` manifests set no `rust-version`; the `dependencies` job installs no toolchain and uses the runner's Rust (`ci.yml:625-640`) |
| Node | `ci.yml:299,316-318,396,486,679,768`; Dockerfile web stage `node:22.23.5-bookworm-slim` (`Dockerfile:6`) | 22.23.5 | yes. `web/package.json` has no `engines` |
| npm | `web/package.json:12` | 10.9.9 | not enforced in CI (whatever comes with Node 22.23.5: NOT CONFIRMED) |
| Zig | `ci.yml:100,195,678,767`, Android job (`ci.yml:900-902`), `release-windows.yml:17`, `scripts/rea-env.sh:12` (refuses other versions), `crates/ghostty-sys/build.rs:44`, `docs/RELEASE.md:74` (zip SHA-256 given) | 0.16.0 | yes |
| Bun | no manifest, workflow or script pins it | not pinned; a recorded run used 1.2.23 (`docs/evidence/m08/s15/unit-tests.json:6`) | n/a: CI does not use Bun |
| Gradle | `android/gradle/wrapper/gradle-wrapper.properties` | 9.9.3, with `distributionSha256Sum` | yes |
| Android Gradle Plugin, Kotlin, Compose BOM | `android/gradle/libs.versions.toml:2-4` | 9.5.3, 2.5.0, 2026.12.00 | single source |
| Android SDK | `android/app/build.gradle.kts:22-24,31-32`; CI installs `platforms;android-37.2` (`ci.yml:906`); `docs/ANDROID-APP.md:142` adds build-tools 36.1.0 | compile 37.2, min 29, target 37 | yes |
| NDK | CI `NDK_VERSION: 30.0.16248370` (`ci.yml:893`); `build-vt.sh` uses `ANDROID_NDK_HOME` or else the newest NDK under the SDK (`android/native/build-vt.sh:15`); no `ndkVersion` in Gradle | r30 in CI; local builds take whatever is newest | **not pinned outside CI** |
| JDK | CI sets `JAVA_HOME_21_X64` (`ci.yml:908`); no Gradle toolchain block found | 21 in CI | not pinned outside CI |
| Playwright | `web/package.json` `@playwright/test` 1.65.1 (lock 1.65.1); CI downloads Firefox and WebKit with `npx playwright install` and uses the runner's Google Chrome (`ci.yml:338`, `web/e2e/playwright.config.ts:10`) | 1.65.1; Chrome version not pinned | partly |
| libclang | CI `/usr/lib/llvm-18` (`ci.yml:172`); Windows LLVM from the runner (`release-windows.yml:54`); `docs/RELEASE.md:75` 18.1.1 | 18 | yes on Linux; Windows runner's version NOT CONFIRMED |
| WiX | `dotnet-tools.json` | 5.0.2 (`rollForward: false`) | yes (`docs/RELEASE.md:77`) |
| cargo-audit | `ci.yml:637` | 0.23.0 | single source |
| cargo-about | `about.toml:1` | 0.9.3 | single source; not run in CI |
| Runners | `ci.yml`, `release-windows.yml` | `ubuntu-24.04`, `windows-2022` | fixed images |
| Docker base images | `deployment/self-host/Dockerfile:6,13,24,31`, `deployment/self-host/compose.yaml:77` | `node:22.23.5-bookworm-slim`, `rust:1.95.0-slim-bookworm`, `debian:bookworm-slim` (x2), `caddy:2.11.9-alpine` | pinned by tag, **not by digest**; `debian:bookworm-slim` is a moving tag |
| GitHub Actions | every `uses:` in both workflows | 40-character commit SHAs with a version comment (`dtolnay/rust-toolchain` is commented `# master`) | yes; Dependabot updates them monthly (`.github/dependabot.yml`) |

## 4. External artifacts fetched at build or install time

| Artifact | Version | URL or source | Places | Checksum verified? |
|---|---|---|---|---|
| herdr-core, Linux | 0.1.22 | `https://releases.herdr.dev/core/0.1.22/herdr-core-linux-x86_64.tar.gz` | Hub image (`deployment/self-host/Dockerfile:26-29`); CI `desktop-linux`, `web-gateway`, `connector-linux`, `upgrade-linux` (`ci.yml:107-115,319-325,437-444,808-814`) | yes: archive `3054ec39…` and binary `b8a6ed37…`; `scripts/package-linux.py:143-160` also checks the binary hash and `--version` |
| herdr-core, Windows | 0.1.22 | `https://releases.herdr.dev/core/0.1.22/herdr-core-windows-x86_64.zip` | `release-windows.yml:44-50`; CI `connector-windows`, `upgrade-windows` (`ci.yml:405-407,527-536,712-717`); `packaging/windows/build-msi.ps1:19-20,40-41` | zip `37cae9d6…` everywhere; `herdr-core.exe` (`9ad0b288…`) only in `connector-windows` |
| herdr-core, latest | latest | `https://releases.herdr.dev/core/install.sh` or `install.ps1`, run by the desktop's setup screen | `src/setup.rs:23-28`, `src/core_bin.rs:241-258` | not by the app; the installer's own checks NOT CONFIRMED |
| herdr-core updates | latest of the generation | the core's own `hc update` | `src/core_bin.rs:272-300` | NOT CONFIRMED (inside the core) |
| `distribution/core-version` | file content `0.1.11` | tracked file | `src/hc.rs:291-294` (desktop minimum); copied into the Hub build stage (`Dockerfile:19`) but not read by the Hub | n/a. It is the **oldest core the desktop accepts**, not the bundled version (`scripts/package:13`). The Hub and connector use 0.1.22 (`protocol/rea-protocol/src/wire_connector.rs:575-576`) |
| Ghostty source | commit `291fd050b9e9c293c8adb6a140742649b7e42d3a` (`v1.3.1-3012-g291fd050b`) | submodule `vendor/ghostty` from `https://github.com/ghostty-org/ghostty` (`.gitmodules`) | `actions/checkout` with `submodules: recursive` (`ci.yml:91-94`, `release-windows.yml:24-27`) | git commit pin. `NOTICE.md:13` names the same commit |
| Ghostty's Zig packages | per `vendor/ghostty/build.zig.zon` | `deps.files.ghostty.org` and `github.com` URLs, each with a `.hash` (`vendor/ghostty/build.zig.zon:15-64`) | fetched by Zig when a build needs them | Zig checks `.hash`; which packages the `-Demit-lib-vt` build fetches: NOT CONFIRMED |
| GPUI | `gpui-pre` 0.3.14 | crates.io crates; eight replaced by `vendor/` copies (`Cargo.toml:82-99`) | root build | crates.io: `Cargo.lock` checksums; vendor copies: tracked files |
| QuickJS | `quickjs-jit` 0.12.11 rev `96593cd7…`; `quickjs-jit-stdlib` 0.12.7 rev `605da483…` | `https://github.com/longbridge/quickjs-jit` | `crates/herdr-shell/Cargo.toml:36-43`; runtime replaced by `vendor/quickjs-jit-runtime` (`Cargo.toml:101-102`) | git revision pin |
| Rust crates | per lock | crates.io | all five workspaces | `Cargo.lock` checksums, `--locked` |
| npm packages | per lock | registry.npmjs.org | `web/` (`npm ci`) | `integrity` hashes in `package-lock.json` |
| Maven / Google libraries | per catalogue | Maven Central, Google | `android/` | **no**: no Gradle verification metadata is tracked |
| Gradle distribution | 9.9.3 | services.gradle.org | wrapper | yes (`distributionSha256Sum`) |
| Android SDK platform and NDK | 37.2, r30 | `sdkmanager` on the runner | `ci.yml:903-908` | by `sdkmanager` (not by the repository) |
| Playwright browsers | per Playwright 1.65.1 | Playwright's download host | `ci.yml:338` | NOT CONFIRMED |
| Zig | 0.16.0 | ziglang.org via `mlugg/setup-zig` (CI); zip by hand (`docs/RELEASE.md:74`) | CI and local | local: SHA-256 in `docs/RELEASE.md:74`; action: NOT CONFIRMED |
| Docker base images | tags in section 3 | Docker Hub | Hub image, Caddy | tag only, no digest |
| 0.8.0 release files (upgrade tests) | 0.8.0 | this repository's GitHub release | `ci.yml:704-710,815-822` | yes, against the release's `SHA256SUMS` files |
| Fonts | n/a | tracked: `assets/fonts/*.ttf` (Geist, Geist Mono, JetBrains Mono, Symbols Nerd Font), `web/public/fonts/` (Geist, JetBrains Mono, with `OFL.txt` and `OFL-JetBrainsMono.txt`), `defaults/mods/win98/fonts/` | desktop binary, web bundle, a default mod | nothing fetched at build time |

## 5. The owner's stack list against the repository

The list is from the owner's prompt (`M11-MASTER-PROMPT.md` section 6).

| Stated | Status | Actual | Evidence |
|---|---|---|---|
| Angular 22.3 | CONFIRMED | 22.3.0 (all `@angular/*`) | `web/package.json:14-20`, `web/package-lock.json` |
| TypeScript 6 | CONFIRMED | 6.0.3 for the web app; the root `package.json` for Bun scripts pins 5.9.3 | `web/package.json:37`, `package.json:8` |
| RxJS | CONFIRMED | 7.8.2 | `web/package.json` (`~7.8.0`), lock |
| xterm.js | CONFIRMED | `@xterm/xterm` 6.0.0 with fit 0.11.0, search 0.16.0, unicode11 0.9.0 | `web/package.json:21-24` |
| Rust | CONFIRMED | 1.95.0, edition 2024 | section 3; `Cargo.toml:7`, `gateway/Cargo.toml:4` |
| Axum | CONFIRMED | 0.8.9, Hub only | `gateway/Cargo.toml:15` |
| Tokio | CONFIRMED | 1.54.1 in Hub, connector and protocol (also in the root lock, not a direct desktop dependency) | section 2.2 |
| GPUI | DIFFERS in form | not upstream `gpui` but `gpui-pre` 0.3.14 from crates.io, with eight crates replaced by patched copies in `vendor/` | `Cargo.toml:82-99`, `crates/herdr-shell/Cargo.toml` (`gpui = { package = "gpui-pre", version = "=0.3.14" }`) |
| Kotlin | CONFIRMED | 2.5.0 | `android/gradle/libs.versions.toml:3` |
| Jetpack Compose | CONFIRMED | BOM 2026.12.00: UI 1.13.1, Material 3 1.5.0 | `libs.versions.toml:4`, notices file `:46,58` |
| Ghostty / libghostty | CONFIRMED, with a note | libghostty-vt built from commit `291fd050`, 3,012 commits after tag v1.3.1, not a release | `.gitmodules`, `git submodule status` |
| SQLite / rusqlite | CONFIRMED | `rusqlite` 0.43.0 with `bundled`, `libsqlite3-sys` 0.40.0; SQLite 3.54.1 read from that crate's source in the local Cargo cache (`.tools/cargo-linux/registry/src/…/libsqlite3-sys-0.40.0/sqlite3/sqlite3.h:149`, not tracked) | `gateway/Cargo.toml:28`, `gateway/Cargo.lock` |
| Ed25519 and P-256 | CONFIRMED | `ed25519-dalek` 3.0.0 (Hub, connector, protocol); `p256` 0.14.0 (protocol feature `mobile`, Hub only); Android keys are Keystore ECDSA P-256; Android verifies the Hub's Ed25519 with Tink 1.24.0 | `protocol/rea-protocol/Cargo.toml:16,19,31,33`, `android/gradle/libs.versions.toml:10,28-29`, `android/app/src/main/kotlin/com/optermix/app/device/DeviceKey.kt:19-23` |
| Rustls | CONFIRMED for the connector | 0.23.46 with the `ring` provider and `rustls-platform-verifier` 0.7.1; the Hub has no TLS (behind a proxy or tunnel); the desktop root lock has 0.23.48 through `gpui-pre-reqwest` | `connector/Cargo.toml` (rustls lines), section 2.2 |
| WebSocket | CONFIRMED | Hub: axum `ws` and `tokio-tungstenite` 0.29.0; connector: `tokio-tungstenite` 0.29.0; web: the browser's WebSocket; Android: OkHttp 5.5.1 | `gateway/Cargo.toml:15`, `connector/Cargo.toml`, `web/src/app/core/terminal-socket.ts:111` |
| Docker | CONFIRMED | `deployment/self-host/Dockerfile`, Compose files; Docker Engine version on any host: NOT CONFIRMED | section 3 |
| Cloudflare Tunnel | CONFIRMED as a deployment assumption only | not in the repository: `cloudflared` runs on the host; named in the CasaOS file comments and `.env.example`; version NOT CONFIRMED | `deployment/casaos/docker-compose.yml:17,30,51`, `deployment/self-host/.env.example:16` |
| Herdr Core 0.1.22 | CONFIRMED for every bundled or fetched core; DIFFERS in two paths | 0.1.22 in the image, deb, tar.gz, MSI, ZIP and CI; but the desktop accepts any core from 0.1.11 and its setup screen installs the **latest** core | section 4; `CODEBASE-AUDIT.md` section 6.4 |

## 6. Licences and notices

| Notice | Generated by | Covers | Shipped in | Checked by |
|---|---|---|---|---|
| `THIRD-PARTY-NOTICES` (21,851 lines) | `scripts/notices.ts` (Bun; `just notices`, `justfile:17-18`) with cargo-about 0.9.3 (`about.toml:1`), template `scripts/notices.hbs`, extra texts in `licenses/` listed in `licenses/inventory.json` | the root `Cargo.lock` and `Cargo.toml`, `vendor/ghostty` inputs (simdutf, highway, Wuffs), the `vendor/gpui-*` and QuickJS copies, fonts and icon licences: 68 inputs, each with a SHA-256 in the header (`THIRD-PARTY-NOTICES:5-72`) | MSI and ZIP (`packaging/windows/build-msi.ps1:59-62`), deb and tar.gz (`scripts/package-linux.py:194-196`) | `tests/notices.rs:91-92` (`third_party_notices_are_current_and_complete`), run in CI on Linux and Windows (`ci.yml:257`) |
| `NOTICE.md` | by hand | component table: desktop source commit, Ghostty commit, core 0.1.22 (it names the **Windows** zip and `core\` paths, `NOTICE.md:14-15`) | MSI, ZIP, deb, tar.gz, Hub image (`Dockerfile:42`) | none |
| herdr-core `LICENSE` and `THIRD-PARTY-NOTICES` | upstream, inside the core archive | the core and ConPTY | Hub image (`Dockerfile:38`), MSI and ZIP (`build-msi.ps1:57-58`), deb and tar.gz (required, `scripts/package-linux.py:150-152`) | presence only |
| `android/app/src/main/assets/third-party-notices.txt` | `scripts/android-notices.py` from `:app:dependencies --configuration releaseRuntimeClasspath` | 153 Maven libraries plus libghostty-vt | the APK, Settings > About (`scripts/android-notices.py:4-5`) | CI `--check` (`ci.yml:942-946`) |
| Web fonts | tracked OFL texts | Geist, JetBrains Mono | `web/public/fonts/OFL.txt`, `OFL-JetBrainsMono.txt` | none |

Gaps:

1. **Connector crates.** The connector ships in every desktop package, but the notices are made
   from the root lock only. `connector/Cargo.lock` has 8 crate names that the root lock lacks
   (`rustls-platform-verifier`, `rustls-platform-verifier-android`, `tokio-tungstenite`,
   `webpki-root-certs`, `jni`, `jni-macros`, `combine`, `simd_cesu8`), and shared crates differ in
   version (for example `rustls` 0.23.46 against 0.23.48). Counted with a `tomllib` comparison of
   package names in the two lock files.
2. **Hub crates.** The Hub image carries `LICENSE`, `NOTICE.md` and the core's notices, but no
   notice for the Hub's own crates: `gateway/Cargo.lock` has 20 crate names not in the root lock
   (among them `axum`, `argon2`, `libsqlite3-sys` with SQLite, `matchit`, `hashlink`).
3. **Web bundle.** No notices file for the npm packages is tracked or checked. Angular writes
   `3rdpartylicenses.txt` in production builds by default (only `development` turns it off,
   `web/angular.json:59`), but the Dockerfile copies only `dist/web/browser`
   (`Dockerfile:41`); whether that file is inside it: NOT CONFIRMED (nothing was built).
4. **Android and Ghostty's parts.** The desktop notices list Ghostty's bundled simdutf, highway and
   Wuffs inputs; the Android file names only "libghostty-vt, built from Ghostty (MIT License)"
   (`third-party-notices.txt:6-8`). Whether the Android build of libghostty-vt contains those
   parts: NOT CONFIRMED.
5. `NOTICE.md` describes the Windows layout (`core\`, the Windows zip) but also ships in the Linux
   packages and the Hub image.
6. `scripts/notices.ts` needs Bun and cargo-about; CI only checks that the file is current, it does
   not regenerate it.

## 7. NOT CONFIRMED

- npm version used in CI (comes with Node 22.23.5).
- What the herdr-core installer scripts and `hc update` verify.
- Which Ghostty Zig packages the libghostty-vt build fetches; whether `mlugg/setup-zig` and
  Playwright check their downloads.
- The Windows runner's LLVM version.
- SQLite version: read from a local, untracked Cargo cache, not from a tracked file.
- Docker Engine and `cloudflared` versions on any host.
- Whether the production web bundle served by the Hub contains `3rdpartylicenses.txt`.
- Whether Android's libghostty-vt contains simdutf, highway or Wuffs code.
- Transitive Android versions beyond the release runtime classpath listed in the notices file.
