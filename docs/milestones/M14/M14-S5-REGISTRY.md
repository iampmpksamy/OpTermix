# M14-S5 (#120): the machine registry

**State 2026-12-27: built, except part 3b, which the owner moved to M15.** In parts, because it touches every app.

| Part | State |
|---|---|
| 1. Pairing with 128-bit fingerprints (Q11, Q14) | built, below |
| 2a. Groups, tags and favourites on the Hub | built, below |
| 2b. The list with filters on the web (board `V2-Web-Machine-Registry`) | built, below |
| 2c. Giving access to a whole group | built, below |
| 3a. Adding a machine with an `op_id` | built, below |
| 3b. Adding a machine from Android and the desktop (boards `V2-Android-Add-Machine`, `V2-Win-Add-Machine-Import-Key`) | moved to M15 (#128) by the owner on 2026-12-27: it needs the vault, and gives phones and desktops a right they do not have today |
| 4. SSH fixtures for M15 | built, below |

## Part 1: what two screens show

8 groups of 4 characters, 128 bits of the SHA-256 of the key, on the web, the desktop and Android. How old and new fit together is in
`docs/DEVICE-PAIRING.md`: the first 4 groups are what was shown before, and nothing that an older app checks has changed.

| Criterion of #120 | Result |
|---|---|
| A pairing whose key differs from the pinned key fails even when the displayed groups match | `m14-grants`: the database is told that two desktops and two phones have the same fingerprint; each is still let in only with its own key |
| Older apps and Hubs | the short fingerprint stays on the wire; the pairing link of a new Hub is read by an older app, and the other way round (`links.json`, shared by web and Android) |

**Not tested:** the new screens on the phone and the tablet; Android is compiled and its unit tests run. An approval by comparing with an older app stays at 64 bits, which only an update of that app changes.

Threat review: nothing is accepted that was refused before. TM-26: a fingerprint is public; no key or secret is added to any answer or log.

## Part 2a: groups, tags, favourites on the Hub

| Route | |
|---|---|
| `GET /api/v2/machine-groups` | groups and tags, only as far as the caller sees the machines; how many people a group opens is for Owner and Administrator |
| `POST`, `PATCH`, `DELETE /api/v2/machine-groups[/{id}]` | Owner and Administrator. `PATCH` needs the `rev` it was made from, 409 otherwise |
| `PUT /api/v2/machines/{id}/tags` | the whole list, with the list as the caller saw it |
| `favorite_machines` in `/api/v2/prefs` | each person's own; also on SQLite |

- **A group can carry access, so entering one is giving access.** Putting a machine into a group that people have access through asks for the password; taking one out or a group nobody uses does not. The one-client rule holds for it too.
- **A forgotten machine leaves its groups.** Before, one that came back would have been open again to the people of its old groups.
- **Deleting a group** ends the access given through it.
- Tags are a column of the machine (migration 0019) and grant nothing.
- `favorite_machines` is not sent to desktops: one up to 0.16 would report an unknown name.
- On SQLite there are no groups and tags; the answer says `managed: false`.

Tests: `m14-groups` (13 checks), and `m13-isolation` asks for a group of another organization. A change to a machine's tags or groups gives the machine a new
`rev`, which every client that sees it hears at once; the web then reads the labels again (found by E2E-03). A group without machines tells nobody.

Threat review: who may not manage machines cannot change any of this, and learns of a group only through a machine they see. The audit holds names of groups and tags; no secret.

## Part 2b: the list on the web

A list with one line for each machine, filters by words, group, tag, state and favourites, and a page for each machine with what was on its
card before: facts, rename, merge, forget. Groups and tags are changed there too. Without PostgreSQL the list has favourites and filters, and no groups or tags.

**Not as on the board, because nothing fills it yet:** health, capture, client, enrollment, the number of the registry, and the hosts that desktops
see (they are under "Import from desktops"). They come with the milestone that has the data.

Tests: `labels.spec.ts`; the browser tests `m08-machines` against an SSH server and `m08-mobile` (44 px for a finger); by hand in Chrome on
PostgreSQL: groups, tags, favourites, filters, the password when a machine enters a group with access, a phone's width.

## Part 2c: access to a whole group

"Where" in the dialog of the Access page (board `V2-Web-Grant-Access`): this machine only, or one of the groups it is in. The dialog says how many
machines that opens, and that machines added later are included. The line then shows on every machine of the group, and can be changed or
ended from each. The same three routes take it, with `group_id`; the machine has to be in the group. `nas_admin` is never given to a group.

Tests: `m14-groups` (17 checks), `access.spec.ts`, and by hand in Chrome.

## Part 3a: a repeated request adds one machine

`POST /api/v2/machines` takes an `op_id`. The same request with the same id gives the machine of the first one, also when both are under way at once
(the second hears `busy`). Another request with the id is refused. One that failed added nothing and may be sent again. The web keeps the id
until it has an answer. Test: `m08-machines`, against an SSH server.

## Part 4: SSH servers for the tests of M15

`scripts/m14-ssh-fixtures.sh up <run>` makes four: one that takes only a key, one that takes a password once and then the key that was appended, a
jump host, and one behind it without a port or a way out. Host keys, the account's key and the password are made for the run. `down` removes
all of it by name. `selftest` (12 checks, in CI) shows each promise, that nothing of one run opens another, that a changed host key is
refused, and that no key or password is in the settings or logs of a container (TM-26).

## MACHINE-REGISTRY section 11

| Item | Result |
|---|---|
| 1 created on Android, seen everywhere within 2 s | moved to M15 (#128) with part 3b |
| 2 two edits from the same `rev` | `m08-sync`: one succeeds, the other gets 409 with the current record; `m14-groups` for groups and tags |
| 3 a repeated create | `m08-machines`, part 3a |
| 4 the move of today's data keeps ids, history and sightings | `import-test.sh`, `cutover-test.sh`; on a copy of the owner's database 19 of 19 (`owner-copy-test.sh`, M13) |
| 5 one machine seen from two places gives one record | `m08-machines`: the same server through a desktop and through the Hub is known by its core and can only be linked, not added again. Not with two desktops: the rule is the same, one record for a core, and the database holds it (`machines_core`) |
| 6 forgetting ends access | `m08-machines` (410); its grants end with it, and open terminals ask every 4 s (M14-S6, M14-S8) |
| 7 no key material in answers, events, logs | `m08-machines`: the key of the Hub's ssh is in no answer about machines, no file of the Hub's data and no log line |

Loading, empty and refused states follow the shared boards (`V2-State-Loading-Empty-Offline`, `V2-State-Errors-Denied`) and `V2-Web-Access-Cases`.
