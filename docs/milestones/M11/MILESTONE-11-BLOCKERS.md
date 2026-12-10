# Milestone 11: blockers, risks and open questions

**Status (stage G, 2026-12-10T20:17Z UTC): B1, B2 and B3 remain BLOCKED; Q7-Q13 open; Milestone 11 is PARTIALLY COMPLETE ([MILESTONE-11-ACCEPTANCE.md](MILESTONE-11-ACCEPTANCE.md)); Q14 and two stage F proofs not executed are in [MILESTONE-11-HANDOVER.md](MILESTONE-11-HANDOVER.md) section 4.** A mandatory artifact or test that cannot be produced is listed here as BLOCKED and stays that way
until it is produced. Risks and questions are listed so that nothing is decided silently.

## Blocked

| # | Item | Why | What unblocks it |
|---|---|---|---|
| B1 | herdr-core 0.1.23 execution tests T1-T6, W1 (PATH, lifecycle, session continuity, agent recovery with resume off, protocol compatibility, rollback, Windows signature validity) | OD-12: an unsigned upstream binary never runs on the production host, and this host has no VM | a disposable VM or separate staging machine; the plan is in [evidence/stageF-core/CORE-0.1.23-VERIFICATION.md](evidence/stageF-core/CORE-0.1.23-VERIFICATION.md) |
| B2 | Reproducible build comparison of herdr-core 0.1.23 (R1) | heavy build, needs the ghostty submodule and pinned toolchains; out of scope on this host | the same VM, or a CI job |
| B3 | Rendering the Mermaid diagrams (the Mermaid blocks in design/*.md plus system-map.mmd) | no Mermaid renderer is installed on this host; fetching the mermaid library from a CDN and running it was refused by this session's safety check, so the diagrams are structure-checked only and appear as source in SYSTEM-MAP-v2.pdf | the owner allows fetching a pinned mermaid release (or installing `@mermaid-js/mermaid-cli`) for rendering only |

## New risks found in stage F

| # | Risk | Evidence | Consequence |
|---|---|---|---|
| R6 | **herdr-core 0.1.23 has no switch to turn OSC 7577 resume off.** Resume runs when a kept terminal is recovered; it is disabled only when the core runs as root or another effective user, or its state folder is not private | upstream `crates/herdr-core/src/resume.rs:19-33`, `kept.rs:103-108` (read from the v0.1.23 source) | OD-12 requires resume off by default: adopting 0.1.23 needs an OpTermix measure (for example not keeping Hub-started terminals, or an environment that leaves the resume token empty) or an upstream change, proven by test T4 before M12 ships it |
| R7 | **0.1.23 changes PATH order on an implicit core start**: login shell PATH first, the caller's folders last; on Windows the caller's PATH is dropped | upstream `platform/unix_login.rs:92`, `:139-157`; `platform/mod.rs:128-169` | the bundled `hc` can lose to another `hc` earlier on PATH; M12 must start the core explicitly with an allow-listed environment (EXECUTION-PLANE.md) and prove it with test T1 |

## Risks to the milestone's own acceptance list

| # | Item | Why it is at risk | What will be done |
|---|---|---|---|
| R1 | "Editable FigCraft artifact produced and validated" | The repository has `design/build-figcraft.py` and two `.figcraft` files from 0.8.0. Whether the current FigCraft tooling can reopen a generated file on this host has not been checked in this milestone | Stage E checks the tool's real format and reopens the result; if that cannot be done here, the export is marked BLOCKED and editable sources are delivered instead, as the master prompt allows |
| R2 | "Complete UI/UX v2" for eight platforms and about 36 screens | About 290 frames if every screen is drawn for every platform. macOS, iOS and Wear OS have no app yet | Stage E draws the design system and every new screen for the platforms that exist, adapts each to phone and tablet, and draws macOS, iOS and Wear OS where their layout differs; what is not drawn is listed, not implied |
| R3 | "Herdr Core 0.1.22 versus 0.1.23 comparison", with tests | Depends on what upstream publishes and on whether a candidate binary's integrity can be verified before it is run | Stage B reads; stage F runs a candidate only in a sandbox and only if its checksum can be verified. Otherwise the test rows are BLOCKED |
| R4 | PostgreSQL and migration prototypes | This host is the owner's homelab and also runs production containers | Throwaway container, no published port, removed afterwards; fixtures are generated, never a copy of the live database |
| R5 | GitHub milestones, issues and Project 8 | Changing them is outward-facing | Stage G writes the plan and an importable manifest first; GitHub is changed only with the owner's go-ahead |

## Questions for the owner: answered 2026-12-10

All six were answered by the owner on 2026-12-10; the answers are OD-1 to OD-6 in
[design/ARCHITECTURE-DECISIONS.md](../../../design/ARCHITECTURE-DECISIONS.md). The table below keeps the questions as asked.

| # | Question | Default taken until answered |
|---|---|---|
| Q1 | Recording: is anything recorded by default, or only where a recording policy has been turned on for an organization, a machine or a session? | Off by default; a policy turns it on; a visible indicator while recording |
| Q2 | Importing an existing SSH private key into the vault: wanted from the first vault release, or only generated keys first? | Generated keys first; import as a separate, explicitly approved action |
| Q3 | Where does PostgreSQL run for a home installation: inside the same Compose project as the Hub, or an existing server? | Same Compose project, not published outside it |
| Q4 | The master prompt lists "clients" under organizations. Is a client a separate tenant, or a label inside one organization? | A group inside an organization, with its own grants |
| Q5 | May the master prompt itself be committed to this public repository? | No: it stays outside; the repository holds the product vision derived from it |
| Q6 | Session recording: the stage D design records **screen output only** in its first release (typed input is never captured, so typed passwords cannot leak), while master prompt section 17 asks for PTY input and output. Is output-only acceptable for the first release? | Output only; input recording only later, and only if the core exposes the terminal's echo state (design/activity/SESSION-RECORDING.md) |

## Questions raised while applying the owner's decisions (2026-12-11)

Each has a proposal written into the design, marked "owner to confirm"; none is decided.

| # | Question | Proposal in the design |
|---|---|---|
| Q7 | SC-4 ("workspace" is the tenancy level, "space" stays the terminal layout), SC-5 (Mode B relays bytes to allow-listed targets; SSH end to end from the Hub) and SC-6 (connector and headless agent are one library with two modes) are not covered by OD-1..OD-12 | keep them as proposed |
| Q8 | Retention not named by OD-7: other operational activity (terminal lifecycle, file and Git operations, sync conflicts), task artifacts, diagnostic logs; hot and warm boundaries; may the 3-year audit floor be lowered | 5 years; project life + 90 days; 14 days; floor not lowerable below 1 year |
| Q9 | OD-1 personal history "across all authorized machines" against OD-4 isolation, when a machine belongs to an independent client organization | assembled at query time, nothing copied across the boundary; Keep Forever of client content only with that client's authorization |
| Q10 | Is personal-workspace AI prompt text indexed into the knowledge search by default? (Client organizations: off by default) | off until enabled in the personal workspace |
| Q11 | OD-10 names 128 bits for machine enrollment; also for device pairing, and from which release? | yes, from the release that changes the pairing screens (M14 or M16) |
| Q12 | Emergency access: must the Organization Owner approve, or may only see it afterwards? | reason, step-up, time limit, read-only, visible to the Owner and Auditors, no second approver |
| Q13 | The `nas_admin` grant for NAS administrative changes | add it, with approval and step-up |

## Design defects found by the stage F PostgreSQL prototype (2026-12-10)

All 15 prototype checks passed with the corrections below applied in the prototype; the design
files must carry the same corrections ([evidence/stageF-postgres/POSTGRES-PROTOTYPE-RESULTS.md](evidence/stageF-postgres/POSTGRES-PROTOTYPE-RESULTS.md)).

| # | Defect | Fix shown in the prototype |
|---|---|---|
| F1 | Plain foreign keys let a session of organization A reference a row of organization B (foreign-key checks ignore row-level security), and the error reveals whether an id exists in another tenant | composite `(id, organization_id)` keys on every tenant-owned reference |
| F2 | GIN indexes for JSONB and full-text search are not used by the application role under row-level security (operators not LEAKPROOF): 86 ms against 0.4 ms on the same query | to be measured and a pattern chosen in M13/M18 (for example security-barrier functions, or filtering on indexed tenant columns first) |
| F3 | The event de-duplication key cannot be unique on the partitioned table, and without `organization_id` another tenant's events were dropped as duplicates | key in an unpartitioned receipt table, with `organization_id`; stream names bound to the authenticated emitter |
| F4 | Today's id validator accepts 26-character ids whose first character is 8 to z (130 bits), which cannot map losslessly to a uuid | the importer refuses them (`E_ID_OVERFLOW`); M13 must check that no live id has such a first character |
| F5 | Smaller: the `workspaces` statement does not parse; `current_setting(...)::uuid` fails on a pooled connection ('' after a transaction); `clock_skew_ms int` overflows past 24.8 days; row-level security trusts the context the Hub sets, so an Instance Administrator with no membership saw rows once context was set | fixed in the prototype SQL; the last point means the Hub must never set an organization context for a caller without a membership or an audited emergency access (OD-9) |


## Question raised in stage E (2026-12-11)

| # | Question | Today |
|---|---|---|
| Q14 | How is a Mode A (Hub SSH) host key shown for comparison: the 128-bit grouped hex of OD-10, the OpenSSH `SHA256:` base64 form people know, or both side by side (as the v2 boards draw it)? | today the web shows `SHA256:` plus a 4x4 grid (`gateway/src/hostkey.rs:12-14`) |
