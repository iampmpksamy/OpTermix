# Milestone 13 plan: PostgreSQL, identity and tenant data foundation

**Status: STARTED 2026-12-23.** Milestone issue #79. The specification is
[design/ROADMAP-v2.md](../../../design/ROADMAP-v2.md) and [design/database/](../../../design/database/);
this file holds the working order and the progress.

M12 is still open only for herdr-core 0.1.23 (#99, #241: they need a disposable staging machine) and
for closing its records. No M13 slice uses 0.1.23, so M13 does not wait for it.

## 1. Rules

- The owner's standing permission of 2026-12-23: branches, commits, pull requests, merges on green CI,
  issue ticks, board and docs need no separate word. A release, any change to the live Hub, an accepted
  security risk or product decision, money, accounts and keys, deleting data and a forced push still do.
- **The Hub keeps SQLite until M13-S4.** Until then everything PostgreSQL is off by default and `main`
  stays releasable as a 0.15.x Hub: no user gets a database that nothing uses.
- The live Hub moves only after the importer (S4), the rollback drill (S5) and the encrypted backups
  (S7) passed on a copy, and with the owner's go-ahead.
- Tests run as throwaway Compose projects; one heavy job at a time through `scripts/heavy.sh`.

## 2. Slices in working order

| Order | Slice | Issue | Needs |
|---|---|---|---|
| 1 | S1 PostgreSQL with pgvector in Compose | #106 | — |
| 2 | S2 schemas, roles, forced row-level security, composite tenant keys | #107 | S1 |
| 3 | S3 identity and tenancy data | #108 | S2 |
| 4 | S6 minimal hash-chained audit, retention | #111 | S2 |
| 5 | S9 knowledge fields and the GIN-under-RLS pattern | #114 | S2 |
| 6 | S7 scheduled encrypted backups | #112 | S1 |
| 7 | S4 importer and staged cutover | #109 | S3 |
| 8 | S5 rollback drill and point-in-time recovery | #110 | S4, S7 |
| 9 | S8 TOTP and recovery codes | #113 | S3 |
| any | S10 one client per Hub-owned machine: record and data rule | #115 | — |

## 3. What the owner is asked, and when

- AR-2 and AR-7 for the PostgreSQL deployment (OWN-14, #250), with the test evidence, before the Hub
  that uses PostgreSQL is merged.
- The backup private key and where it is kept off the host (S7).
- The release, and then the live Hub.

## 4. Progress

- 2026-12-23: S1 implemented ([M13-S1-POSTGRES.md](M13-S1-POSTGRES.md)).
- 2026-12-26: the open acceptance points that need no other milestone and no live Hub are done: every API route against other
  organizations and the Hub's refusal of an unsafe role (#107), a 0.12.0 Hub to PostgreSQL and back (#108), the entity diagrams
  against the database, in CI (`scripts/m13/er-check.py`). Left: the owner's move (#109), joining data after a way back, before M14
  writes such data (#110), the second factor per role, with M17 (#113).
