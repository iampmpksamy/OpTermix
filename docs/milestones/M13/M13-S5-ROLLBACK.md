# M13-S5 (#110): the way back, and recovery to a point in time

`optermix-hub to-sqlite <the imported copy> <its hub.key> <new file>`, with the Hub stopped and `OPTERMIX_HUB_MIGRATE_URL` as for the
import, writes a `gateway.db` for the previous release after PostgreSQL has taken writes. Design:
[ROLLBACK-SECURITY.md](../../../design/database/ROLLBACK-SECURITY.md). **No install is on PostgreSQL yet.**

## How it decides

1. **Blocked** when the owner lost a right on PostgreSQL that SQLite would give back.
2. The security journal since the cutover is replayed into a new file: revocations, rotated keys, ended sessions, the password,
   new devices of the owner. Loosened rules are listed, never applied. An unknown entry blocks.
3. Machines, their cores and layouts, preferences, settings, operation receipts and request nonces follow PostgreSQL as it is now.
   Open pairing windows are closed and every step-up ends.
4. **An independent check** asks both databases which credentials they accept. One that only the file accepts: refused, no file.

The copy and PostgreSQL are only read. The report names what SQLite has no place for, and the earliest time to start the previous
Hub (120 s later, so that no captured request still passes).

## Gate RG-1 to RG-8

`scripts/m13/rollback-test.sh`, over the wire with real Ed25519 and P-256 signatures, the previous Hub being the released 0.15.0. Local
run 2026-12-23: **21 pass, 0 fail**. CI builds 0.15.0 from its tag and runs it in `hub-suites`.

| Gate | Result |
|---|---|
| RG-1 a revoked desktop and phone, an ended session, the old password and a rotated key stay refused by the previous Hub | met |
| RG-2 the plain copy is refused | met: the tool names all five kinds it would bring back |
| RG-3 a failed replay is refused | met: one revocation taken out of the journal; the independent check finds it |
| RG-4 a restriction of the owner blocks | met: a narrowed grant, and a lost owner role |
| RG-5 another person's device is refused | met; the test puts the person into the database, since the Hub cannot add one yet |
| RG-6 the journal is complete | met: `scripts/m13/journal-test.sh` changes credentials through every route and both rotation messages of a real Hub, 24 pass: each writes exactly its entries, in one transaction. The Hub refuses to start when a trigger is missing, switched off or leaves out an operation |
| RG-7 audit | met: the replayed and reconciling rows, and the events since the move; PostgreSQL's chain still verifies. That the encrypted backup holds it is shown by `backup-drill.sh` |
| RG-8 ordinary writes follow PostgreSQL, the rest is in the report | met |

## The schema

`optermix-hub migrate-postgres` (as `optermix_migrator`) applies the migrations that are missing, each in one transaction and recorded
with its SHA-256, in an empty database and at every upgrade. They are part of the program. The Hub starts only on exactly the schema
it was built for: an older, a newer or an edited one is refused with what to do. `scripts/m13/pg-migrate.sh` stays for the tests;
`cutover-test.sh` (30 pass) shows that both agree on every checksum.

## Acceptance of ROLLBACK-PLAN section 7

| Item | Result |
|---|---|
| 1 all ten steps of the drill | met, in four tests: `rollback-test.sh`, `cutover-test.sh`, `backup-drill.sh` and `install-drill.sh`. Step 7, forward again: a new database takes the file that came back, the earlier database is kept. **Not built: joining data that only PostgreSQL can hold** (other people, activity, knowledge); the Hub cannot make such data yet, so nothing is lost today. It has to exist before the first feature that writes it: the first one comes in M14, so #110 stays open until then. `to-sqlite` reports what it leaves behind, and the PostgreSQL database is kept |
| 2 never a revoked device after the way back, with a negative test | met |
| 3 recovery to a chosen second, on two runs in a row | met: `install-drill.sh` restores a Hub that uses PostgreSQL twice to the same second. Both times it is the same Hub, has the change before that second and not the one after it, and its owner signs in |
| 4 a backup set is unreadable without the owner's key | met in S7 |

## For an install

`deployment/self-host/move-database.sh to-postgres`, `to-sqlite` and `migrate`; `install.sh` runs `migrate` before it starts a new version.
`scripts/m13/install-drill.sh` runs all of it on a throwaway Compose project. Local run 2026-12-23: **27 pass, 0 fail**.

- The passwords are made by the script. The migration role has one only while a step runs. The Hub's own is in a 0600 file of the
  data folder, not in `.env` and not in the container's settings.
- A move that fails starts the Hub again on SQLite. That is tested with an import that fails after the Hub has stopped.
- The way back waits two minutes, so that no request signed before it still passes.
- The Hub's container joins the internal network of PostgreSQL. A person with a terminal there can reach the server, and can read the
  Hub's address file, as they can read `gateway.db` today. The superuser stays unreachable.

## Threat review

| Threat | Answer |
|---|---|
| A bug in the replay brings a credential back | the check does not use the journal or the replay's result |
| The journal lost a row | the same check |
| The file is made while the Hub still writes | refused while the Hub's role is connected; one unchanging view of the database |
| Another Hub's copy | its content must be the one that was imported |
| A half-made file is put in place | a failure removes it; the finished one appears in one step and never over another file |
| The file and the copy hold the password hash and device keys | 0600, as `gateway.db` |
| Another person becomes owner on SQLite | their devices are never carried over |

## Known limits

- Grants, other people, vault references, activity and knowledge do not exist on SQLite; they stay in PostgreSQL and in its backup.
- The journal has no hash chain of its own and no retention yet; it holds password hashes and session hashes.
