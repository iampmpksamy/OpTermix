# M13-S4 (#109): from SQLite to PostgreSQL

The largest slice of M13, done in three parts. Each part leaves `main` releasable: the Hub keeps SQLite until the last one.

| Part | What | State |
|---|---|---|
| S4a | The import: `optermix-hub to-postgres` | **built, 2026-12-23** |
| S4b | The Hub's own reads and writes on PostgreSQL, chosen by a setting; the start-up check; second-factor step-up for emergency access; the same test suites against both databases | **started, 2026-12-23**: all 8 areas read and write both databases, and `OPTERMIX_HUB_DATABASE_URL_FILE` chooses one. Open: step-up for emergency access |
| S4c | The cutover: write freeze, fenced SQLite file, compatibility and rollback gates RG-1 to RG-8 with S5 | **started, 2026-12-23**: the old file is closed by a command, the move is tested end to end; the rollback after PostgreSQL took writes is S5 |

**The live Hub is migrated only after all three, the rollback drill of S5, and the owner's word.**

## S4b: the Hub's storage

The Hub has about 210 SQL statements in 14 files, called from about 200 places that hold the one database lock. They move
into `gateway/src/store/` area by area, each with its PostgreSQL version and one test that runs the same steps on both.
**SQLite stays the database of every install** until S4c; no release or compose file sets PostgreSQL.

| Area | State |
|---|---|
| Preferences | **done**: the pilot |
| Operation receipts (`op_log`) | **done** |
| Hub settings, sign-in, browser sessions, password, reading the audit | **done** |
| Devices (desktops and servers) | **done** |
| Phones, their step-up and request nonces | **done** |
| Pairing windows, requests and approvals | **done** |
| Machines, cores, layout cache | **done** |
| Sightings and SSH import | **done** |

**Choices made with the pilot**

- **One PostgreSQL session behind the same lock, not a pool.** The Hub publishes each change on its bus while it still holds
  the connection, so clients see changes in commit order. A pool would break that in many places at once. It can come later,
  area by area, when several people use one Hub.
- That session lives on its own thread, so ordinary and async code call it the same way. A call waits for it, as for SQLite now.
- Each operation is one transaction that first names the person and the organization; row-level security does the rest.
- After a lost connection the call fails and the next one signs in again, with the start-up check repeated. An error never
  claims that nothing was written.
- **The machine registry's rules are written once.** They have many cases (a core that changed, a merge, a forgotten machine that
  comes back), and two copies would drift. They work on a machine's row through small steps that both databases offer inside one
  transaction (`gateway/src/store/machines.rs`). What hangs on a machine only in PostgreSQL (its link, its owner's grant, its SSH
  connection) follows the row there. The areas before it have one or two statements per operation and keep both versions side by side.
- `sqlx` queries are checked by the tests, not at compile time: the committed query data that needs would have to be made
  against a live database at every change. The design recommended compile-time checks; running each operation on both
  databases finds the same mistakes and wrong answers as well.

**Found on the way, fixed for today's Hub too:** a password change that landed between the check of a password and the new
session left a session that the *old* password had opened. Signing in, step-up and the change itself now store only if the password is
still the one that was checked. Each of them and its audit event are one transaction now.

**On PostgreSQL only:** an approval also writes the machine's link and its owner's grant, as the import does for every machine, and a key or core that
belongs to a person who cannot be seen is refused without saying whose it is.

**Choosing the database.** `OPTERMIX_HUB_DATABASE_URL_FILE` names a file with the PostgreSQL address (role `optermix_app`). It is
a file because terminals on the Hub inherit its environment. Without it the Hub uses SQLite as before.

- The callers use one handle (`gateway/src/store/hub.rs`) that picks the version of an operation; they do not know which database it is.
- **A new Hub can start on an empty PostgreSQL database** (migration `0012_new_hub`). Its organization and owner exist from the
  first start, the owner without a password; the first set-up, with the token of the data folder, gives them a name and one.
- The Hub refuses to start on PostgreSQL while a `gateway.db` in its data folder still takes changes, and SQLite refuses a file
  that was closed for the move (`user_version` 1000). Two diverging Hubs cannot come from a wrong setting.
- `hub.key` stays in the data folder and must match the database. `optermix-hub backup` refuses on PostgreSQL: the service `backup` does it.

**Real Hubs on PostgreSQL, 2026-12-23** (`scripts/m13/pg-suites.sh`, each Hub in a new empty database): gateway-pairing, pairing, sync,
connector, mobile, files, security and machines pass, and the audit chain of every database is whole. CI runs them in `hub-suites`.
The suites that look into the database do so through `gateway/tests/hub-db.mjs`; on the throwaway server, views show the
tables in the shape of SQLite, so each check is written once. The leak scans of pairing, mobile and security read a full
`pg_dump` and found no password, code, token or key seed.

`scripts/m13/store-test.sh` runs the PostgreSQL side, checks the audit chain it leaves, and that a role with too many rights is
refused before anything is served. CI runs it in `self-host-image`.

## S4c: the move

`optermix-hub close-sqlite`, with the Hub stopped and `OPTERMIX_HUB_MIGRATE_URL` as for the import, closes the live `gateway.db`:

- **Only when all of it was imported.** The import records a hash of every value in the source; the command computes it again from
  the live file. Something written after the copy: `E_SOURCE_CHANGED`, nothing is closed.
- Refuses while a Hub has the file open (`E_IN_USE`), without an import, and as the Hub's own role.
- Sets `user_version` to 1000, which every Hub on SQLite refuses before it writes, and records the time of the cutover in
  `platform.schema_migrations`. Repeating it changes neither.

`scripts/m13/cutover-test.sh` moves a real Hub with these steps. Local run 2026-12-23 with the released 0.15.0 as the old Hub:
**30 pass, 0 fail**. Same Hub id and key, same password, the browser stays signed in, the audit chain is whole across the move, the
old Hub leaves the closed file byte-identical, and the copy brings the Hub on SQLite back. CI runs it too.

For an install: `deployment/self-host/move-database.sh`. Desktops and phones across the move, and the way back after PostgreSQL took
writes: [M13-S5-ROLLBACK.md](M13-S5-ROLLBACK.md).

## S4a: the import

`optermix-hub to-postgres <copy of gateway.db> <copy of hub.key> [--dry-run] [--sign-out-all]`, with the address of the empty
database, as `optermix_migrator`, in `OPTERMIX_HUB_MIGRATE_URL`.

- Reads a copy made by `backup.sh`, never the live file, and changes no byte of it.
- One transaction. Reading back, comparing and checking happen **before** the commit: any failure leaves the target empty.
- The mapping is the SQL validated in M11 (`gateway/migrations/import/sqlite3-map.sql`). The comparison is separate Rust
  code: it computes every uuid from the old id itself and compares every field of every row.
- Creates no key, id or hash for something that exists. The program checks `hub.key` against the database first.
- Prints counts and hashes, never values. Raw rows are removed before the commit.

**Found on the way:** the audit chain of S6 updates its head for every event. In one large transaction that is quadratic:
40,000 rows took 75 s. Migration `0009_import` lets the import bring its own chain, once, into a database without one, and
verifies all of it. The Hub's events go the normal way.

`sqlx` 0.9 is the PostgreSQL client: about 65 more packages in the Hub's lockfile, no known advisory on 2026-12-23.

### Not carried over, on purpose

Ended and expired browser sessions, used-up nonces, operation answers older than 24 hours, the link of a pairing request to a
machine that no longer exists (counted in the report), addresses that are not addresses, and an SSH alias or host key on a
machine that is not reached through SSH. The answer of an operation on the Hub's own core keeps no machine.

### Acceptance (MIGRATION-PLAN section 9)

`scripts/m13/import-test.sh`, generated data with 100,000 audit rows and ids above 128 bits. Local run 2026-12-23:
**27 pass, 0 fail**; 727,834 fields compared, no difference, 37 s with a debug build. CI runs it in `self-host-image`.

| Item | Result |
|---|---|
| 1 no difference; each bad copy stops with its own error | met |
| 2 on a copy of the owner's database: same identity, password, sessions, devices | **data part met** 2026-12-24 with the owner's go-ahead: `scripts/m13/owner-copy-test.sh`, 19 pass, 0 fail, on a copy of the live Hub's backup. **Left for the day of the move:** the owner signs in, a paired phone connects, a revoked one is refused, and a live browser session stays (the copy held none). See below |
| 3 an old image refuses the fenced file | met with 0.15.0 |
| 4 refuses a filled target, another schema, the live file; keeps ids above 128 bits | met |
| 5 a failed transformation leaves the target empty and the source unchanged | met: a write that fails half-way, and a row that arrives changed |
| 6 rollback gates | **open**: S4c and S5 |

**Generated data was not enough.** The Hub writes an empty text or a core id where an operation has no machine. The generator
did not know that, and the first version of the import refused such a database, which every Hub in use can have. Fixed, and
`scripts/m13/import-suites.sh` now imports the databases that the real Hubs of the Hub suites leave behind (desktops, phones,
SSH machines). Six of them locally on 2026-12-23: all pass; the first version failed on one. CI runs it in `hub-suites`.

### Threat review (what S4a adds)

| Threat | Answer |
|---|---|
| A revoked device or ended session comes back valid | compared field by field; the test makes one arrive as valid and the import refuses |
| The wrong Hub's data or key | the key must match the database |
| The import is used on a running system | refuses a filled database and the Hub's own data folder |
| The Hub uses the import's way into the audit chain | only the migrator may, and only where no chain exists; tested |
| Secrets in output | errors name table, column and row number; the address with its password is never printed |
| TM-26 secret scan | no secret column added; fixtures use a published test key and random bytes |

### Rollback

Nothing calls the command by itself: revert the change.

## The copy of the owner's database (2026-12-24)

`scripts/m13/owner-copy-test.sh <backup folder> <new image> <previous image>`, with the Hub built from main at `266d45c3` and the
released 0.15.1 as the previous one. No container had a network, the live Hub was not touched, the working copy was deleted at the end,
and no name, address, id or count of the owner's devices is recorded here.

- **To PostgreSQL:** 589 fields compared, no difference; `gateway.db` and `hub.key` keep their SHA-256. A second comparison, without the
  importer's code, agrees on the Hub's id and key, the password hash, and every device's id, key, fingerprint, expiry and revocation.
- **Cutover:** 0.15.1 refuses the closed file and changes no byte; the new Hub starts on PostgreSQL, is the same Hub, changes no
  credential by starting, and the audit chains verify.
- **And back:** `to-sqlite` writes a file with the same credentials, and 0.15.1 starts on it as the same Hub.
- **Not shown:** nobody signed in and no real phone connected, because that needs the owner's password and the phones' own keys. The
  same steps pass over the wire with generated owners and devices in `cutover-test.sh` and `rollback-test.sh`.

The same script passes 19 of 19 on generated data with 80 devices and live, revoked and expired sessions.
