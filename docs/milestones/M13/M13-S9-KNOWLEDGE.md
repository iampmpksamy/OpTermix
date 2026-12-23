# M13-S9 (#114): knowledge fields, search under row-level security (F2)

Migration `gateway/migrations/0007_knowledge_and_search.sql`, and the role `optermix_search` (no sign-in) in
`deployment/self-host/postgres/init/10-optermix.sql`. **The Hub does not use PostgreSQL yet** (M13-S4); filling and
searching the knowledge tables is M26.

## What it adds

- `knowledge_entry_sources` and `knowledge_relationships`, with composite tenant keys. `second_brain_sync` waits for the
  export that uses it.
- At most one active embedding model. `knowledge.create_model_index` builds one vector index per model, so models of
  different dimensions live side by side.
- **Search pattern (F2, option b of POSTGRESQL-SCHEMA section 6.4):** `activity.search_events`,
  `activity.search_event_payload` and `knowledge.search_chunks` run as a role that can only read the two tables. Each
  writes the tenant and the client condition into its query. The M11 prototype of the JSON function lacked the client
  condition; here a test requires both in every function of that role.
- The word and JSON indexes now lead with the organization.

## Measured (F2)

`scripts/m13/measure-search.sh`, 1,000,000 events in one organization, first 200 newest matches, median of 5,
PostgreSQL 18.7 with 1 GB and 2 CPUs, 2026-12-23:

| Search | Policies alone | Search function |
|---|---|---|
| Rare word (20 events) | 411 ms | **1.8 ms** |
| Common word (every event) | 1.1 ms | 1.1 ms |
| Rare JSON value (20 events) | 4,341 ms | **1.3 ms** |
| JSON value of 1 in 40 events | 5.8 ms | 310 ms |
| JSON value of 1 in 3 events | 1.4 ms | 547 ms |

The first version of the JSON function took 4.6 s for the rare value: the planner expects 1 match in 100 and reads the
organization in time order. The function now starts from the matches. The price is the last two rows: it sorts every match.
**Use it for selective values** (a repository, a container); list by type or time through the policies and their indexes.
M18 decides this for the activity screens.

The measurement is not in CI: shared runners make times unreliable. The tests of rights and answers are.

## Acceptance of #114

Local run 2026-12-23: `scripts/m13/pg-schema-test.sh` **218 pass, 0 fail**; CI runs it in `self-host-image`.

| Criterion | Evidence |
|---|---|
| VECTOR-SEARCH 10.1: three tables, a second model of another dimension, each with its own partial index | S9.01 to S9.03 |
| F2 measurement recorded | above |

The test run now also fails on a migration warning: PostgreSQL only warns when a `GRANT` grants nothing.

## Threat review (what this slice adds)

| Threat | Answer |
|---|---|
| A search function shows another tenant or client group | both conditions in the query, from the checked context; tested for a member of another organization, a removed member, an Instance Administrator, no context and a member limited to one client group |
| A later function forgets a condition | S9.41 fails |
| The search role is misused | no sign-in, reads two tables, writes nothing; tested |
| A search that reads everything | at most 200 rows are returned; the time limit of a request is set by the Hub (S4) |
| TM-26 secret scan | no secret column added; S2.05 still finds no role password |

## Rollback

Nothing uses the schema yet: revert the change.
