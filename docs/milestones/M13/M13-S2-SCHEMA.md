# M13-S2 (#107): schemas, roles, forced row-level security, composite tenant keys

The SQL validated in M11 (`docs/milestones/M11/evidence/final-postgres/sql/`) as real migrations with
automatic tests. **The Hub does not use PostgreSQL yet** (M13-S4), so nothing changes for a running Hub.

## What there is

| Part | File |
|---|---|
| Extensions, five roles without a password, eight empty schemas; superuser, once | `deployment/self-host/postgres/init/10-optermix.sql` |
| Request settings and Hub ids | `gateway/migrations/0001_ids_and_context.sql` |
| 47 tables in seven schemas, composite tenant keys (F1) | `gateway/migrations/0002_schema.sql` |
| Checked organization context (F5), forced RLS, policies, grants, security journal | `gateway/migrations/0003_row_security.sql` |
| Monthly partitions; `optermix.startup_problems()` | `gateway/migrations/0004_partitions_and_checks.sql` |
| Development and test runner; refuses a changed migration | `scripts/m13/pg-migrate.sh` |
| Tests | `scripts/m13/pg-schema-test.sh`, `scripts/m13/sql/` |

## Differences from the M11 SQL

- **Granting emergency access is left out.** The M11 function let an Instance Administrator grant it alone;
  decision Q12 requires MFA and the owner's approval. It comes with both in M13-S3 (#108). Reading through a
  live grant is in place and tested.
- **Partitions** are made by `platform.ensure_partitions` (UTC months), not a fixed list of dates.
- **The start-up check** is one function that lists every problem: superuser, `BYPASSRLS`, membership in
  another role, ownership, a table without forced RLS, a privilege on a partition, a foreign or unique key
  without the organization.
- The ingestion function of M11 (F3) is not here: it belongs to the activity work.

**Tables of the design that are not made yet: 25 of section 6 and the 14 of section 16** (for example `sync_events`,
`jobs`, `invitations`, `agent_sessions`, `workflow_runs`). The slice that first uses a table adds it in its own
migration. The start-up check applies to it from that moment.

## Acceptance of #107 (POSTGRESQL-SCHEMA section 14)

Local run 2026-12-23: **116 pass, 0 fail**; CI runs it in `self-host-image`.

| Item | Result | Tests |
|---|---|---|
| 1 seven schemas, RLS enabled and forced | met | S2.01 to S2.03 |
| 2 the Hub refuses to start with an unsafe role | **database part met**: the check reports each case. The Hub calls it when it first connects (S4, #109) | S2.10 to S2.19 |
| 3 no row without a context, none of B with context A | **direct queries met**, every table. API routes: S4, when they read PostgreSQL | S2.20 to S2.23 |
| 8 client organization and managing organization share no row | met | S2.24 to S2.26 |
| 10 cross-tenant references refused, with the same error as a random id | met | F1.00 to F1.47 |
| 12 exact clock skew; a pooled connection keeps nothing | met | F5.47, F5.50, S2.30 |

## Threat review (what this slice adds)

| Threat | Answer |
|---|---|
| A Hub bug sets the wrong organization | the context functions check membership in the database; a non-member, removed or suspended user reads nothing; tested |
| A row of one tenant points at another's | composite foreign keys, also for the superuser; tested |
| The application role changes the rules or the audit | owns nothing, cannot become the owner, cannot truncate, alter the audit or read the journal; tested |
| A later table is made without protection | the start-up check names it; tested |
| `SECURITY DEFINER` functions | fixed `search_path`, not executable by PUBLIC; tested |
| TM-26 secret scan | no password in any file, and no `optermix` role has one after installation; tested |

Remaining: the worker role trusts the organization that a job sets, by design; it is used only by the Hub's
background jobs and gets its own review with them. The database administrator can always read everything.

## Rollback

Nothing uses the schema yet: revert the change. The first-start SQL runs only on a new volume, so a `pgdata`
volume made by trying S1's profile must be made again to get the roles.
