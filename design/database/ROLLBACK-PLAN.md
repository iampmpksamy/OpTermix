# OpTermix migration rollback, recovery and backups

**Status: PROPOSAL, NOT BUILT.** Milestone 11, stage D, written 2026-12-10 against release
v0.12.0. Nothing here has been run. Companion of [MIGRATION-PLAN.md](MIGRATION-PLAN.md) (stages,
cutover time `T0`, fencing) and [POSTGRESQL-SCHEMA.md](POSTGRESQL-SCHEMA.md) (roles, tables).
Requirements: master prompt sections 14 (backup and point-in-time recovery) and 15 (rollback,
reconciliation); section 27 (encrypted backups) as summarized in
[../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):124 (F2).

## 1. What this file decides, and what it leaves open

| # | Decision |
|---|---|
| R1 | Three rollback cases, split by `T0` (the moment clients are let in): before cutover, during cutover (before `T0`), after `T0` |
| R2 | **Restoring the old SQLite file after `T0` loses every write made on PostgreSQL after `T0`.** A rollback after `T0` is a reconciliation, not a restore |
| R3 | Revocations and password changes made after `T0` **must** be replayed before the old Hub starts; if they cannot be, the rollback is blocked |
| R4 | PostgreSQL point-in-time recovery: continuous WAL archiving plus base backups, encrypted, on a volume other than the data directory |
| R5 | Backups are encrypted to a **public** key; the private key is never on the Hub host and never stored with the backups; the vault key-encryption key is never in the same backup set as the vault ciphertext |
| R6 | The drill extends `scripts/m10-upgrade-drill.sh` with a PostgreSQL series (section 6) |

Targets set by the owner (OD-10, engineering targets until measured): **RPO 15 minutes, RTO 60
minutes**. Left open: the encryption tool (section 5), the backup tool beyond the built-in ones,
and backup retention numbers. They are chosen in M13 after checking official documentation and
support policies; the choices must meet the RPO and RTO above, proven by a restore drill (M28
validates disaster recovery, OD-8).

## 2. Today's rule, and why it does not carry over

Today a rollback is "stop the Hub, put the pre-migration copy and `hub.key` back, start the image
that wrote it"; an older Hub refuses a newer `user_version`, so it can never run on a migrated
file (`gateway/src/db.rs:12-14`, `:291-294`; [../../docs/MIGRATION-GUIDE.md](../../docs/MIGRATION-GUIDE.md):145-158).
That is complete only because every write after the migration is either kept in the same file
or knowingly lost ("What a rollback loses", MIGRATION-GUIDE.md:571). With PostgreSQL the writes
after `T0` are in **another database**, and the old file knows nothing of them
([../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):88, B7).

## 3. Rollback before and during cutover (no client write on PostgreSQL)

Applies while MIGRATION-PLAN.md stages 1 to 9 run and during step 5 of its cutover, because the
new Hub's smoke tests run on an isolated loopback port (as the drill does,
`scripts/m10-upgrade-drill.sh:26-30`) and the published port opens only at `T0`.

1. Stop the new Hub. Keep the PostgreSQL volume stopped, not deleted (it is evidence).
2. Put the verified schema-3 copy back in place of the fenced file with `restore.sh`, which keeps
   the current file as `gateway.db.replaced-<UTC>` and never deletes it
   (`deployment/self-host/restore.sh:11-15`). `hub.key` is unchanged throughout.
3. Start the previous release's image. Check: same `hub_id` and Hub key fingerprint, the owner
   signs in, an existing session is valid, a desktop and a phone reconnect (the checks of
   `scripts/m10-upgrade-drill.sh:214-221`).
4. Loss: none. Writes stopped when the Hub stopped.

## 4. Rollback after `T0` (PostgreSQL has taken writes)

**Final validation (2026-12-10):** the security part of this section is replaced by
[ROLLBACK-SECURITY.md](ROLLBACK-SECURITY.md): a security journal written by triggers in the same
transaction as each change, a fail-closed replay, and an independent oracle that refuses any
file in which a credential PostgreSQL refuses would be accepted. Where the two files differ,
ROLLBACK-SECURITY.md applies. Its prototype regression test passed on fixtures (final validation
RESULTS.md section 7); the M13 gate is its section 8.

**Plainly: restoring the old SQLite file alone loses every change made after `T0`**: new
pairings, revocations, password changes, renames, preferences, activity, and everything that has
no table in schema 3. Worse, it would make a device revoked after `T0` valid again. The procedure:

### 4.1 Freeze and keep

1. Stop the new Hub (write freeze, as in MIGRATION-PLAN.md section 7).
2. Take an encrypted logical dump and a base backup of the PostgreSQL database as it is now
   (section 5). This is the only complete record of the time after `T0`; it is kept until a
   later roll-forward has re-attached it, never deleted as part of the rollback.

### 4.2 Export the changes since `T0`

`optermix-hub export-since <T0>` (proposed, M13) writes encrypted JSON lines from:
`synchronization.sync_events` after `T0` (every change to a synced entity, with entity, id, `rev`
and operation, POSTGRESQL-SCHEMA.md section 6.3); `activity.security_audit_events` after `T0`;
and rows with `created_at` or `revoked_at` after `T0` in tables the sync log does not cover
(sessions, nonces, pairing rows).

### 4.3 What can be replayed into schema 3, and what cannot

| Change after `T0` | Replay into the schema-3 copy | Notes |
|---|---|---|
| Device revoked (desktop or phone) | **must**: `devices.revoked`, `revoked_reason` or the same on `mobile_devices` | blocking rule R3 |
| Owner password changed | **must**: `owner.hash` (the Argon2id string as stored) | blocking rule R3 |
| Browser session revoked | **must** when the session exists in the copy (`revoked = 1`) | |
| Sessions created after `T0` | no: everyone signs in again | stated to the owner before the rollback |
| New desktop or phone paired | yes **for devices of the migrated owner only**: `devices` / `mobile_devices` row with its public key, id and fingerprint; the `pairing_requests` row | the device keeps its key; nothing is regenerated. **Corrected by the final validation (2026-12-10):** a device of any other person is **not** imported, because schema 3 gives every device the owner's authority ([ROLLBACK-SECURITY.md](ROLLBACK-SECURITY.md) rule RS7) |
| Device renamed, key rotated | yes: `name`, `pubkey`, `prev_pubkey`, `prev_valid_until`, `rev` | |
| Machine added, renamed, edited, forgotten | yes for schema-3 roles and routes (`db.rs:87-88`); the `rev` of PostgreSQL is kept | a machine with route `agent` has no schema-3 form: not replayed, listed |
| Hub name, connector and phone switches | yes: `hub` row | |
| Shared preferences | yes: `prefs` value and `rev` | |
| Security audit events | yes, lossy: one `audit` row each (`ts`, `event` = type, compact detail text, actor `owner`, `device:dv_…` or `system`) | the PostgreSQL rows stay the authoritative record in the kept dump |
| Organizations beyond the first, clients, workspaces, projects, other users, memberships, invitations, service identities | **no**: no table in schema 3 | kept in the dump; unavailable while on SQLite |
| Machine grants, vault credential references, enrollment requests | **no** | the owner has full access in schema 3 anyway; other people lose access, which is the safe direction |
| Activity events, commands, recordings metadata, tasks, approvals, AI messages, knowledge entries and embeddings | **no** | kept in the dump; recording objects stay in object storage |
| Phone request nonces | no | instead the old Hub starts at least `AUTH_SKEW_MS` (120 s, `protocol/rea-protocol/src/limits.rs:121`) after the new Hub stopped, so no captured signed request can still pass the time check |

### 4.4 Apply and verify

1. The replay tool writes into a **copy** of the verified schema-3 backup, never the fenced live
   file, in one SQLite transaction, and adds one `audit` row `rollback_reconciled` with the counts
   replayed and not replayed. `PRAGMA integrity_check` and `foreign_key_check` must pass.
2. If any blocking item (R3) failed, stop. The fallback the owner may choose instead: revoke every
   device and session in the copy and pair again; never start with a revoked device valid.
3. `restore.sh` puts the reconciled copy in place; `hub.key` unchanged.
4. Start the previous release's image. Verify: Hub identity; the owner signs in with the **latest**
   password; each device revoked after `T0` is refused; each device paired after `T0` connects;
   the machine list matches the export; the report of non-replayed items is shown to the owner.

### 4.5 Roll forward again

Fix the cause, then run the migration again from the reconciled schema-3 file into a **fresh**
database, and re-attach what only PostgreSQL had (organizations, grants, activity, tasks,
knowledge) from the kept dump with a merge tool (proposed `optermix-hub reattach`, M13). Ids are
stable across both directions (wire ids map losslessly; new rows have UUID v7), so the merge
matches by id; a conflict (same id changed on both sides) is listed for the owner, never resolved
silently. This tool is design only; its drill is part of section 6.

## 5. PostgreSQL backups and point-in-time recovery

**Mechanism** (PostgreSQL 18 docs, "Continuous Archiving and Point-in-Time Recovery", fetched
2026-12-10): `wal_level` replica or higher, `archive_mode = on`, and an `archive_command` or
`archive_library`; base backups taken with `pg_basebackup` by the `optermix_backup` role; restore
replays WAL up to a target time, so any moment since a base backup can be recovered.

| Item | Proposal (numbers decided in M13) |
|---|---|
| Base backup | nightly, plus one immediately after cutover |
| WAL archive | continuous; `archive_timeout` bounds the recovery point (proposed 60 s, well inside the 15-minute RPO of OD-10) |
| Logical dump | weekly `pg_dump`, for moves across major versions |
| Where | a backup volume on a different disk from the data directory; a NAS share is allowed for **encrypted backup files**, never for the live data directory (master prompt section 14) |
| Retention | 14 days of WAL and base backups, 8 weekly dumps (proposal) |
| Restore | within the 60-minute RTO of OD-10: new data directory from a base backup, `recovery_target_time` just before the bad event, recovery pauses, the owner verifies, then promotes; the Hub is pointed at it |
| Monitoring | `pg_stat_archiver` failures and last archived age on the health endpoint (POSTGRESQL-SCHEMA.md section 10) |
| Records | every backup and every restore test in `platform.backup_records` |

Dedicated backup tools (for example pgBackRest or WAL-G) are not chosen here: to be chosen in M13
after checking their official support policy; the built-in tools above are enough to start.

PITR restores the database only. `hub.key`, the vault key-encryption key and object-storage keys
are files outside PostgreSQL and are backed up as described next; a restored database is checked
against `hub.key` at start (`gateway/src/db.rs:311-317` today; the same check on
`platform.hub_instance`).

**Built 2026-12-23 (M13-S7):** the built-in tools with `age`; `docs/milestones/M13/M13-S7-BACKUP.md` lists the choices and
what is left out (weekly logical dumps, the health endpoint of the Hub).

### 5.1 Encryption and where the keys live

Every backup file (base backup, WAL segment, dump, archived partition, `hub.key` copy) is
encrypted **before** it leaves the Hub's data volume, to a **public** key. Today nothing is
encrypted and `hub.key` sits next to the database copy in plain files (`deployment/self-host/backup.sh:3-9`;
[../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):124). The encryption tool is chosen in
M13 (no encryption tool exists in `deployment/` today, same file:124); the reason for adding one
is the requirement itself.

| Secret | Lives | Never |
|---|---|---|
| Backup **public** key | Hub host configuration (not secret) | — |
| Backup **private** key | offline with the owner (password manager or printed), plus a second escrow copy the owner chooses | on the Hub host, in any backup set, in the database, in the repository |
| `hub.key` | Hub data volume, 0600 (`gateway/src/hubkey.rs:1-6`); an encrypted copy in each backup set | in a backup set unencrypted (as today) |
| Vault key-encryption key | Hub host, outside PostgreSQL (TO-BE section 6); an offline escrow copy | in the same backup set as the vault ciphertext, which would make one stolen set equal every SSH key |
| Object-storage data keys | wrapped by an object-storage key on the host; escrow | in plain beside the objects |
| Database role passwords | Compose secrets on the host | in the repository or a log; restored databases keep SCRAM verifiers only |

A restore therefore needs the backup set **and** the owner's private key; using the vault after a
restore also needs the vault escrow. A stolen backup set alone is ciphertext.

## 6. The drill: extending `scripts/m10-upgrade-drill.sh`

Today the drill knows `0.9>0.10` (schema 2 to 3) and later releases at schema 3
(`scripts/m10-upgrade-drill.sh:46-59`), and fails on a release that changes the schema until it
has its own line (`:49-50`). M13 adds a **PostgreSQL series** in the same style (design here, the
script is not changed in this milestone):

**Isolation, unchanged rules:** containers named for the drill only, loopback ports 18890-18899
(`:45`), data under `.tools/`, through `scripts/heavy.sh`; the live container is only inspected
(`:130`, `:232`). New: a PostgreSQL container on a drill-only `docker network create --internal`
network, **no published port**, removed at the end.

| Step | Checks (each a PASS/FAIL record, as `:94-102`) |
|---|---|
| 1 Fixture | old (last SQLite) image: owner, session, one paired desktop key and one phone key made by the test clients of the M08/M10 suites (which client: NOT CONFIRMED, chosen in M13), one machine |
| 2 Migrate | MIGRATION-PLAN.md stages 1 to 9 on a copy; `hub_id`, fingerprint, `hub.key` bytes, device ids and keys unchanged; old session valid |
| 3 Fence | the old image refuses the fenced file and leaves it byte-identical |
| 4 Rollback before `T0` | section 3 on the copy; old image serves the same identity and session |
| 5 Writes after `T0` | change the password, pair desktop B, revoke desktop A, rename the machine, set a preference, create a client and one activity event |
| 6 Rollback after `T0` | section 4: export, replay, start old image; the new password works and the old one fails; A refused; B connects; preference and name match; the client and the event appear in the "not replayed" report |
| 7 Roll forward | migrate the reconciled file into a fresh database and re-attach; the client and the event are back |
| 8 PITR | base backup; write X; note time t; write Y; restore to t: X present, Y absent |
| 9 Encryption | restore with the private key from a separate folder succeeds; without it fails; no file of the set contains the vault key-encryption key or `hub.key` in plain (byte search) |
| 10 Untouched | fixture files and the live container as before (`:229-232`) |

Evidence: `drill.json` labelled "newly executed" (`:235-242`), under a new evidence folder.

## 7. Acceptance criteria (M13)

1. The drill of section 6 passes all ten steps, recorded as evidence before the first PostgreSQL
   release; any FAIL blocks the release.
2. A rollback after `T0` never starts the old Hub while a device revoked after `T0` is still valid
   in the reconciled file (negative test: the replay of that revocation is made to fail).
   Extended by the final validation into the gate RG-1 to RG-8 of
   [ROLLBACK-SECURITY.md](ROLLBACK-SECURITY.md) section 8 (also MIGRATION-PLAN.md section 9 item 6).
3. A PITR restore to a chosen second reproduces the expected rows (step 8) on two consecutive runs.
4. A backup set copied to another host cannot be read without the owner's private key.

## 8. Security considerations

- The kept post-`T0` dump, the export and the reconciled copy hold every tenant's data and hashes:
  encrypted, 0600 in a 0700 folder, deleted after a successful roll-forward.
- `optermix_backup` has `REPLICATION` and therefore every byte of the database; its password is
  only with the backup job.
- Deleted rows remain in WAL and base backups until they expire: deletion propagation
  (VECTOR-SEARCH.md section 7) is complete only after the retention window; the admin screen says so.
- Rolling back reduces access for everyone but the owner (grants do not exist in schema 3), which
  is the safe direction; it never increases access.

## Later migrations (owner, 2026-12-11)

The security-preserving rollback rules RS1-RS5 and gates RG-1 to RG-8 apply to this migration and to
every later database or schema migration, not only M13: [ROLLBACK-SECURITY.md](ROLLBACK-SECURITY.md) section 9.
