# OpTermix deployment architecture (target)

**Status: PROPOSAL, NOT BUILT.** Written 2026-12-10, Milestone 11 stage D, for master prompt
section 26. Today's deployment is one container (`deployment/self-host/compose.yaml`,
`deployment/casaos/docker-compose.yml`); everything beyond it here is a proposal. No container was
started, built or inspected for this file, and the live Hub was not looked at.

Inputs: [../system-map/TO-BE.md](../system-map/TO-BE.md) section 11 (service mapping) and section
7 (stores); the owner decision OD-3 (`../ARCHITECTURE-DECISIONS.md`, answering Q3 in
`docs/milestones/M11/MILESTONE-11-BLOCKERS.md`): PostgreSQL with pgvector in the default Docker
Compose deployment, never published; an external PostgreSQL server with a compatible pgvector as
an option; a future distributed deployment; SQLite for local device state, offline functions and
durable local event queues; large recordings, transcripts and artifacts in encrypted object storage
or suitable NAS storage; also OD-10 (RPO, RTO) and OD-12 (stage F isolation); [../security/THREAT-MODEL.md](../security/THREAT-MODEL.md)
(vault process, backups, network zones); [../branding/BRAND-MIGRATION-PLAN.md](../branding/BRAND-MIGRATION-PLAN.md):106-109
(names and paths that stay). The database design is in `design/database/`; this file does not
repeat it.

## 1. What this file decides, and what it leaves open

Decides (pending the owner): which logical services run inside the Hub process; a separate vault
process from M15; PostgreSQL as a second container on an internal network; object storage as an
encrypted folder first; backups as a separate job that can encrypt but not decrypt; the volume
names and paths; start order, health checks and the upgrade and rollback rules.

**Deployment forms (OD-3).** (1) Default: PostgreSQL with pgvector as a container of the same
Compose project, on the internal network (this file). (2) External: the Hub points at an existing
PostgreSQL server with a compatible pgvector; the `postgres` service is left out, the connection
uses TLS with full certificate verification (section 7), and the server's own backups must meet
the RPO and RTO of section 12. (3) Distributed (future, not designed in detail): Hub run modes as
separate containers or hosts against one database; nothing in this file may assume a single host
for the database, object storage or workers.

Leaves open: PostgreSQL and pgvector versions and image (`design/database/POSTGRESQL-SCHEMA.md`
names candidates; the final pick is M13 after checking the official support policy); the backup
tool and encryption format (DATA-PLANE.md section 9: chosen in M13); resource numbers (starting values below, measured in M13); whether a later install moves
workers to their own containers (only on a measured need).

## 2. Logical services and processes

Master prompt section 26 lists eight logical services and allows fewer processes. Redis and
Kubernetes are not used (stage D brief).

| Logical service | Process in the first form | Container | From | Why |
|---|---|---|---|---|
| `optermix-hub` | the Hub binary (today `/opt/optermix/optermix-hub`, `deployment/self-host/Dockerfile:61-63`) | `gateway` (service name kept: `backup.sh` and `restore.sh` address it, `deployment/self-host/backup.sh:50`) | today | — |
| `optermix-web` | static bundle served by the Hub (`gateway/src/main.rs:170-173`) | inside `gateway` | today | one origin keeps cookie, CSP and Origin rules simple |
| `optermix-activity-worker` | run mode inside the Hub process | inside `gateway` | M16 to M18 | TO-BE section 1; moves out only on a measured need |
| `optermix-orchestrator` | run mode inside the Hub process | inside `gateway` | M22 | same |
| `optermix-knowledge-worker` | run mode inside the Hub process; embeddings may call a local model server | inside `gateway` | M26 | CPU-heavy embedding is the first candidate to move out |
| `optermix-postgres` | PostgreSQL with pgvector | `postgres` | M13 | OD-3; omitted when an external PostgreSQL server is configured |
| `optermix-object-storage` | a folder on a volume, or suitable NAS storage (OD-3); objects encrypted by the Hub before writing | volume `objects` | M19 | first needed by recordings and transcripts (GAP-ANALYSIS section 2) |
| `optermix-backup` | the Hub image in a `backup` run mode, on a schedule | `backup` | M13 | holds only the backup **public** key: it can encrypt, never decrypt |
| (new) vault | the Hub image in a `vault` run mode; holds the KEK | `vault` | M15 | a different trust boundary (TO-BE section 1 allows a process for that): the Hub process never holds a private SSH key (THREAT-MODEL T2). [../architecture/SSH-VAULT.md](../architecture/SSH-VAULT.md) section 10 starts the vault inside the Hub process with the KEK as a Compose secret and moves it out "later": the owner decides; until then the `vault` row is empty and the KEK is mounted into `gateway` only |

Optional, off by default, each behind a Compose profile: Caddy for HTTPS on a LAN (`https`, as
today, `deployment/self-host/compose.yaml:74-89`); a local model server such as Ollama for
embeddings (`embeddings`, M26); an OpenTelemetry Collector (`telemetry`, M28). An S3-compatible
object store replaces the `objects` folder only when configured.

```mermaid
flowchart LR
  subgraph EDGE["Network edge, the only published port"]
    PX["Reverse proxy or tunnel"]
  end
  subgraph FRONT["Network front"]
    GW["gateway: optermix-hub, web bundle, workers as run modes"]
    CADDY["https profile: Caddy"]
  end
  subgraph INT["Network internal, no outbound, no published port"]
    PG[("postgres")]
    BKP["backup job"]
    OLL["embeddings profile: local model"]
  end
  VLT["vault: reached by a unix socket only"]
  PX --> GW
  CADDY --> GW
  GW --> PG
  GW -->|"unix socket"| VLT
  GW --> OLL
  BKP --> PG
```

## 3. Compose layout (self-host and CasaOS share it)

Illustrative excerpt, not a file to apply. Names in `<>` are placeholders.

```yaml
name: ${REA_PROJECT:?}                 # kept: herdr-rea for existing installs
services:
  gateway:                             # service name kept
    image: ${REA_IMAGE:-optermix-hub}:${REA_VERSION}-uid${REA_UID:-10001}
    ports: ["127.0.0.1:${REA_PORT:-8787}:8787"]          # unchanged
    networks: [front, internal]
    volumes: [data:/data, home:/home/rea, workspace:/workspace, objects:/objects, vault-sock:/run/vault]
    secrets: [pg_hub_password, objects_key]
    depends_on: {postgres: {condition: service_healthy}, vault: {condition: service_healthy}}
  vault:                               # M15
    image: <same image>
    command: ["vault"]
    network_mode: none                 # no network at all; socket only
    volumes: [vault:/vault, vault-sock:/run/vault]
  postgres:                            # M13; version chosen in M13
    image: <PostgreSQL with pgvector, pinned by digest>
    networks: [internal]               # no ports: key
    volumes: [pgdata:/var/lib/postgresql/data]
    secrets: [pg_admin_password, pg_hub_password]
  backup:                              # M13
    image: <same image>
    command: ["backup", "--schedule"]
    networks: [internal]
    volumes: [backups:/backups, objects:/objects:ro, data:/data:ro]
    secrets: [pg_backup_password, backup_public_key]
networks:
  front: {}
  internal: {internal: true}
volumes: {data: {}, home: {}, workspace: {}, caddy: {}, pgdata: {}, objects: {}, vault: {}, backups: {}, vault-sock: {driver_opts: {type: tmpfs, device: tmpfs}}}
```

Every service keeps today's hardening: non-root, `read_only: true`, `cap_drop: [ALL]`,
`no-new-privileges`, `pids_limit`, memory and CPU limits, no Docker socket, no host home
(`deployment/self-host/compose.yaml:63-72`; `docs/ECOSYSTEM-SECURITY.md:167-169`). PostgreSQL
needs a writable data directory and a writable run directory: its exact `read_only` and tmpfs
settings are tested in M13. Images are pinned by digest (THREAT-MODEL T11; today by tag,
SGA:368).

## 4. Volumes and paths

Rule (master prompt section 26): today's paths and names stay through every migration.

| Volume | Self-host name (project `herdr-rea`) | CasaOS bind source | Holds | Status |
|---|---|---|---|---|
| `data` | `herdr-rea_data` (`compose.yaml:60,91-95`) | `/DATA/AppData/herdr-rea/data` (`deployment/casaos/docker-compose.yml:63-65`) | `gateway.db`, `hub.key`, `backups/` migration copies; after the cutover the SQLite file stays as a read-only rollback copy | kept |
| `home` | `herdr-rea_home` (`compose.yaml:61`) | `/DATA/AppData/herdr-rea/home` (`:66-68`) | terminals' home, core state, the Hub's SSH config and known_hosts | kept; hand-placed SSH keys move into the vault in M15 by an owner-approved import, never silently |
| `workspace` | `herdr-rea_workspace` (`compose.yaml:62`) | `/DATA/AppData/herdr-rea/workspace` (`:69-71`) | the only folder Files and Git touch on the Hub | kept |
| `caddy` | `herdr-rea_caddy` (`compose.yaml:84`) | — | Caddy's own CA and certificates | kept |
| `pgdata` | `herdr-rea_pgdata` | `/DATA/AppData/herdr-rea/postgres` | PostgreSQL cluster | new, M13; on a local disk, never an SMB or NFS share |
| `objects` | `herdr-rea_objects` | `/DATA/AppData/herdr-rea/objects` | encrypted recordings, artifacts, exports | new, M19 |
| `vault` | `herdr-rea_vault` | `/DATA/AppData/herdr-rea/vault` | the KEK, 0600, vault uid only | new, M15; in a backup only wrapped to the offline recovery key |
| `backups` | `herdr-rea_backups`, or `REA_BACKUP_DIR` as today (`backup.sh:14-16`) | `/DATA/AppData/herdr-rea/backups` | encrypted backup sets | new, M13; copy off the host |

A fresh install may use another project name; `install.sh` must refuse to change the name of an
existing install, because Docker names volumes after the project
([../branding/BRAND-MIGRATION-PLAN.md](../branding/BRAND-MIGRATION-PLAN.md):108). The CasaOS app id,
container name `herdr-rea-gateway` and the data folder stay (same file, lines 106-107).

## 5. Network boundaries

| Listener | Where | Reachable from |
|---|---|---|
| Hub HTTP 8787 | `gateway` | published on `127.0.0.1` (self-host default, `compose.yaml:33`) or on the host address the CasaOS file names; reached only through the proxy or tunnel |
| Caddy 443 | `https` profile | the LAN address in `REA_LAN_IP` (`compose.yaml:81`) |
| PostgreSQL 5432 | `postgres` | `internal` network only; **no `ports:`**; `internal: true` blocks outbound traffic too |
| Vault | `vault` | a unix socket on a tmpfs volume shared with `gateway`; `network_mode: none` |
| Backup | `backup` | no listener |
| Local model server | `embeddings` profile | `internal` only |
| Workers, orchestrator | inside `gateway` | no listener of their own |

No management port is published: no database console, no metrics endpoint on a public address.
The Hub's outbound needs (SSH to Mode A targets, the "check for updates" fetch) go from `gateway`
through `front`. A connector or agent always dials the Hub's public URL; nothing dials a machine
except Mode A SSH.

## 6. Deployment targets

| Target | Edge | Notes |
|---|---|---|
| Docker Compose, self-host | `127.0.0.1` publish; HTTPS by one of the options below | `./install.sh` remains the only path that builds an image; a plain `docker compose up` only starts an existing one (`compose.yaml:3-24`) |
| CasaOS / 6DAiNAS-OS | the existing tile, applied with `6dainas-cli app-management apply herdr-rea -f ...` (`deployment/casaos/docker-compose.yml:2`) | the file keeps app id, container name, bind sources, port and pinned network (`:18-34`); the new services join the same project; every apply needs the person's approval (`:6-7`) |
| Ubuntu VPS | Caddy with a public certificate, or a tunnel; host firewall allows 443 only (and SSH for the admin) | the Hub stays on loopback; `REA_GW_COOKIE_SECURE=1`; Cloudflare Access or another identity layer in front is recommended (`docs/SELF-HOST-DEPLOYMENT.md:93-97`) |
| Private homelab | `https` profile with Caddy's internal CA on a LAN address (`deployment/self-host/Caddyfile`) | Caddy strips client-set address headers (`Caddyfile:20-23`) |
| HTTPS reverse proxy (any) | the proxy terminates TLS; `REA_GW_TRUSTED_PROXIES` names only it | AR-7 applies on a shared host |
| Cloudflare Tunnel | cloudflared to the published loopback port | only behind Cloudflare Access **and** the Hub's login (`docs/SELF-HOST-DEPLOYMENT.md:95-97`); connectors and agents need a service token (`:116-119`); whether Access is set up on the live tile is NOT CONFIRMED |
| Private network (Tailscale, WireGuard) | `tailscale serve` to loopback (`docs/SELF-HOST-DEPLOYMENT.md:87-91`) | the strongest option against AR-1: machines and devices reach the Hub without a public terminator |

## 7. TLS

- Edge: TLS ends at the proxy, tunnel or tailnet; the Hub speaks HTTP on loopback, as today. HSTS
  is sent when every allowed origin is `https` (`gateway/src/main.rs:159,185-186`).
- Machine links: rustls, never skip-verify (SGA:46); the Hub key is pinned on top (TM-02).
- Inside one host: `gateway` to `postgres` on the internal Docker network may be plaintext in the
  first form; TLS with full verification is required when PostgreSQL runs on another host.
- Vault: no network, so no TLS; the socket's file permissions are the boundary.

## 8. Secrets

| Secret | Lives | Delivered as | Backup |
|---|---|---|---|
| `hub.key` | `data` volume, 0600 (today) | file | in the backup set, encrypted (today: in clear, SGA:303-307) |
| Vault KEK | `vault` volume only | file, vault uid, 0600 | only wrapped to an offline recovery key the owner keeps (SSH-VAULT.md section 4 "recovery kit"; DATA-PLANE.md section 9) |
| PostgreSQL role passwords (admin, hub, backup) | Compose `secrets:` files, 0600 on the host | `/run/secrets/*` | regenerated on restore |
| Object-storage key-encryption key | `gateway` secret file | file | wrapped to the offline recovery key |
| Audit signing key (DATA-PLANE.md section 6) | `gateway` secret file | file | wrapped to the offline recovery key |
| Backup public key | `backup` secret | file | — |
| Backup private key, offline recovery key | **off the host** with the owner | — | — |
| Setup token | `data` until the owner exists; logging off by default (`compose.yaml:40`) | file | — |

Secrets go in files, not in environment variables, where Compose allows it (an environment
variable shows in `docker inspect`). Today's `REA_*` variables carry no secret and stay
([../branding/BRAND-MIGRATION-PLAN.md](../branding/BRAND-MIGRATION-PLAN.md) G4 covers
`OPTERMIX_*` aliases).

## 9. Health checks and start order

Today: the image's `HEALTHCHECK` runs `optermix-hub healthcheck`, which asks `/api/v1/health`
(`deployment/self-host/Dockerfile:61`; `gateway/src/main.rs:322-329`); `/api/v1/ready` also checks
the Hub's own core (`gateway/src/api.rs:193-197`).

| Service | Health check (proposed) | Starts after |
|---|---|---|
| `postgres` | `pg_isready` against the local socket | — |
| `vault` | `optermix-hub vault healthcheck` over its socket; fails while the KEK is missing | — |
| `gateway` | as today, plus `/api/v1/ready` gains the database (reachable, schema at the version this binary expects) and the vault | `postgres` healthy, `vault` healthy (`depends_on: condition: service_healthy`) |
| `backup` | the age of the last good backup, reported to the Hub; the container itself has no listener | `postgres` healthy |
| `https` | Caddy's own | `gateway` |

The Hub never migrates a schema at start by itself without the rule of section 12; a Hub that
finds a newer schema refuses to start, as today (`docs/SELF-HOST-DEPLOYMENT.md:155-158`).

## 10. Graceful shutdown

Today: SIGTERM stops new requests; sync and terminal sockets get `lost hub_restart` and close
1001; terminal sockets get up to 3 s so leases are released (`gateway/src/main.rs:291-318`);
`stop_grace_period: 20s` (`compose.yaml:72`). Terminals keep running in their cores.

Target, in this order inside the Hub: stop accepting new tasks and new ingestion; tell sockets
`hub_restart`; let in-flight HTTP finish; stop renewing execution leases, so the orchestrator's
leases expire and nothing is re-run automatically after restart (reconcile before retry,
SD-9); flush acknowledged ingestion; close the database pool. Machines keep events in their
outbox while the Hub is away. Compose stops services in reverse dependency order, so `postgres`
stops last; give it a longer `stop_grace_period` (starting value 60 s) so it shuts down cleanly.

## 11. Resource limits (starting values, to be measured in M13)

| Service | CPU | Memory | Other |
|---|---|---|---|
| `gateway` | 2.0 (today) | 2 GB (today, `compose.yaml:69-71`) | `pids_limit: 512` (today); raise only on measurement once workers run inside |
| `postgres` | 1.0 | 1 GB | shared memory size set explicitly |
| `vault` | 0.25 | 128 MB | `pids_limit: 32` |
| `backup` | 0.5 | 256 MB | runs at night by default |
| `embeddings` (optional) | per model | per model | off by default |

The owner's homelab rule (one heavy job at a time) applies to backups and indexing schedules.

## 12. Backup, restore, upgrade, rollback

**Backup (M13).** The method is [../architecture/DATA-PLANE.md](../architecture/DATA-PLANE.md)
section 9: continuous WAL archiving plus scheduled base backups (point-in-time recovery), tool
chosen in M13; targets (OD-10, engineering targets until measured): RPO 15 minutes, RTO 60
minutes, validated by restore drills and finally in M28 (OD-8).
This file adds how it runs: the `backup` container writes, to the `backups` volume, the base
backups and WAL encrypted to the backup **public** key, the `data` volume the same way, `objects`
copied as stored (already ciphertext), the Hub keys each wrapped to the offline recovery key, and,
per set as today (`deployment/self-host/backup.sh:1-10`), `INFO`, `SHA256SUMS` and a manifest that
records the latest signed audit checkpoint (DATA-PLANE.md section 6). `home` and `workspace` stay
opt-in, as `--workspace` is today. Copy backup sets off the host; the CasaOS tip already says so
(`deployment/casaos/docker-compose.yml:154`).

**Restore.** `restore.sh` keeps its rules (`docs/SELF-HOST-DEPLOYMENT.md:131-139`): check sums;
never delete the current state, keep it as `*.replaced-<UTC>`; then, with the owner's backup
private key, decrypt, restore into a stopped stack, start, and check `hub_id`, key fingerprint,
sign-in and a paired device. Two Hubs never run on the same data
([../branding/BRAND-MIGRATION-PLAN.md](../branding/BRAND-MIGRATION-PLAN.md):106). A restore drill
on a copy is part of each milestone that adds a store.

**Upgrade.** `./install.sh` as today: check the version, back up first when the running image
differs, build the new tag, keep the previous one (`compose.yaml:25-27`;
`docs/SELF-HOST-DEPLOYMENT.md:153-158`). PostgreSQL schema changes are forward-only and staged
(expand, migrate, contract), each with a verified backup first. The SQLite to PostgreSQL cutover
follows the plan in `design/database/` (master prompt section 15): write freeze, verified copy,
migration, checks, and the owner's approval before the live tile is touched.

**Rollback.** Image only: start the previous tag (`compose.yaml:25-29`). After a schema change:
restore the pre-upgrade backup with the previous image. After PostgreSQL has taken writes,
going back to SQLite loses those writes; the cutover is therefore the last step of a drilled
runbook, and the SQLite file stays read-only beside it for a stated period. A PostgreSQL major
version upgrade is a dump and restore into a new `pgdata`, keeping the old one until checks pass.

## 13. Acceptance criteria (M13 for the base, later milestones per row of section 2)

1. From outside the host, only the Hub's published port answers; a scan of the host shows no
   PostgreSQL, vault or worker port (recorded).
2. `docker compose config` of both files shows no `ports:` on `postgres`, `vault`, `backup`.
3. Existing volumes and bind sources are unchanged; an upgrade drill on a copied fixture keeps
   `hub_id`, `hub.key` bytes, the owner's sign-in and a paired connector (the G7 method).
4. A backup set is unreadable without the off-host key; the KEK in it opens only with the offline recovery key; a restore drill
   passes end to end.
5. Stopping the stack leaves no half-written database and no re-run task after start.
6. Health checks turn unhealthy when PostgreSQL or the vault is stopped, and the Hub reports it.

## 14. Security considerations

The second and third containers add attack surface on the host: the internal network has no
outbound route, the vault has no network, and every container keeps today's hardening. Backups
become more valuable (vault ciphertext, activity); asymmetric encryption keeps the backup job
from reading what it writes. AR-7 (a local process choosing its reported address) keeps its own gate (not accepted by the 2026-12-11 architecture approval; THREAT-MODEL.md section 13) and is reviewed with test evidence and re-accepted
in M13 or replaced by a unix-socket proxy hop. Nothing in this file names a real host, address or
domain; the CasaOS file's own values are not repeated here.

Testing rule (OD-12): an unsigned upstream binary (herdr-core 0.1.23) is never run on the
production host; it runs only in a disposable VM or an isolated staging system with networking
off, otherwise its tests are BLOCKED. The PostgreSQL with pgvector image is tested from a pinned
digest with no external network, no published port, no production volume or mount, no Docker
socket and no privileges, on generated fixtures with resource limits; afterwards only the named
test resources are removed, never by a broad prune.

NOT CONFIRMED: whether Cloudflare Access is set up on the live tile; whether the tunnel reaches the
Hub by host port or by container name (BRAND-MIGRATION-PLAN:106); disk encryption of the host
disk under `/DATA/AppData`; which PostgreSQL image can run with a read-only root file system.
