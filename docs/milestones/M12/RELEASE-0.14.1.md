# Release 0.14.1, 2026-12-15 UTC: published

A patch release after 0.14.0 (R2) for one fix: terminals and agents started by the self-hosted Hub
ran in `/bin/sh` (dash), which keeps no history, so Up did not bring back the last line. The Hub
image now sets `SHELL=/bin/bash`, the login shell of its user (#263). Found by the tablet device
suite against 0.14.0 (`PairingFlowTest`: "Up and Enter did not run the line again"; it failed
against the 0.12.0 and 0.13.0 images too). The owner's go-ahead: 2026-12-15 ("Sari pannu": merge
#263, release 0.14.1, the live Hub upgrade).

| Step | Result |
|---|---|
| The fix | PR #263 (`1c87d172`): `SHELL=/bin/bash` in the Hub image, and a CI check in `self-host-image` that a terminal shell in the running image is bash with history on; CI 17 of 17 green; merged as `d1f61563` |
| Release tree | `release/0.14.1`: `130d1d39` (the version 0.14.1 in the six manifests and their lock files, web, Android version code 1401; notices; deployment files; changelog; migration guide "0.14.0 to 0.14.1") and `f55192c1` (the upgrade drill counts a patch release as a later release; it refused 0.14.0 → 0.14.1 before) |
| CI on the release tree | 17 of 17 green (run 49557775791; one connector test, `SIGTERM: graceful exit` within 3 s, missed its time on a busy runner and passed when the job was run again; the PR changes no connector code) |
| Merge | PR #264 merged as `abf4ee1e`; the merged tree equals the tested one |
| Tag | `v0.14.1` (annotated) on `abf4ee1e` |
| Windows and Linux | workflow `release-windows` on the tag (run 49566356876): build, build-linux, draft-release all green |
| Android | `OpTermix-0.14.1.apk` built here from the tag's tree and signed with the release key (APK signature v2, one signer, certificate SHA-256 `43:C0:9E:…:0B:14` as in [android/RESERVED-IDS.md](../../android/RESERVED-IDS.md)); version code 1401, `arm64-v8a` and `armeabi-v7a` |
| GitHub release | `v0.14.1` published 2026-12-15T15:07:09Z with 14 files; every file downloaded again and checked against `SHA256SUMS.txt`, `SHA256SUMS-windows.txt` and `SHA256SUMS-android.txt`; the MSI, ZIP, deb, tar.gz and their SBOMs each have one attestation of this repository (GitHub attestations API); `releases/latest/download/` answers 200 for the APK, deb and MSI |
| Program name in the packages | deb: `/opt/optermix/optermix-desktop`, with `optermix` and `/usr/bin/optermix`, `/usr/bin/optermix-desktop` as links to it; tar.gz: `optermix-desktop` and `optermix` |
| Release validation | workflow `release-validation` on the published release (run 49571592797): green |
| Hub image | `optermix-hub:0.14.1-uid1000` built here from the release tree (the tag's tree) with the capped builder (image `sha256:61e5e907…`, `SHELL=/bin/bash`; [evidence/m12/release-0141/drill-build.json](../../evidence/m12/release-0141/drill-build.json)) |
| Drill with that image | 0.14.0 → 0.14.1 → back to 0.14.0 on the same data → 0.14.1: settings as `REA_*` only 24 pass, 0 fail; `OPTERMIX_*` only 24 / 0; both names 25 / 0 ([old](../../evidence/m12/release-0141-old/drill.json), [new](../../evidence/m12/release-0141-new/drill.json), [both](../../evidence/m12/release-0141-both/drill.json)). The live container was only inspected |
| Device suite (tablet) | Galaxy Tab A8, the app's device tests from the tag's tree against a sandbox Hub on the 0.14.1 image: 13 tests OK (`PairingFlowTest` 3 pass and 1 skipped by its assumption, `PhoneLayoutTest` 2, `ScreensTest` 5, `VtEngineTest` 2), Up and Enter included; the live Hub untouched, the owner's app kept |

Files (SHA-256, first 16 hex digits; the full values are in the release's checksum files):

| File | SHA-256 |
|---|---|
| `OpTermix-0.14.1-x64.msi` | `6016193842c7ee80…` |
| `OpTermix-0.14.1-x64.zip` | `28d69cc3a8172140…` |
| `optermix_0.14.1_amd64.deb` | `b73cfb15e50d614d…` |
| `OpTermix-0.14.1-linux-x86_64.tar.gz` | `642de67eb09f43ac…` |
| `OpTermix-0.14.1.apk` | `f83f4035666ee742…` |

## Done the same day (the owner's go-ahead)

- **The live Hub to 0.14.1** (CasaOS tile, 15:08 UTC): the live file was the v0.14.0 file exactly;
  the 0.14.1 file changes nothing but the image. Backup before (database, key, workspace, the live
  tile file; checksums verified) and after; the v0.14.1 tile file applied. Healthy on
  `optermix-hub:0.14.1-uid1000`; the same hub id and key fingerprint; phones still on; the public
  address answers; nothing refused in the log. In the container `SHELL` is `/bin/bash` and its
  history is on. The way back is the v0.14.0 tile file.
- **The tablet**: the 0.14.1 release APK installed over 0.14.0 (version code 1401; the same
  signing key, so the pairing stays).

## Not done here (the owner's step)

- **The phone**: install the 0.14.1 APK (it was not connected).

## Still open in M12

- `opx` (a later slice), S4 and OWN-05 (they need a staging machine), as in the plan.
