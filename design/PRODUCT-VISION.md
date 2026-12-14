# OpTermix product vision

Written 2026-12-10 for Milestone 11, stage C. Source: the owner's Milestone 11 master prompt,
which stays outside this repository (owner decision OD-5, answering Q5 in
[../docs/milestones/M11/MILESTONE-11-BLOCKERS.md](../docs/milestones/M11/MILESTONE-11-BLOCKERS.md)).
OD-5 keeps the master prompt itself private; it does not exclude authorized AI prompt history
from the product database, which is a required feature.
It is paraphrased here and cited as "master prompt section N". Where an earlier rule of this
project is replaced, the register is [ARCHITECTURE-DECISIONS.md](ARCHITECTURE-DECISIONS.md)
(SD-1 to SD-9, the stage C decisions SC-1 to SC-8, and the owner decisions OD-1 to OD-12 of
2026-12-10, which supersede any conflicting proposal).

This file says what the product is meant to become. It is not a statement of what is built. What
is built today, with evidence, is in [audit/FEATURE-EVIDENCE-MATRIX.md](audit/FEATURE-EVIDENCE-MATRIX.md)
and [audit/PLATFORM-PARITY-MATRIX.md](audit/PLATFORM-PARITY-MATRIX.md). The target design is in
[system-map/TO-BE.md](system-map/TO-BE.md) and the distance between the two in
[system-map/GAP-ANALYSIS.md](system-map/GAP-ANALYSIS.md).

## 1. The product

**OpTermix**. Tagline: **One Terminal. Infinite Agents. Anywhere.** (master prompt, title).

OpTermix is a self-hosted system for managing machines and AI coding agents from many devices.
One person or one team installs a Hub once. Every machine they are allowed to use, every terminal
on those machines, every agent and every recorded technical activity is then reachable from any of
their devices, and searchable later (master prompt section 2).

OpTermix is its own product. Herdr is the upstream technology it is built on (the terminal runtime
`herdr-core` and the desktop fork base), not its identity (master prompt section 2; upstream
status in [upstream/HERDR-CORE-COMPARISON.md](upstream/HERDR-CORE-COMPARISON.md) and
[upstream/HERDR-DESKTOP-COMPARISON.md](upstream/HERDR-DESKTOP-COMPARISON.md); licence duties in
[branding/LICENSE-ATTRIBUTION.md](branding/LICENSE-ATTRIBUTION.md)).

## 2. Principles

The owner's six principles (master prompt section 2), and what each one means in practice:

| Principle | Meaning |
|---|---|
| Self-host once | One Hub, run by the owner on their own hardware (Docker, CasaOS, a VPS or a homelab). No outside service is required to use it (master prompt sections 2, 26) |
| Connect from anywhere | Any supported client enters the Hub's address, proves who it is, and sees everything it is authorized for (master prompt section 2) |
| Add a machine once | A machine is registered on the Hub, not on the device that added it. It is not tied to that device (master prompt sections 2, 11) |
| Access it everywhere | Every authorized device of every authorized person reaches that machine, its terminals and its agents (master prompt sections 2, 11) |
| Record authorized activities | Who did what, from which device, on which machine, for which client and project, with what result: recorded by explicit policy, never covertly (master prompt sections 16, 17) |
| Remember technical work | Recorded activity becomes searchable, source-linked knowledge: past fixes, commands, prompts and their outcomes (master prompt section 22) |

## 3. Supported clients and their roles

| Client | Role in the product | Today (0.12.0) |
|---|---|---|
| Web app (Angular, served by the Hub) | Full workspace and administration: machines, terminals, agents, workflows, approvals, activity, search, organization and user management; an organization switcher in every app (OD-4) | ships ([audit/PLATFORM-PARITY-MATRIX.md](audit/PLATFORM-PARITY-MATRIX.md):44); one owner account only ([audit/TECHNICAL-DEBT.md](audit/TECHNICAL-DEBT.md):42) |
| Windows and Linux desktop apps (Rust, GPUI, Ghostty) | Native terminal workspace; works without a Hub in local mode; can also be an execution machine through its connector | ship, unsigned ([audit/PLATFORM-PARITY-MATRIX.md](audit/PLATFORM-PARITY-MATRIX.md):45-46) |
| macOS app | Same role as the other desktop apps | nothing exists (same file:47) |
| Android phone (Kotlin, Compose) | Monitor, take control of a terminal, receive "needs you" notifications, decide scoped approvals | ships, sideloaded (same file:48) |
| Tablet (Android now, iPad later) | A layout made for the larger screen, not a stretched phone (master prompt section 24) | same APK with a side rail (same file:49) |
| iOS app | Same role as the Android phone app | nothing exists (same file:50) |
| Wear OS companion | Notifications, status, supported usage counters, carefully scoped approvals; no terminal (master prompt section 24) | nothing exists (same file:51) |
| Headless machine agent (`optermix-agent`) | Runs on a server or NAS with no person at it; connects out to the Hub; no user interface | nothing exists (same file:52) |
| CLI (`opx`) | Scripted access for a person, under the same authorization as the apps (master prompt section 8) | nothing exists ([branding/BRAND-MIGRATION-PLAN.md](branding/BRAND-MIGRATION-PLAN.md):177-183) |

A user device (something a person holds) and an execution machine (something that runs
terminals) are different things with different identities, even when one desktop is both
(master prompt section 11; decision SC-6).

## 4. What the Hub is authoritative for, and what stays on execution machines

The Hub is the source of truth for (master prompt sections 2, 11; decision SD-6):

- people, organizations, clients, workspaces, projects, memberships, roles and machine grants.
  A client is either a group inside an organization or, preferred where it needs its own users,
  permissions, infrastructure and history, an independent client organization with its own
  isolated tenant boundary (OD-4). One authorized operator switches between permitted
  organizations from every app; no client's data is exposed to another;
- the device registry (paired user devices) and the machine registry (enrolled machines, their
  connection methods, credential references, health and last-seen state);
- the encrypted SSH credential vault (decision SD-3);
- policies: recording, retention, approval and connector policies;
- synchronization state: versioned records, event log, cursors, deletion tombstones;
- activity metadata and the security audit record, once received from devices and machines;
- orchestration state: tasks, workflow runs, approvals, attempts;
- the knowledge index built from recorded activity.

Each execution machine stays the authority for (master prompt section 2; decision SD-6):

- live terminal processes, their screens and their layout on that machine's core;
- who holds control of a terminal right now (the control lease);
- the machine's own consent switches: what the Hub may make it do. They are the last word;
- AI provider logins, which stay on the machine that runs the agent (master prompt section 19);
- events not yet acknowledged by the Hub, in a local durable queue.

## 5. Non-negotiable rules

These hold in every milestone and every client. A design that breaks one is wrong, whatever else
it achieves.

1. **Nothing is replayed.** Typed input, agent prompts, approval decisions, file writes, Git
   commits and destructive commands are never queued for later or re-sent after a reconnection.
   A record of something that happened is history, never a queue to execute (master prompt
   sections 11, 17, 19). The rule is already enforced for input today
   ([audit/FEATURE-EVIDENCE-MATRIX.md](audit/FEATURE-EVIDENCE-MATRIX.md):154).
2. **No secret leaves its boundary.** User credentials, device keys, machine keys, SSH
   credentials, AI provider credentials and Hub keys are separate kinds, each kept where it
   belongs. Raw private keys are never sent to client devices and never appear in an API answer,
   front-end state, log, activity record, recording index, embedding or export (master prompt
   section 12).
3. **Nothing destructive.** No rewrite, no database reset, no volume removal, no force-push, no
   change to a production server without the owner's authorization. Existing identities, paired
   devices, sessions and volumes are preserved through every migration (master prompt sections 4,
   8, 15).
4. **Evidence before "done".** A feature is complete only when a named test or recorded evidence
   shows it working. A screen, a route, a table or a document is not proof. A blocked test stays
   BLOCKED (master prompt sections 1, 31).
5. **Authorization is a chain, not a role.** Identity, membership, role, machine grant, device
   capability, the machine's own policy and the control lease are all checked. A denied person
   sees no metadata, counts, output or search results of what they may not reach. Revoking access
   ends active access, not only future sign-ins (master prompt section 21).
6. **Recording only by policy, never covert.** Structured activity and full terminal recording
   are separate (OD-1). Security audit metadata is always on. Structured command history and AI
   prompt and task history are on **after an explicit workspace setup authorization**. Full
   terminal session recording is off by default and, in its first release, output-only (OD-6).
   Raw keystroke logging is off; recording of authentication input is prohibited. Client machines
   are recorded only through authorized client-specific policies. Policies exist at workspace,
   client, machine and session level, with a visible indicator. The owner's personal workspace
   offers long-term history across all authorized machines (OD-1, OD-7). Passwords, keys and
   tokens are not intentionally recorded; redaction runs before indexing or export; the limits of capture and of
   redaction are stated, never hidden (master prompt section 17; decision SD-2).
7. **Uncertain means look first.** When the outcome of a remote action is unknown, the machine's
   state is checked before any retry. Exactly-once execution is not promised (master prompt
   section 19).
8. **Retrieved text is data, not instructions.** Content from repositories, logs, AI answers and
   knowledge entries never becomes an action without policy validation (master prompt section 27).
9. **Generated is labelled as generated.** A summary or journal keeps links to its source events
   and is shown apart from verified execution evidence (master prompt section 22).

## 6. Explicitly out of scope

| Out of scope | Source |
|---|---|
| Covert deployment, hidden persistence, monitoring without the client's explicit authorization | master prompt section 13 |
| Unrestricted remote administration: open root access or an open Docker socket for the Hub | master prompt sections 13, 20 |
| Indexing client file contents into knowledge automatically; storing whole NAS contents in the database | master prompt sections 14, 20 |
| Capturing every external command or every secret reliably; inferring commands from screen text | master prompt sections 16, 17 |
| Exactly-once execution of arbitrary remote commands | master prompt section 19 |
| Inventing provider APIs, quotas or capabilities an AI tool does not publish | master prompt section 19 |
| Arbitrary command execution through the knowledge or MCP interfaces (read-only by default) | master prompt section 22 |
| Replacing Angular, Rust, GPUI, Kotlin, Ghostty or xterm.js; adding React, Flutter, Electron, Tauri or NestJS by preference | master prompt sections 4, 6 |
| Redis, Kubernetes or Elasticsearch without a measured need; microservices by default | master prompt sections 6, 10, 26; decision SD-7 |
| Renaming wire protocols, signed contexts or key-store ids for branding alone; renaming user-owned folders or repositories | master prompt section 8; [branding/BRAND-MIGRATION-PLAN.md](branding/BRAND-MIGRATION-PLAN.md):177-183 |
| Floating `latest` upstream versions in production; automatic merge of upstream changes | master prompt section 9 |
| Publishing the database, workers or management ports to the network | master prompt section 26 |
| A hosted service run by the project: the requirements describe a self-hosted product only | master prompt section 2 |

## 7. How the product gets there

The roadmap of master prompt section 29 runs from M12 to M30 in six phases: runtime and
foundation, centralized ecosystem, activity intelligence, agent orchestration, cross-platform
clients, production engineering. The owner fixed the order of the security-relevant milestones
(OD-8): M13 PostgreSQL, tenant identities, database-level isolation, minimum tamper-evident audit
chain and encrypted backup foundation; M14 authorization engine and authorization-aware sync; M15
SSH vault with key import and passwordless SSH; M16 connector relay and standalone machine
enrollment; M17 multi-user management and client workspace administration; M18 advanced activity
intelligence; M19 command auditing and terminal session recording; M28 final security hardening
and disaster-recovery validation. Milestones M01 to M10 and their records stay as they are
(decision SD-8). The dependency check of that roadmap, with a proposed reordering, is in
[system-map/GAP-ANALYSIS.md](system-map/GAP-ANALYSIS.md) section 2.
