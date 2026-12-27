# OpTermix roadmap v2: milestones M12 to M30

Written 2026-12-11 for Milestone 11, stage G, as a PROPOSAL for the owner. **Status: ACCEPTED by the owner on 2026-12-11 as the development baseline for M12 to M30 (owner decision OC-19), with the owner's corrections of 2026-12-11 applied (section 8, changes 10 to 26; section 10).**
**Nothing in M12 to M30 is built; every feature named below is DESIGN ONLY or NOT IMPLEMENTED today.** Accepting this roadmap accepts no residual risk (section 3, rule 8). M12 starts only after the M11 pull request is merged and the owner separately authorizes M12. No test was run
for this file. Where a recorded result is cited, its date and source are given.

Sources, in order of precedence:

1. The owner decisions OD-1 to OD-12 of 2026-12-10, approved
   ([ARCHITECTURE-DECISIONS.md](ARCHITECTURE-DECISIONS.md):68-81). **OD-8 sets the order**
   (`ARCHITECTURE-DECISIONS.md:77`); it confirms the reordering of
   [system-map/GAP-ANALYSIS.md](system-map/GAP-ANALYSIS.md):128-155.
2. The owner's master prompt (kept outside the repository, OD-5, `ARCHITECTURE-DECISIONS.md:74`):
   section 29 (milestone names and phases), section 32 (the 30 end-to-end acceptance tests),
   section 28 (issue content and workflow), section 27 (security in every milestone).
3. The module list of [system-map/TO-BE.md](system-map/TO-BE.md) (ids C1 to X5, `TO-BE.md:97-172`)
   and the gap per module with its target milestone (`GAP-ANALYSIS.md:30-102`).
4. The acceptance-criteria sections of the stage D design files (cited per milestone below).
5. Blockers, risks, defects and open questions: [../docs/milestones/M11/MILESTONE-11-BLOCKERS.md](../docs/milestones/M11/MILESTONE-11-BLOCKERS.md)
   (B1-B3 `:10-12`, R6-R7 `:18-19`, Q7-Q13 `:51-57`, F1-F5 `:66-70`).
6. Security per milestone: [security/THREAT-MODEL.md](security/THREAT-MODEL.md) section 9
   (`:361-384`), accepted risks (`:321-339`), controls of section 27 (`:341-359`).
7. Upstream and branding: [upstream/UPSTREAM-INTEGRATION-PLAN.md](upstream/UPSTREAM-INTEGRATION-PLAN.md),
   [branding/BRAND-MIGRATION-PLAN.md](branding/BRAND-MIGRATION-PLAN.md).

The GitHub side of this roadmap (milestone objects, issues, Project 8 workflow) is in
[../docs/milestones/M11/GITHUB-PLAN.md](../docs/milestones/M11/GITHUB-PLAN.md) and the importable
[../docs/milestones/M11/github-issue-manifest.json](../docs/milestones/M11/github-issue-manifest.json).

## 1. History and the current milestone

| Milestones | State | Record |
|---|---|---|
| M00 to M10 | **History. Not rewritten here.** Outcomes, partial gates and numbering changes are as recorded | [../docs/MASTER-ROADMAP.md](../docs/MASTER-ROADMAP.md) (table `:45-61`, numbering history `:63-65`) |
| M10 Android | released as 0.10.0, 0.11.0 and 0.12.0; 0.12.0 published 2026-12-10 and the live Hub upgraded (recorded 2026-12-10, `docs/MILESTONE-10-PLAN.md:882-896`) | `docs/MILESTONE-10-PLAN.md` |
| **M11** | **This milestone**: architecture reconciliation, artifact-first design, upstream and branding audit. Audit and design only. Accepted by the owner on 2026-12-11 as PARTIALLY COMPLETE (OC-5): B1 and B2 stay BLOCKED and carry forward as M12-S4 release gates; B3 is CLOSED | [../docs/milestones/M11/MILESTONE-11-PLAN.md](../docs/milestones/M11/MILESTONE-11-PLAN.md) |
| M12 to M30 | this file | — |

The roadmap rows "11 OpTermix Wear", "12 iOS", "13 Customization", "14-15 Launch" of
`docs/MASTER-ROADMAP.md:58-61` are superseded by SD-8 (`ARCHITECTURE-DECISIONS.md:22`): Wear OS
becomes M27, iOS part of M25, customization part of M24, launch part of M30. `MASTER-ROADMAP.md`
itself is not edited by this milestone.

## 2. Phases and milestones

Module ids are those of `TO-BE.md` section 2. Sizes use the scale of `GAP-ANALYSIS.md:26-28`
(S, M, L, XL). Titles follow master prompt section 29, adjusted where OD-8 moves work (marked †).

| Phase | Milestone | Title | Main TO-BE modules | Size |
|---|---|---|---|---|
| 1 Architecture and runtime foundation | M11 | Master architecture reconciliation, artifact-first design and upstream audit | (documents) | — |
| | M12 | Upstream runtime integration, backend rebranding and compatibility migration | E1, C10, X5 (name), CI | L |
| | M13 † | PostgreSQL migration, identity and tenant data foundation, minimal tamper-evident audit, encrypted backups | C1, C2, C4 (mapping), D2 (minimal), D6 (audit, pairing), D7, K1 (schema fields) | XL |
| 2 Centralized ecosystem | M14 † | Authorization engine, universal machine registry and authorization-aware synchronization | C3, C5, C8, E2 (grants), E6 (grants) | XL |
| | M15 | SSH credential vault and passwordless access | C7, E3 | L |
| | M16 † | Connector relay, headless machine enrollment and event envelope v1 | C6, E4, E5, D1 (envelope, ingestion) | XL |
| | M17 † | Multi-user management, invitations and client workspace administration | C1 (passkeys), C2 (invitations, switcher), C4 (per person), C9, C10 (admin API) | L |
| 3 Activity intelligence | M18 | Centralized event store and security audit engine | D1 (catalogue), D2 (full), D3, D6 (activity), E6 (events) | L |
| | M19 | Command auditing and terminal session recording | E8, D4, D5, C9 (recording policies), object storage | XL |
| | M20 | NAS management and infrastructure observability | E9 | L |
| 4 AI agent orchestration | M21 | Provider adapters, AI prompt history and usage capture | O1, E7 | XL |
| | M22 † | Distributed task scheduling, agent delegation, workflow DAG and approval core | O2, O3, O4 (DAG), O5 (leases), O6 (core) | XL |
| | M23 | Human approvals, recovery, workflow templates and analytics | O5 (recovery), O4 (templates), O6 (inbox) | L |
| 5 Complete cross-platform ecosystem | M24 | Angular web and Rust desktop integration | X1, X2 (Windows, Linux), X5 (functions) | XL |
| | M25 † | Android, iOS, macOS and tablet feature completion | X3, X2 (macOS) | XL |
| | M26 | OpTermix memory, semantic search, Second Brain and MCP integration | K1-K5 | L |
| | M27 | Wear OS companion and agent monitoring | X4 | L |
| 6 Production engineering | M28 † | Final security hardening, performance and disaster-recovery validation | all (no new fundamental control) | L |
| | M29 | Complete ecosystem integration and acceptance testing | all | L |
| | M30 | Signed production distribution and release | release, signing | L |

† M13: OD-8 adds the tamper-evident audit chain and encrypted backup foundation. M14: OD-8 replaces
the master prompt's "Universal Machine Registry and Durable Synchronization" with the
authorization engine plus the registry and authorization-aware sync. M16: GAP 2.1 adds the event
envelope v1 and ingestion endpoint (`GAP-ANALYSIS.md:138`). M17: the authorization engine moved
out to M14 (`GAP-ANALYSIS.md:139`). M22: the core of the approval service moved in from M23
(`GAP-ANALYSIS.md:142`). M25: Apple developer setup, test signing and a macOS CI runner moved in
(`GAP-ANALYSIS.md:144`). M28: hardening and drills only, no first introductions (OD-8).

## 3. Rules that hold for every milestone

1. **Security is in every milestone.** Each milestone's definition of done carries the work of
   `THREAT-MODEL.md:363-367`: a threat review of its own changes, new threat rows with test ids,
   the TM-26 secret scan over every store it adds, the route and socket list tests extended to its
   routes, blocking scans green, and accepted risks it touches re-signed by the owner. A security
   control is never postponed past the feature that depends on it (OD-8).
2. **Evidence before done.** A slice or milestone closes only with a recorded pass on the release
   tree; a blocked mandatory test stays BLOCKED, never PASS (master prompt section 31).
3. **Nothing destructive.** No migration without a rehearsed rollback on a copy; the live Hub is upgraded only after tests and a backup, with the owner's go-ahead (`UPSTREAM-INTEGRATION-PLAN.md:213-221`).
4. **Test hygiene on the homelab host.** Tests run in sandboxes or throwaway VMs; one heavy job at a time; test shells run with an empty `HISTFILE`; cleanup removes only the named test resources, never a broad prune (OD-12, `ARCHITECTURE-DECISIONS.md:81`); the live container and its data are never a test target.
5. **Identity, authorization, tenant isolation and event contracts arrive when first needed** (master prompt section 29): tenant ids and row-level security in M13, enforcement in M14, the event envelope in M16, the knowledge-node contract in M18 (item 6 of the owner's corrections of 2026-12-11).
6. **Wire names stay.** `rea-sync.v1`, `rea-terminal.v2`, `rea-connector.v1`, `rea-mobile.v1` change only by a new negotiated version, never for branding (SD-5, `ARCHITECTURE-DECISIONS.md:19`; `TO-BE.md:29-32`).
7. **Security-preserving rollback for every later migration** (owner, 2026-12-11; correction item 4). The rollback security gate of `design/database/ROLLBACK-SECURITY.md` section 8 (RG-1 to RG-8, first an M13 gate; scope extended in its section 9) applies to every later milestone that migrates data or schema (M14, M15, M16, M17, M18, M19, M22, M23, M26, and any migrating fix in M28). Before such a release ships and before the live Hub is migrated, a rollback to the previous release must keep every revocation, credential change and restriction made after the upgrade (RG-1, RG-4), refuse a naive restore and a failed replay (RG-2, RG-3), give no other person access (RG-5), journal every security change in its own transaction (RG-6), keep the audit chain verifiable (RG-7) and report ordinary writes (RG-8). Tenant isolation and revocation hold across every database migration. Any FAIL blocks the release.
8. **Architecture approval is not risk acceptance** (owner, 2026-12-11). The approved decisions Q7a to Q14 (section 10.1) accept no residual risk. AR-1, AR-2, AR-3, AR-4, AR-6, AR-7 and AR-8 to AR-11 keep their individual implementation gates (section 4; `THREAT-MODEL.md` section 13) and are reviewed with actual test evidence in the milestone that changes their premise. No real credential is enabled in the central SSH vault until the vault's security gates pass (M15).
9. **Decided inputs.** OD-1 to OD-12 (2026-12-10) and the owner decisions of 2026-12-11 (section 10; `ARCHITECTURE-DECISIONS.md` "Owner decisions of 2026-12-11") are decided. A milestone implements them as worded; it does not reopen them.
10. **Early client integrations are not platform parity** (correction item 7). When a milestone before M24 ships a screen on one or a few clients (add-machine on desktop and Android in M14, vault screens in M15, NAS screens in M20, workflow launch in M22, the approval inbox in M23), that is an early client integration: it is accepted on its own milestone's tests and claims nothing for any other client. Final platform parity is built in M24 (web, Windows, Linux) and M25 (Android, iOS, macOS, tablet; Wear OS in M27) and is claimed only with the M29 evidence of E2E-30.
11. **Verified originating device attribution is kept** (correction item 9). Event envelopes (M16), security audit rows (M13 minimal, M18 full), command records (M19) and task records (M22) keep the verified originating device (`source_device_id`: the device key that signed the request, or the device bound to the session; `EVENT-SCHEMA.md:49`; `ORCHESTRATOR-DESIGN.md:155`) wherever one is available. Where none is verified, the field is `null` with its attribution (for example `local_input`, AI-7); it is never guessed. Machine-reported actor fields stay claims (AR-11). No migration or export drops or rewrites the field.
12. **AI usage figures only where the provider supports them** (correction item 10). Usage counters, reset windows, token usage and usage notifications stay requirements for every client that shows agents (M21, M24, M25, M27). Each is shown only where the provider reports it, with the provider's field name, provider version, time and machine; otherwise the view says "not reported by this provider". Nothing is fabricated, and nothing is estimated without being labelled as an estimate (`ORCHESTRATOR-DESIGN.md` section 20.11; OR-22).
13. **Artifact-first UI design gates** (correction item 11; M11 acceptance gate 24). A screen that is not yet drawn in the UI/UX v2 canvas (`design/ui-ux/v2/README.md`, "What is not drawn") is drawn in the canvas and accepted before its code is written, in the milestone that implements it (mapping in section 10.3). The canvas is the reference; it is never redrawn from the code.
14. **One client per Hub-owned execution machine** (OC-16, owner decision 2026-12-11). Until verified per-person operating-system isolation is implemented, a Hub-owned execution machine is granted to people of one client only, and the grant screen says that `control` there is shared with every other grantee (`CONTROL-PLANE.md:326-328`; AR-2).
15. **NAS capability extensions stay gated** (correction item 12; Q13). A new NAS collector, action or platform needs its authorization (collector authorization for reads; `nas_admin`, step-up authentication and scoped approval for administrative operations) and a recorded validation on each platform version it claims; a platform cell marked UNKNOWN in `NAS-MANAGER.md` section 3 is not built (`NAS-MANAGER.md:23`).

## 4. Gates before a milestone starts

Everything here must be closed (or, where stated, explicitly accepted by the owner in writing)
before the milestone named in column 3 starts, or before the slice named. "Closed" means the
decision or result is recorded in the repository.

| Item | What it is | Must be closed before | Why |
|---|---|---|---|
| M11 acceptance | the owner accepts the M11 reports; the M11 branch is merged by pull request. **Owner, 2026-12-11:** M11 accepted as PARTIALLY COMPLETE (OC-5); one controlled push and one pull request authorized after the pre-push checks (OC-4); the pull request is not merged automatically | M12 | M12 builds on the M11 designs; M12 also needs the owner's separate authorization |
| Owner go-ahead for GitHub (R5) | changing issues, milestones, Project 8 | any GitHub change of this plan | outward-facing (`MILESTONE-11-BLOCKERS.md:29`) |
| **B1** | herdr-core 0.1.23 execution tests T1-T6 and W1 need a disposable VM or staging machine (`MILESTONE-11-BLOCKERS.md:10`; test list `docs/milestones/M11/evidence/stageF-core/CORE-0.1.23-VERIFICATION.md:348-354`). **BLOCKED; an M12-S4 release gate (owner, OC-7, 2026-12-11):** the tests run only in dedicated disposable Linux and Windows staging environments; a normal hosted runner is not approved staging for executing the candidate (OC-8) | **M12-S4 adopts core 0.1.23.** M12 may start and ship on the 0.1.22 lock without it. Also before M22 if task recovery is to use OSC 7577 resume (see section 6) | OD-12 forbids running the unsigned binary on the production host |
| **B2** | reproducible build comparison of 0.1.23 (`MILESTONE-11-BLOCKERS.md:11`). **BLOCKED; an M12-S4 release gate (owner, OC-7 and OC-8, 2026-12-11):** it may run in ephemeral, secret-free CI (source build and provenance verification; no candidate binary is executed there). B2 provenance requirements are not waived | M12 ships 0.1.23. The earlier route "or the owner accepts it UNTESTED in writing" (`UPSTREAM-INTEGRATION-PLAN.md:235`) does not apply to B2 (owner, 2026-12-11) | integrity of the upstream binary |
| B3 | Mermaid diagrams not rendered (`MILESTONE-11-BLOCKERS.md:12`). **CLOSED 2026-12-11:** 39 of 39 Mermaid diagrams rendered offline with a pinned renderer, 0 issues (`design/system-map/build/README.md`; commit `036f573e`) | no longer a gate (was: end of M13, ER-DIAGRAM acceptance 2, `design/database/ER-DIAGRAM.md:486-487`) | the M13 catalog check compares against the rendered diagrams |
| **R6** | 0.1.23 has no switch to turn OSC 7577 resume off (`MILESTONE-11-BLOCKERS.md:18`) | M12 ships 0.1.23: an OpTermix measure or an upstream change, proven by T4. **Mandatory gate (owner, 2026-12-11).** The upstream issue draft is prepared for the owner's review and never published automatically (OC-18) | OD-12 requires resume off by default |
| **R7** | 0.1.23 changes PATH order on an implicit core start (`MILESTONE-11-BLOCKERS.md:19`) | M12 ships 0.1.23: explicit start with an allow-listed environment, proven by T1. **Mandatory gate (owner, 2026-12-11).** Issue draft as for R6 (OC-18). AR-6 (the core starting itself) is reviewed with the T1 evidence (section 3, rule 8) | the bundled `hc` can lose to another `hc` |
| **F1** | composite `(id, organization_id)` keys on every tenant-owned reference (`MILESTONE-11-BLOCKERS.md:66`) | **M13** | foreign keys bypass row-level security |
| **F2** | GIN indexes not used under row-level security (`:67`) | M13 chooses and measures the pattern before any RLS-filtered full-text or JSONB index ships; re-measured in M18 and M26 | 86 ms against 0.4 ms recorded 2026-12-10 |
| **F3** | event de-duplication key with `organization_id` in an unpartitioned receipt table; stream bound to the emitter (`:68`) | **M13** (schema), enforced in M16 (ingestion) | cross-tenant event loss |
| **F4** | 26-character ids with first character 8 to z do not map to a uuid (`:69`) | **M13 cutover**: check that no live id has such a first character; **changed by the M11 final validation:** such ids are kept (UUID v8 plus `legacy_id`), M13 implements and tests that mapping | the importer refuses them (`E_ID_OVERFLOW`), superseded: kept losslessly (`MIGRATION-PLAN.md` section 3) |
| **F5** | `workspaces` statement, pooled-connection setting, `clock_skew_ms` overflow, organization context for callers without membership (`:70`) | **M13** | each one breaks the schema or isolation |
| Q7 | SC-4 (workspace against space), SC-6 (one library, two modes; machine key apart) (`:51`). **Q7a and Q7c APPROVED (owner, 2026-12-11):** Workspace is the tenancy and project grouping concept; Space is the terminal layout concept; they stay separate in APIs, schema and UI. One shared Rust library with separate connector and headless-agent run modes; separate machine and device identities; existing desktop identities and pairings preserved | **M13** (data model and key mapping) | names and key tables are fixed by the M13 schema |
| Q7 | SC-5 (Mode B relays bytes; SSH end to end from the Hub). **Q7b APPROVED (owner, 2026-12-11):** Mode B uses an allow-listed encrypted byte relay; SSH remains end to end from the Hub; connector policy must independently authorize targets; raw vault keys are never transferred to the connector | **M16** | the relay form |
| Q8 | retention not named by OD-7, hot and warm boundaries, the audit floor (`:52`). **APPROVED WITH CONDITIONS (owner, 2026-12-11):** operational activity 5 years by default; task artifacts project lifetime plus 90 days; diagnostic logs 14 days by default; security audit 3 years by default, configurable minimum 1 year, subject to stricter client and legal requirements; hot and warm boundaries measured in M13 and reviewed before M18; deletion propagates to authorized derivative stores, indexes, recordings and embeddings | **M13** for audit and pairing rows and the boundary measurement; **M18** for the rest, after the boundary review | M13 implements audit retention |
| Q9 | personal history across client organizations (`:53`). **APPROVED (owner, 2026-12-11):** authorized cross-organization personal history is assembled at query time; independent client data is never copied automatically into personal storage; Keep Forever for client data requires explicit authorization from that client | **M18** | first query that assembles personal history |
| Q10 | personal-workspace prompt text in knowledge search (`:54`). **APPROVED (owner, 2026-12-11):** personal AI prompt indexing remains disabled until explicitly enabled; independent client prompt indexing is off by default | **M26** | first indexing of prompt text |
| Q11, Q14 | 128-bit fingerprints also for device pairing, from which release (`:55`). **Q11 APPROVED (owner, 2026-12-11):** at least 128-bit human-verifiable fingerprints for device pairing from M14, with complete cryptographic key verification and pinning. **Q14 APPROVED:** OpenSSH SHA256 fingerprints for SSH host keys with a visual verification grid; grouped hexadecimal fingerprints for OpTermix-native device and machine keys; identity verification is never truncated to the displayed fingerprint (owner-action card OWN-19) | **M14** (Q11; Q14 for the registry and pairing screens); **M15** (Q14, vault onboarding); **M16** (Q14, machine enrollment) | the pairing screens change in M14 |
| Q12 | emergency access: approval or after-the-fact visibility (`:56`). **APPROVED WITH CONDITIONS (owner, 2026-12-11):** emergency access must be scoped, time-limited, read-only, reason-bound, MFA-protected and audited; independent client organizations require organization-owner approval by default; the Instance Administrator never automatically inherits access to client data | **M13** (schema, approval state, database check); M14 (route enforcement); M17 (approval by real organization owners) | `emergency_access` rows are in the M13 schema (`design/database/POSTGRESQL-SCHEMA.md:703-706`) |
| Q13 | the `nas_admin` grant (`:57`). **APPROVED (owner, 2026-12-11):** a dedicated `nas_admin` grant; administrative operations require authorization, step-up authentication and scoped approval; if the shared approval service is not yet available in M20, M20 implements the required minimal approval control or keeps administrative operations disabled | **M14** (grant vocabulary); hard stop M20 | grants are built in M14; the shared approval service is built in M22 |
| Shared OS user | separating people who share the Hub's OS user (`GAP-ANALYSIS.md:120`; `design/architecture/CONTROL-PLANE.md:326-328`). **Decided (OC-16, owner, 2026-12-11):** one client per Hub-owned execution machine until verified per-person operating-system isolation is implemented | enforced from **M14** (grant screen); per-person isolation built and verified by test in **M17**, or the rule stays | roles do not separate one OS user |
| AR-2, AR-7 | re-acceptance (`THREAT-MODEL.md:330,334`); not accepted by the architecture approval: reviewed with actual test evidence (owner, 2026-12-11) | merge of the M13 code that changes their premise | owner signature |
| AR-3 | re-acceptance (`THREAT-MODEL.md:331`); reviewed with the vault's test evidence; no real credential in the central SSH vault until its security gates pass (owner, 2026-12-11) | **M15 stores a real credential** | the Hub starts to hold SSH credentials |
| AR-1 | decision (`THREAT-MODEL.md:329`), with test evidence (owner, 2026-12-11) | M16 merge | headless agents use the terminator path |
| AR-4 | re-acceptance (`THREAT-MODEL.md:332`), with test evidence (owner, 2026-12-11) | M17 merge | Admins approve members' devices |
| AR-8 to AR-11 | proposed new accepted risks (`THREAT-MODEL.md:337-339`); each keeps its own gate and is decided with test evidence (owner, 2026-12-11); AR-6 is in the R7 row | AR-11 before M16; AR-8 and AR-9 before M19; AR-10 before M22 | each first matters there |

## 5. Milestones

Each milestone lists: objective; scope (TO-BE modules); dependencies (validated in section 6);
security work; migration and rollback; the design acceptance criteria it must pass; the
end-to-end acceptance tests of master prompt section 32 assigned to it (each test belongs to
exactly one milestone, section 7), each with preconditions, expected result, evidence and
cleanup; and what must be closed before it starts (section 4).

### M12: Upstream runtime integration, backend rebranding and compatibility migration

- **Objective.** One pinned, verified source for every upstream version; no floating `latest`;
  the first backend rebranding release with a tested compatibility path; the hand-run test suites
  in CI.
- **Scope.** E1 thin adapter and lock (`GAP-ANALYSIS.md:62`); C10 upstream lock, the four upstream
  workflows and Settings › Updates › Runtime & Dependencies (`UPSTREAM-INTEGRATION-PLAN.md:134-269`);
  core 0.1.23 adoption behind tests T1-T6, W1; brand release R1, then R2 as a second M12 release
  (`BRAND-MIGRATION-PLAN.md:177-185`); the `opx` name (X5, `GAP-ANALYSIS.md:102`); the hand-run
  Hub and desktop suites in CI (`GAP-ANALYSIS.md:169`); open desktop checks from issue #27
  (uninstall, DPI, reboot), which the program renames of R1 and R2 touch. **Added 2026-12-11 (owner acceptance, OC-19):** build provenance and SBOMs (correction item 8; detail in `docs/milestones/M11/M12-SCOPE.md` priority 4); the backend branding compatibility proofs skipped in M11 (OC-6); optional herdr-app 0.1.21 integration (OC-17) and the R6 and R7 upstream issue drafts (OC-18), both in section 10.2.
- **Depends on.** M11 designs. Nothing later.
- **Security.** Upstream lock with hash verification; SBOM per shipped artifact; blocking
  dependency scans on every lockfile; the decision on open item 27(h)
  (`THREAT-MODEL.md:371`; `design/audit/SECURITY-GAP-ANALYSIS.md:64`). A build-provenance attestation per shipped artifact, verifiable against the release commit, and an upstream provenance record per pinned version (correction item 8). B2 provenance for a candidate is not waived (owner, 2026-12-11).
- **Migration and rollback.** Branding: dual names, Hub reads `OPTERMIX_*` first with `REA_*`
  fallback, conflicting values refuse to start; nothing in "never for branding" changes
  (`BRAND-MIGRATION-PLAN.md:184`). Upstream: rollback per `UPSTREAM-INTEGRATION-PLAN.md:223-231`
  (close the PR; revert the merge; reinstall the previous release; previous Hub image, which
  `install.sh` never overwrites). Core state written by 0.1.23 must be readable by 0.1.22 (T6).
- **Design acceptance criteria.** `design/architecture/EXECUTION-PLANE.md:252-257` (items 1-2);
  brand upgrade proofs per group `BRAND-MIGRATION-PLAN.md:154-164`; release validation
  `UPSTREAM-INTEGRATION-PLAN.md:201-211`. **Added 2026-12-11:** release validation fails when any shipped artifact lacks its SBOM or its build-provenance attestation; the attestation verifies with a documented command against the release commit; the upstream record for 0.1.22 states each item as proven, not proven or blocked (correction item 8; `M12-SCOPE.md` priority 4). The backend branding compatibility proofs (E2E-25 and the group proofs of `BRAND-MIGRATION-PLAN.md` section 3) run and pass in M12 (OC-6). Every M12 release carries the 0.1.22 hashes until M12-S4 passes.
- **Closed before start.** M11 acceptance (OC-5, 2026-12-11), the merge of the M11 pull request and the owner's separate authorization of M12; root disk free space rechecked before any heavy build (owner, 2026-12-11). Before M12-S4 adopts 0.1.23: B1, R6, R7; before it
  ships: B2 (provenance not waived; owner, 2026-12-11). Until then herdr-core 0.1.22 stays the shipped baseline (section 10.2).
- **End-to-end acceptance tests.**
  - **E2E-23 Upgrade the Core runtime without destructive configuration changes.**
    Preconditions: a VM per platform (Linux desktop, Windows desktop, Hub image fixture) on the
    previous release with kept terminals, known settings files and a paired sandbox connector.
    Expected: after the upgrade every settings file is byte-identical except fields the release
    notes name; kept terminals and scrollback survive (T3); `hc` in a new terminal is the bundled
    core (T1); no `REA_*` value is lost. Evidence: before and after hashes of every configuration
    file, T1 and T3 logs, the CI run id. Cleanup: destroy the VMs and the sandbox Hub volume by
    name.
  - **E2E-24 Roll back a failed upstream integration.** Preconditions: an
    `upstream-compatibility` run on a test branch with a candidate that fails one matrix cell.
    Expected: the draft PR is closed and `main` and the lock are untouched; a second drill after
    a test merge is reverted and `scripts/upstream-pins check` passes; desktop reinstall of the
    previous release and the previous Hub image restore service with the same `hub_id` (T6).
    Evidence: workflow run ids, the revert commit, the drill log. Cleanup: delete the test branch
    and test release drafts.
  - **E2E-25 Upgrade legacy Herdr REA installations to branded OpTermix.** <!-- name-check: keep (master prompt test 25 names the former product) --> Preconditions:
    0.8.0 deb and MSI installs and a Hub fixture with a `.env` holding only `REA_*`, run by
    `scripts/m09/upgrade.sh`, `scripts/m09/upgrade.ps1` and `scripts/m10-upgrade-drill.sh`
    extended for G2, G4 and G9 (`BRAND-MIGRATION-PLAN.md:154-164`). Expected: one installed
    product entry; same `hub_id` and `hub.key` bytes; owner session valid; paired desktop and
    phone reconnect without re-pairing; old and new program names start the same build.
    Evidence: harness pass counts with the tree's commit, CI job ids. Cleanup: harness sandboxes
    removed by their own teardown; no live system touched.

### M13: PostgreSQL migration, identity and tenant data foundation

- **Objective.** Move the Hub from one SQLite file to PostgreSQL with pgvector without losing an
  identity, with tenant ids and row-level security on every row, a minimal tamper-evident audit
  chain and encrypted scheduled backups, so that M14 and M15 have their foundations.
- **Scope.** PostgreSQL with pgvector in the default Compose deployment, internal network only,
  external server supported (OD-3; `design/deployment/DEPLOYMENT-ARCHITECTURE.md:51,53`); seven
  schemas, roles and forced RLS (`POSTGRESQL-SCHEMA.md:687-713`); C1 people, sessions bound to a
  person, TOTP and recovery codes, service identity type, Instance Administrator flag (OD-9); C2
  organizations, client groups, independent client organizations, workspaces, projects,
  memberships (data only, OD-4); C4 mapping of the two device tables; the SQLite importer and
  staged cutover (`design/database/MIGRATION-PLAN.md`); D2 minimal hash chain; D6 retention for
  audit and pairing rows; D7 scheduled encrypted backups and point-in-time recovery; K1 schema
  fields; the shared-OS-user rule (OC-16, decided 2026-12-11: one client per Hub-owned execution machine until verified per-person operating-system isolation is implemented; section 3, rule 14); measurement of the hot and warm storage boundaries (Q8).
- **Depends on.** M12 (CI, lock, scans). Nothing later.
- **Security.** Database roles and RLS; organization ids on every row; TOTP; encrypted backups with
  separate keys; minimal hash-chained audit; separate Hub secrets; AR-2 and AR-7 re-accepted
  (`THREAT-MODEL.md:372`). Not published outside the deployment (OD-3). **Added 2026-12-11:** emergency access is scoped, time-limited, read-only, reason-bound, MFA-protected and audited; independent client organizations require organization-owner approval by default; the Instance Administrator never automatically inherits access to client data (Q12). The Q8 retention defaults are seed rows (security audit 3 years by default, configurable minimum 1 year, subject to stricter client and legal requirements). AR-2 and AR-7 are reviewed with actual test evidence (section 3, rule 8).
- **Migration and rollback.** Importer refuses a non-empty target, another schema, the live file
  path (`MIGRATION-PLAN.md:242-243`); the SQLite file is fenced so an old image refuses it
  (`MIGRATION-PLAN.md:240-241`); the ten-step rollback drill passes before the first PostgreSQL
  release (`design/database/ROLLBACK-PLAN.md:189-194`); `hub.key`, `hub_id`, device ids, keys and
  fingerprints unchanged (`MIGRATION-PLAN.md:236-239`). The live Hub is migrated only with the
  owner's go-ahead, on a copy first.
  **Rollback security gate (explicit acceptance gate, added by the M11 final validation,
  2026-12-11):** before the first PostgreSQL release and before the live Hub is migrated, the
  gates RG-1 to RG-8 of `design/database/ROLLBACK-SECURITY.md` section 8 pass on the M13 code: a
  credential (device, phone, browser session, password, rotated key) revoked or changed after
  `T0` stays invalid after a rollback to the schema-3 file, proven against the previous Hub image;
  a naive restore and a failed replay are refused; a post-`T0` restriction of the owner blocks the
  rollback; no other person gains access; every security change writes a journal row in its own
  transaction. Any FAIL blocks the release (`MIGRATION-PLAN.md` section 9 item 6).
- **Design acceptance criteria.** `ROLLBACK-SECURITY.md` section 8 (RG-1 to RG-8, gate);
  `POSTGRESQL-SCHEMA.md:687-713` (1-4, 6-12; item 5 is M14);
  `MIGRATION-PLAN.md:232-244`; `ROLLBACK-PLAN.md:187-194`; `ER-DIAGRAM.md:481-487`;
  `CONTROL-PLANE.md:343-349` (items 5, 6, 8); `DATA-PLANE.md:255-256, 259` (items 4, 5, 7);
  `DEPLOYMENT-ARCHITECTURE.md:279-289`; vector schema fields `VECTOR-SEARCH.md:277-278` (item 1). **Added 2026-12-11:** (a) at least one real backup restoration drill: a scheduled encrypted backup of the M13 test Hub is restored into an isolated environment with its off-host key and verified (row counts, audit chain verification, `hub_id` and identity key unchanged, an owner sign-in, the same backup unreadable without the key), with the drill log as evidence; a backup design alone does not pass (correction item 5; `DEPLOYMENT-ARCHITECTURE.md` section 13 item 4). (b) Hot and warm storage boundaries measured from partition sizes and recorded for the review before M18 (Q8). (c) `identity.emergency_access` holds an approval state, and row-level security opens access only for an approved grant where organization-owner approval applies (Q12). (d) "workspace" (tenancy and project grouping) and "space" (terminal layout) stay separate in schema and API names (Q7a).
- **Closed before start.** F1, F3, F5 in the design and prototype (folded into the designs in
  commit `d0dafc57`, 2026-12-11; proven only by M13's own tests); F2 pattern chosen inside M13
  before RLS-filtered indexes ship; F4 live-id check before cutover; Q7a, Q7c, Q8 and Q12 (approved by the owner on 2026-12-11,
  section 10.1); B3 CLOSED on 2026-12-11 (39 of 39 Mermaid diagrams rendered).
- **End-to-end acceptance tests.** None of the 30 is assigned here: they need clients and
  features of later milestones. M13 is accepted on its design criteria above, and E2E-22 (M28)
  re-tests its backups.

### M14: Authorization engine, universal machine registry and authorization-aware sync

- **Objective.** Every route, socket, sync event and machine operation passes the seven-step chain
  (`TO-BE.md:274-296`) before any vault, relay or second person exists; the machine registry and
  sync become durable and tenant-aware.
- **Scope.** C3 roles, machine grants (`view`, `arrange`, `control`, `start`, `end`, `files`, `git`,
  `commit`, `agent_answer`, `vault_use`, `files_write`, `tasks`, `approve`, plus `nas_admin` (Q13, approved
  2026-12-11)), audience filtering, revocation propagation; C5 organization and client columns, groups,
  tags, favourites, edits from every client, **add a machine from the desktop and Android apps** (moved to M15 by the owner, 2026-12-27),
  local-mode import (`GAP-ANALYSIS.md:40,136`); C8 durable event log, cursors, snapshot recovery,
  tombstones, offline-queue rules (`design/architecture/SYNC-ENGINE.md`); grant checks on E2 streams
  and E6 Files and Git; v1 machine routes closed (`CONTROL-PLANE.md:229`). Used by one person until
  M17. **Added 2026-12-11:** (a) SSH test fixtures for M15 (correction item 2): sandboxed `sshd` targets in the sandbox network, host keys generated per run, test accounts and keys generated per run, no real credentials, removed by name at cleanup; E2E-01 uses them. (b) Device pairing uses fingerprints of at least 128 bits with complete cryptographic key verification and pinning (Q11). (c) Host keys are shown as OpenSSH SHA256 fingerprints with a visual verification grid; OpTermix-native device and machine keys as grouped hexadecimal; verification is never truncated to the displayed fingerprint (Q14). (d) The grant screen enforces one client per Hub-owned execution machine (OC-16). (e) Add-machine on the desktop and Android apps is an early client integration (section 3, rule 10); the grant dialogs are drawn and accepted before their code (rule 13).
- **Depends on.** M13 (PostgreSQL, tenant ids, RLS, identities). Nothing later.
- **Security.** Authorization chain, role enforcement, machine grants, audience filtering; 5 s
  revocation target, 30 s maximum (OD-10); v1 routes closed (`THREAT-MODEL.md:373`).
- **Migration and rollback.** The existing owner receives grants on every existing machine so it
  loses nothing (SC-3, OD-9); every `machine_id`, `rev`, core history and sighting kept; paired
  desktops reconnect without new pairing (`MACHINE-REGISTRY.md:236-237`); an unmodified v0.12.0
  web client keeps working (`SYNC-ENGINE.md:298`). Rollback: previous Hub image plus PostgreSQL
  point-in-time restore to before the upgrade (M13 mechanism). Security-preserving rollback (section 3, rule 7): a grant or device revoked after the upgrade stays refused after a rollback.
- **Design acceptance criteria.** `CONTROL-PLANE.md:336-342, 350-353` (items 1-4, 9, 10);
  `SYNC-ENGINE.md:284-298`; `design/architecture/MACHINE-REGISTRY.md:228-241`;
  `POSTGRESQL-SCHEMA.md:696-697` (item 5); `design/api-contracts/API-OVERVIEW.md:282-290` for each
  group built; `design/api-contracts/WEBSOCKET-CONTRACTS.md:250-255` (items 1-3). **Added 2026-12-11:** the SSH fixture set builds and tears down with no real credential (TM-26 scan of the fixtures and their logs); a pairing whose key differs from the pinned key fails even when the displayed groups match (Q11, Q14); RG-1, RG-5 and RG-6 repeated for grants and revocations (rule 7).
- **Closed before start.** Q11, Q13 (vocabulary) and Q14: approved by the owner on 2026-12-11 (cards OWN-11, OWN-13, OWN-19).
- **End-to-end acceptance tests.**
  - **E2E-01 Add a machine from Windows and access it from Web.** Preconditions: sandbox Hub of
    this milestone; organization A with an Administrator who has a paired Windows desktop (VM) and
    a browser session; a test SSH target in the sandbox network. Expected: the machine created in
    the desktop app appears in the web app within 2 s with the same `machine_id` and `rev`; after
    a `view` and `control` grant a terminal opens from the web; a person of organization B and a
    person without the grant see nothing. Evidence: test log with ids, `rev` and timestamps; audit
    rows for create and grant; screenshots of both clients. Cleanup: forget the machine (410),
    revoke the test grants and device, delete the sandbox Hub volume by name.
  - **E2E-03 Edit a machine from Web and verify synchronization on all authorized clients.**
    Preconditions: E2E-01 setup plus a Linux desktop VM and the Android test tablet, all signed in
    as authorized persons, and one unauthorized person. Expected: an edit (name, tags, group)
    reaches every authorized client with the new `rev`; a concurrent edit with the same `base_rev`
    gets 409 with the current record (`MACHINE-REGISTRY.md:233-234`); the unauthorized client
    receives no event and no `seq` change reveals one. Evidence: per-client event logs with `rev`
    and `seq`; the 409 answer. Cleanup: as E2E-01.
  - **E2E-19 Revoke a paired device and verify active access is removed.** Preconditions: 50 open
    sync and attach sockets across two principals (`CONTROL-PLANE.md:339-341`). Expected: the
    revoked device's sockets close within 5 s at the 99th percentile and never later than 30 s;
    it cannot reconnect or sign a request; the other principal's sockets stay open. Evidence:
    timing histogram, socket close logs, the revocation audit row. Cleanup: remove the test
    devices and principals.
  - **E2E-21 Verify reconnect does not replay commands or prompts.** Preconditions: web, desktop
    and Android clients attached with a control lease; the link cut by the test. Expected: typed
    input, text sent to an agent's prompt and a commit request made while disconnected are never
    executed after reconnect; the client shows them as not sent (extends
    `web/e2e/m08-replay.spec.ts:15` to every client, `SYNC-ENGINE.md:296-297`). Evidence: terminal
    transcripts before and after, Hub operation log showing no execution. Cleanup: close the test
    terminals; sandbox removed.

### M15: SSH credential vault and passwordless access

- **Objective.** A central, encrypted SSH credential vault in its own process, with import,
  generation, password onboarding to passwordless access, rotation, revocation and jump hosts,
  where raw private keys never reach a client device (OD-2, SD-3).
- **Scope.** C7 (`design/architecture/SSH-VAULT.md`); vault run mode holding the KEK
  (`DEPLOYMENT-ARCHITECTURE.md:54`); E3 Mode A with a credential lent per connection, scoped SSH
  agent socket; vault screens for use (never export) on web, desktop and Android. These screens are an early client integration (section 3, rule 10); the vault recovery kit dialog is drawn and accepted before its code (rule 13). Host keys are shown as Q14 sets.
- **Depends on.** M13 (encrypted backups, audit chain, TOTP), M14 (`vault_use` grant, chain).
  The M14 SSH test fixtures (no real credentials): the vault is built and tested against them before any real target is used, so M15 does not wait for itself (correction item 2). Nothing later.
- **Security.** Vault process, KEK handling, every vault use audited; AR-3 re-accepted before a
  real key (`THREAT-MODEL.md:374`); step-up for import and rotation; TOTP built at the latest here
  if M13 slipped (`CONTROL-PLANE.md:67`). **Added 2026-12-11:** no real credential is enabled in the central SSH vault until its security gates pass (`SSH-VAULT.md:246-264`, run on the M14 fixtures) and AR-3 is reviewed with that test evidence (section 3, rule 8).
- **Migration and rollback.** Keys placed by hand in the Hub's `home` volume today
  (`TO-BE.md:234`) are imported only with explicit authorization and explicit key selection,
  never by a sweep (OD-2); until the owner removes them they keep working. Rollback: disable the
  vault run mode; Mode A falls back to the existing keys; a backup restored without the KEK
  decrypts nothing (`SSH-VAULT.md:252-253`). Security-preserving rollback (rule 7): a credential revoked or rotated after the upgrade stays unusable after a rollback.
- **Design acceptance criteria.** `SSH-VAULT.md:246-264`; `EXECUTION-PLANE.md:258-259` (item 3).
- **Closed before start.** The M14 SSH test fixtures. AR-3 before the first real credential, reviewed with test evidence, and the vault's security gates passed (owner, 2026-12-11).
- **End-to-end acceptance tests.**
  - **E2E-04 Configure passwordless SSH once and reuse it across authorized devices.**
    Preconditions: a throwaway Linux VM with password SSH; two persons with `vault_use` on it,
    each on a different device kind (web and Android); one person without the grant. Expected:
    one password onboarding leaves the VM accepting the vault key; the password is stored nowhere
    (`SSH-VAULT.md:262-264`); both authorized persons connect without a password from their
    devices; the third is refused; a marker-key scan of API answers, sync events, logs, activity
    rows and exports finds nothing (`SSH-VAULT.md:250-251`). Evidence: connection logs, vault use
    audit rows, scan report. Cleanup: revoke the credential (exactly one key line removed from the
    VM), destroy the VM, delete test vault entries.

### M16: Connector relay, headless machine enrollment and event envelope v1

- **Objective.** Reach machines behind NAT and inside private networks safely: single-use
  enrollment, a headless agent with its own machine key, an allow-listed byte relay, and the event
  envelope with idempotent ingestion for heartbeats and machine events.
- **Scope.** C6 (`design/architecture/REMOTE-AGENT.md`); E4 headless run mode, machine key apart
  from device key (SC-6), Linux service package, durable outbox; E5 Mode B relay (SC-5); D1
  envelope v1 and ingestion endpoint (`design/database/EVENT-SCHEMA.md`); 128-bit machine
  fingerprints with full key pinning; bounded fail-closed leases (OD-10). **Added 2026-12-11:** Mode B as approved (Q7b): an allow-listed encrypted byte relay; SSH stays end to end from the Hub; the connector's policy authorizes targets independently; raw vault keys are never transferred to the connector. One shared Rust library with separate connector and headless-agent run modes, separate machine and device identities, existing desktop identities and pairings preserved (Q7c). Machine fingerprints in grouped hexadecimal (Q14). The envelope keeps the verified originating device (section 3, rule 11). The Mode B allow-list editor is drawn and accepted before its code (rule 13).
- **Depends on.** M13 (receipt table F3), M14 (Admin approval, grants for the relay allow-list),
  M15 (vault keys used through the relay). Nothing later.
- **Security.** Enrollment tokens single-use and short-lived; fingerprint of at least 128 bits;
  bounded fail-closed leases; event provenance (stream bound to emitter, F3); AR-1 decision
  (`THREAT-MODEL.md:375`).
- **Migration and rollback.** A paired v0.12.0 desktop keeps working with the same key
  (`REMOTE-AGENT.md:198`); existing paired desktops gain a machine record without a new key
  (`TO-BE.md:224-225`). Rollback: disable enrollment and relay at the Hub; `uninstall` leaves no
  unit, file or key (`REMOTE-AGENT.md:197`); revoked machines do not reconnect. Security-preserving rollback (rule 7): a machine revoked after the upgrade stays revoked after a rollback.
- **Design acceptance criteria.** `design/architecture/REMOTE-AGENT.md:186-202`; `EXECUTION-PLANE.md:260-265`
  (items 4-6); `EVENT-SCHEMA.md:419-436`; `ACTIVITY-INTELLIGENCE.md:287` (AI-1);
  `WEBSOCKET-CONTRACTS.md:256-258` (items 4-5). Added 2026-12-11: an envelope of a signed request carries that device's `source_device_id`; one without a verified device carries `null` and its attribution (rule 11).
- **Closed before start.** Q7b (approved 2026-12-11); AR-11 before ingestion stores machine-reported actors; AR-1 decided with test evidence before merge.
- **End-to-end acceptance tests.**
  - **E2E-05 Enroll a Linux server behind NAT using OpTermix Agent.** Preconditions: a clean
    Linux VM on a network with no inbound path from the Hub; an Administrator; an enrollment
    request. Expected: the ten enrollment steps complete; the Hub shows a machine record and no
    device record; `ss -tlnp` shows no network-reachable listener of the agent or core; the
    fingerprint shown on both sides has at least 128 bits; a reused or expired token is refused
    and audited (`REMOTE-AGENT.md:188-200`). Evidence: enrollment audit rows, `ss` output, firewall
    rules of the test network, screenshots of both fingerprints. Cleanup: revoke the machine
    (link closes within 5 s), run `uninstall`, check the file list, destroy the VM.

### M17: Multi-user management, invitations and client workspace administration

- **Objective.** Several people and client organizations on one Hub, each seeing only what their
  memberships and grants allow, administered from every app.
- **Scope.** C2 invitations, suspension, removal, organization switcher in every app, independent
  client organizations (OD-4); C4 per-person devices and Admin approval of members' devices; C1
  passkeys (WebAuthn) and the factor parameters; C9 policy store v1 (recording, retention,
  approval, connector); C10 admin API and client workspace administration screens; per-client
  decision to move client groups into independent organizations (`CONTROL-PLANE.md:329-331`). **Added 2026-12-11:** organization-owner approval of emergency access for independent client organizations, by default (Q12); per-person operating-system isolation on Hub-owned execution machines, verified by test, or the one-client rule stays in force (OC-16); the organization switcher and any administration screen shipped on Android are early client integrations (section 3, rule 10); grant, emergency-access and service-identity dialogs and every phone administration screen M17 ships are drawn and accepted before their code (rule 13).
- **Depends on.** M13 (tenancy data), M14 (engine, grants, revocation). Nothing later.
- **Security.** Passkeys; per-person devices; invitations; AR-4 re-accepted (`THREAT-MODEL.md:376`). AR-2 and AR-4 reviewed with test evidence (rule 8).
- **Migration and rollback.** The owner account keeps credentials, identities and pairings (OD-9).
  Moving a client group into an independent organization is a data move between tenants: done on
  a copy first, with a dry-run report, and reversible by point-in-time restore until the owner
  confirms. Rollback: previous image plus restore. Rule 7 applies to the move: a rollback never widens anyone's access.
- **Design acceptance criteria.** `CONTROL-PLANE.md:346` (item 7, passkeys and TOTP) and items 2-4
  and 9 re-run with several real persons; `POSTGRESQL-SCHEMA.md:701-702` (item 8, OD-4). Added 2026-12-11: an emergency-access request for an independent client organization opens nothing until that organization's Owner approves; the Instance Administrator sees no client data without it (Q12).
- **Closed before start.** AR-4 (before merge); OC-16 (decided 2026-12-11): one client per Hub-owned execution machine until
  verified per-person operating-system isolation is implemented; the grant screen enforces it.
- **End-to-end acceptance tests.**
  - **E2E-18 Verify cross-tenant access is denied.** Preconditions: two independent client
    organizations and, inside one of them, two client groups; a person with memberships in two
    organizations; a canary string in client A's machine names, activity and files. Expected:
    every route, WebSocket topic and search, called as a member of B, returns no row, count or
    snippet of A, and 404 for a direct id of A (same as a missing id, `CONTROL-PLANE.md:337-338`);
    switching organization changes scope without leaking counts. Re-run as a regression in M18,
    M19, M26 and M29 on their new routes and stores. Evidence: the generated route-by-route
    report, canary scan of all answers. Cleanup: delete the test organizations through the admin
    API; check the deletion records.

### M18: Centralized event store and security audit engine

- **Objective.** Durable, queryable, tenant-filtered activity and a full tamper-evident security
  audit log with retention, deletion and controlled export.
- **Scope.** D1 event catalogue and full pipeline (activity worker run mode,
  `DEPLOYMENT-ARCHITECTURE.md:48`); D2 full log with Auditor queries and migration of old audit
  rows as opaque text (`GAP-ANALYSIS.md:77`); D3 activity store with partitions and queries by
  client, machine, device and date; D6 activity retention with the OD-7 defaults, deletion
  propagation, exports; E6 file and Git events; clock-skew and gap detection. **Added 2026-12-11 (correction item 6):** the **knowledge-node contract v1**, fixed here next to the event catalogue so that it exists before M22: the versioned schema and read API shape of a knowledge node (`knowledge.knowledge_entries`: ids, organization, client, project, machine, kind, title, body, generated flag with model and version, visibility, `rev`), its source references (`knowledge.knowledge_entry_sources`: event id and `event_received_at`, with `occurred_at` and `machine_id` from the catalogue), node relationships (`knowledge.knowledge_relationships`) and the `knowledge_context` hit shape of `ORCHESTRATOR-DESIGN.md` section 20.14. Contract, schema validation and fixtures only: no indexing, search or retrieval here; the Second Brain retrieval is built in M26. Audit rows keep the verified originating device (section 3, rule 11).
- **Depends on.** M13 (schema, chain), M14 (audience), M16 (envelope, ingestion). Nothing later.
- **Security.** Full audit and activity access control, Auditor queries, step-up exports
  (`THREAT-MODEL.md:377, 359`). Personal history across client organizations is assembled at query time from authorized organizations only; independent client data is never copied automatically into personal storage; Keep Forever for client data needs that client's explicit authorization (Q9). Deletion propagates to authorized derivative stores, indexes, recordings and embeddings (Q8).
- **Migration and rollback.** Old audit rows migrated once, verifiable by count and hash; the
  connector's own `audit.jsonl` is kept (`TO-BE.md:179`). Rollback: disable the worker run mode;
  machines keep events in their outboxes until acknowledged, so nothing is lost. Security-preserving rollback (rule 7) for the migrated audit rows and the new stores.
- **Design acceptance criteria.** `DATA-PLANE.md:250-258` (items 1-3, 6); `ACTIVITY-INTELLIGENCE.md:288-296`
  (AI-2 to AI-5, AI-9, AI-10); `EVENT-SCHEMA.md` catalogue part. Added 2026-12-11: knowledge-node contract fixtures validate against the schema; a generated node without a source reference is refused; a source reference resolves only to events in the reader's audience (correction item 6).
- **Closed before start.** Q8 (rest) and Q9, approved 2026-12-11; the hot and warm boundaries measured in M13 reviewed and recorded (Q8).
- **End-to-end acceptance tests.**
  - **E2E-20 Recover authorized history after temporary network interruption.** Preconditions:
    an enrolled test machine producing 500 commands or events while its link is cut for
    10 minutes (AI-3, `ACTIVITY-INTELLIGENCE.md:289`). Expected: every event arrives after
    reconnection, once, in `source_seq` order; gaps are reported, not invented; nothing is
    executed again. Evidence: count and order check, `ingest.gap` rows if any. Cleanup: delete the
    test machine's events by an authorized deletion (which itself leaves a record).
  - **E2E-29 Validate event integrity, retention and export controls.** Preconditions: 10,000
    security events; a retention policy with a short test window; an Auditor and a Viewer.
    Expected: changing one byte of a hashed field fails verification at that row (AI-4,
    `EVENT-SCHEMA.md:430-431`); an expired partition is dropped with `retention.purged` and the
    chain still verifies (`POSTGRESQL-SCHEMA.md:700`); an authorized deletion removes events,
    embeddings and cached journals and leaves one `deletion.executed` (AI-9); export needs
    step-up, is scoped, redacted and audited; the Viewer cannot export. Evidence: verification
    output, export audit rows, deletion record. Cleanup: drop the test organization's data by
    authorized deletion.

### M19: Command auditing and terminal session recording

- **Objective.** Authorized, attributed command history and output-only terminal recording with
  consent, indicator, redaction, encryption and retention, without keystroke logging (OD-1,
  OD-6).
- **Scope.** E8 shell hooks for Bash, Zsh, PowerShell 7, local redaction, outbox
  (`design/activity/COMMAND-AUDITING.md`); D4 output-only recorder and recording service
  (`design/activity/SESSION-RECORDING.md`); D5 redaction with a measured miss rate; object
  storage, encrypted (first user, `DEPLOYMENT-ARCHITECTURE.md:52`); C9 recording policies at
  workspace, client, machine and session level; E2 recording tap; the privacy text change in every
  client before any recording policy can be enabled (SR-8); web player and `.cast` export. Command records keep the verified originating device (section 3, rule 11; AI-6, AI-7).
- **Depends on.** M16 (outbox, ingestion), M17 (policy store), M18 (activity store). Nothing
  later.
- **Security.** Recording consent, indicator, encryption, redaction, retention
  (`THREAT-MODEL.md:378`); authentication input never recorded (OD-1); AR-8 and AR-9 proposed, not accepted: each is decided with test evidence before M19 (owner, 2026-12-11).
- **Migration and rollback.** The shipped promise that typing is not stored (SD-2,
  `GAP-ANALYSIS.md:69`) changes visibly before the first recording. Recording stays off by
  default; structured history only after the workspace setup authorization (OD-1). Rollback:
  turn the policies off; hooks are removed byte-for-byte (CA-5); recordings follow their retention
  or are deleted by authorized deletion. Security-preserving rollback (rule 7) for the new stores.
- **Design acceptance criteria.** `COMMAND-AUDITING.md:189-198` (CA-1 to CA-8);
  `SESSION-RECORDING.md:245-255` (SR-1 to SR-9); `ACTIVITY-INTELLIGENCE.md:292-298` (AI-6 to
  AI-8, AI-11, AI-12); `DATA-PLANE.md:260` (item 8).
- **Closed before start.** AR-8, AR-9 decided by the owner with test evidence (not accepted by the 2026-12-11 approval).
- **End-to-end acceptance tests.**
  - **E2E-12 Capture an executed command with timestamp, source device and target machine.**
    Preconditions: a workspace with setup authorization; a test machine with the hook; a terminal
    started from the web. Expected: a command shows actor, source device, machine, cwd, exit code,
    duration and both times (AI-6); a command typed into a desktop window shows
    `source_device_id: null` and `local_input` (AI-7). Evidence: the stored events, screenshot of
    the history view. Cleanup: authorized deletion of the test workspace's events; hook removed.
  - **E2E-14 Search command history by client, machine, device and date.** Preconditions: two
    clients, three machines, two devices, commands on three dates. Expected: each filter and
    combination returns exactly the seeded set; a Viewer of client A gets nothing of client B.
    Evidence: query results against the seed list. Cleanup: as E2E-12.
  - **E2E-15 Replay an authorized recorded terminal session.** Preconditions: a recording policy
    on for one test terminal; a person with view rights on recordings. Expected: playback in the
    web player shows correct output, resizes and command markers; seeking to a marker lands within
    100 ms (SR-1); a person without the right is refused; no route sends recording content to a
    terminal (SR-7). Evidence: player log, access audit rows. Cleanup: delete the recording
    (segments, sealed key, chunks; SR-6).
  - **E2E-16 Verify sensitive authentication input is excluded from recordings.**
    Preconditions: recording on; `sudo -k; sudo true` with a typed password; a file with a test
    private key printed with `cat`. Expected: the password appears in no segment, transcript,
    index or export (SR-2); the key is stored as `[REDACTED:private_key]` (SR-3); no outbox row
    holds keystrokes (AI-12). Evidence: seeded-string scan report over database, object storage
    and logs. Cleanup: delete the recording and the test file; rotate the test password.

### M20: NAS management and infrastructure observability

- **Objective.** Read-only health, storage, SMART, RAID, Docker and backup status of authorized
  client NAS through the Hub, and administrative actions only with `nas_admin`, approval and
  step-up.
- **Scope.** E9 collectors and the NAS manager (`design/architecture/NAS-MANAGER.md`), screens on
  web, desktop and Android (early client integrations, section 3, rule 10). **Added 2026-12-11 (Q13; correction items 3 and 12):** administrative operations need the `nas_admin` grant, step-up authentication and scoped approval. M20 does not depend on M22: if the shared approval service (M22-S5) is not available in M20, M20 implements the minimal approval control the operations need (scoped to person, machine, action and expiry, `NAS-MANAGER.md` section 6) or keeps administrative operations disabled. Every NAS capability extension (a new collector, action or platform) needs its authorization and a recorded validation per platform version; cells marked UNKNOWN in `NAS-MANAGER.md` section 3 are not built (rule 15).
- **Depends on.** M14 (grants), M15 (vault for Mode A NAS), M16 (agent), M18 (events). Nothing
  later (not M22: correction item 3).
- **Security.** Collectors read-only by default; no Docker socket and no root by default
  (`THREAT-MODEL.md:379`). No administrative operation runs without `nas_admin`, step-up and an approval.
- **Migration and rollback.** No data migration. Rollback: withdraw collector authorization;
  uninstall the agent's collectors.
- **Design acceptance criteria.** `NAS-MANAGER.md:169-180`. Added 2026-12-11: with no approval control present, every administrative operation is refused (disabled); with the M20 minimal control or the shared service, item 3 of those criteria holds; each platform the release claims has a recorded validation run (correction item 12).
- **Closed before start.** Q13 (approved 2026-12-11); the M20 plan names the approval path (minimal control or operations disabled).
- **End-to-end acceptance tests.**
  - **E2E-06 Access an authorized client NAS through the centralized Hub.** Preconditions: an
    Ubuntu-based test NAS VM in client A, agent enrolled, collectors authorized; a person of
    client A with grants and one of client B. Expected: the Hub shows storage use, SMART summary
    and mdadm or ZFS state; no product process holds the Docker socket or runs as root; the client
    B person cannot list, browse or see alerts (`NAS-MANAGER.md:171-177`). Evidence: screenshots,
    process and mount listing, denial log. Cleanup: revoke collectors and machine; destroy the VM.

### M21: Provider adapters, AI prompt history and usage capture

- **Objective.** A provider registry that declares only verified capabilities per agent program
  and version, and capture of prompts, tool calls, outcomes and usage where a provider supports it
  (OD-11).
- **Scope.** O1 provider registry; E7 adapters for Claude Code, Codex, Antigravity, OpenCode,
  Gemini CLI and Craft Anything wherever supported, and GitHub Copilot CLI (issue #25); prompt and
  tool-call capture under redaction; usage and rate limits where supported (the Claude Code
  status-line feed first planned for Wear, issue #32); Agent Dashboard with evidence links.
  **M11 final corrections (2026-12-11):** provider capability detection per machine with
  effective capabilities and `capability_missing` placement refusals
  (`design/orchestration/ORCHESTRATOR-DESIGN.md` section 20.10); usage counters only where a
  provider reports them; reset counters stay **unsupported** for every provider until a recorded
  run verifies one (section 20.11). **Added 2026-12-11 (correction item 10):** supported usage counters, reset windows, token usage and usage notifications are shown only where the provider supports them; nothing is fabricated or estimated without a label (section 3, rule 12). Task and prompt records keep the verified initiating device (rule 11).
- **Depends on.** M16 (ingestion), M18 (activity store), M19 (redaction, "before M21",
  `GAP-ANALYSIS.md:80`). Nothing later.
- **Security.** Prompt capture under redaction; provider credentials stay on execution machines
  (`THREAT-MODEL.md:380`).
- **Migration and rollback.** No data migration. An adapter is disabled per provider and version;
  the program still runs as a plain terminal program, as today.
- **Design acceptance criteria.** `design/orchestration/ORCHESTRATOR-DESIGN.md:441, 451` (OR-1,
  OR-11); `design/architecture/ORCHESTRATION-PLANE.md:291` (item 7); M11 final corrections:
  `ORCHESTRATOR-DESIGN.md:888-889` (OR-21 provider version without a declaration runs
  interactive only and a step needing a missing capability is not placed; OR-22 no reset counter
  shown for any provider, usage only with `source = provider_reported`). Added 2026-12-11: a usage notification fires only from a provider-reported figure.
- **Closed before start.** None beyond M19.
- **End-to-end acceptance tests.**
  - **E2E-07 Start Claude Code from Windows and continue the same session from Android.**
    Preconditions: a Windows desktop VM with Claude Code installed and signed in on that machine;
    the Android test tablet paired to the same person; grants `start`, `control`. Expected: the
    session started on Windows is listed on Android with the same terminal and task correlation
    (initiating device, execution machine, user, project); Android takes the control lease and
    continues the conversation; the provider login never leaves the Windows machine. Evidence:
    task record, lease change audit rows, screenshots. Cleanup: end the session; remove test
    prompts by authorized deletion.
  - **E2E-13 Capture supported AI prompts, tool calls and task outcomes.** Preconditions: each
    adapter with a recorded declaration; a test task per provider. Expected: prompts, tool calls
    and outcomes appear for providers whose declaration verifies them; others show
    "not reported by this provider" (OR-11); a seeded secret in a prompt is redacted. Evidence:
    stored events per provider, declaration-to-test links. Cleanup: authorized deletion of the
    test events.

### M22: Distributed task scheduling, agent delegation, workflow DAG and approval core

- **Objective.** Tasks and workflows that run across machines with durable leases, fencing and
  reconcile-before-retry, and approvals that are scoped, expiring and deny-by-default from the
  first task.
- **Scope.** O2 task store with the twelve states; O3 scheduler; O4 DAG, parent and child
  delegation, parallel and sequential steps; O5 leases, fencing tokens, idempotency keys; O6 core
  (approval record, scope, expiry, deny by default, `GAP-ANALYSIS.md:142`); worktree isolation
  for coding tasks; workflow launch from web and Android (needed by E2E-08; the rest of Android
  parity is M25); remote delegation (issue #24); orchestrator run mode
  (`DEPLOYMENT-ARCHITECTURE.md:49`). **M11 final corrections (2026-12-11,
  `ORCHESTRATOR-DESIGN.md` section 20):** edge conditions `on_success`, `on_failure`,
  `on_timeout`, `on_cancel`, `on_approval_denied`, `always` with `end_reason` and skip
  propagation (20.1); effective step classes, where `read_only` is earned only by
  machine-verified isolation and tests and builds are `effectful` by default, plus a verified
  machine `sandbox` capability (20.2); one commit SHA pinned per repository per run, fetched by
  SHA or imported from a digest-verified bundle (20.3); one isolated worktree per agent task
  (20.4); typed input and output contracts (20.5); content-addressed, tenant-scoped artifact
  transfer with size limits (20.6); per-machine resource and concurrency limits (20.9); the
  core of the approval binding hash and its machine-side check (20.12). **Added 2026-12-11:** slices M22-S8 (effective step classes and the verified machine sandbox capability, 20.2) and M22-S9 (content-addressed artifact transfer, 20.6) (OC-1 option A; section 10.4). Task records keep the verified originating device (section 3, rule 11). Workflow launch on Android is an early client integration (rule 10); a launch screen not in the canvas is drawn and accepted first (rule 13). Typed contracts (20.5) use the M18 knowledge-node contract for `knowledge_context`; retrieval itself is M26.
- **Depends on.** M14 (grants `tasks`, `approve`), M16 (machine link), M18 (events), M21
  (providers). Recovery through OSC 7577 resume additionally needs core 0.1.23 (M12-S4, B1);
  without it M22 reconciles by process inspection only. The knowledge-node contract (M18) exists before M22 (correction item 6).
- **Security.** Approvals, scoped tasks, injection containment (`THREAT-MODEL.md:381`); the 27(h)
  proof of concept refused or the Files-write plus Git combination refused (`THREAT-MODEL.md:255-257`);
  AR-10 accepted; threats T17 (side effects of steps called read-only), T18 (code substitution),
  T22 (artifacts), T23 (resource exhaustion) and the core of T19 (approval context swap) of
  `THREAT-MODEL.md` section 12. AR-10 decided with test evidence (rule 8).
- **Migration and rollback.** New tables only (including `POSTGRESQL-SCHEMA.md` section 16).
  Rollback: disable the orchestrator run mode; running tasks go to `UNKNOWN` and are reconciled on
  the machine, never silently re-run. Security-preserving rollback (rule 7): an approval revoked after the upgrade stays revoked.
- **Design acceptance criteria.** `ORCHESTRATION-PLANE.md:284-290` (items 1-6);
  `ORCHESTRATOR-DESIGN.md:442-450` (OR-2, OR-3, OR-5, OR-6, OR-8, OR-9, OR-10); M11 final
  corrections `ORCHESTRATOR-DESIGN.md:879-884, 887` (OR-12 every edge condition and no edge from
  UNKNOWN; OR-13 a test step without verified sandbox is `effectful` and planted side effects
  downgrade it; OR-14 pinned SHA and verified bundle; OR-15 one worktree per agent task; OR-16
  contracts; OR-17 artifact digests and tenant scope; OR-20 machine limits);
  `POSTGRESQL-SCHEMA.md` section 16.10; `API-OVERVIEW.md` section 13.5;
  `WEBSOCKET-CONTRACTS.md` section 13.3. OR-13 and OR-17 are owned by slices M22-S8 and M22-S9.
- **Closed before start.** AR-10; B1 if resume-based recovery is in scope; the sandbox mechanism
  per operating system chosen (ORCHESTRATOR-DESIGN section 20.16), otherwise every test and build
  step stays `effectful` in M22. B1 runs only in the dedicated staging of section 4 (owner, 2026-12-11).
- **End-to-end acceptance tests.**
  - **E2E-08 Launch a multi-agent workflow from a mobile device.** Preconditions: the Android
    test tablet paired; two test machines with grants; a two-step workflow. Expected: the workflow
    runs and every task records the requester's device (OR-10). Evidence: task records,
    screenshots. Cleanup: delete test workflow history by authorized deletion; remove worktrees.
  - **E2E-09 Run dependent tasks across multiple execution machines.** Preconditions: two
    machines; a DAG of two parallel tasks and one join. Expected: the join starts only after both
    finish (OR-2); a cut link moves a task to `UNKNOWN` and reconcile finds no second process
    (OR-3); both machines work on the run's pinned commit SHA and the join receives its parents'
    result SHAs, not branch names (OR-14); each task has its own worktree (OR-15). Evidence: task
    state history with timestamps and fencing tokens, `source.pinned` and `source.synced` events.
    Cleanup: as E2E-08.

### M23: Human approvals, recovery, workflow templates and analytics

- **Objective.** Durable recovery after Hub restarts, an approval inbox on the existing clients,
  reusable templates and workflow analytics.
- **Scope.** O5 checkpoints and recovery; O6 approval inbox on web, Windows and Linux desktop and
  Android (iOS and macOS in M25, Wear OS in M27: see section 8, change 1); O4 templates; analytics
  and history; failure and retry management screens. **M11 final corrections (2026-12-11,
  `ORCHESTRATOR-DESIGN.md` section 20):** scheduled workflows with cron, IANA time zone, overlap
  and missed-run policies and one authority person (20.7); reusable agent and workflow templates
  with draft, published and retired versions (20.8); approval binding over action, repository,
  branch, commit SHA, task, machine, workflow version and authorized actor, with invalidation on
  any change, `use_by` expiry and revocation until use (20.12); execution history with
  view-only replay, where "run again" is a new run with new approvals (20.13). **Added 2026-12-11:** slice M23-S6 (scheduled workflows with time zone, overlap and authority rules, 20.7) (OC-1 option A; section 10.4). The approval inbox on web, desktop and Android is an early client integration (section 3, rule 10).
- **Depends on.** M22. Nothing later (after change 1).
- **Security.** Approvals cannot be reused for another task, machine or time
  (`THREAT-MODEL.md:351, 381`), nor after any bound field changes; threats T19 in full, T20
  (history turned into execution) and T21 (schedules outliving their authority) of
  `THREAT-MODEL.md` section 12.
- **Migration and rollback.** Template and analytics tables only. Rollback: previous image;
  tasks reconcile as in M22. Security-preserving rollback (rule 7): a schedule suspended or an approval revoked after the upgrade stays so after a rollback.
- **Design acceptance criteria.** `ORCHESTRATOR-DESIGN.md:444, 447` (OR-4, OR-7);
  `ORCHESTRATION-PLANE.md:289` (item 5); M11 final corrections `ORCHESTRATOR-DESIGN.md:885-886,
  890-892` (OR-18 schedules across a daylight-saving change, a Hub restart and authority loss;
  OR-19 immutable published versions; OR-23 approval invalidation by a new commit, machine, epoch
  or workflow version and the machine-side hash check; OR-24 revocation and `use_by`; OR-25
  history routes start nothing and "run again" is a new run). OR-18 is owned by slice M23-S6.
- **Closed before start.** None.
- **End-to-end acceptance tests.**
  - **E2E-10 Verify agent approval authorization and expiration.** Preconditions: a task that
    asks for approval; an addressee with `approve`, a person without it. Expected: an approval
    used after expiry, for another digest, or by a person without `approve` is refused and
    audited; an expired request moves the task to `TIMED_OUT` (OR-7); a commit pushed to the
    bound branch after approval invalidates the approval and a new request appears, and a
    revoked approval stops the action and takes the `on_approval_denied` edge (OR-23, OR-24).
    Evidence: approval audit rows with binding hashes, task state history. Cleanup: as E2E-08.
  - **E2E-11 Recover task state after Hub restart.** Preconditions: two `RUNNING` and three
    `QUEUED` tasks. Expected: after a Hub restart the running ones are reconciled, not restarted;
    the queued ones run after the window (OR-4). Evidence: process list on the machines before and
    after, task history. Cleanup: as E2E-08.

### M24: Angular web and Rust desktop integration

- **Objective.** Every module of M13 to M23 has its screens on the web and on the Windows and
  Linux desktop apps, the desktops open remote terminals natively, local mode stays usable, and
  the `opx` CLI works.
- **Scope.** X1 screens for every module (features with an API but no screen cannot be accepted,
  `GAP-ANALYSIS.md:98`); X2 native remote terminals on Windows and Linux, Hub integration;
  customization of layouts, themes and mods (issue #20); X5 `opx` functions; web real-device
  checks of issue #58 for desktop browsers. **Added 2026-12-11:** final web, Windows and Linux parity is built here and claimed only with the M29 evidence (section 3, rule 10); usage figures only where providers report them (rule 12); screens not yet drawn (section 10.3, M24 rows) are drawn and accepted before their code (rule 13).
- **Depends on.** M14 to M23 (the modules it shows). Nothing later.
- **Security.** Each client's storage and screenshot rules (as TM-40) (`THREAT-MODEL.md:382`);
  tokens never in shell history for `opx` (`GAP-ANALYSIS.md:102`).
- **Migration and rollback.** Desktop upgrades through the existing installers and harnesses;
  local-mode data stays on the device until the person migrates it (`TO-BE.md:183`). Rollback:
  reinstall the previous release.
- **Design acceptance criteria.** `API-OVERVIEW.md:282-290` for every group a screen uses; the UI/UX
  v2 boards (`design/ui-ux/`). Every screen built here is in the canvas and accepted before its code (rule 13).
- **Closed before start.** None.
- **End-to-end acceptance tests.**
  - **E2E-02 Add a machine from Android and access it from Linux.** Preconditions: the Android
    test tablet (add-machine screen from M14) and a Linux desktop VM of the same organization with
    grants. Expected: the machine created on Android appears on Linux within 2 s with the same
    `machine_id` and `rev`, and a native terminal opens in the Linux app. Evidence: ids and
    timestamps, screenshots. Cleanup: forget the machine; remove test grants.
  - **E2E-27 Validate native desktop remote access without mandatory browser redirection.**
    Preconditions: Windows and Linux desktop VMs; a Hub machine and an agent machine. Expected:
    both open, type into and resize remote terminals inside the desktop app; no browser is
    launched (process list during the test). Evidence: process list, screen recording. Cleanup:
    close terminals; destroy VMs.
  - **E2E-28 Verify local mode remains usable when the Hub is unavailable.** Preconditions: a
    desktop VM with local terminals and locally configured SSH machines; the sandbox Hub stopped.
    Expected: local terminals, local SSH, Files and Git work; Hub features show an offline state;
    when the Hub returns nothing typed while offline is replayed. Evidence: test log, screenshots.
    Cleanup: restart the sandbox Hub; destroy the VM.

### M25: Android, iOS, macOS and tablet feature completion

- **Objective.** Android reaches web parity for authorized actions; iOS and macOS clients exist;
  tablet layouts are complete; Apple signing for test installs and a macOS CI runner exist.
- **Scope.** X3 Android parity (start terminals and agents, Files, Git, tasks, approval inbox);
  iOS app (issue #33); X2 macOS desktop app; tablet layouts on Android and iPad; Apple developer
  setup, test signing, macOS CI runner (`GAP-ANALYSIS.md:144`); approval inbox on iOS and macOS;
  Android dynamic analysis (issue #28); iPhone Safari and installed-PWA checks (issue #58); start
  of the Play closed-test track early enough for M30 (section 8, change 5). **Added 2026-12-11:** final Android, iOS, macOS and tablet parity is built here and claimed only with the M29 evidence (section 3, rule 10). Undrawn screens gated here (rule 13; section 10.3): Spaces on phone and tablet; phone and tablet administration not shipped in M17; a phone workflow builder, provider registry and prompt history; iOS add-machine and task detail; a tablet held upright; macOS headless agent screens; loading and empty states of these screens.
- **Depends on.** M14 (grants, device capability classes), M22 and M23 (approvals), M24 (screens
  to match). Nothing later.
- **Security.** Each client's storage and screenshot rules; keystore-held device keys on iOS and
  macOS (`TO-BE.md:232`).
- **Migration and rollback.** Android upgrades over the same signing key and `applicationId`
  (`docs/android/RESERVED-IDS.md`); new apps have no data to migrate. Rollback: previous APK; iOS
  and macOS builds stay in test distribution until M30.
- **Design acceptance criteria.** `design/audit/PLATFORM-PARITY-MATRIX.md` rows for Android, iOS,
  macOS and tablet; `WEBSOCKET-CONTRACTS.md:250-251` (fixtures decoded by every client). Each screen of the M25 list in section 10.3 is drawn in the canvas and accepted before its code is written.
- **Closed before start.** None beyond M24.
- **End-to-end acceptance tests.** None of the 30 is assigned here: its platforms are verified
  together in E2E-30 (M29). M25 is accepted on its parity rows.

### M26: OpTermix memory, semantic search, Second Brain and MCP integration

- **Objective.** Tenant-filtered knowledge built from redacted activity, with journals that link to
  sources, exports to Second Brain and a read-only MCP server.
- **Scope.** K1 indexer, K2 hybrid search, K3 journals and summaries, K4 API, webhooks and exports,
  K5 read-only MCP server; optional local model runtime; knowledge worker run mode
  (`DEPLOYMENT-ARCHITECTURE.md:50`); the workflow step `knowledge_retrieve`, which returns
  source-referenced, tenant-scoped hits under the run's authorized actor's audience
  (`ORCHESTRATOR-DESIGN.md` section 20.14, M11 final corrections). **Added 2026-12-11 (correction item 6):** the actual Second Brain retrieval is implemented here, on the knowledge-node contract fixed in M18; slice M26-S7 carries `knowledge_retrieve` (OC-1 option A; section 10.4). Personal AI prompt indexing remains disabled until explicitly enabled; independent client prompt indexing is off by default (Q10).
- **Depends on.** M13 (pgvector, schema fields, service identity type), M14 (audience), M17
  (service identity administration), M18 (activity store), M19 (redaction, "before M26"). Nothing
  later.
- **Security.** Tenant-filtered search; MCP read-only; service identities (`THREAT-MODEL.md:383`);
  retrieved text never becomes an action. Deletion reaches chunks, embeddings, journals and exports (Q8).
- **Migration and rollback.** Embedding model switch with re-embedding and a rollback grace
  period (`design/database/VECTOR-SEARCH.md:286-287`). Rollback: disable the worker; full-text
  search keeps working with no model (`KNOWLEDGE-PLANE.md:194`). Security-preserving rollback (rule 7) for the knowledge tables: a deletion or revocation made after the upgrade holds after a rollback.
- **Design acceptance criteria.** `design/architecture/KNOWLEDGE-PLANE.md:185-195`;
  `VECTOR-SEARCH.md:279-289`; `design/knowledge/MCP-SERVER.md:329-335`;
  `design/knowledge/SECOND-BRAIN-INTEGRATION.md:220-226`; `ORCHESTRATOR-DESIGN.md:893` (OR-26:
  a retrieval step returns only the actor's tenant and client hits, each with source ids;
  threat T22 of `THREAT-MODEL.md` section 12). OR-26 is owned by slice M26-S7; every node returned matches the M18 contract (correction item 6).
- **Closed before start.** Q10 (approved 2026-12-11); the M18 knowledge-node contract.
- **End-to-end acceptance tests.**
  - **E2E-17 Verify Second Brain retrieves source-linked technical knowledge.** Preconditions: a
    seeded troubleshooting history (a Docker failure on a test machine and its fix) in client A; a
    service identity bound to client A. Expected: "how did I resolve the Docker failure on
    machine X" returns a troubleshooting record whose every statement links to existing source
    events (SB-1); generated items carry the "Generated" label, model and version (SB-2); a client
    B identity gets nothing (SB-3). Evidence: the answer with source ids, link check report.
    Cleanup: authorized deletion of the seeded history; deletion notices reach the test subscriber
    (SB-4).

### M27: Wear OS companion and agent monitoring

- **Objective.** A standalone Wear OS app for notifications, agent status, counters and scoped
  approvals only (issue #32).
- **Scope.** X4; the `glance` device class (`CONTROL-PLANE.md:167`); complications, Tiles, optional
  watch face; approval inbox on the watch for requests a policy marks `glance_ok`; content-free
  push. **Added 2026-12-11:** counters, reset windows, token usage and usage notifications on the watch only where the provider reports them, never fabricated or estimated without a label (section 3, rule 12).
- **Depends on.** M21 (usage data), M22 and M23 (approvals), M25 (Android parity, shared
  `applicationId` and signing key, `docs/MASTER-ROADMAP.md:58`). Nothing later.
- **Security.** The watch decides approvals only, never opens a terminal or reads output
  (`THREAT-MODEL.md:382`; `CONTROL-PLANE.md:167`).
- **Migration and rollback.** None; the watch app ships inside the same Play listing. Rollback:
  previous build.
- **Design acceptance criteria.** Wear rows of `PLATFORM-PARITY-MATRIX.md`; the Wear boards of UI/UX
  v2 (`design/ui-ux/`).
- **Closed before start.** None beyond M25.
- **End-to-end acceptance tests.** None assigned; verified in E2E-30 (M29) and by the approval
  rules of E2E-10 repeated on the watch.

### M28: Final security hardening, performance and disaster-recovery validation

- **Objective.** Prove the controls introduced in M12 to M27 on the release tree, measure the
  engineering targets, and drill disaster recovery. No fundamental control is introduced here
  (`THREAT-MODEL.md:366-367`).
- **Scope.** Every threat row T1 to T16 with a recorded pass on the release tree
  (`THREAT-MODEL.md:388-389`); measurement of revocation time, ingestion, search and recovery;
  OpenTelemetry collector (`DEPLOYMENT-ARCHITECTURE.md:58`); an external security review; restore
  drills against RPO 15 minutes and RTO 60 minutes (OD-10). The first real restore drill is M13's (correction item 5); M28 repeats it on the release tree against the targets.
- **Depends on.** M13 to M27. Nothing later.
- **Security.** Final hardening and disaster-recovery validation (`THREAT-MODEL.md:384`).
- **Migration and rollback.** None beyond fixes; each fix follows its milestone's rollback rule.
- **Design acceptance criteria.** `THREAT-MODEL.md:386-393`; `DEPLOYMENT-ARCHITECTURE.md:286-289`.
- **Closed before start.** None.
- **End-to-end acceptance tests.**
  - **E2E-22 Restore database and recording storage from verified backups.** Preconditions: a
    throwaway host; a backup set of a release-tree test Hub with recordings, the off-host backup
    key and the offline recovery key. Expected: a point-in-time restore to a chosen minute
    succeeds; recording segments verify; a backup set without the key cannot be read
    (`ROLLBACK-PLAN.md:194`; `DEPLOYMENT-ARCHITECTURE.md:286-287`); measured RPO and RTO are
    written down against the 15 and 60 minute targets. Evidence: drill log with timings,
    verification output. Cleanup: destroy the throwaway host and its volumes by name.

### M29: Complete ecosystem integration and acceptance testing

- **Objective.** All 30 end-to-end tests pass again on one release tree across every supported
  platform.
- **Scope.** The full E2E suite; the protocol compatibility matrix across all clients; the
  platform feature-parity verification. **Added 2026-12-11:** final platform parity is claimed only here, by E2E-30 (section 3, rule 10).
- **Depends on.** M12 to M28. Nothing later.
- **Security.** The security regressions of every milestone (E2E-18 included) on the release tree.
- **Migration and rollback.** None.
- **Design acceptance criteria.** `WEBSOCKET-CONTRACTS.md:252` (item 2); `PLATFORM-PARITY-MATRIX.md`.
- **Closed before start.** None.
- **End-to-end acceptance tests.**
  - **E2E-26 Verify all supported clients negotiate compatible protocol versions.**
    Preconditions: every client at the release version and at the previous release; the Hub at
    both. Expected: every combination either works or shows a typed "update needed" refusal; no
    silent downgrade; the M09 gate-11 matrix for pairing, sync, attach and Needs You passes
    (`BRAND-MIGRATION-PLAN.md:162`). Evidence: the generated matrix with run ids. Cleanup: remove
    test installs.
  - **E2E-30 Verify every supported platform against its feature-parity requirements.**
    Preconditions: web, Windows, Linux, macOS, Android phone and tablet, iOS, Wear OS, headless
    agent, Hub image. Expected: every row of the parity matrix has a recorded result per platform
    with one of the eight status labels; no row claims VERIFIED without a named test. Evidence:
    the filled matrix with run ids. Cleanup: remove test installs and devices' test pairings.

### M30: Signed production distribution and release

- **Objective.** Signed, verifiable distribution on every platform and the 1.0 release.
- **Scope.** Windows code signing (issue #29); Apple signing and notarization, App Store
  submission; Google Play production release after the closed test; Linux package signing and the
  Flathub id decision (`BRAND-MIGRATION-PLAN.md:173`); brand 1.0 items: compatibility links
  removed, harness version patterns accept 1.x (`BRAND-MIGRATION-PLAN.md:164, 182`); launch and
  commercial items (issue #21: store listings, pricing, licensing review); the release-validation
  workflow on the 1.0 tree; the CasaOS app id stays unless the owner chooses the G7 drill
  (`BRAND-MIGRATION-PLAN.md:183`).
- **Depends on.** M29 (all tests on the release tree), M25 (Apple setup), M12 (release
  validation). Nothing later.
- **Security.** Signing keys held by the owner; SBOM and hashes per artifact; publishing stays a
  person's step behind a protected environment (`UPSTREAM-INTEGRATION-PLAN.md:209-211`).
- **Migration and rollback.** Upgrade from every supported earlier release tested (E2E-25 rerun);
  the previous release stays published.
- **Design acceptance criteria.** `UPSTREAM-INTEGRATION-PLAN.md:201-211`.
- **Closed before start.** The trademark searches named open in `docs/MASTER-ROADMAP.md:56`
  (EUIPO, WIPO, India) before store listings.
- **End-to-end acceptance tests.** None assigned; M30 reruns the M29 suite on the signed
  artifacts.

## 6. Dependency check

Rule: no milestone may need something that a later milestone delivers. Each row is one
dependency; "Delivered in" is the milestone whose scope above contains it. A row is **OK** when
the delivering milestone is earlier or the same (same-milestone rows are ordered by slices in the
GitHub plan).

| # | Milestone | Needs | Delivered in | Check |
|---|---|---|---|---|
| 1 | M12 | M11 designs | M11 | OK |
| 2 | M12-S4 (core 0.1.23) | B1 in dedicated disposable Linux and Windows staging; B2 in ephemeral, secret-free CI, provenance not waived; R6, R7 measures (mandatory) | gate (section 4) | OK as a gate; M12 can ship on 0.1.22 |
| 3 | M13 | CI with hand-run suites, scans, SBOM | M12 | OK |
| 4 | M13 | F1, F3, F4, F5 corrections | M11 (design, prototype) | OK |
| 5 | M14 | PostgreSQL, tenant ids, RLS, people and sessions | M13 | OK |
| 6 | M15 | add-machine in desktop and Android apps (moved from M14 by the owner, 2026-12-27) | M14 registry, M15 vault | OK |
| 7 | M15 | `vault_use` grant and the chain | M14 | OK (was row 2 of `GAP-ANALYSIS.md:113`, fixed by OD-8) |
| 8 | M15 | tamper-evident record of vault use | M13 | OK (was row 3, fixed by OD-8) |
| 9 | M15 | encrypted scheduled backups | M13 | OK (was row 4, fixed by OD-8) |
| 10 | M15 | TOTP before a real key | M13 | OK |
| 11 | M16 | Admin approval by role, relay allow-list per grant | M14 | OK (was row 5, fixed by OD-8) |
| 12 | M16 | event receipt table with `organization_id` (F3) | M13 | OK |
| 13 | M16 | heartbeats and events reaching the Hub | M16 | OK (was row 6, fixed by GAP 2.1) |
| 14 | M16 | vault keys used through the relay | M15 | OK |
| 15 | M17 | engine, grants, revocation | M14 | OK |
| 16 | M17 | shared-OS-user decision | M13 | OK (was row 9, fixed by GAP 2.1) |
| 17 | M18 | envelope and ingestion | M16 | OK |
| 18 | M18 | audience filtering | M14 | OK |
| 19 | M19 | policy store | M17 | OK |
| 20 | M19 | activity store | M18 | OK |
| 21 | M19 | object storage | M19 | OK (same; first user) |
| 22 | M20 | headless agent, vault, grants, events | M16, M15, M14, M18 | OK |
| 23 | M20 | `nas_admin` grant | M14 (Q13 approved 2026-12-11) | OK |
| 24 | M21 | redaction "before M21" | M19 | OK |
| 25 | M21 | ingestion and activity store | M16, M18 | OK |
| 26 | M22 | provider registry | M21 | OK |
| 27 | M22 | scoped approvals for agents that ask | M22 (core) | OK (was row 7, fixed by GAP 2.1) |
| 28 | M22 | Android workflow launch screen (E2E-08) | M22 | OK (same; pulled forward from M25, change 4) |
| 29 | M22 | OSC 7577 resume for recovery | M12-S4 (if B1 closes) | **Conditional**: OK if B1 closes; otherwise M22 recovers without resume (stated in M22 scope) |
| 30 | M23 | approval core, leases | M22 | OK |
| 31 | M23 | approval inbox "on every client" incl. iOS, macOS, Wear | M25, M27 | **Was an inversion; fixed by change 1** (inbox on existing clients in M23; iOS and macOS in M25; Wear in M27) |
| 32 | M24 | every module it shows | M13-M23 | OK |
| 33 | M25 | Apple signing and macOS runner for test installs | M25 | OK (was row 8, fixed by GAP 2.1) |
| 34 | M25 | approvals, grants, device classes | M22-M23, M14 | OK |
| 35 | M26 | pgvector, schema fields, service identities | M13, M17 | OK |
| 36 | M26 | redaction "before M26", activity store | M19, M18 | OK |
| 37 | M27 | approvals, usage data, Android parity | M22-M23, M21, M25 | OK |
| 38 | M28 | every control to harden; recordings to restore | M12-M27 | OK |
| 39 | M29 | all clients | M24-M27 | OK |
| 40 | M30 | Play closed test of 12 testers for 14 days (`docs/MASTER-ROADMAP.md:58`) | started in M25 (change 5) | OK (lead time, not an inversion) |
| 41 | M30 | Apple setup | M25 | OK |
| 42 | M12 to M28 | blocking dependency scanning and SBOM | M12 | OK (was row 10, fixed by GAP 2.1) |
| 43 | E2E-01 (M14) | desktop add-machine | M14 | OK |
| 44 | E2E-02 (M24) | Android add-machine (M14), native Linux terminal (M24) | M14, M24 | OK |
| 45 | E2E-07 (M21) | Android attach and control (M10, history), grants (M14), adapters (M21) | ≤ M21 | OK |
| 46 | E2E-08 (M22) | Android launch screen, DAG | M22 | OK |
| 47 | E2E-18 (M17) | independent client organizations with persons | M17 | OK |
| 48 | E2E-22 (M28) | backups (M13), recordings (M19) | ≤ M28 | OK |
| 49 | E2E-26, E2E-30 (M29) | all clients incl. iOS, macOS, Wear | M25, M27 | OK |
| 50 | M15 | SSH test fixtures: sandboxed `sshd` targets, generated host keys, no real credentials | M14 | OK (added 2026-12-11, correction item 2: the vault no longer waits for test targets of its own) |
| 51 | M20 | approval for NAS administrative operations (Q13) | M20 (minimal approval control) or operations disabled | **Was an inversion: the shared approval service is built in M22 (M22-S5); fixed 2026-12-11 (correction item 3, Q13)** |
| 52 | M18 | event catalogue that knowledge source references point to | M18 | OK (same) |
| 53 | M22 | knowledge-node contract (schema and API of knowledge nodes and source references) | M18 (contract), M13 (tenant columns, row-level security) | OK (added 2026-12-11, correction item 6) |
| 54 | M26 | Second Brain retrieval on that contract | M18 (contract); built in M26 | OK |
| 55 | M22-S8 | leases and reconcile-before-retry (M22-S4); a sandbox mechanism per operating system | M22; gate under M22 "Closed before start" | OK (same milestone; without a verified sandbox every test and build step stays `effectful`) |
| 56 | M22-S9 | DAG and typed contracts (M22-S3); encrypted object storage | M22, M19 | OK |
| 57 | M23-S6 | published, pinned template versions (M23-S3); revocation propagation | M23, M14 | OK |
| 58 | M26-S7 | hybrid search filtered before ranking (M26-S2); typed contracts | M26, M22 | OK |
| 59 | M14 to M28 (every milestone that migrates data or schema) | security journal, oracle and the RG-1 to RG-8 method | M13 | OK (section 3, rule 7; correction item 4) |
| 60 | M14, M17 | one client per Hub-owned execution machine until verified per-person OS isolation | M14 (grant screen); M17 (isolation, or the rule stays) | OK (each delivered in its own milestone; OC-16) |
| 61 | M12 | build-provenance attestation and SBOM per shipped artifact | M12 | OK (same; correction item 8) |
| 62 | M24, M25, M27 | provider-reported usage figures | M21 | OK (correction item 10) |
| 63 | M16, M18, M19, M22 | verified originating device on envelope, audit, command and task records | M13 (device identities), M16 (envelope) | OK (correction item 9) |
| 64 | every milestone that builds a screen not yet drawn | the screen drawn and accepted in the canvas | the same milestone, before its code | OK (section 3, rule 13; section 10.3) |

**Result (re-checked 2026-12-11 after the owner's corrections): 64 dependencies checked; 61 OK,
2 inversions found and fixed (row 31, change 1; row 51, change 13), 1 conditional on blocker B1
(row 29).** Rows 1 to 49 are the stage G check; rows 50 to 64 were added on 2026-12-11. The ten inversions of the master prompt order listed in
`GAP-ANALYSIS.md:110-121` are all resolved by the OD-8 reordering (rows 7-9, 11, 13, 16, 27, 33,
42; row 10 of the GAP list is row 42 here).

## 7. Acceptance-test register (master prompt section 32)

Each of the 30 tests belongs to exactly one milestone. Later milestones re-run earlier tests as
regressions; M29 re-runs all 30 on the release tree.

| Test | Milestone | Test | Milestone | Test | Milestone |
|---|---|---|---|---|---|
| 1 | M14 | 11 | M23 | 21 | M14 |
| 2 | M24 | 12 | M19 | 22 | M28 |
| 3 | M14 | 13 | M21 | 23 | M12 |
| 4 | M15 | 14 | M19 | 24 | M12 |
| 5 | M16 | 15 | M19 | 25 | M12 |
| 6 | M20 | 16 | M19 | 26 | M29 |
| 7 | M21 | 17 | M26 | 27 | M24 |
| 8 | M22 | 18 | M17 | 28 | M24 |
| 9 | M22 | 19 | M14 | 29 | M18 |
| 10 | M23 | 20 | M18 | 30 | M29 |

Count per milestone: M12 3, M14 4, M15 1, M16 1, M17 1, M18 2, M19 4, M20 1, M21 2, M22 2, M23 2,
M24 3, M26 1, M28 1, M29 2; M13, M25, M27 and M30 none. **Total 30; each test once.**

## 8. Changes this file makes to the roadmap, and why

| # | Change | Reason |
|---|---|---|
| 1 | M23's "approval inbox on every client" (`GAP-ANALYSIS.md:143`) is split: web, Windows, Linux and Android in M23; iOS and macOS in M25; Wear OS in M27 | iOS, macOS and Wear clients do not exist before M25 and M27; otherwise M23 depends on later milestones (row 31) |
| 2 | Acceptance test 1 is placed in M14, not M24 as the note at `GAP-ANALYSIS.md:123-125` suggests; test 2 in M24 | GAP 2.1, confirmed by OD-8, moved "adding a machine from the desktop app" into M14 (`GAP-ANALYSIS.md:136`) and the registry's own criterion builds Android creation in M14 (`MACHINE-REGISTRY.md:230-232`); test 2 also needs a native Linux terminal, which is M24 |
| 3 | TOTP is built in M13 (as `THREAT-MODEL.md:372` and `:348` say), at the latest M15 (`CONTROL-PLANE.md:67`) | `CONTROL-PLANE.md:332` leaves "the TOTP parameters (M17)", which disagrees with both; the roadmap follows the security file; that line needs correcting in a later pass |
| 4 | M22 includes a minimal workflow-launch screen on Android (and web) | E2E-08 is placed in M22 by `ORCHESTRATOR-DESIGN.md:450` (OR-10); the rest of Android parity stays in M25 |
| 5 | The Play closed test (12 testers × 14 days, `docs/MASTER-ROADMAP.md:58`) starts in M25 | otherwise its lead time gates M30 |
| 6 | Brand release R2 is a second M12 release, not part of M13's release | keeps the PostgreSQL cutover release free of renames; `BRAND-MIGRATION-PLAN.md:181` only says "the one after" R1 |
| 7 | Old roadmap items are placed: Wear OS (#32) M27, iOS (#33) M25, customization (#20) M24, launch and commercial (#21) M30 | SD-8 (`ARCHITECTURE-DECISIONS.md:22`); customization and launch were not placed by SD-8 and are placed by fit |
| 8 | Open test and release issues are placed: #24 M22, #25 M21, #26 M14, #27 M12, #28 M25, #29 M30, #58 M25 (desktop browser parts in M24) | each item's subject first changes in that milestone; detail in the GitHub plan |
| 9 | M21, M22, M23 and M26 gain the orchestrator corrections of 2026-12-11 (edge conditions, earned step classes, pinned commit SHAs, worktree per agent task, contracts, artifacts, machine limits and approval binding core in M22; schedules, template versions, approval invalidation and revocation, view-only history in M23; detection and usage counters in M21; knowledge retrieval in M26) | section 5 of the owner's M11 final-validation prompt; `ORCHESTRATOR-DESIGN.md` section 20; no milestone moved or added |
| 10 | 2026-12-11: the status changes from PROPOSAL to the accepted development baseline (header); M11 is recorded as accepted PARTIALLY COMPLETE (section 1, section 4 row "M11 acceptance") | owner decisions OC-19, OC-5, OC-4 |
| 11 | 2026-12-11: B3 is recorded as CLOSED (39 of 39 Mermaid diagrams rendered) in section 1, the section 4 B3 row and M13 "Closed before start"; it is no longer an M13 gate | correction item 1; `design/system-map/build/README.md`; commit `036f573e` |
| 12 | 2026-12-11: M14 provides the SSH test fixtures (sandboxed `sshd` targets, generated host keys, no real credentials); M15 depends on them (M14 scope and criteria, M15 dependencies; section 6 row 50) | correction item 2 |
| 13 | 2026-12-11: M20 administrative NAS operations need `nas_admin`, step-up and scoped approval, and do not depend on M22: M20 builds a minimal approval control or keeps the operations disabled (M20; section 6 row 51, an inversion fixed) | correction item 3; Q13 |
| 14 | 2026-12-11: the security-preserving rollback gate (RG-1 to RG-8) applies to every later milestone that migrates data or schema (section 3 rule 7; the migration lines of M14 to M19, M22, M23, M26) | correction item 4; owner section 3 |
| 15 | 2026-12-11: M13 requires at least one real backup restoration drill into an isolated environment, verified (M13 criteria (a)); M28 repeats it | correction item 5 |
| 16 | 2026-12-11: the knowledge-node contract (schema and API of knowledge nodes and source references) is fixed in M18, before M22; the Second Brain retrieval is built in M26 (section 3 rule 5; M18, M22, M26; section 6 rows 52-54) | correction item 6 |
| 17 | 2026-12-11: early client integrations are separated from final platform parity (section 3 rule 10; M14, M15, M20, M22, M23 marked early; M24, M25, M29 parity) | correction item 7 |
| 18 | 2026-12-11: M12 build provenance and SBOM requirements are in the M12 scope, security and acceptance criteria | correction item 8; `docs/milestones/M11/M12-SCOPE.md` priority 4 |
| 19 | 2026-12-11: verified originating device attribution is kept on envelopes, audit, command and task records (section 3 rule 11; M16, M18, M19, M21, M22) | correction item 9 |
| 20 | 2026-12-11: usage counters, reset windows, token usage and notifications only where the provider supports them, never fabricated or estimated without a label (section 3 rule 12; M21, M24, M27) | correction item 10 |
| 21 | 2026-12-11: the screens not yet drawn become artifact-first design gates in the milestones that implement them (section 3 rule 13; section 10.3; M14 to M25) | correction item 11; M11 acceptance gate 24 |
| 22 | 2026-12-11: NAS capability extensions stay subject to authorization and per-platform validation (section 3 rule 15; M20) | correction item 12; Q13 |
| 23 | 2026-12-11: one client per Hub-owned execution machine until verified per-person OS isolation exists (section 3 rule 14; section 4 "Shared OS user"; M13, M14, M17) | OC-16 |
| 24 | 2026-12-11: B1 and B2 are BLOCKED M12-S4 release gates with the owner's staging rules; the written-acceptance route for B2 is removed; R6 and R7 are mandatory gates; OC-6, OC-17, OC-18 are placed in M12 (section 4 rows B1, B2, R6, R7; M12; section 10.2) | owner section 4; OC-6, OC-7, OC-8, OC-17, OC-18 |
| 25 | 2026-12-11: four slices added, M22-S8, M22-S9, M23-S6, M26-S7 (section 10.4; M22, M23, M26; section 6 rows 55-58) | OC-1 option A |
| 26 | 2026-12-11: Q7a to Q14 recorded as decided where the roadmap names them (section 4; M13 to M18, M20, M26; section 10.1); "architecture approval is not risk acceptance" and the vault rule added (section 3 rules 8, 9; section 4 AR rows) | owner sections 2 and 3 |

No milestone was renumbered or dropped; the owner's numbering of section 29 is kept (OD-8). The
changes of 2026-12-11 add four slices (section 10.4) and no milestone.

## 9. NOT CONFIRMED

- Whether the F1 to F5 corrections are complete: they were folded into the designs in commit
  `d0dafc57` (2026-12-11; `POSTGRESQL-SCHEMA.md:16`, acceptance items 10-12 at `:707-713`;
  `EVENT-SCHEMA.md:433-436`; `MIGRATION-PLAN.md:242-243`), but no M13 code exists to prove them;
  F2 stays open by design until M13 measures a pattern.
- Whether dedicated disposable Linux and Windows staging environments (B1) and an ephemeral,
  secret-free CI job (B2) will exist; M12-S4 and the resume-based part of M22 depend on them.
- The sandbox mechanism that lets a test or build step earn `read_only` on Linux, Windows and
  macOS (`ORCHESTRATOR-DESIGN.md` section 20.16); until one is verified, those steps are
  `effectful` in M22.
- The release version numbers of M12 to M29: not set here.
- Whether the Play closed-test rule for a new personal account still applies when M25 starts.
- Whether Gemini CLI and Craft Anything expose what an adapter needs (OD-11 says "wherever
  supported"; nothing was checked for this file).
- No test named in this file was run for it; every expected result is a requirement, not a
  result.
- Whether the Android workflow-launch screen of M22 is fully covered by the existing boards
  (`V2-Eco-Workflow-Phone-Watch`, `V2-Android-Agents`); if not, it is drawn first (rule 13).
- Which milestones ship Windows and macOS headless agents: this roadmap schedules only the Linux
  service package (M16). Section 10.3 places their screens in M24 (Windows) and M25 (macOS) by
  fit; the gate moves with the package.
- Whether M20 builds the minimal approval control or ships with administrative operations
  disabled: the M20 plan chooses (Q13).
- The name "knowledge-node contract" appears in no design file. Section 10.5 assembles it from
  `POSTGRESQL-SCHEMA.md` section 6.6 and `ORCHESTRATOR-DESIGN.md` section 20.14, and places it in
  M18 next to the event catalogue. That placement is this file's choice under correction item 6.
- Issue and estimate counts after OC-1 option A and the OWN-19 card are kept in
  `docs/milestones/M11/GITHUB-PLAN.md` and `github-issue-manifest.json`, which are changed
  separately; this file does not restate them.
- Lines 1 to 868 (up to the end of the stage G dependency rows) keep their line numbers after the
  2026-12-11 changes, so citations of the form `ROADMAP-v2.md:<line>` in other files (all at or
  below line 812 when checked) still point at the same rows; several of those lines now hold
  longer text. Sections 6 (result), 7, 8 and 9 moved down by the 15 new dependency rows.

## 10. Owner acceptance of 2026-12-11: decisions and corrections

Source: owner decisions of 2026-12-11 (the owner's M11 closure instructions, sections 1 to 7 and
10), also recorded in [ARCHITECTURE-DECISIONS.md](ARCHITECTURE-DECISIONS.md) "Owner decisions of
2026-12-11" and [../docs/milestones/M11/OWNER-DECISIONS-PENDING.md](../docs/milestones/M11/OWNER-DECISIONS-PENDING.md).
They are decided. OD-1 to OD-12 are unchanged. Nothing below is implemented.

### 10.1 Architecture decisions Q7a to Q14

| Id | Decision (owner's wording) | Where this roadmap applies it |
|---|---|---|
| Q7a | APPROVED. Workspace is the tenancy and project grouping concept. Space is the terminal layout concept. Keep them separate in APIs, schema and UI. | section 4 row Q7; M13 criteria (d); every milestone that adds an API or screen |
| Q7b | APPROVED. Mode B uses an allow-listed encrypted byte relay. SSH remains end-to-end from the Hub. Connector policy must independently authorize targets. Do not transfer raw vault keys to the connector. | section 4 row Q7 (SC-5); M16 |
| Q7c | APPROVED. Use one shared Rust library with separate connector and headless-agent run modes. Separate machine and device identities. Preserve existing desktop identities and pairings. | section 4 row Q7; M13 (key mapping); M16 |
| Q8 | APPROVED WITH CONDITIONS. Operational activity: 5 years by default. Task artifacts: project lifetime plus 90 days. Diagnostic logs: 14 days by default. Security audit: 3 years by default, configurable minimum 1 year, subject to stricter client and legal requirements. Hot and warm boundaries must be measured in M13 and reviewed before M18. Deletion must propagate to authorized derivative stores, indexes, recordings and embeddings. | section 4 row Q8; M13 security and criteria (b); M18 "Closed before start"; M18, M26 deletion |
| Q9 | APPROVED. Assemble authorized cross-organization personal history at query time. Never automatically copy independent client data into personal storage. Keep Forever for client data requires explicit authorization from that client. | section 4 row Q9; M18 |
| Q10 | APPROVED. Personal AI prompt indexing remains disabled until explicitly enabled. Independent client prompt indexing is off by default. | section 4 row Q10; M26 |
| Q11 | APPROVED. Use at least 128-bit human-verifiable fingerprints for device pairing from M14, with complete cryptographic key verification and pinning. | section 4 row Q11, Q14; M14 |
| Q12 | APPROVED WITH CONDITIONS. Emergency access must be scoped, time-limited, read-only, reason-bound, MFA-protected and audited. Independent client organizations require organization-owner approval by default. Instance Administrator must never automatically inherit access to client data. | section 4 row Q12; M13 security and criteria (c); M17 |
| Q13 | APPROVED. Introduce a dedicated nas_admin grant. Administrative operations require authorization, step-up authentication and scoped approval. If the shared approval service is not yet available in M20, either implement the required minimal approval control or keep administrative operations disabled. | section 4 row Q13; M14 scope; M20; section 3 rule 15 |
| Q14 | APPROVED. Retain OpenSSH SHA256 fingerprints for SSH host keys with a visual verification grid. Use grouped hexadecimal fingerprints for OpTermix-native device and machine keys. Do not truncate cryptographic identity verification to the displayed fingerprint. | section 4 row Q11, Q14; M14, M15, M16; owner-action card OWN-19 (OC-1, OC-2) |

**Security risk acceptance (owner, 2026-12-11).** Architecture approval is not blanket
residual-risk acceptance. AR-1, AR-2, AR-3, AR-4, AR-6, AR-7 and AR-8 to AR-11 retain their
individual implementation gates and are reviewed with actual test evidence. Real credentials are
not enabled in the central SSH vault until its security gates pass. Tenant isolation, revocation
and security-preserving rollback requirements hold across every future database migration
(section 3, rules 7 and 8).

### 10.2 Herdr upstream (owner, 2026-12-11)

- herdr-core **0.1.22** stays the shipped runtime baseline. 0.1.23 is not adopted or executed on
  the production host.
- **B1 and B2 stay BLOCKED** and carry forward as **M12-S4 release gates**.
- **OC-7 and OC-8.** Dedicated disposable Linux and Windows staging environments are required for
  the B1 execution tests. Ephemeral, secret-free CI may perform the B2 source build and provenance
  verification. A normal hosted runner is not approved staging for executing the candidate. B2
  provenance requirements are not waived. R6 resume safety and R7 executable resolution remain
  mandatory gates.
- **OC-17.** herdr-app 0.1.21 integration stays optional M12 work on an isolated branch, done only
  after verifying the actual upstream version and establishing the upstream lock. The
  OpTermix-specific updater restrictions are kept.
- **OC-18.** The upstream R6 and R7 issue drafts are prepared for the owner's review. They are not
  published automatically.
- **OC-6.** The new backend branding compatibility proofs were accepted as SKIPPED for M11; they
  run in M12 (E2E-25 and the group proofs of `BRAND-MIGRATION-PLAN.md` section 3).

### 10.3 UI/UX screens not yet drawn: design gates per milestone

Source: [ui-ux/v2/README.md](ui-ux/v2/README.md) "What is not drawn" and M11 acceptance gate 24
([../docs/milestones/M11/MILESTONE-11-ACCEPTANCE.md](../docs/milestones/M11/MILESTONE-11-ACCEPTANCE.md)).
Each screen is drawn in the UI/UX v2 canvas and accepted before its code is written, in the
milestone below (section 3, rule 13). If a screen is built earlier than listed, its gate moves
with it.

| Screen not yet drawn | Milestone that implements it | Note |
|---|---|---|
| Grant dialogs (machine grants, `nas_admin`) | M14 | with the one-client rule of OC-16 |
| Vault recovery kit dialog | M15 | vault process, KEK and recovery kit; drawn and accepted 2026-12-27 |
| Mode B allow-list editor | M16 | Q7b |
| Emergency access request and approval dialogs | M17 | Q12; the approval state is in the M13 schema |
| Service identity dialogs | M17 | service identity administration (M26 depends on it) |
| Phone and tablet administration | M17 for each administration screen M17 ships on Android; the rest M25 | section 3, rule 10 |
| Windows headless agent screens | M24 (by fit; see section 9) | M16 ships the Linux service package only |
| macOS headless agent screens | M25 (by fit; see section 9) | macOS app is "design only" today |
| Spaces on phone and tablet | M25 | Q7a: "space" is the terminal layout |
| Phone workflow builder | M25 | M22 ships workflow launch only (see section 9) |
| Provider registry and prompt history on phone | M25 | drawn for the web only; web built in M21 |
| iOS add-machine and task detail | M25 | iOS app is "design only" today |
| A tablet held upright | M25 | tablet layouts |
| Loading and empty states of administration, phone and tablet screens | the milestone that builds each screen (M14 to M25) | the shared state boards are the pattern; each screen's own states are drawn with it |

### 10.4 Slices added by OC-1 option A

Source: [../docs/milestones/M11/GITHUB-DRY-RUN.md](../docs/milestones/M11/GITHUB-DRY-RUN.md)
section 4.5 (option A, chosen by the owner on 2026-12-11) and
[orchestration/ORCHESTRATOR-DESIGN.md](orchestration/ORCHESTRATOR-DESIGN.md) sections 20.2, 20.6,
20.7, 20.14 and 20.15. Same form as the other slices of the GitHub plan. Nothing here is
implemented.

#### M22-S8 Effective step classes and the verified machine sandbox capability

**Priority:** P0 · **Size:** M · **Estimate:** 3 · **Status:** Backlog · **Milestone:** M22

- **Objective.** A step's effective class is computed per attempt on the chosen machine;
  `read_only` is earned only by machine-verified isolation.
- **Scope.** Effective step class per attempt (`ORCHESTRATOR-DESIGN.md` section 20.2): a step the
  orchestrator cannot classify, an agent step, and tests, builds, package installs, scripts and
  container tools are `effectful` by default; `read_only` only when R1 to R5 (read-only or
  disposable source, no network, no credentials, no writes outside the sandbox, verified and
  reported by the machine) hold and are enforced by the machine executor; a verified machine
  `sandbox` capability per operating system; a provider's own read-only switch alone never earns
  `read_only`; a detected side effect downgrades the attempt; an `effectful` attempt is never
  retried automatically without reconcile (section 9 of that file).
- **Depends on.** M22-S4. The sandbox mechanism per operating system chosen
  (`ORCHESTRATOR-DESIGN.md` section 20.16); without it every test and build step stays
  `effectful`.
- **Acceptance.**
  - [ ] OR-13: a test step declared `read_only` on a machine without a verified `sandbox`
    capability runs as `effectful` and is not retried automatically; on a machine with it, a test
    that writes outside the sandbox, opens a network connection or reads a planted credential
    fails the attempt and downgrades it
  - [ ] threat T17 (side effects of steps called read-only) closed by test
  - [ ] threat review and TM-26 secret scan for what this slice adds
- **Evidence.** Test names or run ids on the release tree, recorded in the milestone's test report.

#### M22-S9 Content-addressed artifact transfer between dependent tasks

**Priority:** P1 · **Size:** M · **Estimate:** 3 · **Status:** Backlog · **Milestone:** M22

- **Objective.** Artifacts pass between dependent tasks by digest, inside one tenant.
- **Scope.** `ORCHESTRATOR-DESIGN.md` section 20.6: an artifact is identified by the SHA-256 of its
  plaintext and stored encrypted in object storage, keyed by `(organization_id, sha256)`; a
  download right bound to `(task, attempt, epoch, sha256)`; the machine checks SHA-256 and size
  before use; a mismatch ends the task FAILED with `artifact_digest_mismatch` and is never retried
  with other content; limits measured in M22 (proposals: 256 MiB per artifact, 32 outputs per task,
  2 GiB per run, an organization quota); media types from an allow-list; archives unpacked only
  inside the task's worktree; retention by the task artifact class (Q8: project lifetime plus
  90 days); deletion removes the object and history keeps the digest only.
- **Depends on.** M22-S3. Also uses encrypted object storage (M19).
- **Acceptance.**
  - [ ] OR-17: an artifact passed between tasks on two machines arrives with the same SHA-256; a
    changed byte is refused; organization B cannot fetch organization A's artifact by its digest,
    and the answer equals that for a random digest
  - [ ] threat T22 (cross-tenant artifact leakage) closed by test
  - [ ] threat review and TM-26 secret scan for what this slice adds
- **Evidence.** Test names or run ids on the release tree, recorded in the milestone's test report.

#### M23-S6 Scheduled workflows with time zone, overlap and authority rules

**Priority:** P1 · **Size:** M · **Estimate:** 3 · **Status:** Backlog · **Milestone:** M23

- **Objective.** A schedule starts runs of one published, pinned workflow version, once per slot,
  only while one person with the grants stands behind it.
- **Scope.** `ORCHESTRATOR-DESIGN.md` section 20.7: five-field cron with a minimum interval
  (proposal: 5 minutes); an IANA time zone, with a skipped local time firing once at the next valid
  minute and a repeated one firing once; inputs checked at save and at each fire; overlap policy
  `skip` (default), `queue_one` or `allow_parallel` (1 to 3); missed-run policy `skip` (default) or
  `run_once` within `max_lateness`; one authority person, never a service identity; the schedule
  is `suspended` (`authority_revoked`) within the OD-10 revocation target when that person loses
  a grant or membership; a schedule carries no approval; retiring the pinned version suspends it;
  one fire-decision row per `(schedule_id, scheduled_for)`, so a Hub restart never fires a slot
  twice.
- **Depends on.** M23-S3. Also uses revocation propagation (M14).
- **Acceptance.**
  - [ ] OR-18: a schedule in a daylight-saving time zone fires once per slot across the change; a
    Hub restart during a slot fires it once; overlap `skip` records `skipped_overlap`; removing
    the authority person's grant suspends the schedule within the revocation target
  - [ ] threat T21 (scheduled work outlives its authority) closed by test
  - [ ] threat review and TM-26 secret scan for what this slice adds
- **Evidence.** Test names or run ids on the release tree, recorded in the milestone's test report.

#### M26-S7 Workflow step `knowledge_retrieve` with source references

**Priority:** P2 · **Size:** S · **Estimate:** 1 · **Status:** Backlog · **Milestone:** M26

- **Objective.** A workflow step that returns tenant-scoped knowledge hits, each with its sources.
- **Scope.** `ORCHESTRATOR-DESIGN.md` section 20.14: the step runs in the knowledge worker and
  returns a typed `knowledge_context` output on the knowledge-node contract fixed in M18; it
  queries with the run's authorized actor's audience under row-level security, filtering before
  ranking and counting, never as a service identity, never as the Instance Administrator and
  never across organizations; a hit without a source reference is dropped; retrieved text is
  untrusted data and changes no provider, machine, permission, approval or step class; limits
  (proposals: 20 hits, 16 KiB of snippets per step); each retrieval is an activity event
  `knowledge.retrieved`; a deleted source leaves a tombstone, not its text.
- **Depends on.** M26-S2. Also uses the M18 knowledge-node contract and the M22 typed contracts.
- **Acceptance.**
  - [ ] OR-26: a `knowledge_retrieve` step of a run started by a person of client A returns only
    A's hits, each with source ids; the same step for a person of client B returns nothing of A,
    not even a count; a hit without a source is dropped
  - [ ] threat T22 (cross-tenant knowledge leakage through orchestration) closed by test
  - [ ] threat review and TM-26 secret scan for what this slice adds
- **Evidence.** Test names or run ids on the release tree, recorded in the milestone's test report.

### 10.5 The knowledge-node contract (correction item 6)

Fixed in **M18**, next to the event catalogue its source references point to, so that it exists
before M22; implemented for retrieval in **M26**. It is assembled from designs that already exist:

| Part | Source | Fixed in |
|---|---|---|
| Knowledge node: `knowledge.knowledge_entries` (ids, organization, client, project, machine, kind, title, body, generated flag with model and version, visibility, `rev`) | `POSTGRESQL-SCHEMA.md` section 6.6 | tenant columns and row-level security M13; contract v1 M18 |
| Source reference: `knowledge.knowledge_entry_sources` (event id, `event_received_at`), with `occurred_at` and `machine_id` from the event catalogue | `POSTGRESQL-SCHEMA.md` section 6.6; `EVENT-SCHEMA.md` | M18 |
| Node relationships: `knowledge.knowledge_relationships` | `POSTGRESQL-SCHEMA.md` section 6.6 | M18 |
| Retrieval hit: the `knowledge_context` output (snippet as untrusted text, record or event id, source references, generated flag, model and version, search mode) | `ORCHESTRATOR-DESIGN.md` section 20.14 | shape M18; built M26 (M26-S7) |

M18 acceptance for the contract: fixtures validate against the schema; a generated node without a
source reference is refused; a source reference resolves only to events in the reader's audience.
