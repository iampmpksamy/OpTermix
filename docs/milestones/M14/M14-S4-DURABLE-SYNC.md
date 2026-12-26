# M14-S4 (#119): durable sync

**State 2026-12-26: two of the five points checked; nothing is built yet. The scope waits for the owner (below).**

| SYNC-ENGINE section 14 | State |
|---|---|
| 1 after a Hub restart a client gets only what it missed | open: today it gets a snapshot, correct and complete |
| 2 a cursor that is too old gets `resync` and a snapshot; no event is applied twice | the behaviour exists and is tested (`m08-sync`, `bus.rs`); with a durable log it has to be shown again |
| 5 edits made offline are sent after the reconnect, conflicts are shown | open: no client has such a queue |
| 6 typed input, a prompt or a commit made while disconnected never runs later | web: met (`m08-replay.spec.ts`). Desktop and Android: E2E-21 (#230) |
| 7 an unmodified 0.12.0 web app works with the new Hub | **met**: the web app out of the 0.12.0 image, served by the Hub of `47c9c3c8`: 9 of 9 browser tests (terminals, take and release, replay, files, commit, sessions, layouts), Chrome, local run |

## What the owner has to decide

The design asks for a log of events in PostgreSQL and for edit queues in the apps. Since #118 a person who does not see everything has event
numbers of their own per connection; a durable log would need another numbering for them, or a change in every app.

- **A: leave both out for now.** After a break every app goes on getting a fresh snapshot, as today. Nothing is lost or shown twice. Edits
  need a connection, as today. The log comes when something needs it (tasks and approvals, M22), the queues with the apps (M25).
- **B: build both now**, as designed: about 5 points, more writing in the database, and changes in the web and Android apps.
