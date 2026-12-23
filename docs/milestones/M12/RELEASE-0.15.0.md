# Release 0.15.0, 2026-12-17 UTC: published

A minor release: the `opx` command line (#101), `hc` in terminals is the bundled core also when
the connector started it (T1, found by E2E-23), `hc` on Windows, no "files in use" box when the
MSI upgrades a running OpTermix, and a clean connector stop just after it started. The Hub is
unchanged (its image changes only its version). The owner's go-ahead: 2026-12-17 ("Okay pannu"
for the release prep, the push and pull request, the merge and tag, the rerun and the publish;
"Sari pannu" for the Hub image, the drill and this record).

| Step | Result |
|---|---|
| Release tree | `release/0.15.0`: `75db753e` (the version 0.15.0 in the six manifests and their lock files, web, Android version code 1500; notices; deployment files; changelog; migration guide "0.14.x to 0.15.0") and `7331dd0d` (E2E-23 step 6 evidence) |
| CI on the release tree | 19 of 19 green twice (runs 50058773336 and 50063707075), `e2e23-linux` and `e2e23-windows` included |
| E2E-23 step 6 | the published 0.14.1 to this tree and back: Linux **PASS 28/0/1**, Windows **PASS 29/0/3** ([E2E-23-24-PLAN.md](E2E-23-24-PLAN.md) section 12); recorded as PASS on 0.1.22, candidate run pending M12-S4 |
| Merge | PR #275 merged as `640fcf5b`; the merged tree equals the tested one |
| CI on main | run 50076976559: `agents-suite` failed once (9 pass, 6 fail: desktop B's blocked agent showed "open" only, then every answer was refused as `invalid`; teardown clean) and passed when the job was run again (15 pass, 0 fail); the same tree had passed it on both pull-request runs, and the release changes no agent code. Every other job green |
| Tag | `v0.15.0` (annotated) on `640fcf5b` |
| Windows and Linux | workflow `release-windows` on the tag (run 50077166103): build, build-linux, draft-release all green |
| Android | `OpTermix-0.15.0.apk` built here from the tag's tree and signed with the release key (APK signature v2, one signer, certificate SHA-256 `43:C0:9E:…:0B:14` as in [android/RESERVED-IDS.md](../../android/RESERVED-IDS.md)); version code 1500, `arm64-v8a` and `armeabi-v7a` |
| GitHub release | `v0.15.0` published 2026-12-17T15:23:13Z with 14 files; every file downloaded again and checked against `SHA256SUMS.txt`, `SHA256SUMS-windows.txt` and `SHA256SUMS-android.txt`; the MSI, ZIP, deb, tar.gz and their SBOMs each have one attestation of this repository (GitHub attestations API); `releases/latest/download/` answers 200 for the APK, deb and MSI |
| Release validation | workflow `release-validation` on the published release (run 50087595454): green |
| Hub image | `optermix-hub:0.15.0-uid1000` built here from the release tree (the tag's tree) with the capped builder (image `sha256:56b28452…`, `SHELL=/bin/bash`; [evidence/m12/release-0150/drill-build.json](../../evidence/m12/release-0150/drill-build.json)) |
| Drill with that image | 0.14.1 → 0.15.0 → back to 0.14.1 on the same data → 0.15.0: settings as `REA_*` only 24 pass, 0 fail; `OPTERMIX_*` only 24 / 0; both names 25 / 0 ([old](../../evidence/m12/release-0150-old/drill.json), [new](../../evidence/m12/release-0150-new/drill.json), [both](../../evidence/m12/release-0150-both/drill.json)). The live container (still on 0.14.1) was only inspected |

Files (SHA-256, first 16 hex digits; the full values are in the release's checksum files):

| File | SHA-256 |
|---|---|
| `OpTermix-0.15.0-x64.msi` | `4efbe79abde3af27…` |
| `OpTermix-0.15.0-x64.zip` | `2b2a8d5027758774…` |
| `optermix_0.15.0_amd64.deb` | `738e5daf59b535c4…` |
| `OpTermix-0.15.0-linux-x86_64.tar.gz` | `3469162e9723dcc1…` |
| `OpTermix-0.15.0.apk` | `7f45355ecca504f9…` |

## Done the same day (the owner's go-ahead, "Yes pannu")

- **The live Hub to 0.15.0** (CasaOS tile, 16:19 UTC): the live file was the v0.14.1 file exactly;
  the 0.15.0 file changes nothing but the image. Backup before (database, key, workspace, the live
  tile file; checksums verified) and after; the v0.15.0 tile file applied. Healthy on
  `optermix-hub:0.15.0-uid1000`; the same hub id and key fingerprint; phones still on; the public
  address answers; nothing refused in the log; `SHELL` is `/bin/bash` with history on. The way
  back is the v0.14.1 tile file.

## Done later

- 2026-12-18: issues #232 and #233 record the release-tree PASS (step 6 on 0.15.0, PASS on 0.1.22; the
  candidate run waits for M12-S4). #232 moved to Review; #233 was already there.
- 2026-12-19: **the tablet** (Samsung SM-X205, wireless debugging) took the 0.15.0 APK over 0.14.1:
  versionCode 1401 -> 1500, install `Success`. The pairing stayed (same key). A look-only smoke test,
  nothing typed and control not taken: the app starts with no crash or ANR in logcat; Spaces shows the
  Hub green and up to date and the space's terminal streams (Watching, 200x120); Settings says Connected,
  "The Hub proved its key", Hub key `E48D-E0CC-B546-94A6` (unchanged), Hub runtime "OpTermix Hub 0.15.0 ·
  herdr-core 0.1.22 (pinned)", About OpTermix 0.15.0; Machines shows the Hub online with 1 terminal and
  the tablet connected; Agents shows none running.

- 2026-12-23: **the phone** (Samsung Galaxy J8, SM-J810G, Android 10) took the 0.15.0 APK over **0.12.0**
  (0.13.0 to 0.14.1 were never installed on it): versionCode 1200 -> 1500. The first install, over USB,
  failed when the USB link dropped and left 0.12.0 in place; the second, over Wi-Fi adb, said `Success`
  (Wi-Fi adb was turned off again afterwards). The pairing stayed. The same look-only smoke test passed:
  no crash or ANR; Spaces up to date and the space's terminal shown (Watching, 200x120); Settings
  Connected, "The Hub proved its key", the same Hub key, Hub runtime 0.15.0 with herdr-core 0.1.22, About
  OpTermix 0.15.0; Machines shows the Hub online and the phone connected; Agents shows none running. Read
  from the screen's text, not from screenshots: the app blocks those on Android 10 to 12 (since 0.12.0).

## Still open in M12

- S4 and OWN-05 (they need a staging machine), as in the plan.
