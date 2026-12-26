# M14-S3 (#118): lists and live updates show what a person may see

| Who | Sees |
|---|---|
| Owner, Administrator | the row of every machine; terminals, layouts, leases, agents and questions only where a grant gives `view` |
| Operator, Viewer | machines with a grant that gives `view`, and what is on them |
| Auditor | no machine |
| Not a member any more | nothing: the live connection closes with 4403 |

- `authz::Audience` answers it from one query. It is used for the lists (`machines`, `devices`, `terminals`, `inbox`, `agents`, `runtime`, `sync/status`), the
  snapshot, the replay and every event. An event carries the machine or core it is about; one without that is nobody's.
- **Numbers.** Who sees everything reads the Hub's own `epoch` and `seq`, as always. Everybody else gets an epoch and a `seq` of their
  socket's own, without holes. So the web and Android apps need no change (the web takes a hole for a loss and would ask for a snapshot
  each time), and no number tells that something was left out. After a reconnect such a client gets a snapshot, not the missed events; the durable
  log of #119 (S4) can change that.
- **Changes.** A live connection asks for its audience every 4 s, and at once when it hears of a machine it does not know. When it changed, `resync` and a
  snapshot follow. The design says `delete` events; a snapshot does the same and cannot miss one.
- If the database does not answer, a live connection goes on for at most 24 s and then closes.
- A person's own device stays in their list; the id of a machine they may not see is left out of it.
- On SQLite the one owner sees everything, and nothing is asked.

## Acceptance of #118

| Criterion | Tests |
|---|---|
| SYNC-ENGINE 14.3: nothing of another organization, no event, count or seq | `isolation-test.sh` (snapshot and lists); the numbers: `a_narrowed_socket_has_numbers_of_its_own` |
| CONTROL-PLANE 11.4: no row, count or snapshot entry of a machine without a grant | `stream-grants.mjs` on PostgreSQL, in `sync` (7 checks) and `security` (6 checks, a desktop) |
| WEBSOCKET-CONTRACTS 11.3: an audience test per topic, no trace in `seq` | the unit test above covers machines, terminals, leases, inbox and preferences |
| Threat review, TM-26 secret scan | below |

## Threat review

| Threat | Answer |
|---|---|
| A new kind of event is sent to everybody | the topic list in `bus.rs` has no default case: a new topic does not compile until it says whom it is about |
| An inbox item is published without its core | it is about nobody and nobody but a full audience gets it; tested |
| Holes in the numbers tell of hidden work | none; tested |
| What was shown before the grant ended | stays with the person; the app replaces its state with the next snapshot |
| Many live connections load the database | one short query per connection every 4 s; at most 64 connections |
| TM-26 secret scan | nothing new is stored or logged |

Rollback: revert the change; no data is touched.
