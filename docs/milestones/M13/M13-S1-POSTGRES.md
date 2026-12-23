# M13-S1 (#106): PostgreSQL with pgvector in the Compose deployment

`deployment/self-host/compose.yaml` has a `postgres` service. **The Hub does not use it yet**, so it is
behind the Compose profile `postgres` and does not start by default; M13-S4 makes it part of the default
start. The CasaOS file and the live Hub are not touched.

## Choices

| Question | Choice | Why |
|---|---|---|
| Version | PostgreSQL 18.7, pgvector 1.0.0 | re-checked 2026-12-23: 18.7 is the newest 18 (supported to 2030-11-14); 19 has had no minor release |
| Image | `pgvector/pgvector:1.0.0-pg18-bookworm`, by digest | the same Debian as the Hub image; in `upstream/upstream-lock.toml`, held by `upstream-pins` (rule 56) and watched by the monitor |
| Network | `internal` only (`internal: true`), no `ports:` | nothing outside the project reaches it and it reaches nothing outside. The Hub joins this network in S4 |
| Superuser | local socket inside the container only | a random password is made for `initdb` and kept nowhere; `postgres/pg_hba.conf` refuses the superuser over the network. No secret file is needed in this slice |
| Other roles | SCRAM, from the project's network, only the database `optermix` | the roles themselves are M13-S2 |
| Hardening | uid 999, read-only root, no capability, `no-new-privileges`, 1 GB, 1 CPU, 256 processes | as the Hub; the starting values of DEPLOYMENT-ARCHITECTURE section 11 |
| Health check | `pg_isready` over 127.0.0.1 in the container | differs from the design (local socket): during `initdb` a temporary server already answers on the socket |
| External server (OD-3) | leave the profile off | the connection settings, with verified TLS, come with S4: nothing would read them now |

## Acceptance of #106

| Criterion | Evidence |
|---|---|
| `docker compose config` shows no `ports:` on postgres | `scripts/compose-postgres.test.py`, 5 tests, PASS |
| only the Hub's port on the host | `scripts/m13/postgres-service.sh`: Docker publishes one port for the whole project, the Hub's on 127.0.0.1; PASS |
| threat review, TM-26 secret scan | below |

`scripts/m13/postgres-service.sh` starts the Hub image and PostgreSQL as a throwaway project: local run
2026-12-23 with the 0.15.0 Hub image **25 pass, 0 fail**; CI runs both in `self-host-image`.

## Threat review (what this slice adds)

| Threat | Answer |
|---|---|
| The database is reachable from the LAN or the internet | no published port, internal network, refused by `pg_hba.conf` outside it; tested |
| A stolen or guessed superuser password | the superuser is refused over the network even with the right password; tested |
| A compromised database container | no root, no capability, read-only root, no way out of its network; tested |
| A changed image under the same tag | pinned by digest. The image is not built here, so its OS packages are updated only by a new digest, which the monitor reports |
| TM-26 secret scan | no secret in the settings, `docker inspect` or the log; tested |

The image's OS packages were not scanned here. **Settled in M13-S7:** the image is now built from
`deployment/self-host/postgres/Dockerfile` with Debian's security updates, and CI scans it like the Hub image.

## Rollback

Leave the profile off, or revert the change: nothing else depends on it. A `pgdata` volume made by
trying the profile stays until its owner removes it.
