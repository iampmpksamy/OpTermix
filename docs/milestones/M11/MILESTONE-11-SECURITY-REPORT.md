# Milestone 11: security report

Security findings of Milestone 11: the state of v0.12.0, the target threat model, what the stage F
proofs exposed, and how M11 itself was run. **No security test of the product was run in stages A-G; the final validation ran ten Hub security suites (section 7).**
Results of earlier milestones are cited with their date and source. Branch
`milestone/m11-architecture` at `3bbe0369`.

Main sources: [design/audit/SECURITY-GAP-ANALYSIS.md](../../../design/audit/SECURITY-GAP-ANALYSIS.md)
(state today), [design/security/THREAT-MODEL.md](../../../design/security/THREAT-MODEL.md) (target),
[design/upstream/UPSTREAM-SECURITY-REVIEW.md](../../../design/upstream/UPSTREAM-SECURITY-REVIEW.md),
the stage F evidence under [evidence/](evidence/).

## 1. Critical and high findings about the product today

| # | Finding | Severity (for the target) | Evidence | Mitigation (milestone) |
|---|---|---|---|---|
| S1 | The desktop installs and updates herdr-core without an OpTermix pin or hash: "Install" pipes the upstream installer to a shell, "Update" runs `hc update` to the latest; also inside WSL | High (threat 12) | `src/core_bin.rs:239-258,272-300`, `src/wsl.rs:526-545`; UPSTREAM-SECURITY-REVIEW.md:23-25 | upstream lock and pinned install and update paths (M12-S1, M12-S2) |
| S2 | Upstream publishes no signature, attestation, SBOM or provenance for herdr-core; tag and release commit unsigned; only integrity (hash) can be checked, not origin | High (threats 11, 12) | [CORE-0.1.23-VERIFICATION.md](evidence/stageF-core/CORE-0.1.23-VERIFICATION.md):32-34 (check 5a FAIL as an origin check) | reproducible-build comparison (B2) or owner's written acceptance before shipping 0.1.23 |
| S3 | No SBOM; container base images pinned by tag, not digest; Android dependencies not locked or verified; no scan of Android, `bun.lock`, OS packages or the image; desktop lockfile audit is warning-only (19 advisories, recorded 2026-11-28) | High (threat 11) | SECURITY-GAP-ANALYSIS.md:355-379 | blocking scans and SBOM for every lockfile (SEC-12, M12); signing M30 |
| S4 | Releases are unsigned (Windows MSI, Linux packages); `SHA256SUMS` sits on the same release page | High (threat 11) | SECURITY-GAP-ANALYSIS.md:375 | origin proof (attestation or detached signature) need not wait for M30 |
| S5 | A compromised Hub can do what each desktop's local policy allows (accepted risk AR-3); `view` and `layout_edit` are on after pairing, while a document says "default-deny" | Critical once the Hub holds the vault | SECURITY-GAP-ANALYSIS.md:59, :126-143 | vault in its own process (M15); AR-3 re-accepted before the vault stores a real key |
| S6 | Single owner: every signed-in client receives everything; no per-person isolation | Critical (threat 4) once tenants exist | [TECHNICAL-DEBT.md](../../../design/audit/TECHNICAL-DEBT.md):18-24; GAP-ANALYSIS risk 1 | tenant ids and RLS (M13), authorization engine (M14) |
| S7 | Evidence debt: most security PASS results are from 2026-11-28 on the M08 tree; 12 of 13 Hub suites are not in CI | High (cannot show controls still hold) | SECURITY-GAP-ANALYSIS.md:12-17; [CODEBASE-AUDIT.md](../../../design/audit/CODEBASE-AUDIT.md):412-421 | hand-run suites into CI (M12-S8) |
| S8 | A revoked browser session's sockets live up to 30 s | Medium | SECURITY-GAP-ANALYSIS.md:35 | 5 s target, 30 s maximum (OD-10), measured in M14 |

The sixteen threats of master prompt section 27, rated for the target, with the milestone that
must close each: SECURITY-GAP-ANALYSIS.md:88-105. Four are Critical: Hub compromise, cross-tenant
access, unauthorized command execution, and backup compromise once a vault exists.

## 2. Target threat model (design)

[THREAT-MODEL.md](../../../design/security/THREAT-MODEL.md) covers assets, actors, trust boundaries,
threats T1-T16 with controls and residual risk, accepted risks the target changes (section 7),
section 27 controls by milestone (section 8), and security work in every milestone (section 9).
Rules that do not change (section 2) include: raw private keys never reach client devices or any
log, export or embedding; recorded history is never an executable queue; authentication input is
never recorded (OD-1, OD-6).

Settled in stage D, each to the safer choice (activity log :34): the vault runs in its own process
from M15; key import is sealed to the vault so the Hub never sees the key; a second factor by M15
at the latest (the roadmap builds TOTP in M13); knowledge routes are scoped to an organization.

## 3. Findings exposed by the stage F proofs

| # | Finding | Effect | Where it is handled |
|---|---|---|---|
| F1 | Plain foreign keys let organization A reference organization B's row (RLS does not apply to foreign-key checks), and the error reveals whether an id exists in another tenant | cross-tenant reference and existence leak | composite `(id, organization_id)` keys, folded into the design in `d0dafc57`; proven only by M13 tests |
| F2 | GIN indexes for JSONB and full-text search are not used by the application role under RLS (operators not LEAKPROOF): 86 ms against 0.4 ms | performance pressure to weaken RLS | pattern to be measured and chosen in M13/M18; open by design |
| F3 | The event de-duplication key could not be unique on the partitioned table, and without `organization_id` another tenant's events were dropped | cross-tenant event loss (integrity) | receipt table with `organization_id`; stream names bound to the authenticated emitter (M13 schema, M16 ingestion) |
| F4 | Today's id validator accepts 26-character ids that cannot map to a uuid | import failure | importer refuses them (`E_ID_OVERFLOW`); live-id check before M13 cutover |
| F5 | RLS trusts the organization context the Hub sets: an Instance Administrator without membership saw rows once context was set; `current_setting(...)::uuid` fails on a pooled connection | isolation depends on the Hub | the Hub must never set an organization context for a caller without a membership or an audited emergency access (OD-9) |
| R6 | herdr-core 0.1.23 has no switch to turn OSC 7577 resume off: a recovered kept terminal may restart its program by itself | unattended program restart, against OD-12's "resume off by default" | an OpTermix measure proven by test T4 before M12 ships 0.1.23 |
| R7 | 0.1.23 puts the login shell's PATH first on an implicit core start; on Windows the caller's PATH is dropped | a different `hc` may run in terminals | explicit core start with an allow-listed environment; test T1 |

Sources: [MILESTONE-11-BLOCKERS.md](MILESTONE-11-BLOCKERS.md):18-19, :66-70;
[POSTGRES-PROTOTYPE-RESULTS.md](evidence/stageF-postgres/POSTGRES-PROTOTYPE-RESULTS.md) section 5.

Prototype controls that held (PASS, generated fixtures): RLS enabled and forced on every table,
0 rows of other tenants visible in every table and in 100 vector queries; roles NOSUPERUSER
NOBYPASSRLS; importer refuses the live file path, a non-empty target and another schema.

## 4. Accepted risks the owner must re-accept or decide

The owner signed AR-1 to AR-7 on 2026-11-28 for M08. The target changes the premise of several
([THREAT-MODEL.md](../../../design/security/THREAT-MODEL.md):321-339):

| Id | What changes | Re-accept or decide in |
|---|---|---|
| AR-2, AR-7 | Hub-owned machines shared by people of one OS user; more containers (PostgreSQL, workers) share the Hub host | M13, before merge |
| AR-3 | the Hub will hold the vault, recordings, prompts and tenants' data | M15, before the vault holds a real key |
| AR-1 | the TLS terminator sees every person's cookies and every tenant's traffic | M16 |
| AR-4 | Admins, not only the owner, approve devices | M17 |
| AR-8 to AR-11 (new, proposed) | redaction is imperfect; recordings and prompts readable by the Hub; prompt injection contained, not prevented; machine-reported actors are claims | AR-11 before M16; AR-8, AR-9 before M19; AR-10 before M22 |

## 5. How Milestone 11 itself was run

| Control | Result | Evidence |
|---|---|---|
| No unsigned upstream binary executed on the production host (OD-12) | held: archives extracted by streaming, no execute bit, no `--version`, no `ldd`, no container | CORE-0.1.23-VERIFICATION.md:7-10 |
| PostgreSQL proof isolated (OD-12) | held: pinned digest, `--network none`, no port, no mount, `cap-drop ALL` plus 3 capabilities, `no-new-privileges`, CPU, memory and PID limits; tmpfs data | POSTGRES-PROTOTYPE-RESULTS.md:55-84 |
| Clean-up by exact name, no prune | held: container and pulled image removed by name; Docker containers, volumes, networks unchanged (140, 42, 54) | same, :435-448; activity log :47 |
| Prototype password | generated in the start script's shell, passed as an environment variable, never written or printed | same, :78-80 |
| Live Hub and its data | not touched; no live container read | activity log; SECURITY-GAP-ANALYSIS.md:388-392 |
| Secrets, hosts and the owner's domain in the 203 added or changed files | scan of added lines (stage G, 2026-12-10T20:08Z): no private-key header or token pattern; IPv4 only loopback, `0.0.0.0` and documentation ranges; no domain | [MILESTONE-11-TEST-REPORT.md](MILESTONE-11-TEST-REPORT.md) G10 |
| GitHub changes | none (read-only `gh` calls only) | [GITHUB-PLAN.md](GITHUB-PLAN.md):3-5 |

One observation for the owner: the GitHub plan, the manifest, the plan file and the codebase audit
name the repository by its owner/name slug, because the `gh` commands need it. The repository is
public, so this discloses nothing new; it is noted because the reports avoid personal names.

## 6. Unresolved security risks

1. B1: no runtime evidence for herdr-core 0.1.23 (PATH, resume, lifecycle, protocol, rollback,
   Windows signature validity). 0.1.23 must not ship before T1, T4 and W1 pass.
2. B2: no reproducible-build comparison, so origin of the upstream binary is unproven.
3. F2: RLS-compatible indexing pattern not chosen.
4. Q11, Q14: fingerprint length for device pairing and how a Mode A host key is shown are open
   ([MILESTONE-11-HANDOVER.md](MILESTONE-11-HANDOVER.md) section 4).
5. AR re-acceptances of section 4 pending.
6. NOT CONFIRMED from the audit: the live Hub's settings and proxy, whether access control in
   front of the tunnel is set up, GitHub branch protection and secret scanning, Android at-rest
   handling of a half-typed input line, the integrity checks of third-party CI tools
   (SECURITY-GAP-ANALYSIS.md:386-408).

## 7. Final validation (2026-12-11)

Appended 2026-12-11 (local date; UTC 2026-12-10T21:33Z to 2026-12-11T00:30Z) at branch HEAD
`87eb49b4`. Results executed by the final-validation agents are cited from their evidence files;
the pre-push scan was run by this report's author. Nothing here is a production result.

### 7.1 Security tests newly executed on the 0.12.0 code

Ten of the twelve Hub suites CI does not run were executed in sandboxes on loopback on
2026-12-10 21:52Z-22:12Z: `m08-pairing` 72, `m08-sync` 47, `m08-connector` 54, `m08-security` 35 PASS
plus TM-30 OBSERVED (the documented accepted risk AR-2: `hc send` on the owning machine still
types while a web client holds control), `m08-files` 40, `m08-machines` 40, `m08-migrate` 14,
`m10-migrate` 8, `m10-mobile` 28, `lifetime-e2e` 10; 0 FAIL. `ssh-e2e` and `agents-e2e` SKIPPED
with reasons ([evidence/final-regression/REGRESSION-RESULTS.md](evidence/final-regression/REGRESSION-RESULTS.md)
sections 3.2 and 6). The Hub unit tests (219, including CSRF on every declared mutation) and the
browser security specs (TM-16 clipboard and escape sequences in Chrome) also passed. This closes
most of the evidence debt S7 for the 0.12.0 tree; a CI design for the suites is in
[SECURITY-SUITES-CI-PLAN.md](evidence/final-regression/SECURITY-SUITES-CI-PLAN.md) (M12-S8).

### 7.2 Findings and their state after the final validation

| # | Finding | State on 2026-12-11 | Evidence |
|---|---|---|---|
| S2 | upstream origin unproven | partly improved: the Windows files of 0.1.23 and 0.1.22 carry a **valid** Authenticode signature (offline check: digest, signer signature, chain to the Microsoft Identity Verification root, timestamp, CRLs), signer `CN=herdr` via a Microsoft identity-verified CA; Linux archives have no signature; that the validated identity is the upstream GitHub organization is NOT CONFIRMED; reproducible build still BLOCKED (B2) | [CORE-0.1.23-VERIFICATION.md](evidence/stageF-core/CORE-0.1.23-VERIFICATION.md) F1, F3 |
| S1 | unpinned install and update paths | unchanged in code; the exact check M12 must add per path is written (9 paths, including WSL and `HERDR_RELEASES_URL`) | same, F4 |
| S7 | evidence debt | mostly closed for 0.12.0 (7.1); the CI integration is M12 | REGRESSION-RESULTS.md |
| F1 | cross-tenant foreign references | **PASS** on the revised schema (43/43); one more leak of the same kind found (a unique key without `organization_id` answers "exists") and fixed in schema and design | [final-postgres/RESULTS.md](evidence/final-postgres/RESULTS.md) section 4 |
| F2 | RLS and search indexes | isolation **PASS**; performance MEASURED (forced RLS 471 ms; a reviewed `SECURITY DEFINER` function with a composite index 0.45 ms, 0 rows to an administrator without membership); vector search 0 foreign rows; pattern not adopted (owner decision before M13/M18); tenant isolation was not weakened for speed | same, section 8 |
| F3 | cross-tenant event suppression | **PASS** 13/13 and 10/10 concurrent; a deadlock found and fixed | same, section 4 |
| F4 | legacy ids | **PASS** on fixtures with a lossless UUID v8 mapping that keeps the wire id | same, section 5 |
| F5 | instance administrator isolation | **PASS at the database** (40/40: direct SQL, keyword, JSONB, trigram, vector and hybrid search all return 0 rows without membership or a live audited grant); API negative tests DESIGN ONLY / NOT RUN | same, section 6 |
| N1 (new) | a plain restore after cutover re-enabled 5 revoked credentials | designed fix: security journal replayed onto the restored copy, refusing a naive restore; prototype 22/22 PASS; **RG-1 to RG-8 are a mandatory M13 acceptance gate** | [ROLLBACK-SECURITY.md](../../../design/database/ROLLBACK-SECURITY.md) sections 1, 7, 8 |
| R6 | resume cannot be turned off in 0.1.23 | resolution designed without weaker permissions or root (supported `shell` configuration plus a downstream adapter); untested (T4, B1); residual risk for the owner (Windows not covered) | CORE-0.1.23-VERIFICATION.md F2; [OWNER-DECISIONS-PENDING.md](OWNER-DECISIONS-PENDING.md) Part 2 |
| R7 | PATH order on implicit start | resolution designed: explicit core start without SSH login variables on Linux; untested (T1, B1) | same, F2 |
| T17-T23 (new, design) | orchestrator threats: effectful steps marked read-only, code substitution, approval reuse or context swap, history turned into execution, schedules outliving authority, cross-tenant artifacts, resource exhaustion | controls designed: `read_only` must be earned by machine-verified isolation; approvals bind action, repository, branch, commit SHA, task, machine, workflow version and actor and are invalidated when any of them changes; replay is view-only | [THREAT-MODEL.md](../../../design/security/THREAT-MODEL.md) section 12; [ORCHESTRATOR-DESIGN.md](../../../design/orchestration/ORCHESTRATOR-DESIGN.md) sections 20.2, 20.12, 20.13 |

### 7.3 How the final validation itself was run

| Control | Result | Evidence |
|---|---|---|
| No upstream binary executed on the production host (OD-12) | held: Authenticode and hashes read from bytes; staging scripts only `bash -n` checked; they refuse the production host | CORE-0.1.23-VERIFICATION.md "Final validation"; [staging-package/scripts/guard.sh](staging-package/scripts/guard.sh) |
| PostgreSQL run isolated | held: image by digest, `NetworkMode=none`, no port, no bind mount, `CapDrop=[ALL]` plus 3, `no-new-privileges`, limits; password generated and never written; container, volume and image removed by exact name; no prune | final-postgres RESULTS.md sections 2, 12 |
| Regression runs isolated | held: throwaway `HOME` and XDG folders, `HISTFILE=` empty, display, D-Bus, SSH agent and keyring variables removed, loopback ports only, the repository's sandbox; live Hub not touched; `~/.bash_history` time unchanged | REGRESSION-RESULTS.md sections 2, 7 |
| FigCraft GUI test isolated | held: Xvfb with `-nolisten tcp`, no Wayland or D-Bus session, scratch `HOME`, a copy of the file, control port on loopback | FIGCRAFT-VALIDATION.md section 7 |
| Mermaid renderer | held: pinned 12.4.1, `sha512` and `sha1` match, registry signatures and SLSA provenance verified, origin-less page with every non-file request aborted (0 blocked), `securityLevel: 'strict'`, no HTML labels; not installed globally, not vendored | [design/system-map/build/README.md](../../../design/system-map/build/README.md) |
| GitHub | read-only; the dry-run script refuses write calls; nothing applied | [GITHUB-DRY-RUN.md](GITHUB-DRY-RUN.md) section 5 |
| Storage | read-only audit; nothing deleted or pruned | private infrastructure evidence, retained by the owner outside the public repository |
| Secrets, keys, tokens in the branch (338 files, all 26 commits) | none; internal host details found (P-1 to P-5) | [PRE-PUSH-REVIEW.md](PRE-PUSH-REVIEW.md) |

### 7.4 Unresolved security risks (current list)

1. B1: no runtime evidence for 0.1.23 (PATH, resume, lifecycle, protocol, rollback, Windows-native
   signature check). 0.1.23 must not ship before T1, T4 and W1 pass.
2. B2: no reproducible build; origin of the Linux binaries unproven.
3. R6 residual (adapter gaps, Windows) and the AR-6 basis change (OWNER-DECISIONS-PENDING.md
   Part 2; THREAT-MODEL.md:333 still says unchanged: the two disagree).
4. F2 pattern decision; F5 Hub-side checks and API tests (M13/M14); the worker role still trusts
   the raw organization setting (M14).
5. RG-1 to RG-8 rollback gate before any M13 cutover.
6. Q11, Q12, Q14 and the AR re-acceptances (AR-1 to AR-4, AR-7; new AR-8 to AR-11).
7. Pre-push findings P-1 to P-5: homelab host name, user name, internal paths and the storage
   audit's detail in a public repository (owner decides before the push).
8. Still NOT CONFIRMED from the audit: the live Hub's settings and proxy, access control in front
   of the tunnel, GitHub branch protection and secret scanning.

## Closure (2026-12-11)

Owner decisions of 2026-12-11, given after reviewing the export at `3246d9c1`, are recorded in
[OWNER-DECISIONS-PENDING.md](OWNER-DECISIONS-PENDING.md) Part 5. M11 is accepted as **PARTIALLY
COMPLETE** (OC-5), not COMPLETE AND VERIFIED. Gates: **31 MET, 2 PARTIALLY MET** (4, 24), after the
owner accepted the new-name branding proofs as SKIPPED for M11 (OC-6;
[MILESTONE-11-ACCEPTANCE.md](MILESTONE-11-ACCEPTANCE.md) section "Closure"). B1 and B2 stay
BLOCKED and are M12-S4 release gates; B3 is CLOSED for the 39 rendered diagrams. No product code
changed; no test of the product was re-run for the closure. M12 is PREPARED, NOT STARTED.

Security changes in the closure: the owner's architecture approval is **not** residual-risk
acceptance; AR-1, AR-2, AR-3, AR-4, AR-6, AR-7 and AR-8 to AR-11 keep their individual gates and
are reviewed with test evidence in their milestones ([../../../design/security/THREAT-MODEL.md](../../../design/security/THREAT-MODEL.md)
section 13). No real credentials in the central SSH vault until its security gates pass.
Security-preserving rollback (RS1-RS5, RG-1 to RG-8) now applies to every future database or schema
migration ([../../../design/database/ROLLBACK-SECURITY.md](../../../design/database/ROLLBACK-SECURITY.md)
section 9). Q12 emergency access and Q13 `nas_admin` conditions are in the design; schema gaps for
Q12 (MFA marker, approval state, approval audit events) are listed for M13. Pre-push: the public
tree is free of host names, home paths and the storage audit's host details after the closure
commit; the earlier commits are not (PRE-PUSH-REVIEW.md section 6).
