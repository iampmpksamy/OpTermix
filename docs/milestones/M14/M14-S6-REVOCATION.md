# M14-S6 (#121): a revocation reaches open sockets within 5 seconds

Target (OD-10): 5 s for 99 of 100, 30 s at most.

| What ends | How an open socket hears of it | Measured 2026-12-26 |
|---|---|---|
| A browser's session | it asks every 4 s (it was 30 s) | 50 sockets of two sessions: the revoked one's 25 after 3.3 to 3.5 s; the other's 25 stayed open |
| A phone or tablet | told at once | 12 ms |
| A desktop | its link closes at once, and with it every terminal on it | `m08-connector`, `m08-security` |
| A machine grant, a role, a membership | terminals and the live connection ask every 4 s (S8, S3) | 3.8 to 4.0 s |
| A machine | its grants end with it; the same check | as above |

The new question is a read of one row and does not count as activity, so an open page still does not keep a session alive (TM-12).

## Acceptance of #121

| Criterion | Result |
|---|---|
| CONTROL-PLANE 11.3: 50 sockets, two principals; grant, membership, device, session and machine revoked in turn | met for one person with two sessions and for each kind above. **Open: the same with two people**, one of them untouched by the other's grant and membership. A Hub cannot have a second person before M17 |
| Threat review, TM-26 secret scan | below |

## Threat review

| Threat | Answer |
|---|---|
| A stolen browser session goes on in an open socket | 5 s after it was ended in Settings |
| The checks slow the Hub down | one short read per socket every 4 s; at most 64 live connections and 32 terminals |
| TM-26 secret scan | nothing new is stored or logged |

Rollback: revert the change; no data is touched.
