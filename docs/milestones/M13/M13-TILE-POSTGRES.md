# M13: PostgreSQL for the CasaOS tile (2026-12-24)

`move-database.sh` moves a Compose install. The owner's Hub is a 6DAiNAS-OS / CasaOS tile, whose file CasaOS keeps itself, so
there was no way to move it. `deployment/casaos/move-tile.sh` is that way. **It has not run on the live tile**; that needs the
owner's go-ahead.

## How it works

`prepare` lays `postgres.overlay.yml` over the file of the installed tile, so every setting and text there stays, and writes two files
beside the tile's data: `ready.yml` (PostgreSQL, its backup job and the proxy socket beside the Hub, still on SQLite) and `postgres.yml`
(one setting more: the Hub on PostgreSQL). For a tile that has PostgreSQL already it changes only the version. CasaOS applies the files;
the import, the closing of the old file and the way back are the Hub's own commands, the same as in a Compose install.

| | |
|---|---|
| Database | volume `herdr-rea_pgdata`; no published port; an internal network, 172.31.93.0/28 (`TILE_SUBNET`) | <!-- name-check: keep (the kept CasaOS project name) -->
| Backups | `backups` beside the tile's data, encrypted; copy it off the host |
| Tunnel | `proxy/hub.sock` beside the tile's data; only root may use it (AR-7) |

## The day of the move

1. Build both images; `prepare`, then `apply-ready`. The Hub restarts once, still on SQLite.
2. Set the tunnel's service to `unix:<folder>/proxy/hub.sock`. Until then the Hub works through its port, but every visitor counts as one
   address for the sign-in limit.
3. `to-postgres`. Then the open part of MIGRATION-PLAN section 9 item 2: the owner signs in, a paired phone connects, a revoked one does not.
4. `to-sqlite` brings it back with every change.

## Test

`scripts/m13/tile-drill.sh <version>`: a throwaway app made from the tile's real file. 24 pass, 0 fail on 2026-12-24, and in CI.
CasaOS is not part of it: a file is applied with `docker compose up` in the background.

**Not tested:** `6dainas-cli` with these files, and cloudflared over the socket. Both come first on the day of the move, before any
data moves, and both are undone by applying the file from before (`move/before.yml`).
