# M14-S1 (#116): authorization engine

Design: [CONTROL-PLANE.md](../../../design/architecture/CONTROL-PLANE.md) section 6, [TO-BE.md](../../../design/system-map/TO-BE.md) section 10.

| Part | What | State |
|---|---|---|
| 1 | every route declares what it needs; an undeclared one is closed; the chain as one function with tests | built 2026-12-26 |
| 2 | the handlers ask the chain, with the person's role and live machine grants from PostgreSQL | open |

## Part 1

- `gateway/src/authz.rs`, `ROUTES`: 103 lines, one per method and path. A test reads both routers and fails on a route without a line, and on
  a line without a route.
- `gate` runs on both routers. A route without a line answers 403 `not_declared` and is logged; a wrong method answers 405. A phone also
  has to pass its device class. Its own short list (`mobile.rs`, `ALLOWED`) stays and is narrower.
- `authorize`: identity, membership, role, machine grant, device class. The machine's own policy and the control lease stay with the
  machine. Tested for every route with one step missing at a time.

**Nobody notices this part.** A Hub has one person, and the handlers still ask only for the session. The chain is compiled for the tests
only, until part 2 uses it.

## Choices

- **Names of the capabilities** are those of the released database (`arrange`, `commit`), not the wire names that CONTROL-PLANE 6.1 proposes
  (`layout_edit`, `git_write`): the tables of 0.16.0 are frozen.
- **A Hub on SQLite** has no grants. In part 2 its owner counts as having every capability on every machine, as today; grants to other people
  need PostgreSQL.
- An answer to an agent needs `agent_answer` and `approve`; the record of the approval itself is M22.

## Acceptance of #116

| CONTROL-PLANE section 11 | Result |
|---|---|
| 1 route coverage | met: `every_route_says_what_it_needs_and_no_line_is_left_over`, `a_route_without_a_line_is_closed` |
| 2 one missing step is a refusal | the function: met; over the API: part 2 |
| 10 the owner without a grant is refused | the function: met; over the API: part 2 |

## Threat review

| Threat | Answer |
|---|---|
| A new route is added without a check | closed until it has a line; a test fails as well |
| A line asks for too little | a line is reviewed as a security decision; part 2 makes the handler and the line use the same need |
| The refusal tells a stranger that something exists | the chain answers a stranger the same with and without a grant; `isolation-test.sh` checks the API |
| TM-26 secret scan | no store, log value or answer with a secret is added; the log line names the method and the route pattern |

Rollback: revert the change; no data is touched.
