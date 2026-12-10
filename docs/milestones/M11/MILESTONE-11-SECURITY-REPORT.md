# Milestone 11: security report

Security findings of Milestone 11: the state of v0.12.0, the target threat model, what the stage F
proofs exposed, and how M11 itself was run. **No security test of the product was run in M11.**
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
