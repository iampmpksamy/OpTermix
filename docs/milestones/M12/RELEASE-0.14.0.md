# Release 0.14.0 (R2), 2026-12-15 UTC: published

The second release of M12 (M12-S5 R2, #100). The owner's go-ahead: 2026-12-15 ("3-um pannu": the
release, the live Hub upgrade to 0.13.0 and the APK installs). The live Hub was
moved to 0.14.0 the same day, on its own go-ahead (below).

| Step | Result |
|---|---|
| Release tree | `94f2e45e` on `release/0.14.0`: the version 0.14.0 (six manifests and their lock files, web, Android version code 1400), notices, deployment files, changelog, migration guide "0.13.x to 0.14.0" |
| CI on the release tree | 17 of 17 green (run 49511384361) |
| Merge | PR #261 merged as `d8260c09`; the merged tree equals the tested one |
| Tag | `v0.14.0` (annotated) on `d8260c09` |
| Windows and Linux | workflow `release-windows` on the tag (run 49516024026): build, build-linux, draft-release all green |
| Android | `OpTermix-0.14.0.apk` built here from the tag's tree and signed with the release key (APK signature v2, one signer, certificate SHA-256 `43:C0:9E:…:0B:14` as in [android/RESERVED-IDS.md](../../android/RESERVED-IDS.md)); version code 1400, `arm64-v8a` and `armeabi-v7a` |
| GitHub release | `v0.14.0` published 2026-12-15T10:34:54Z with 14 files; every file downloaded again and checked against `SHA256SUMS.txt`, `SHA256SUMS-windows.txt` and `SHA256SUMS-android.txt`; the MSI, ZIP, deb, tar.gz and their SBOMs each have one attestation of this repository (GitHub attestations API); `releases/latest/download/` answers 200 for the APK, deb and MSI |
| Program name in the packages | deb: `/opt/optermix/optermix-desktop`, with `optermix` and `/usr/bin/optermix`, `/usr/bin/optermix-desktop` as links to it; tar.gz: `optermix-desktop` and the `optermix` script |
| Release validation | workflow `release-validation` on the published release (run 49520053166): green |
| Hub image | `optermix-hub:0.14.0-uid1000` built here from the tag's tree with the capped builder (image `sha256:2136828c…`; [evidence/m12/release-0140/drill-build.json](../../evidence/m12/release-0140/drill-build.json)); the same tree's image passed the CI image scan (`self-host-image`, run above) |
| Drill with that image | 0.13.0 → 0.14.0 → back to 0.13.0 on the same data → 0.14.0: settings as `REA_*` only 24 pass, 0 fail; `OPTERMIX_*` only 24 / 0; both names 25 / 0, including the refusal of two different values ([old](../../evidence/m12/release-0140-old/drill.json), [new](../../evidence/m12/release-0140-new/drill.json), [both](../../evidence/m12/release-0140-both/drill.json)). The live container was only inspected |
| E2E-25 on the release tree (#234) | Galaxy Tab A8, `scripts/m12/phone-upgrade-drill.sh` with the 0.13.0 and 0.14.0 images: the paired app reconnects after the upgrade, the rollback and the upgrade again, with the same device and key and no new pairing: 15 pass, 0 fail ([evidence/m12/release-0140-phone/drill.json](../../evidence/m12/release-0140-phone/drill.json)) |

Files (SHA-256, first 16 hex digits; the full values are in the release's checksum files):

| File | SHA-256 |
|---|---|
| `OpTermix-0.14.0-x64.msi` | `36db8ce3bbd90fdc…` |
| `OpTermix-0.14.0-x64.zip` | `7c0593b74b9a1d42…` |
| `optermix_0.14.0_amd64.deb` | `9e77bb16cf858b56…` |
| `OpTermix-0.14.0-linux-x86_64.tar.gz` | `eca4871ea710ecb3…` |
| `OpTermix-0.14.0.apk` | `8c1f7d39aa6edee4…` |

## Done the same day (the owner's go-ahead)

- **The live Hub to 0.13.0** (CasaOS tile, 10:03 UTC): backup first (database, key, workspace,
  the live tile file; checksums verified), the live file was the v0.12.0 file exactly, then the
  v0.13.0 tile file applied. Healthy on `optermix-hub:0.13.0-uid1000`; the same hub id and key
  fingerprint; phones still on; the public address answers. Backup after the upgrade taken too.
  The way back is the v0.12.0 tile file.
- **The tablet**: the 0.13.0 release APK installed over 0.12.0, then 0.14.0 over it (version code
  1400; the same signing key, so the pairing stays).

- **The live Hub to 0.14.0** (CasaOS tile, 10:51 UTC, the owner's go-ahead "Sari pannu"): the live
  file was the v0.13.0 file exactly; the 0.14.0 file gives the same twelve settings under the
  `OPTERMIX_HUB_*` names and changes nothing else but the image. Backup before (checksums
  verified) and after; the v0.14.0 tile file applied. Healthy on `optermix-hub:0.14.0-uid1000`;
  the same hub id and key fingerprint; phones still on, desktop connections still off; the public
  address answers; no setting refused. The way back is the v0.13.0 tile file.

## Not done here (the owner's step)

- **The phone**: install the 0.14.0 APK (it was not connected).

## Still open in M12

- `opx` (a later slice), S4 and OWN-05 (they need a staging machine), as in the plan.
