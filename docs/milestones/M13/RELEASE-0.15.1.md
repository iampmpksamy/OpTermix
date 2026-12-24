# Release 0.15.1, 2026-12-24 UTC: published

A security patch on 0.15.0 for self-hosted Hubs: the limit on wrong passwords also holds for attempts sent at the same moment
(finding 2 of [M13-CLOSING-REVIEW.md](M13-CLOSING-REVIEW.md)). It holds none of the M13 work. The owner's go-ahead for the release
and the live Hub: 2026-12-24 ("Okay pannu").

| Step | Result |
|---|---|
| Release tree | branch `release/0.15.1` from the tag v0.15.0: `9722e4fa` (the fix, with a test that sends 40 attempts at once: 5 are checked), `37ea6fa6` (version, Android version code 1501), `c7afc7c8` and `6d84f27c` picked from main for advisories in build tools (domutils; the lint tool's bcprov exception), `695194cd` (notices fingerprint) |
| CI on the release tree | run 51519101444: 19 of 19 green, `e2e23-linux` and `e2e23-windows` (0.15.0 to this tree) included. Two earlier runs failed: new advisories in build tools, then a stale fingerprint in the notices |
| Tag | `v0.15.1` (annotated) on `695194cd`. The branch comes to main with the closing-review pull request, which has the grown form of the same fix |
| Packages | workflow `release-windows` on the tag, run 51522769604: green |
| Android | `OpTermix-0.15.1.apk`, version code 1501, signed with the release key (certificate SHA-256 `43:C0:9E:…:0B:14`). Built at `cdfad1d4`; the tag differs from it only in the notices file, which the app does not contain |
| GitHub release | published 2026-12-24T06:25:20Z, 14 files, downloaded again and checked against the three checksum files; the MSI, ZIP, deb and tar.gz have one attestation each |
| Hub image | `optermix-hub:0.15.1-uid1000`, `sha256:822c5a28…`, built here from `37ea6fa6`. The tag differs from it in a build tool of the web app (domutils), the notices and scan settings; the Hub's code is the same |
| Drill with that image | 0.15.0 → 0.15.1 → 0.15.0 → 0.15.1 on throwaway data: 24 pass, 0 fail ([drill.json](../../evidence/m13/release-0151/drill.json)) |
| The live Hub | updated 05:02 UTC, **before** the fix was pushed, so the flaw was not public while the live Hub had it. The live settings differed from the new tile file only in the image. Backup before and after, checksums verified. Healthy, the same Hub id and key fingerprint, phones still on, the public address answers. The way back is the v0.15.0 tile file |

| File | SHA-256 (first 16) |
|---|---|
| `OpTermix-0.15.1-x64.msi` | `c821515fc8aff796…` |
| `OpTermix-0.15.1-x64.zip` | `a6b893287d8582f7…` |
| `optermix_0.15.1_amd64.deb` | `2064f516303b08a6…` |
| `OpTermix-0.15.1-linux-x86_64.tar.gz` | `58883c4bbac8aa04…` |
| `OpTermix-0.15.1.apk` | `a12025fc1777a650…` |

Not done: the phone and the tablet stay on 0.15.0; for them 0.15.1 changes only the version.
