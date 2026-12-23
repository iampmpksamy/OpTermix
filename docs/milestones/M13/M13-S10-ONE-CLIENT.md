# M13-S10 (#115): one client per machine that the Hub runs or reaches itself

The owner's decision OC-16 (2026-12-11) is recorded in `design/ARCHITECTURE-DECISIONS.md` and is now a rule of the database
(migration `0014_one_client_per_shared_machine`). Everybody who works on such a machine shares one operating-system account there, so
one person can read what another does.

## The rule

- It covers machines of the routes `hub-core` (the Hub's own container) and `hub-ssh`. A desktop with its own connector is not shared.
- The people with a live grant, directly or through a machine group, may belong to **one** client together. The machine's own client counts too.
- People who are not limited to a client are the organization's own and do not count. This is the choice made here: "people of a
  second client" are people limited to it.
- It is checked at every change that could break it: a grant, a group's member, a person's client, a membership that comes back, the
  machine's client or route, a forgotten machine that comes back. It holds for every role, the superuser included.
- The refusal is `E_ONE_CLIENT`. The Hub has no grant screen yet; M14 shows it there and says that `control` is shared.

## Acceptance

| Criterion | Result |
|---|---|
| Decision recorded | met |
| A grant to a person of a second client is refused by the data rule | met: S10.01 to S10.16 of `scripts/m13/pg-schema-test.sh`, 16 pass (2026-12-23) |
| Threat review, TM-26 secret scan | below; no secret column added |

| Threat | Answer |
|---|---|
| The rule is evaded through a group, a changed route or a person's second client | each has a test |
| Two grants at the same moment | they wait for each other on that machine; **not** tested with two sessions |
| Somebody limited to one client learns of another through the refusal | the message names nobody; that a second client exists can be inferred, and only by a person who may give grants |
| A grant that ran out comes back by itself | a grant ends at its time and is checked again when that time is changed |

Rollback: a later migration drops the triggers. Nothing in the Hub depends on them.
