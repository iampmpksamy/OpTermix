# M14-S7 (#122): close the machine routes of `/api/v1`

| Step | What | State |
|---|---|---|
| 1 | the web app needs none of them any more | built 2026-12-26 |
| 2 | the test suites move to `/api/v2`; the routes are removed | built 2026-12-26 |

## Step 1

- **New: `DELETE /api/v2/terminals/{core_id}/{address}?confirm=end&op_id=&issued_at=`.** The web app has asked for it since 0.8.0 and fell back
  to `/api/v1`, which knows only the Hub's own core: **"End terminal" did not work for a terminal of a desktop.** It does now, when the
  desktop's own policy allows `end`. A repeat gets the stored answer; a request older than 15 s runs nothing; a lost answer is `202 unknown` and
  is never sent again. It needs the grant `end`; a phone browser confirms the password first; the audit has `terminal.ended`.
- The web app no longer falls back to `/api/v1` for the agents of a machine, ending a terminal and reconnecting an SSH machine.
  `/api/v1` keeps sign-in, setup, sessions, the password and the summary in Settings.

Tests: `m08-sync` (the Hub's own core), `m08-files` (a desktop: refused by its policy, then ended), `m14-rights` (the grant).

## Step 2

- 18 routes and the socket `rea-terminal.v1` are gone from the Hub. `/api/v1` is what is left: health, setup, sign-in, sessions, password and the summary.
- `authz.rs` has no line for them, so its test shows that none is left.
- The Hub still removes a control lease that an older Hub left for a v1 socket when it crashed.
- `e2e`, `lifetime-e2e`, `m08-sync`, `m08-connector`, `m08-security`, `m08-pairing`, `m10-mobile` and the Android device test use `/api/v2`. Files and Git of
  the Hub's own core were tested twice; `m08-files` keeps them. `agents-e2e` (real, signed-in agents, by hand) and the Android device
  test are changed but **not run**.
- **For clients:** the web app comes with the Hub, so it fits. The Android app and the connector never used these routes. A page of 0.16.0 or older that is still
  open must be reloaded once. Own scripts that call them must move to `/api/v2`.
- An API path without a route is a 404 with an error in JSON (found by the 0.17.0 upgrade drill: a `GET` got the page of the web app with a 200). `m14-rights`.

## Threat review

| Threat | Answer |
|---|---|
| Ending somebody else's terminal | the grant `end` in the Hub, the policy switch on the desktop |
| A cross-site request | Origin and CSRF token, checked before anything else; tested for every route |
| A repeated or delayed request ends a new terminal with the old address | op id and time limit; the core does not use an address again while it runs |
| TM-26 secret scan | nothing secret is stored or logged; the audit names the terminal |

Rollback: the previous image; no data changes. An audit entry `terminal.ended` is shown under that name by an older Hub.
