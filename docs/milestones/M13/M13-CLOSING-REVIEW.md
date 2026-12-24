# M13 closing review (2026-12-24)

One independent reviewer read the M13 code at `4b27e120` without running it, briefed on the files and not on our conclusions. It
reported 15 findings. Each was checked against the code before it was accepted; none was wrong.

| # | Finding | Severity | What was done |
|---|---|---|---|
| 1 | Nobody made new monthly partitions: a Hub on PostgreSQL could write no audit event, and with it no sign-in and no revocation, three to four months after its setup | high | fixed: made at every start and every day; the Hub refuses to start when this or the next month is missing. Expiry and the check of the audit chains run daily too |
| 2 | Sign-in limits were asked before the slow check and counted after it, so attempts sent together all passed | high | fixed: an attempt counts from the moment it is taken. A test sends 40 at once: 5 are checked. It was in the released versions too, up to 0.15.0; 0.15.1 fixes it |
| 3 | A move that failed just after closing the old file left no Hub running and said otherwise | medium | fixed, and in the install drill |
| 4 | A PostgreSQL server that stops answering froze the Hub | medium | fixed with time limits on both sides; the drill freezes the server |
| 5 | A second restore of the same backup set could write over the WAL of the first | medium | fixed: a restored server archives where its history begins |
| 6 | Rows without a client column (layouts, sightings, sessions, audit, ...) are visible to a person limited to another client | medium, once a Hub has more people | fixed in 0017: such a row is seen only through a machine, task or entry the person may see, or when it is about themselves. A test refuses a new table without a rule |
| 7 | Taking a person's last client away lets them see all clients | medium, as 6 | fixed in 0017: being limited is stored with the membership; without a client left they see only what has no client |
| 8 | A way back that failed early could leave the Hub stopped | low | fixed |
| 9 | A Hub moved without a backup job could not be upgraded | low | fixed: `install.sh --without-backup` |
| 10 | Restoring a backup brings revoked devices back, without a word | low | the script and the guide say so; it lies in the nature of a restore |
| 11 | A right password without a code left no trace | low | fixed: `login_code_missing` in the audit |
| 12 | The S8 record understated what a terminal in the Hub's container can do | low | corrected; M17 separates the accounts |
| 13 | An owner's grant that was taken away came back with the next change of the machine | low, later | fixed: only a new machine, or one that comes back, gets it |
| 14 | Two changes at the same moment could pass the one-client rule | low, later | fixed with one lock per organization; not tested with two sessions |
| 15 | The start-up check did not know the triggers of 0014 and 0015 | low | fixed in 0016 |

One control was loosened for 1: the Hub's database role may now start the expiry. It takes no argument and removes only what is due; the
role still cannot delete an audit event itself.

**Not read by the reviewer:** the SQLite half of the machine registry's rules, `store/sightings.rs`, `prefs.rs`, the end of approving a pairing on
PostgreSQL, the writing half of `store/audit.rs`, `hubkey.rs`, the web interface and the test scripts.

## Process: a gate that was passed without its signature

`#250` asks for the owner's signature on AR-2 and AR-7 before the merge of the M13 code that changes their premise. PRs #295 to #300 were
merged on 2026-12-23 without it. No release and no install contains or uses that code. No M13 code was merged from
when this was noticed until the owner signed on 2026-12-24 and decided to keep them; #301 followed the signature.

## Evidence for AR-2 and AR-7

- **AR-2** (programs of the same account on a machine can type past the lease): unchanged on desktops. On machines the Hub runs or reaches
  itself, people of one client only can be granted access; the database refuses the rest (S10, 16 tests). A Hub still has one person.
- **AR-7** (a local process can choose the client address): the services M13 adds are PostgreSQL and the backup job. The backup job has no
  network. PostgreSQL is on a second network that the Hub joins; its address is trusted only if `OPTERMIX_HUB_TRUSTED_PROXIES` names that
  network, which nothing does. The recommended closing (a Unix socket or mTLS between proxy and Hub) was not built when this review was made (since then: [M13-AR7-PROXY-SOCKET.md](M13-AR7-PROXY-SOCKET.md));
  the owner accepted AR-7 only on the condition that it is, before a release offers PostgreSQL.

## Rows without a client

A machine, task or workspace whose client is empty is still visible to everybody in the organization, limited people too (0003).
That is the meaning of "no client" in the design, not an oversight: whoever limits a person in M14 or M17 must see which machines have
no client. What a limited person sees of other people (now: nobody) is decided there as well.
