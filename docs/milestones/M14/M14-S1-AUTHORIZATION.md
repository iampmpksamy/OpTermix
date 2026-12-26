# M14-S1 (#116): authorization engine

Design: [CONTROL-PLANE.md](../../../design/architecture/CONTROL-PLANE.md) section 6, [TO-BE.md](../../../design/system-map/TO-BE.md) section 10.

| Part | What | State |
|---|---|---|
| 1 | every route declares what it needs; an undeclared one is closed; the chain as one function with tests | built 2026-12-26 |
| 2 | the gate runs the chain before every handler, with the person's role and live grants from PostgreSQL | built 2026-12-26 |

## Part 1

- `gateway/src/authz.rs`, `ROUTES`: 103 lines, one per method and path. A test reads both routers and fails on a route without a line, and on
  a line without a route.
- `gate` runs on both routers. A route without a line answers 403 `not_declared` and is logged; a wrong method answers 405. A phone also
  has to pass its device class. Its own short list (`mobile.rs`, `ALLOWED`) stays and is narrower.
- `authorize`: identity, membership, role, machine grant, device class. The machine's own policy and the control lease stay with the
  machine. Tested for every route with one step missing at a time.

## Part 2

- `gate` asks the database for the person's role, the Instance Administrator flag and their live grants on the machine the route names, and
  runs the chain before the handler. A handler cannot forget it. `gateway/src/store/rights.rs` is the one query: grants on the machine and
  on its groups count; revoked and expired ones do not.
- Refused: 403 `not_permitted`. Without a grant, everybody but Owner and Administrator gets the 404 of a machine that does not exist.
- An edit that ends terminals needs `end` besides `arrange`.
- If the database does not answer, the request is refused (503).
- The cost is one short transaction per request on a machine.

`scripts/m13/isolation-test.sh m14-rights` takes roles and grants away on a real Hub, one at a time, and calls every route; what each needs is
read from `authz.rs`. CI runs it in `hub-suites`.

**The owner of a Hub with one person notices nothing:** pairing, adding and importing a machine have always given them a grant.

## Open, in other slices

- **Taking control inside an open terminal** needs `control`; today the socket asks only for `view` when it opens. #123 (S8).
- Lists and the live connection hold every machine of the organization; #118 (S3). Open sockets after a grant ended; #121 (S6).
- The machine routes of `/api/v1` are for Owner and Administrator only, without a look at grants. The web app still uses three of them. #122 (S7).

None of these matters before a second person exists; M17 adds the first one.

## Choices

- **Names of the capabilities** are those of the released database (`arrange`, `commit`), not the wire names that CONTROL-PLANE 6.1 proposes
  (`layout_edit`, `git_write`): the tables of 0.16.0 are frozen.
- **A Hub on SQLite** has no grants. Its owner counts as having every capability on every machine, as today; grants to other people
  need PostgreSQL.
- An answer to an agent will also need `approve`, with the record of the approval in M22, and connecting an SSH machine `vault_use`, with the
  vault in M15. The grants given so far do not have these two, so asking for them now would lock owners out. Until then an answer needs
  `agent_answer`, and connecting is for Owner and Administrator.

## Acceptance of #116

| CONTROL-PLANE section 11 | Result |
|---|---|
| 1 route coverage | met: `every_route_says_what_it_needs_and_no_line_is_left_over`, `a_route_without_a_line_is_closed` |
| 2 one missing step is a refusal | met, `m14-rights` |
| 10 the owner without a grant is refused | met, `m14-rights` |

## Threat review

| Threat | Answer |
|---|---|
| A new route is added without a check | closed until it has a line; a test fails as well |
| A line asks for too little | a line is reviewed as a security decision; the gate enforces the line itself, and `m14-rights` compares behaviour and table |
| The refusal tells a stranger that something exists | the chain answers a stranger the same with and without a grant; `isolation-test.sh` checks the API |
| TM-26 secret scan | no store, log value or answer with a secret is added; the log line names the method and the route pattern |

Rollback: revert the change; no data is touched.
