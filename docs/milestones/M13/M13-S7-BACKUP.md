# M13-S7 (#112): scheduled encrypted backups with separate keys

A second service, `backup`, and an own PostgreSQL image. Both are off by default: **the Hub does not use PostgreSQL yet**
(M13-S4). For the owner: [POSTGRES-BACKUP.md](../../POSTGRES-BACKUP.md).

## Choices

| Question | Choice | Why |
|---|---|---|
| Backup tool | PostgreSQL's own `pg_basebackup` and WAL archiving | enough for one server; supported as long as PostgreSQL is |
| Encryption | `age` 1.4.0, built from source | a private key is one short line that fits a password manager; its default keys also resist a later quantum computer |
| Two keys | database and WAL to the backup key, `hub.key` to the recovery key | one lost key does not give away both |
| Sign-in of the job | the local socket, as the account `optermix_backup` | no password exists that could leak |
| Network of the job | none | it only needs the socket and three volumes |
| Loss at most | about 1 minute of changes (`archive_timeout` 60 s), then 20 s to collect | target of OD-10: 15 minutes |
| Kept | 14 days, never fewer than two sets | proposal of ROLLBACK-PLAN section 5 |

**The image is now ours** (`deployment/self-host/postgres/Dockerfile`): the pinned pgvector image, Debian's security updates,
`age`, without `gosu`. Debian's own `age` was tried first: the image scan found about 100 known defects in the Go release
it was built with. CI scans this image under the Hub image's policy: 0 blocking on 2026-12-23.

## Acceptance of #112

`scripts/m13/backup-drill.sh` starts the Hub, PostgreSQL and the job, fills the database, copies the backups away, destroys
the database, its WAL and the backup volume, and restores from the copy with keys that were never on the "Hub". Local run
2026-12-23: **30 pass, 0 fail**; CI runs it in `self-host-image`.

| Criterion | Result |
|---|---|
| A backup set cannot be read without the key | met: another key, the wrong one of the two keys and a damaged set are refused; no known text and no `hub.key` bytes in the copy |
| Restore drill with the off-host key: row counts, audit chain, identity key unchanged | met: every table has the exact count, up to a chosen moment and up to the end; chains verify; `hub.key` identical |
| Same drill: `hub_id`, owner sign-in | **open**: the Hub still keeps both in SQLite. Repeated when it uses PostgreSQL (S4, S5) |
| DEPLOYMENT-ARCHITECTURE 13.4, "the KEK opens only with the offline recovery key" | no KEK exists before the vault (M15); `hub.key` is handled that way now |
| Threat review, TM-26 secret scan | below |

The first CI run failed: a copy of the backup folder belongs to the Hub's user id, and `restore-postgres.sh` could not enter it
as another user. Fixed, repeated with both ids. The refusal tests now also check the reason, because in that run they had passed
for the wrong one.

The drill uses generated data on one host and restores in 3 seconds. It says nothing about the 60-minute target with a large database.

## Threat review (what this slice adds)

| Threat | Answer |
|---|---|
| A stolen backup copy | encrypted; names, times and sizes can be read |
| The Hub's host is compromised | it can read the live data, but the private keys are not there: older backups stay closed. **It can delete the backups on that host: copy them away** |
| A compromised database destroys the backups | it reaches only the outbox `wal`, not the volume `backups`; tested by the Compose test |
| The backup role is misused | its account exists only on the socket; it cannot query tables or become the superuser, tested. It can copy the whole cluster: that is its job |
| A backup that never worked | health check, a record per set, and a restore that verifies checksums, manifest and audit chains |
| WAL fills the disk when archiving fails | PostgreSQL keeps it until it succeeds; the health check of `backup` reports it, the owner must act |
| TM-26 secret scan | no private key in any container setting; tested |

## Left for later

Weekly logical dumps (needed for a move to another major version), showing the state in the Hub (S4), warnings (M18), and
the CasaOS file. `backup.sh` for today's SQLite Hub is unchanged: **its `hub.key` copy is still not encrypted.**

## Rollback

Leave the profiles off, or revert the change. Restored volumes and backups stay until their owner removes them.
