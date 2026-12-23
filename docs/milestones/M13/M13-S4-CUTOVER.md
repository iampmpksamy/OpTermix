# M13-S4 (#109): from SQLite to PostgreSQL

The largest slice of M13, done in three parts. Each part leaves `main` releasable: the Hub keeps SQLite until the last one.

| Part | What | State |
|---|---|---|
| S4a | The import: `optermix-hub to-postgres` | **built, 2026-12-23** |
| S4b | The Hub's own reads and writes on PostgreSQL, chosen by a setting; the start-up check; second-factor step-up for emergency access; the same test suites against both databases | not started |
| S4c | The cutover: write freeze, fenced SQLite file, compatibility and rollback gates RG-1 to RG-8 with S5 | not started |

**The live Hub is migrated only after all three, the rollback drill of S5, and the owner's word.**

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
| 2 on a copy of the owner's database: same identity, password, sessions, devices | **open**: needs S4b and the owner's go-ahead |
| 3 an old image refuses the fenced file | **open**: S4c |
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
