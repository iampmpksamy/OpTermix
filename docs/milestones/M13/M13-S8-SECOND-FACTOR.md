# M13-S8 (#113): a second factor and recovery codes

An authenticator app (TOTP) beside the password. **Only a Hub on PostgreSQL has it**, and no install is on PostgreSQL yet. It is off
until the owner sets it up in Settings › Account.

## What it does

- Signing in, confirming the password (also on a phone's signed step-up) and changing the password need a code. A wrong password never
  learns that a code is wanted.
- Turning it on needs a step-up and a first right code. Then ten recovery codes are shown once, and every other browser signs in again.
- A code works once. Wrong codes count toward the same limits as wrong passwords.
- **Phone lost:** a recovery code, also once each. **Codes lost too:** `optermix-hub recovery-file` in the Hub's container writes a file
  into the data folder. Its content counts as the code of one sign-in, with the password, within an hour, and turns the factor off.

## Choices

| Question | Choice | Why |
|---|---|---|
| Parameters | SHA-1, 6 digits, 30 s, one step before or after | what every authenticator app supports (RFC 6238) |
| Key that seals the app's secret | made from `hub.key` (HKDF-SHA256), AES-256-GCM, bound to its row | outside the database, and the encrypted copy of `hub.key` is all a restore needs |
| Recovery codes | ten of 80 random bits, stored as SHA-256 | long enough that a slow hash adds nothing |
| SQLite | no second factor | the previous releases have no place for it, and a way back must stay possible |
| Way back to SQLite | refused while it is on | there the password alone would sign in again |
| Phones already paired | go on working | they sign each request with a key inside the device; only their step-up asks for the code |

`ring` is a direct dependency now; it was in the build already.

## Acceptance

| Criterion | Result |
|---|---|
| Enrolment, loss and recovery tested, audited | met for the one person a Hub has: `scripts/m13/factor-test.sh`, 19 pass, with codes made by independent code; storage and crypto tests; web tests; the whole path once by hand in a browser (2026-12-24). **"Per role" waits for more people (M17)** |
| Threat review, TM-26 secret scan | below; a full dump and the log hold neither the secret nor a recovery code |

| Threat | Answer |
|---|---|
| Stolen database | the secret is sealed, recovery codes are hashes; the key is not in the database |
| Stolen database **and** `hub.key` | codes can be made; the password is still needed |
| A code seen while it is typed | it is used up in the transaction that accepts it |
| Password and code phished together | not stopped (THREAT-MODEL residual); passkeys come with M17 |
| A sealed secret moved to another person's row | does not open |
| Somebody with a terminal in the Hub's container | **not stopped.** They can read `/data`: the database address and `hub.key`. With those they can change the database as the Hub does, the password and the second factor included. It was the same with `gateway.db`. Terminals under another account than the Hub's would end it (M17) |
| A password somebody knows, tried without a code | refused, and written to the audit as `login_code_missing` |
| Turned off unnoticed | needs password and code; audit and security journal |

## Open

- The step-up for **emergency access** (#108): a session now records which factor was shown and when, as the database asks. The routes
  come with the first Hub that has more than one person.
- An existing step-up stays valid for its ten minutes when the factor is turned on.
- The Android app has no step-up screen, so nothing changed there.

Rollback: turn it off, then move back as before.
