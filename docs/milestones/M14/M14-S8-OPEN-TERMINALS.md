# M14-S8 (#123): grants on open terminals, Files and Git

The gate of S1 checks a request once. A terminal stays open for hours, so it asks again.

- When a terminal opens, `view` is needed; `control` too for typing. Without it the person watches and is told `not_permitted`. A take inside
  the open terminal needs it as well.
- Every 4 s an open terminal asks the database for the person's rights. Without `control` it gives control back and only watches; without
  `view` it closes with 4403. The same for a terminal of a desktop, whose connector keeps its own policy besides.
- If the database does not answer, an open terminal goes on for at most 24 s and then closes. A new one does not open.
- Files and Git are single requests, checked by the gate each time: a write needs `files_write`, a stage or commit `commit`.
- A Hub on SQLite has one owner and no grants: it asks nothing.

The cost is one short read of the database every 4 s for each open terminal.

## Acceptance of #123

| Criterion | Tests |
|---|---|
| A stream opened past a revoked grant is closed | `stream-grants.mjs` in the suites `sync` (Hub) and `security` (desktop) on PostgreSQL: 5 checks each. Local run 2026-12-26: closed after 3.9 s |
| A write without `files_write` is refused | `m14-rights` |
| Threat review, TM-26 secret scan | below |

## Threat review

| Threat | Answer |
|---|---|
| Typing goes on after the right to it ended | refused in the Hub as soon as it knows, before the lease or the desktop has answered; tested by what the shell really ran |
| Control cannot be given back (the core does not answer) | the socket is closed |
| Somebody silences the database to keep a terminal | 24 s at most, under the 30 s of OD-10 |
| What was shown before the revocation | stays on the person's screen; nothing can take that back |
| TM-26 secret scan | nothing new is stored or logged |

The live connection of the lists and an ended membership followed in #118 (S3). Left for #121 (S6): an ended session, which still takes up to 30 s.

Rollback: revert the change; no data is touched.
