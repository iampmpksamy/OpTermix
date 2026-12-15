# Release 0.13.0 (R1), 2026-12-15 UTC: published

The first release of M12. The owner's go-ahead: 2026-12-15 ("Fix, merge and release R1"). The live
Hub is **not** upgraded by this record (the owner's step, below).

| Step | Result |
|---|---|
| Release tree | `697e15a2` on `milestone/m12-supply-chain`: the version 0.13.0 (five manifests and their lock files, web, Android version code 1300), notices, deployment files, changelog, migration guide "0.12.x to 0.13.0", and the release workflow's new Linux job |
| CI on the release tree | 17 of 17 green (run 49460709612) |
| Merge | PR #257 merged as `f7d2da0d`; `main` was an ancestor, so the merged tree is the tested one |
| Tag | `v0.13.0` (annotated) on `f7d2da0d` |
| Windows and Linux | workflow `release-windows` on the tag (run 49464470507): jobs build (Windows), build-linux (new: the packages had no SBOM or attestation when built on the homelab host for 0.12.0, which release validation now requires), draft-release (SBOMs, build-provenance attestation, release validation, draft) all green |
| Android | `OpTermix-0.13.0.apk` built here from the tag's tree and signed with the release key (APK signature v2, one signer, certificate SHA-256 `43:C0:9E:…:0B:14` as in [android/RESERVED-IDS.md](../../android/RESERVED-IDS.md)); version code 1300, `arm64-v8a` and `armeabi-v7a` |
| GitHub release | `v0.13.0` published 2026-12-15T04:52:23Z with 14 files; every file downloaded again and checked against `SHA256SUMS.txt`, `SHA256SUMS-windows.txt` and `SHA256SUMS-android.txt`; the MSI, ZIP, deb, tar.gz and the SBOMs each have one attestation of this repository (GitHub attestations API; this host's `gh` 2.45 has no `attestation` command); `releases/latest/download/` answers 200 for the APK, deb and MSI |
| Release validation | workflow `release-validation` on the published release (run 49466456148): green |
| Hub image | `optermix-hub:0.13.0-uid1000` built here from the tag's tree with the capped builder (image `sha256:f96175ef…`; [evidence/m12/release-0130/drill-build.json](../../evidence/m12/release-0130/drill-build.json)) |
| Image scan | OSV-Scanner 2.7.1 (pinned checksum): 0 blocking, 662 reported (no fix for this base). The live 0.12.0 image has 72 findings with a fix; they go with the upgrade |
| Drill with that image | 0.12.0 → 0.13.0 → back to 0.12.0 on the same data → 0.13.0, settings as `REA_*` only: 24 pass, 0 fail; with both names: 25 pass, 0 fail, including the refusal of two different values ([release-0130-old](../../evidence/m12/release-0130-old/drill.json), [release-0130-both](../../evidence/m12/release-0130-both/drill.json)). The live container was only inspected |

Files (SHA-256, first 16 hex digits; the full values are in the release's checksum files):

| File | SHA-256 | Size |
|---|---|---|
| `OpTermix-0.13.0-x64.msi` | `47ed17f3be450f35…` | 28.5 MB |
| `OpTermix-0.13.0-x64.zip` | `dc220b28941e16f5…` | 37.9 MB |
| `optermix_0.13.0_amd64.deb` | `99f28af0438a8571…` | 33.6 MB |
| `OpTermix-0.13.0-linux-x86_64.tar.gz` | `b94ed2b59de07312…` | 48.8 MB |
| `OpTermix-0.13.0.apk` | `286b4db6e8a1e453…` | 43.3 MB |

## Not done here (the owner's steps)

- **The live Hub** (CasaOS tile): backup, then apply the 0.13.0 tile file (image
  `optermix-hub:0.13.0-uid1000`, built above); the way back is the 0.12.0 file. Steps:
  [MIGRATION-GUIDE.md](../../MIGRATION-GUIDE.md), "0.12.x to 0.13.0".
- The tablet and phone: install the 0.13.0 APK over 0.12.0.

## Still open in M12

- R2 (PR #258): merged only now that R1 is out; it needs `main` and the launcher's version 0.13.0.
- E2E-25 (#234): recorded on the release tree of R2.
- S6, S4 and OWN-05 as in the plan.
