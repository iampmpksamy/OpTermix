# M14-S5 (#120): the machine registry

**State 2026-12-26: part 1 of the slice.** Built in parts, because it touches every app.

| Part | State |
|---|---|
| 1. Pairing with 128-bit fingerprints (Q11, Q14) | built, below |
| 2. Groups, tags, favourites and the list with filters (board `V2-Web-Machine-Registry`) | open |
| 3. Adding a machine with an `op_id`, and from Android and the desktop (boards `V2-Android-Add-Machine`, `V2-Win-Add-Machine-Import-Key`) | open; the credential steps on these boards are M15 |
| 4. SSH fixtures for M15 | open |

## Part 1: what two screens show

8 groups of 4 characters, 128 bits of the SHA-256 of the key, on the web, the desktop and Android. How old and new fit together is in
`docs/DEVICE-PAIRING.md`: the first 4 groups are what was shown before, and nothing that an older app checks has changed.

| Criterion of #120 | Result |
|---|---|
| A pairing whose key differs from the pinned key fails even when the displayed groups match | `m14-grants`: the database is told that two desktops and two phones have the same fingerprint; each is still let in only with its own key |
| Older apps and Hubs | the short fingerprint stays on the wire; the pairing link of a new Hub is read by an older app, and the other way round (`links.json`, shared by web and Android) |

**Not tested:** the new screens on the phone and the tablet; Android is compiled and its unit tests run. An approval by comparing with an older app stays at 64 bits, which only an update of that app changes.

Threat review: nothing is accepted that was refused before. TM-26: a fingerprint is public; no key or secret is added to any answer or log.
