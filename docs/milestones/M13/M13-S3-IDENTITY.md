# M13-S3 (#108): identity and tenancy data, emergency access with approval

Migration `gateway/migrations/0005_identity_and_emergency_access.sql` on top of S2, which already made the tables for
people, sessions, organizations, clients, workspaces, projects and service identities. **The Hub does not use
PostgreSQL yet** (M13-S4).

## What it adds

- The five organization roles as fixed rows. An Instance Administrator is a flag on the person, not a role.
- A person can change their own name and password hash through the application role, **not** their Instance
  Administrator flag or account status. S2's policy alone would have allowed it.
- An organization's kind and its approval rule are not ordinary settings either.
- Sessions record who ended them and why, and accept only the three known assurance levels.
- **Emergency access (Q12)** as a request with an approval state:

| Function | Who | Effect |
|---|---|---|
| `request_emergency_access` | active Instance Administrator, second factor not older than 10 minutes | waits, or starts at once if the organization needs no approval |
| `decide_emergency_access` | active owner of that organization, never the requester, within 24 hours | approved: the time limit starts now |
| `end_emergency_access` | the requester or an owner | closed at once |
| `set_emergency_approval` | an owner | requires approval or not; the default is yes for a client organization, no for a standard one |

Each step writes an event into the organization's audit chain in the same transaction. The application role cannot
write the rows itself.

## Choices made here

- Scope stays at data-class level (schema names), as tested in M11. Naming single machines or projects can be added later.
- An old request has no `expired` state: after 24 hours it can no longer be approved.
- The database records the second factor that the Hub says it checked. The check itself is the Hub's.

## Acceptance of #108

Local run 2026-12-23: `scripts/m13/pg-schema-test.sh` **156 pass, 0 fail** (40 new, S3.01 to S3.63); CI runs it in `self-host-image`.

| Criterion | Result |
|---|---|
| CONTROL-PLANE 11.5: a v0.12.0 owner signs in with the old password and keeps sessions, devices, machines | met 2026-12-26: `rollback-test.sh` with the program of the 0.12.0 image, 21 pass, 0 fail. After the move the owner's password works, a browser signed in on 0.12.0 stays in, its desktops and phones connect. The Hub finds its owner by the Instance Administrator flag, so it would not start without it |
| CONTROL-PLANE 11.6: no organization set, zero rows | met, S2.21 |
| CONTROL-PLANE 11.8 and POSTGRESQL-SCHEMA 14.9: Instance Administrator reads nothing without a membership; emergency access is named, read-only, expires, needs MFA and approval | database part met, F5.01 to F5.46 and S3.16 to S3.53. The Hub records the second factor and its time since S8. The routes to ask for and approve such access are M14 and M17 (decision Q12); until then nobody can start one over the API |
| Emergency rows carry scope, expiry, read-only mode, reason, MFA, audit, approval state (Q12) | met; read-only holds for every row, through `write_org()` |
| "workspace" and "space" are separate names (Q7a) | met, S3.02 |
| Threat review, TM-26 secret scan | below |

## Threat review (what this slice adds)

| Threat | Answer |
|---|---|
| An administrator approves their own request | refused by the function and by a constraint that also binds the superuser; tested |
| The managing organization approves for its client organization | only an owner of that organization can; tested |
| An administrator weakens the rule first | only an owner changes it, and it is audited; tested |
| An old second factor or an old request is reused | 10 minutes and 24 hours; tested |
| Access outlives its purpose | at most 8 hours, and an owner can end it at once; tested |
| TM-26 secret scan | no secret column added; S2.05 still finds no role password |

Remaining: the database trusts the person that the Hub names in the request setting. The Hub's own checks stay the first line.

## Rollback

Nothing uses the schema yet: revert the change.
