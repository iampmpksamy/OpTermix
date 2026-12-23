# M13-S6 (#111): hash-chained security audit, retention of audit, session and pairing rows

Migration `gateway/migrations/0006_audit_chain_and_retention.sql`, and one more role, `optermix_retention` (no sign-in),
in `deployment/self-host/postgres/init/10-optermix.sql`. **The Hub does not use PostgreSQL yet** (M13-S4).

## The chain

- One chain per organization and one for events of no organization, such as a failed sign-in. Only an active
  Instance Administrator reads that one.
- **The database sets sequence, previous hash and hash** in a trigger. A writer cannot choose them, and the Hub
  cannot date an event more than 5 minutes away from now.
- `row_hash = SHA-256(prev_hash || canonical form)`: RFC 8785 over every stored field except the client address, which
  may be removed earlier. Whole numbers and ASCII keys only: anything else is refused, because implementations could
  write it differently. `scripts/m13/audit-chain-check.py` computes the same hashes outside the database.
- `activity.audit_chain_heads` holds the end of each chain, so a cut-off end is found too.
- `optermix.verify_audit()` checks every chain and writes `audit.chain_broken` into a broken one.

## Retention

- `optermix.run_retention()` removes expired audit events from the old end of a chain, writes `retention.purged` with
  the last purged hash, and drops months that are empty. It also removes old sessions, pairing rows and used-up nonces.
- Only these tables are open to the retention role. The worker may run the function, and nothing else.
- An organization's own period wins over the default, never below the highest floor of the instance, the organization
  and its clients. A legal hold stops the expiry of the whole organization's audit. A damaged chain is kept.
- Defaults (OD-7, Q8) are seed rows. Security audit: 1095 days, floor 365; a lower floor is refused.
- **Chosen here, no owner decision names it:** pairing windows and requests are kept 90 days. It is a policy row.

## Acceptance of #111

Local run 2026-12-23: `scripts/m13/pg-schema-test.sh` **196 pass, 0 fail**; CI runs it in `self-host-image`.

| Criterion | Tests |
|---|---|
| DATA-PLANE 11.4: a row changed by hand is reported by the next check | S6.21 to S6.27 |
| DATA-PLANE 11.5: the application cannot update or delete audit rows | S2.42, S2.43 |
| POSTGRESQL-SCHEMA 14.7: after dropping an expired month, `retention.purged` exists and the chain verifies | S6.42 to S6.48 |
| Q8 defaults are seed rows, floor of 1 year, stricter requirements win | S6.30 to S6.35, S6.41 |
| Hot and warm boundaries measured | below |

## Hot and warm storage: measurement for the review before M18

`scripts/m13/measure-partitions.sh`, 300,000 generated `command.completed` events in one month, one organization,
PostgreSQL 18.7 limited to 1 GB and 2 CPUs, 2026-12-23:

| Measured | Value |
|---|---|
| Table and indexes per event | 805 + 731 bytes, about 1.5 KB |
| Exported and compressed (zstd -10) | 100 bytes per event; generated text repeats, so real data compresses less |
| Latest 100 events | 16 ms |
| One machine, one day | 10 ms |
| Word search over the month | 94 ms, and it grows with the organization's events (open item F2) |

At 5,000 events a day, an assumption, that is about 2.8 GB a year. **Proposal for the review:** hot 90 days, warm after
that. The seed rows leave `hot_days` and `warm_days` empty until then. Real events should be measured again before M18.

## Threat review (what this slice adds)

| Threat | Answer |
|---|---|
| The Hub or a stolen application password changes or removes audit rows | no privilege; tested |
| Forged or back-dated events | chain fields and time are controlled by the database; tested. The Hub can still add an untrue event with the current time |
| The administrator of the database edits a row | found by the next check; tested. **Someone who recomputes every later hash and the head is not found**: that needs signed checkpoints outside the Hub (DATA-PLANE section 6), not part of this minimal chain |
| Retention is used to erase evidence | floor of 1 year, legal hold, only the old end, and an event about it; tested |
| TM-26 secret scan | no secret column added; S2.05 still finds no role password |

Open: `platform.security_journal` (S2) copies whole rows, among them password hashes and session values, and has no
retention yet. The application cannot read it. Its period depends on the rollback window and is settled in M13-S5.

## Left for later

The daily calls of both functions and the import of today's audit rows come with M13-S4 and S5. Export of expired
months, deletion on request and expiry of the other classes come with the data they are about (M18).

## Rollback

Nothing uses the schema yet: revert the change.
