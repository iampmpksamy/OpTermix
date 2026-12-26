# M14-S2 (#117): who may use a machine

An Owner or Administrator gives a person access to a machine, changes it and takes it away: web, Machines › Access. The boards
`V2-Web-Machine-Access`, `V2-Web-Grant-Access` and `V2-Web-Access-Cases` were accepted by the owner on 2026-12-26, before the code.

| Route | What it does |
|---|---|
| `GET /api/v2/machines/{id}/grants` | the people of the organization, and the live grants on the machine, those of its groups included |
| `POST` the same | the person may do exactly this from now on. What they had ends in the same transaction and has to be named; if it is something else by now, 409 and nothing changes |
| `DELETE …/grants/{grant_id}` | ends it |

All three need Owner or Administrator; the changes need a step-up and write an audit event, and the database writes the journal that a
rollback replays. Rules: `gateway/src/grants.rs`, `gateway/src/store/grants.rs`. The contract had the routes under `/orgs/{org_id}`; they
are under the machine, like everything else of a machine, and `openapi.yaml` says so.

## Decisions

- **`vault_use`, `tasks` and `approve` are refused** until something needs them (M15, M22). Given today, they would start to work later without anybody deciding it.
- **`nas_admin` (Q13)** can be given over the API, alone, to an Owner or Administrator, on a NAS, with an end. The API and the database (migration 0018) both hold this. The web does not offer it before M20: until then it opens nothing, and a button for it would do nothing.
- **Groups of machines** have no page yet. A grant through a group is shown, not changed here. The board's "Where" field comes with groups.
- **A role limits the choice**: a Viewer gets only looking, an Auditor nothing. More would look given and be refused.
- **The owner can take their own access away** (OD-9) and give it back; the page says so first.
- The page is on its own until the machine page with its tabs is built.

## Acceptance of #117

| Criterion | Result |
|---|---|
| Each capability refuses what it lacks | `m14-rights`: each of the ten that open something is taken away and every route is called, 31 checks. The other four open no route |
| Design gate | the three boards, accepted 2026-12-26 |
| A person of a second client on a machine of the Hub is refused | `m14-grants` over the wire (409 `other_client`), `t-s10-one-client.sql` in the database |
| Rollback: nothing widened, a revoked grant stays revoked | `m13-rollback`: with the owner's access narrowed or taken away, the way back to SQLite is refused, because the owner could do everything there; `m14-grants`: every step is in the journal. Going back to a release before this one: see below |
| Threat review, TM-26 secret scan | below |

Tests: `scripts/m13/isolation-test.sh m14-grants` (15 checks), `access.spec.ts` of the core and of the page, and by hand the page in Chrome on
a real Hub: give, change, refuse, take away, also at a phone's width. That run found an error before the merge: with quick clicks the chosen
end was lost and the access was given without one. The page now changes the dialog as it is, not as it was drawn; a test clicks faster than it draws.

**Not tested:** two people signed in at the same time. A Hub cannot have a second person before M17; the tests put the others into the database.

## Threat review

| Threat | Answer |
|---|---|
| An open browser of an administrator gives access | the password is asked (10 minutes) |
| Somebody gives themselves more | only Owner and Administrator reach these routes. They may give themselves access, as designed (SC-3); it is in the audit |
| Two administrators overwrite each other | the second is told and sees the new list |
| A grant of another machine or organization is named in the address | 404: the machine has to match, and row security hides other organizations |
| People of two clients meet on one account | refused by the database, whoever asks |
| TM-26 secret scan | the audit holds ids, permissions, the end and the reason that was typed; no secret |

Rollback: 0018 only adds an allowed name and one rule. A Hub from before it does not start on this schema; the way back is a restore or
`to-sqlite`, as for every migration.
