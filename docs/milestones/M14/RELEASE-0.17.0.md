# Release 0.17.0, 2026-12-27 UTC: published

Machine access, groups and tags on PostgreSQL; the old `/api/v1` machine routes are gone. An upgraded Hub stays on its database.
The owner's go-ahead for the release: 2026-12-27 ("yes"). **It does not cover the live Hub**, which stays on 0.15.1 and SQLite
until the owner says so.

| Step | Result |
|---|---|
| Release tree | branch `release/0.17.0` (PR #329): `b960c0b2` sets the version (Android version code 1700) and the guides, `c2615ca5` makes an API path that does not exist answer 404 |
| CI on the release tree | 19 of 19 green on `c2615ca5`, the upgrades from the latest release (`E2E-23`, Linux and Windows) included |
| Tag | `v0.17.0` (annotated) on `c2615ca5` |
| Packages | workflow `release-windows` on the tag, run 52068757168: green |
| Android | `OpTermix-0.17.0.apk`, version code 1700, built at the tag's commit, signed with the release key (certificate SHA-256 `43:C0:9E:…:0B:14`) |
| GitHub release | published 2026-12-27T06:49:39Z, 14 files. The published files are identical to the checked draft; the checksum files match, the 37 files inside the ZIP too; the MSI, ZIP, deb and tar.gz have one attestation each, for this tag and commit |
| After publishing | release-validation run 52071143305: success |
| Images built here | `optermix-hub:0.17.0-uid1000` `sha256:e3423631…`, `optermix-postgres:0.17.0-uid1000` `sha256:04cf04c5…`, not published: every install builds its own |
| Upgrade drill on SQLite | 0.16.0 → 0.17.0 → 0.16.0 → 0.17.0 on throwaway data: 24 pass, 0 fail ([drill.json](../../evidence/m14/release-0170/drill.json)) |
| Upgrade drill on PostgreSQL | `scripts/m14-install-upgrade-drill.sh`: a 0.16.0 install on PostgreSQL → `install.sh` → 0.17.0 → SQLite → 0.16.0: 13 pass, 0 fail |
| Tile drill | `scripts/m13/tile-drill.sh`: 24 pass, 0 fail, on generated data |

| File | SHA-256 (first 16) |
|---|---|
| `OpTermix-0.17.0-x64.msi` | `22819b28a1bbc21d…` |
| `OpTermix-0.17.0-x64.zip` | `2396b1657e65abce…` |
| `optermix_0.17.0_amd64.deb` | `2c076dfd569bd7a6…` |
| `OpTermix-0.17.0-linux-x86_64.tar.gz` | `967eff3a288289cb…` |
| `OpTermix-0.17.0.apk` | `114bb863fbbcb981…` |

Migrations 0018 and 0019 are released now: like 0001 to 0017 they are never edited again, a change is a new migration.

## What the drills found

- The first PostgreSQL upgrade drill showed that a removed API path answered 200 with the web page. Fixed in `c2615ca5` before the tag.
- The tile drill failed twice (13 pass, 11 fail) on a wrongly built test image: `optermix-postgres:0.17.0-uid1000` was built without
  `REA_UID=1000`, so PostgreSQL refused the backup job, and `move-tile.sh` refused to move without a backup, as it should. Both
  PostgreSQL drills in the table ran after the rebuild. `install.sh` passes the uid itself. An image for the CasaOS tile is built by
  hand and needs it:
  `docker build --build-arg REA_UID=1000 -f deployment/self-host/postgres/Dockerfile -t optermix-postgres:<version>-uid1000 .`

Not done: `move-tile.sh` with CasaOS itself, cloudflared over the proxy socket, and the 0.17.0 release app on the phone and the tablet.
