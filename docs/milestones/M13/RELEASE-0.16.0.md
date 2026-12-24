# Release 0.16.0, 2026-12-24 UTC: published

The first release that offers PostgreSQL to a self-hosted Hub. An upgraded Hub stays on SQLite. The owner's go-ahead for the release:
2026-12-24 ("Yes pannu"). **It does not cover the live Hub**, which stays on 0.15.1 and SQLite until the owner says so.

| Step | Result |
|---|---|
| Release tree | branch `release/0.16.0` from main at `fbe8e827`; `b74a1fbc` sets the version (Android version code 1600) and the guides |
| CI on the release tree | run 51604900656: 19 of 19 green, the upgrades from the latest release (`E2E-23`, Linux and Windows) included |
| Tag | `v0.16.0` (annotated) on `b74a1fbc` |
| Packages | workflow `release-windows` on the tag, run 51611146146: green |
| Android | `OpTermix-0.16.0.apk`, version code 1600, built at the tag's commit, signed with the release key (certificate SHA-256 `43:C0:9E:…:0B:14`) |
| GitHub release | published 2026-12-24T15:25:23Z, 14 files. The published files are identical to the checked draft; the checksum files match, the 37 files inside the ZIP too; the MSI, ZIP, deb and tar.gz have one attestation each, for this tag and commit |
| After publishing | release-validation run 51614380858: success |
| Images built here | `optermix-hub:0.16.0-uid1000` `sha256:f3cb2e5b…`, `optermix-postgres:0.16.0-uid1000` `sha256:08419bc7…`, not published: every install builds its own |
| Upgrade drill | 0.15.1 → 0.16.0 → 0.15.1 → 0.16.0 on throwaway data: 24 pass, 0 fail ([drill.json](../../evidence/m13/release-0160/drill.json)) |
| Tile drill and move with 0.15.1 as the way back | 24 and 19 pass, 0 fail, on generated data |

| File | SHA-256 (first 16) |
|---|---|
| `OpTermix-0.16.0-x64.msi` | `827dee2873a590c7…` |
| `OpTermix-0.16.0-x64.zip` | `6506880c734c6a27…` |
| `optermix_0.16.0_amd64.deb` | `2c3acd27fa7fbb0c…` |
| `OpTermix-0.16.0-linux-x86_64.tar.gz` | `f8bf3f267713e812…` |
| `OpTermix-0.16.0.apk` | `84b36c36901c543a…` |

Migrations 0001 to 0017 are released now: they are never edited again, a change is a new migration.

Not done: `move-tile.sh` with CasaOS itself, cloudflared over the proxy socket, and the 0.16.0 app on the phone and the tablet
(it changes only the version).
