# M13-S5 (#110): the way back, and recovery to a point in time

`optermix-hub to-sqlite <the imported copy> <its hub.key> <new file>`, with the Hub stopped and `OPTERMIX_HUB_MIGRATE_URL` as for the
import, writes a `gateway.db` for the previous release after PostgreSQL has taken writes. Design:
[ROLLBACK-SECURITY.md](../../../design/database/ROLLBACK-SECURITY.md). **Nothing calls it by itself, and no install is on PostgreSQL.**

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
| 1 all ten steps of the drill | steps 1 to 6 and 10 (the live Hub is never touched) by the tests here and `cutover-test.sh`; 8 and 9 by `backup-drill.sh`; **step 7, rolling forward again and joining what only PostgreSQL had, is open** |
| 2 never a revoked device after the way back, with a negative test | met |
| 3 recovery to a chosen second, on two runs in a row | `backup-drill.sh` restores to a chosen moment; two runs in a row on a Hub that uses PostgreSQL: **open** |
| 4 a backup set is unreadable without the owner's key | met in S7 |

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
