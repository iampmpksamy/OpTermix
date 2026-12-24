# Milestone 11: owner decisions (asked 2026-12-11, decided 2026-12-11: register in Part 5)

**The owner decided these items on 2026-12-11; the decisions are recorded in Part 5, which supersedes the "Recommended" lines of Parts 1-4.** Written 2026-12-11 (local date; 2026-12-10T23:46Z UTC) for sections 2 and 14 of the owner's M11
final-validation prompt. Branch `milestone/m11-architecture`, read at `75924e2f`. **Nothing in this
file is approved. Every "Recommended" line is a recommendation only; the owner decides.** No test
was run for this file. Results cited from other files keep their recorded date and source.

The owner decisions OD-1 to OD-12 are decided and are not asked again here
([../../../design/ARCHITECTURE-DECISIONS.md](../../../design/ARCHITECTURE-DECISIONS.md):68-81).
Where an open question touches one of them, it is cited as a fixed input.

## How to read this file

- **Part 1**: the open design questions Q7 to Q14
  ([MILESTONE-11-BLOCKERS.md](MILESTONE-11-BLOCKERS.md):51-57, :82), one block each.
- **Part 2**: accepted risks that need the owner's renewed approval, AR-3 first, then every other
  AR whose basis changes under the TO-BE design, then the proposed new AR-8 to AR-11 and one
  unnumbered residual risk found in the final validation.
- **Part 3**: the other open owner choices found on 2026-12-11 (GitHub, push, storage, staging
  machine, roadmap items).
- **Part 4**: a one-page summary table.

**What "blocks M11 closure" means here.** M11 closes when the owner accepts the M11 reports and
the branch is merged by pull request ([../../../design/ROADMAP-v2.md](../../../design/ROADMAP-v2.md):111).
M11 is an audit and design milestone; its acceptance gates ask for designs and proofs, not for
answers to every design question
([MILESTONE-11-ACCEPTANCE.md](MILESTONE-11-ACCEPTANCE.md):9-14). An unanswered question blocks M11
closure only if an M11 gate or M11 deliverable cannot be finished without it. A question that
only gates a later milestone is marked **"No (gates M__)"**. The status COMPLETE AND VERIFIED is
held back by B1 and B2 in any case ([MILESTONE-11-ACCEPTANCE.md](MILESTONE-11-ACCEPTANCE.md):65-76);
that is a separate matter from the decisions below.

---

## Part 1. Open design questions Q7 to Q14

None of Q7 to Q14 blocks M11 closure. Each has a proposal written into the design and marked for
the owner, except Q14, which had none. Each gates a later milestone, named per block.

### Q7. Three stage C proposals that OD-1 to OD-12 do not cover (SC-4, SC-5, SC-6)

Q7 bundles three separate decisions. They are presented one by one, because they gate different
milestones and can be answered separately.

#### Q7a. SC-4: "workspace" against "space"

| Field | Content |
|---|---|
| Decision ID | Q7a (SC-4); GitHub card OWN-07 (proposed, not created) |
| Exact question | Is "workspace" the tenancy level (organization → client → workspace → project), while the terminal layout on a core keeps the name "space", and are the two never merged? ([MILESTONE-11-BLOCKERS.md](MILESTONE-11-BLOCKERS.md):51; [ARCHITECTURE-DECISIONS.md](../../../design/ARCHITECTURE-DECISIONS.md):52) |
| Existing assumption | Yes, as proposed. The designs, the schema and the boards already use it ("keep them as proposed", BLOCKERS.md:51) |
| Alternatives | (A) as proposed: two words, two meanings. (B) one word "workspace" for both, distinguished by context. (C) rename the tenancy level to something else (for example "project group") and leave "workspace" unused |
| Recommended | **A.** "Space" is already the product's word for a core layout (web route Spaces, ADR-15, core document; ARCHITECTURE-DECISIONS.md:52). Merging the words would put one name with two meanings into APIs, tables and screens. C would rename a level the master prompt names |
| Security implications | Low but real: an authorization check written against the wrong "workspace" would test the wrong scope. Distinct names keep the tenancy filter (row-level security on `organization_id` and the workspace id) separate from layout objects that have no tenancy meaning |
| Implementation consequences | A: no change to the design. B: every API, table and board that says "space" or "workspace" must be re-read and partly renamed before M13 fixes the schema. C: schema, API and board renames |
| Milestone dependency | **M13** (the M13 schema fixes table and column names; [ROADMAP-v2.md](../../../design/ROADMAP-v2.md):123, :235) |
| Blocks M11 closure | **No (gates M13)** |

#### Q7b. SC-5: the Mode B connector relay form

| Field | Content |
|---|---|
| Decision ID | Q7b (SC-5); card OWN-07 |
| Exact question | Does Mode B relay a byte stream from the connector to `host:port` targets on an allow-list tied to grants, with the SSH session running end to end from the Hub, the credential lent by the vault, and the connector seeing only encrypted SSH traffic; and does the core's own one-hop forwarding stay rejected? (ARCHITECTURE-DECISIONS.md:53; BLOCKERS.md:51) |
| Existing assumption | Yes, as proposed. Written into [EXECUTION-PLANE.md](../../../design/architecture/EXECUTION-PLANE.md) section 3.2: the allow-list is a local file the machine owner controls; the Hub proposes entries, the connector owner confirms them |
| Alternatives | (A) as proposed. (B) the connector holds SSH credentials of its own network and dials the target itself (a connector-side SSH client). (C) keep ADR-19's rejection and offer only Mode A and Mode C |
| Recommended | **A.** It meets OD-2 (scoped SSH agent socket; raw private keys never on synchronized devices, ARCHITECTURE-DECISIONS.md:71) and OD-8 (connector relay in M16, :77). B puts vault keys or local keys on a device that also serves people; C drops a mode the master prompt requires |
| Security implications | A: a compromised connector can refuse, drop or observe connection metadata, but cannot read the SSH session or obtain a key; a compromised Hub can only reach targets on the connector's own allow-list. This supersedes ADR-19's rejection for this form only (ARCHITECTURE-DECISIONS.md:53). B widens the blast radius of a compromised connector to every credential it holds |
| Implementation consequences | A: relay stream type, allow-list file and confirmation flow, an OpenSSH `ProxyCommand` helper. That herdr-core's machine transport accepts this is NOT CONFIRMED and is an M16 test (EXECUTION-PLANE.md section 3.2) |
| Milestone dependency | **M16** (ROADMAP-v2.md:124, :349) |
| Blocks M11 closure | **No (gates M16)** |

#### Q7c. SC-6: one library with two run modes; a machine key apart from the device key

| Field | Content |
|---|---|
| Decision ID | Q7c (SC-6); card OWN-07 |
| Exact question | Are the desktop connector and the headless agent one Rust library with two run modes (`optermix-connector`, `optermix-agent`), does a machine get its own machine key apart from any device key, and does an existing paired desktop keep its present key (no new identity)? (ARCHITECTURE-DECISIONS.md:54) |
| Existing assumption | Yes, as proposed ([EXECUTION-PLANE.md](../../../design/architecture/EXECUTION-PLANE.md) section 3.3; [REMOTE-AGENT.md](../../../design/architecture/REMOTE-AGENT.md)) |
| Alternatives | (A) as proposed. (B) two separate code bases. (C) one library, but every existing desktop is re-enrolled with a new machine key |
| Recommended | **A.** It reuses the existing connector's typed operations, policy file and kill switch, and it keeps the rule that a migration alone never replaces an identity (OD-9 keeps the owner's pairings, ARCHITECTURE-DECISIONS.md:78). C breaks that rule; B doubles the security-critical code to review |
| Security implications | A: one defect affects both modes, so tests must cover both. Separate machine and device keys let a machine be revoked without unpairing a person's device and the other way round. Keeping the present key for existing desktops avoids a mass re-pairing, which is itself a phishing opportunity (AR-4) |
| Implementation consequences | A: key tables in the M13 schema carry two key kinds; the headless mode is built in M16 (card M16-S2). B: a second program to package, test and update. C: every paired desktop re-pairs |
| Milestone dependency | **M13** (key mapping in the schema), **M16** (headless mode) (ROADMAP-v2.md:123) |
| Blocks M11 closure | **No (gates M13)** |

### Q8. Retention periods OD-7 does not name, storage-stage boundaries, and the audit floor

| Field | Content |
|---|---|
| Decision ID | Q8; card OWN-08 |
| Exact question | What is the retention of (1) other operational activity (terminal lifecycle, file and Git operations, sync conflicts), (2) task artifacts, (3) diagnostic logs; where are the hot and warm stage boundaries; and may the 3-year security-audit floor be lowered? (BLOCKERS.md:52) |
| Existing assumption | (1) 5 years, with the command history it explains; (2) life of the project plus 90 days; (3) 14 days of container log rotation; floor not lowerable below 1 year ([DATA-PLANE.md](../../../design/architecture/DATA-PLANE.md):157, :165-167; BLOCKERS.md:52). Hot and warm day boundaries: open (DATA-PLANE.md:243-245; [POSTGRESQL-SCHEMA.md](../../../design/database/POSTGRESQL-SCHEMA.md):776-778) |
| Alternatives | For (1): 5 years (proposal), or 3 years like the security audit, or 90 days like full recordings. For (2): project life + 90 days (proposal), or a fixed period, or same as the task history (5 years, OD-7). For the floor: (a) 1 year minimum (proposal), (b) 3 years fixed, (c) no floor |
| Recommended | **Keep the proposal for (1), (2), (3) and the 1-year floor**, and let M13 propose the hot and warm day boundaries from measured partition sizes, for the owner to confirm in M18. Reason: (1) explains command history, which OD-7 keeps 5 years, so a shorter period would leave commands without context; (2) artifacts can be large and may hold client code, so tying them to the project limits what is kept; a 1-year floor keeps an investigation window while letting a small installation save space |
| Security implications | A floor lower than the time needed to notice a compromise destroys evidence. Longer retention of artifacts and activity widens what a database or backup compromise exposes (T13, T14). OD-7 requires deletion to reach summaries, embeddings, recordings and indexes |
| Implementation consequences | Values are seed rows of the retention policy table (`floor_days`, `hot_days`, `warm_days`, POSTGRESQL-SCHEMA.md:541-544); all are configurable (OD-7), so a later change is a policy change, not a migration |
| Milestone dependency | **M13** for the audit and pairing part; **M18** for the rest (ROADMAP-v2.md:125, :235, :407) |
| Blocks M11 closure | **No (gates M13)** |

### Q9. Personal history across machines of independent client organizations

| Field | Content |
|---|---|
| Decision ID | Q9; card OWN-09 |
| Exact question | OD-1 gives the owner's personal workspace history "across all authorized machines"; OD-4 isolates independent client organizations. How do both hold when a machine belongs to an independent client organization? (BLOCKERS.md:53) |
| Existing assumption | Personal history is assembled at query time from each organization the person currently belongs to, under that organization's rules; nothing is copied across the boundary; a Keep Forever archive may hold client content only with that client's authorization ([KNOWLEDGE-PLANE.md](../../../design/architecture/KNOWLEDGE-PLANE.md):145-149) |
| Alternatives | (A) query-time assembly (proposal). (B) a copy of the person's own activity into the personal workspace at the time it happens. (C) personal history covers only the person's own organizations; client organizations are searched separately, one at a time |
| Recommended | **A.** It is the only option where removing the person from a client organization also removes that client's content from their personal history at once, which OD-4 ("no client's data is exposed to another", ARCHITECTURE-DECISIONS.md:73) requires. B creates a copy outside the client's tenant boundary; C loses most of what OD-1 asks for |
| Security implications | A keeps every row inside its tenant and every query under that tenant's row-level security and current membership. B would need its own retention and deletion propagation and would survive a membership removal |
| Implementation consequences | A: a federated query over the person's memberships; slower than one table; ranking across organizations needs care. No schema change beyond what M13 holds |
| Milestone dependency | **M18** (ROADMAP-v2.md:126, :407) |
| Blocks M11 closure | **No (gates M18)** |

### Q10. Personal-workspace AI prompt text in the knowledge search

| Field | Content |
|---|---|
| Decision ID | Q10; card OWN-10 |
| Exact question | Is AI prompt text of the personal workspace indexed into the knowledge search by default? (Client organizations are off by default.) (BLOCKERS.md:54) |
| Existing assumption | Off until enabled in the personal workspace (BLOCKERS.md:54) |
| Alternatives | (A) off until enabled (proposal). (B) on by default for the personal workspace. (C) metadata only (titles, times, project), never prompt text |
| Recommended | **A.** Prompts often hold pasted secrets, client names and code. Redaction is imperfect (proposed AR-8), so indexing should follow an explicit choice. B is convenient but indexes before the owner has seen the redaction miss rate that M19 must measure |
| Security implications | Indexed prompt text enters embeddings and search results; deletion must reach them (OD-7). Off by default keeps the exposure of a search or MCP compromise smaller |
| Implementation consequences | One policy flag per workspace, read by the indexer in M26. No schema change |
| Milestone dependency | **M26** (ROADMAP-v2.md:127, :712) |
| Blocks M11 closure | **No (gates M26)** |

### Q11. 128-bit fingerprints for device pairing, and from which release

| Field | Content |
|---|---|
| Decision ID | Q11; card OWN-11 |
| Exact question | OD-10 sets a human-verifiable fingerprint of at least 128 bits for machine enrollment. Does the same apply to device pairing, and from which release? (BLOCKERS.md:55) |
| Existing assumption | Yes, from the release that changes the pairing screens, M14 or M16 (BLOCKERS.md:55). Today pairing uses a 50-bit code stored hashed and a 64-bit fingerprint ([SECURITY-GAP-ANALYSIS.md](../../../design/audit/SECURITY-GAP-ANALYSIS.md):47; [API-OVERVIEW.md](../../../design/api-contracts/API-OVERVIEW.md):145) |
| Alternatives | (A) yes, from M14. (B) yes, from M16 with machine enrollment. (C) no: pairing keeps 64 bits, because a person and an approver compare it at the same time inside an owner-opened window |
| Recommended | **A, M14.** The roadmap gate already places Q11 before M14 (ROADMAP-v2.md:128, :266), M14 changes the pairing and machine screens, and Admins start approving members' devices in M17 (AR-4), where a longer fingerprint matters more. One fingerprint format for devices and machines also means one comparison habit |
| Security implications | 64 bits is enough against chance collision but gives little margin against a prepared attacker who can grind keys for a matching prefix; 128 bits removes that. Today's controls (window, typed code, step-up, one device per window) stay |
| Implementation consequences | New fingerprint rendering on every client's pairing screen (web, desktop, Android; later iOS and Wear). Existing paired devices keep their keys; only the display changes. Tests for both lengths during a transition |
| Milestone dependency | **M14** (ROADMAP-v2.md:128) |
| Blocks M11 closure | **No (gates M14)** |

### Q12. Emergency access: approval before, or visibility after

| Field | Content |
|---|---|
| Decision ID | Q12; card OWN-12 |
| Exact question | When an Instance Administrator uses emergency access to an organization's confidential content, must that organization's Owner approve first, or may the Owner only see it afterwards? (BLOCKERS.md:56) |
| Existing assumption | Reason, step-up, time limit, read-only, named resources of one organization, a security audit record visible to the Owner and Auditors; **no second approver** ([CONTROL-PLANE.md](../../../design/architecture/CONTROL-PLANE.md):56-61; schema `identity.emergency_access`, POSTGRESQL-SCHEMA.md:190-193). The database side was tested on 2026-12-10 UTC: with a live grant the administrator reads only the granted classes and cannot write; expired, ended and foreign grants open nothing (recorded, [evidence/final-postgres/RESULTS.md](evidence/final-postgres/RESULTS.md) section 6; BLOCKERS.md:75) |
| Alternatives | (A) visibility after the fact only (proposal). (B) the Organization Owner approves before access starts. (C) a per-organization policy: approval required, or after-the-fact allowed; with a time-out fallback ("approve within N minutes or access starts and is flagged") as an option |
| Recommended | **C, with "approval required" as the default for independent client organizations and "after the fact" as the default for the owner's own organizations.** Reason: on a single-person Hub the Instance Administrator and the Owner are the same person, so a second approver adds nothing there; for an independent client organization (OD-4), which may have its own users and its own trust in the operator, prior consent is what the client would expect. OD-9 requires only "explicit and audited" (ARCHITECTURE-DECISIONS.md:78), so all three options are within it |
| Security implications | A lets one compromised Instance Administrator account read a client's content before anyone can object; detection is only after the fact. B and C need a working Owner channel; if the Owner is unreachable in an outage, B leaves no way in, which is why C offers a flagged fallback. In every option the access stays read-only and never reveals a private key (CONTROL-PLANE.md:61) |
| Implementation consequences | A: as designed. B or C: an approval state (requested, approved, denied, expired) on `identity.emergency_access`, an approval route and screen, notification to the Owner; the row-level security check opens access only for an approved grant. Must be in the M13 schema |
| Milestone dependency | **M13** (`emergency_access` rows are in the M13 schema; ROADMAP-v2.md:129, :235) |
| Blocks M11 closure | **No (gates M13)** |

### Q13. A `nas_admin` grant

| Field | Content |
|---|---|
| Decision ID | Q13; card OWN-13 |
| Exact question | Is there a separate machine-grant capability `nas_admin` for NAS administrative changes, never implied by `view`, `files` or `control`? (BLOCKERS.md:57) |
| Existing assumption | Add it, with approval and step-up at the time of each change; typed actions only (restart a named service or container, start a scrub or a SMART self-test); never queued or replayed ([NAS-MANAGER.md](../../../design/architecture/NAS-MANAGER.md):116-124) |
| Alternatives | (A) add `nas_admin` (proposal). (B) reuse `control` for NAS changes. (C) no NAS administrative changes from OpTermix; read-only monitoring only |
| Recommended | **A.** `control` lets a person type into terminals; mixing it with NAS changes would give every operator NAS administration. C is safer but drops a master-prompt feature. A keeps the SC-3 grant vocabulary that OD-9 confirmed and adds one word |
| Security implications | A: a separate grant, approval and step-up limit what a stolen session can do on a NAS. The collector stays read-only by default without the Docker socket (THREAT-MODEL.md section 9, M20 row) |
| Implementation consequences | One capability in the M14 grant list and its checks; the approval service is needed by M20 |
| Milestone dependency | **M14** (grant vocabulary); hard stop **M20** (ROADMAP-v2.md:130, :487) |
| Blocks M11 closure | **No (gates M14)** |

### Q14. How a Mode A host key is shown for comparison

| Field | Content |
|---|---|
| Decision ID | Q14; **no GitHub card existed** (card OWN-19 added on 2026-12-11, Part 5.4) (0 matches in [github-issue-manifest.json](github-issue-manifest.json) and [GITHUB-PLAN.md](GITHUB-PLAN.md)); the handover asks for one ([MILESTONE-11-HANDOVER.md](MILESTONE-11-HANDOVER.md):102) |
| Exact question | How is a Mode A (Hub SSH) host key shown for comparison: the 128-bit grouped hex of OD-10, the OpenSSH `SHA256:` base64 form people know, or both side by side (as the v2 boards draw it)? (BLOCKERS.md:82) |
| Existing assumption | None decided. Today the web shows `SHA256:…` plus a 4×4 grid ([gateway/src/hostkey.rs](../../../gateway/src/hostkey.rs):10-14). Raised in stage E ([BUILD-ACTIVITY-LOG.md](BUILD-ACTIVITY-LOG.md):41) |
| Alternatives | (A) OpenSSH `SHA256:` only. (B) grouped hex of 128 bits only. (C) both side by side. (D) `SHA256:` as the comparison value, the grid as a visual aid (today), and grouped hex only for OpTermix's own machine and device keys |
| Recommended | **D.** A host key is compared against what the target's administrator can print with standard tools (`ssh-keygen -l` prints the `SHA256:` form). The `SHA256:` form carries the full 256-bit hash, so it already meets OD-10's "at least 128 bits". A second format for the same key on the same screen invites comparing the wrong one. Grouped hex suits OpTermix-made keys, where OpTermix also controls the other screen |
| Security implications | The risk is a person accepting a wrong key because the two sides show different formats. D keeps one format per kind of key. C doubles the reading effort; B forces a conversion the person cannot do by hand |
| Implementation consequences | D: no change for host keys; the OD-10 grouped hex is used for machine enrollment (M16) and, if Q11 is A, device pairing (M14). The v2 boards that draw both side by side would need a note or a correction (board list not checked for this file: NOT CONFIRMED which boards) |
| Milestone dependency | **M14** (machine registry screens) or **M15** (vault onboarding) (HANDOVER.md:100) |
| Blocks M11 closure | **No (gates M14 or M15)**. A missing owner-action card for Q14 should be added before the GitHub plan is applied (Part 3, OC-2) |

---

## Part 2. Accepted risks that need renewed owner approval

The owner signed AR-1 to AR-7 on 2026-11-28 for M08 ([../../ECOSYSTEM-SECURITY.md](../../ECOSYSTEM-SECURITY.md):138-146).
The M08 security report of the same day still says "not signed"
([../../MILESTONE-08-SECURITY-REPORT.md](../../MILESTONE-08-SECURITY-REPORT.md):213-214); it was written
before the sign-off, and ECOSYSTEM-SECURITY.md (last changed 2026-12-10) shows the signatures. The
target design changes the premise of several of them; each must be **re-accepted before the code
that changes its premise is merged** ([THREAT-MODEL.md](../../../design/security/THREAT-MODEL.md):321-339).
**None of them blocks M11 closure:** M11 changes no product code
([MILESTONE-11-ACCEPTANCE.md](MILESTONE-11-ACCEPTANCE.md):53), so no signed premise has changed yet.

### AR-3. A compromised Hub (first, because the vault changes it most)

| Field | Content |
|---|---|
| Risk | A compromised Hub can act on machines. Signed wording: "A compromised Hub has owner-level control within each desktop's enabled capabilities" (ECOSYSTEM-SECURITY.md:142) |
| Current acceptance | Signed 2026-11-28. Premise: the Hub holds **no secret that opens a machine**; the blast radius on desktops is cut by local policy, kill switch and local audit (TM-11) ([SECURITY-GAP-ANALYSIS.md](../../../design/audit/SECURITY-GAP-ANALYSIS.md):128-132) |
| What changes, and why the vault matters | Under the TO-BE design the Hub holds the **SSH credential vault** (SD-3, OD-2), performs central SSH (Mode A), lends signatures for Mode B, stores **recordings and prompts** (SD-2, OD-1, OD-6) and serves **several tenants** (OD-4). A compromised Hub would no longer be limited to "what desktops allow": it could obtain SSH signatures for every target with a grant, and read every recording, prompt and knowledge item it can decrypt, for every organization. The premise "no secret that opens a machine" no longer holds (SGA:136-138). Severity rises to Critical (SGA:139-140). Hub-owned machines have no machine-side policy layer at all today (SGA:129-131) |
| Proposed new wording (design) | "While compromised, the Hub can act within each machine's local policy for every tenant, obtain SSH signatures from the vault for targets that have grants (never the private keys), and read activity, recordings and knowledge it can decrypt. Limits: local policy, kill switch, local audit, vault isolation, tamper-evident log, encrypted backups." (THREAT-MODEL.md:331) |
| Options | (A) re-accept with the new wording, with its preconditions: vault in its own process from M15 (decided by the stage lead to the safer choice, THREAT-MODEL.md:26-31), TOTP by M15, tamper-evident audit (M13), encrypted backups (M13). (B) re-accept with a narrower scope: vault holds keys only for machines of the owner's own organizations until an external key store (hardware or remote KMS) exists. (C) do not re-accept: no vault keys in the Hub; Mode A keeps hand-placed keys and Mode B/C only |
| Recommended | **A, and only after its preconditions are proven by test**: (1) read access to the Hub's database and files alone yields no usable private key; (2) a machine's own policy refuses what it forbids when the Hub asks; (3) an altered or deleted audit record is detected (closing proof, SGA:141-143; THREAT-MODEL.md:185-187). The words "never the private keys" are true only when the vault is its own process (THREAT-MODEL.md:28-29). If any of the three tests fails, B is the fallback |
| Security implications | A accepts a single point of high value; the controls make it harder to reach and detectable, not impossible. C keeps today's premise but contradicts OD-2 (vault approved) |
| Must be re-accepted by | **Before M15 stores a real credential** (ROADMAP-v2.md:133, :316; card OWN-15) |

### AR-2. Same-user local programs type past the control lease

| Field | Content |
|---|---|
| Risk | Programs running as the same OS user (`hc` CLI, mods, agents using `hc send`) can type past the lease and read `policy.json` (ECOSYSTEM-SECURITY.md:141) |
| Current acceptance | Signed 2026-11-28; herdr-core has no exclusive-input attach; the OS user is the core's only boundary. Observed as designed in the 2026-12-10 regression run (`m08-security` 35 PASS + 1 OBSERVED = TM-30; recorded, [evidence/final-regression/REGRESSION-RESULTS.md](evidence/final-regression/REGRESSION-RESULTS.md):19-20) |
| What changes | Unchanged on desktops. On headless agents the service user becomes the boundary. On **Hub-owned machines several people share one OS user**, so with multi-user (OD-4, OD-9) one person's program can type into another person's terminal (THREAT-MODEL.md:330) |
| Options | (A) re-accept with the added sentence "On Hub-owned machines, people of one client only, until separated" (THREAT-MODEL.md:330). (B) refuse sharing: one person per Hub-owned OS user from M13. (C) build per-person OS users on Hub-owned machines before multi-user ships |
| Recommended | **A for M13, with the shared-OS-user decision (Part 3, OC-16) answered in M13 and built or bounded by M17** (ROADMAP-v2.md:131, :377). Reason: M13 adds tenants to the data but no second person's terminals yet; the separation work belongs with M17's per-person devices |
| Security implications | Until separated, a person granted a Hub-owned machine can affect others on it; limiting a machine to one client keeps that inside one client |
| Must be re-accepted by | **Merge of the M13 code** (ROADMAP-v2.md:132; card OWN-14) |

### AR-7. A local process on the Hub host can set the client-address header

| Field | Content |
|---|---|
| Risk | A process on the Hub's host that reaches the Hub's loopback port can set the trusted client-IP header and so choose the address used for rate limits and audit (ECOSYSTEM-SECURITY.md:146) |
| Current acceptance | Signed 2026-11-28; the header is trusted only from the configured proxy address; owner sessions and step-up do not depend on the address |
| What changes | More containers share the host and the internal network: PostgreSQL, activity worker, orchestrator, knowledge worker, object storage, backup (SD-7; THREAT-MODEL.md:334). Each is a new local process that could forge the header |
| Options | (A) re-accept. (B) bind the proxy hop to a unix socket or mTLS (the "future fix", ECOSYSTEM-SECURITY.md:146), so no other container can reach the address-trusting listener |
| Recommended | **B in M13**, with A as a stop-gap only if B slips. Reason: M13 is where the extra containers arrive; the audit chain built in M13 should not record forgeable addresses |
| Security implications | A forged address can dodge per-address lockout and mislead the audit log; it cannot sign in by itself |
| Must be re-accepted (or closed) by | **Merge of the M13 code** (ROADMAP-v2.md:132; card OWN-14) |

### AR-1. The TLS terminator is trusted for confidentiality

| Field | Content |
|---|---|
| Risk | An active relay at the TLS terminator (for example the tunnel edge) can inject frames after a genuine connector handshake (ECOSYSTEM-SECURITY.md:140) |
| Current acceptance | Signed 2026-11-28, because the terminator already sees the owner's password |
| What changes | The terminator would see **every person's cookies and every tenant's traffic**, and headless agents (M16) would use the same path (THREAT-MODEL.md:329) |
| Options | (A) re-accept: "trusted for confidentiality for all tenants". (B) private network URL only for tenants and agents. (C) access control with MFA in front of the tunnel. (D) channel-bound framing (X25519 plus AEAD bound to the handshake) in a new protocol version (THREAT-MODEL.md:329; [WEBSOCKET-CONTRACTS.md](../../../design/api-contracts/WEBSOCKET-CONTRACTS.md):27, :218) |
| Recommended | **D for machine links (agents and connectors) in M16, plus C for browsers; A only for browser traffic in the meantime.** Reason: once other tenants and unattended agents use the path, a single trusted third party for all of them is a larger exposure than the owner's own login; channel binding removes the injection risk for machine links without trusting the edge |
| Security implications | A keeps a third party able to read and inject into all tenants' sessions. D needs a negotiated protocol version, tested old against new (G9 rule) |
| Must be decided by | **M16 merge** (ROADMAP-v2.md:134; card OWN-16) |

### AR-4. A pairing approver may approve an attacker's device

| Field | Content |
|---|---|
| Risk | An approver accepts a pairing request without comparing fingerprints (ECOSYSTEM-SECURITY.md:143) |
| Current acceptance | Signed 2026-11-28 for one approver, the owner |
| What changes | **Administrators approve members' devices** (M17); more approvers, more chances (THREAT-MODEL.md:332) |
| Options | (A) re-accept with "the same fingerprint step for every approver". (B) require the device's own person to confirm too (two-sided comparison). (C) only Organization Owners approve |
| Recommended | **A, with Q11 (128-bit fingerprints) in place before M17.** Reason: the controls (window, typed code, fingerprint tick, step-up, one device per window) scale to more approvers; Q11 strengthens the step they all share |
| Security implications | Each extra approver is one more account an attacker may phish |
| Must be re-accepted by | **M17 merge** (ROADMAP-v2.md:135; card OWN-17) |

### AR-6. `hc connect` starts the session's core by itself (basis changes with core 0.1.23)

| Field | Content |
|---|---|
| Risk | `hc connect` autostarts the session's core when the desktop is not running (ECOSYSTEM-SECURITY.md:145) |
| Current acceptance | Signed 2026-11-28 because 0.1.22 has no connect-existing option. THREAT-MODEL.md:333 lists AR-5 and AR-6 as "unchanged" |
| What changes (finding of this file; THREAT-MODEL.md disagrees) | In 0.1.23 an **implicitly** started core (the `hc connect` case) no longer inherits the caller's environment and puts the login shell's `PATH` first (R7, BLOCKERS.md:19; [HERDR-CORE-COMPARISON.md](../../../design/upstream/HERDR-CORE-COMPARISON.md):117-118). So the autostart that AR-6 accepts behaves differently under 0.1.23: the bundled `hc` can lose to another `hc` on `PATH`. The planned measure (explicit start, SSH login variables removed; [EXECUTION-PLANE.md](../../../design/architecture/EXECUTION-PLANE.md) section 13) replaces the implicit start where OpTermix starts the core |
| Options | (A) re-accept AR-6 unchanged when 0.1.23 is adopted. (B) re-accept with the added condition "OpTermix never relies on an implicit start; T1 proves the bundled core wins". (C) close AR-6 if every OpTermix path starts the core explicitly |
| Recommended | **B at M12-S4 (adoption of 0.1.23), then C if T1 shows no implicit start remains.** On 0.1.22 nothing changes |
| Security implications | Under 0.1.23 without the measure, a different `hc` earlier on the login `PATH` could run in terminals |
| Must be re-accepted by | **M12-S4, before 0.1.23 is adopted** (not in THREAT-MODEL.md section 7; proposed here) |

### AR-5. Takeover settle window

Basis unchanged: the takeover drain behaviour is OpTermix's and the core's, not changed by the
TO-BE design (THREAT-MODEL.md:333). No renewed approval is needed. Listed for completeness.

### Proposed new accepted risks AR-8 to AR-11 (first acceptance, not renewal)

These are proposed by the threat model and have never been signed (THREAT-MODEL.md:336-339; card
OWN-18). Each is a first decision, needed only when the milestone that makes it real starts.

| Id | Risk | Why it arises | Options | Recommended | Needed by |
|---|---|---|---|---|---|
| AR-8 | Redaction is imperfect: a secret can survive in a recording, prompt or index | master prompt section 17; output may hold secrets (OD-6) | accept with a measured miss rate written down (THREAT-MODEL.md:269); or keep recording off for client organizations until a target is met | **accept, conditioned on the measured miss rate from M19's secret fixtures** | before **M19** (ROADMAP-v2.md:136, :448) |
| AR-9 | Recordings and prompts are encrypted at rest but readable by the Hub that serves them (no end-to-end encryption) | the Hub must serve playback and search | accept; or end-to-end encryption to viewer devices (no server search) | **accept**, with AR-3's new wording covering the same Hub | before **M19** |
| AR-10 | Prompt injection is contained, not prevented | injection cannot be filtered (THREAT-MODEL.md:249) | accept with containment (scoped approvals, sandboxed steps, T17-T23); or no unattended agent steps | **accept, only with the M22 sandbox gate in place** (ROADMAP-v2.md:577-579) | before **M22** |
| AR-11 | Actor fields reported by a machine are claims, not proof | a machine reports who ran a command; the Hub stamps the link identity (WEBSOCKET-CONTRACTS.md:265) | accept and label such fields as "reported by machine"; or accept only Hub-observed actors | **accept, with the label shown in every view** | before **M16** ingestion stores them (ROADMAP-v2.md:349) |

### Residual risk of the R6 resume adapter (no AR id yet)

| Field | Content |
|---|---|
| Risk | With the recommended R6 adapter (start commands unset `OSC7577_TOKEN`; the Hub's core gets a wrapping `shell` setting; resume records audited), any program running as the same user can still read the token from the core's private `terminals.json`; a recovered shell of a connector-started terminal on a desktop whose own config has no wrapper gets a fresh token; **Windows is not covered** ([CORE-0.1.23-VERIFICATION.md](evidence/stageF-core/CORE-0.1.23-VERIFICATION.md):558-563) |
| Current acceptance | None. The verification file asks the owner "to accept or not" |
| What changes | It exists only if 0.1.23 is adopted |
| Options | (A) accept for Linux and the Hub, and do not adopt 0.1.23 on Windows until an upstream switch or a Windows design exists. (B) accept for all platforms. (C) do not accept: wait for the upstream switch (patch and issue drafted, not filed: CORE-0.1.23-VERIFICATION.md:589-620) |
| Recommended | **A.** The same-user part is the AR-2 boundary again (hostile same-user code has other ways to persist). The Windows gap is a functional gap against OD-12's "resume off by default", which B would accept silently |
| Must be decided by | **M12-S4**, together with T4 results |

---

## Part 3. Other open owner choices found on 2026-12-11

| Id | Choice | Source | Options | Recommended | Blocks M11 closure |
|---|---|---|---|---|---|
| OC-1 | Four orchestrator corrections (OR-13, OR-17, OR-18, OR-26) have no slice card | the 2026-12-11 dry run at `3246d9c1` (GITHUB-DRY-RUN.md, superseded; now its section 6) | **A**: add 4 issues M22-S8, M22-S9, M23-S6, M26-S7 (178 issues, estimate 600; GITHUB-PLAN counts 233 → 237). **B**: fold the acceptance lines into M22-S4, M22-S3, M23-S3 (retitled "Workflow templates, versions and schedules") and M26-S2 (174 issues kept) | **A.** OR-13 (earned step classes and the sandbox capability) is a P0 security control behind threat T17; a card of its own makes it visible on Project 8 and keeps it from being closed as a side line of retry safety. The cost is four cards and a small count change | No (gates the GitHub apply) |
| OC-2 | Go-ahead to apply the GitHub plan (OWN-04) | [GITHUB-DRY-RUN.md](GITHUB-DRY-RUN.md) section 5; [GITHUB-PLAN.md](GITHUB-PLAN.md) section 6 | apply now (after M11 merge); apply before merge; do not apply | **Apply after the M11 pull request is merged**, because the issue bodies cite files on the M11 branch (GITHUB-DRY-RUN.md section 5). Before applying: re-run `python3 scripts/m11-github-dry-run.py` on the day; add a Q14 owner-action card (OWN-19, proposed); choose OC-1 | No |
| OC-3 | Separate GitHub items outside the automatic apply | GITHUB-PLAN.md:540-547 | close the M08 milestone object; close #19 [M10]; add a wiki "Roadmap" page; add a pointer line in `docs/MASTER-ROADMAP.md` | **Close the M08 object and #19** (both released; M10 published 2026-12-10, ROADMAP-v2.md:35); **wiki: read its current pages first**, as the plan says; the MASTER-ROADMAP pointer in a later milestone | No |
| OC-4 | Go-ahead to push the branch and open one pull request to `main` | [MILESTONE-11-HANDOVER.md](MILESTONE-11-HANDOVER.md):134-142 | push now; push after the final-validation commits; no push | **One push after all final-validation commits** (each push starts every CI workflow), one pull request, merge commit to keep the stage commits traceable; no release and no live Hub change from M11 | **Yes**: M11 closure needs the merge (ROADMAP-v2.md:111) |
| OC-5 | Acceptance of the M11 reports and status PARTIALLY COMPLETE | ROADMAP-v2.md:111; [MILESTONE-11-ACCEPTANCE.md](MILESTONE-11-ACCEPTANCE.md):65-76 | accept as PARTIALLY COMPLETE with B1 and B2 carried into M12; or keep M11 open until a staging machine exists | **Accept as PARTIALLY COMPLETE and carry B1, B2 as M12-S4 gates.** M12 can ship on 0.1.22 without them (ROADMAP-v2.md:113) | **Yes** (this is the closure decision itself) |
| OC-6 | Branding compatibility proofs not run in M11 | HANDOVER.md:119-124 | accept as SKIPPED for M11 (first run E2E-25 in M12); or run before closure | **Accept as SKIPPED**: no rename exists yet to prove; the proofs test M12's renames. The other half of that item ("existing runtime behaviour") was run on 2026-12-10 UTC: 34 of 37 runs PASS, no failure pointing at a product defect (recorded, REGRESSION-RESULTS.md:8-22) | Yes, as a choice inside OC-5 |
| OC-7 | A staging machine for B1 (and B2) | BLOCKERS.md:10-11; [staging-package/README.md](staging-package/README.md):25-41; card OWN-05 | (a) a physical machine or a VM on a host other than the production homelab, Linux x86-64, plus a Windows 11 machine or VM for W1; (b) for B2 only: an ephemeral CI job that builds upstream source and compares hashes; (c) written acceptance that 0.1.23's origin stays unproven (B2 only; [UPSTREAM-INTEGRATION-PLAN.md](../../../design/upstream/UPSTREAM-INTEGRATION-PLAN.md):235; ROADMAP-v2.md:114); (d) none: stay on 0.1.22 | **(a) for B1; (b) for B2.** B1 needs networking off during execution, which a hosted CI runner cannot guarantee (OD-12, ARCHITECTURE-DECISIONS.md:81). B2 builds from source and runs no upstream binary, so a CI job without secrets fits; it still runs upstream build scripts, so the job must hold no secrets and only `contents: read`. **Until then (d) holds by default** | No: B1/B2 keep M11 PARTIALLY COMPLETE but do not stop its closure (OC-5) |
| OC-8 | Does a GitHub-hosted runner count as "approved staging" for running 0.1.23? | the integration plan allows "an isolated runner or VM" ([UPSTREAM-INTEGRATION-PLAN.md](../../../design/upstream/UPSTREAM-INTEGRATION-PLAN.md):212); OD-12 requires networking off during tests | yes; no; yes only for steps that do not execute the binary | **"Yes only for steps that do not execute the binary"** (integrity, Authenticode offline, reproducible build); execution tests T1-T6 and W1 on the dedicated machine of OC-7 | No (gates M12-S3/S4) |
| OC-9 | Storage proposal S1: move Rust and Gradle build output to the developer SSD | storage audit S1 (private infrastructure evidence, retained by the owner outside the public repository) | yes (an ext4 image file or partition on that disk); no | **Yes, as an ext4 image or partition**, not the NTFS share itself (exec bits and locking differ); frees up to 15 GB on a root disk at 95 % | No |
| OC-10 | Storage proposal S2: remove the BuildKit state volume of the old capped builder | storage audit S2 (private evidence) | remove volume and builder; keep | **Remove**, after confirming no planned image build needs its cache (8.6 GB; the next capped build is slower) | No |
| OC-11 | Storage proposal S3: trim the npm cache | storage audit S3 (private evidence) | `npm cache verify`; clear `_npx` only; keep | **Clear `_npx` (4.0 GB) first**, then `npm cache verify`; later installs re-download | No |
| OC-12 | Storage proposal S4: vacuum the systemd journal to a cap | storage audit S4 (private evidence) | cap at 1 GB; keep | **Owner's call on log retention**; if logs older than about a month are not needed for any open incident, cap at 1 GB (about 3 GB freed). This deletes production system logs | No |
| OC-13 | Storage proposal S5: remove Hub images 0.9.0 to 0.10.0 | storage audit S5 (private evidence) | remove; keep | **Remove, keep 0.11.0** as the rollback for 0.12.0 (about 1 GB; no effect on the live Hub) | No |
| OC-14 | Storage proposal S6: empty the desktop trash | storage audit S6 (private evidence) | empty; keep | **Owner checks it first**: they are the owner's files (3.7 GB) | No |
| OC-15 | Storage proposal S7: clean old agent scratch folders of finished sessions | storage audit S7 (private evidence) | clean folders of finished sessions; keep | **Clean only folders of sessions the owner confirms finished**, never this session's (up to 30 GB) | No |
| OC-16 | Shared OS user on Hub-owned machines: separate people, or refuse sharing | ROADMAP-v2.md:131; [CONTROL-PLANE.md](../../../design/architecture/CONTROL-PLANE.md):326-328 | per-person OS users; one client per machine until separated; refuse sharing | **One client per machine until separated** (decided M13), per-person OS users built by M17 (matches AR-2 recommendation) | No (gates M13) |
| OC-17 | herdr-app 0.1.21 sync go-ahead | [MILESTONE-11-UPSTREAM-REPORT.md](MILESTONE-11-UPSTREAM-REPORT.md):111-112; [HERDR-DESKTOP-COMPARISON.md](../../../design/upstream/HERDR-DESKTOP-COMPARISON.md):102-110 | sync tag `v0.1.21` on an isolated branch; wait | **Sync the tag, not `master`, on an isolated branch in M12** after the lock exists, keeping the disabled updater | No (M12) |
| OC-18 | Filing the drafted upstream issues for R6 (and optionally R7) | CORE-0.1.23-VERIFICATION.md:608-630 (not filed) | file; do not file | **File the R6 issue** (an upstream switch would replace two of the three adapter layers and cover Windows); the R7 documentation issue is optional. Filing is an outward-facing write and needs the owner's word | No |
| OC-19 | Roadmap v2 itself: accept as the plan for M12-M30 | ROADMAP-v2.md:3-4 ("PROPOSAL for the owner") | accept; accept with changes | **Accept**, with the M12 differences listed in [M12-SCOPE.md](M12-SCOPE.md) section 2 | Part of OC-5 |
| OC-20 | Later roadmap owner items (no decision needed now) | BRAND-MIGRATION-PLAN.md:81-82, :183; ROADMAP-v2.md:797, :806; [NAS-MANAGER.md](../../../design/architecture/NAS-MANAGER.md):94-96 | — | Listed so they are not decided silently: removal of `REA_*` names (1.0 or later); new settings created as `OPTERMIX_HUB_*` only once R1 shipped; CasaOS app id move (G7, only with a passed drill; default keep); trademark searches before store listings (M30); vendor NAS API keys stored in the vault (proposal); `ssh-e2e` port or retire ([SECURITY-SUITES-CI-PLAN.md](evidence/final-regression/SECURITY-SUITES-CI-PLAN.md):144, owner or lead) | No |

B3 (Mermaid rendering) is no longer an open owner choice: the owner gave a conditional approval in
the final-validation prompt (section 3), and a build pipeline with a pinned, hash-checked
renderer is recorded in [design/system-map/build/README.md](../../../design/system-map/build/README.md):3-12.
Whether its result closes B3 is for the BLOCKERS and ACCEPTANCE updates, not for this file
(NOT CONFIRMED here).

---

## Part 4. Summary (one page)

| Id | Decision | Recommended (owner decides) | Needed by | Blocks M11 closure |
|---|---|---|---|---|
| Q7a | SC-4 workspace vs space | keep two words, two meanings | M13 | No |
| Q7b | SC-5 Mode B relay form | relay bytes to allow-listed targets; SSH end to end from the Hub | M16 | No |
| Q7c | SC-6 one library, two modes; separate machine key | as proposed; existing desktops keep their key | M13 | No |
| Q8 | retention not named by OD-7; stage boundaries; audit floor | 5 y; project + 90 d; 14 d; floor ≥ 1 y; boundaries measured in M13 | M13 (audit), M18 | No |
| Q9 | personal history across client organizations | assemble at query time; never copy across | M18 | No |
| Q10 | index personal prompt text by default | off until enabled | M26 | No |
| Q11 | 128-bit fingerprints for device pairing | yes, from M14 | M14 | No |
| Q12 | emergency access approval | per-organization policy; approval by default for independent client organizations | M13 | No |
| Q13 | `nas_admin` grant | add, with approval and step-up | M14 (M20) | No |
| Q14 | host-key display | `SHA256:` plus grid for host keys; grouped hex for OpTermix keys | M14/M15 | No |
| AR-3 | compromised Hub, now with vault, recordings, tenants | re-accept new wording only after the three closing tests pass | before M15 stores a real key | No |
| AR-2 | same-user typing; shared OS user on Hub machines | re-accept with "one client per machine until separated" | M13 merge | No |
| AR-7 | local header forgery, more containers | close with a unix-socket or mTLS proxy hop | M13 merge | No |
| AR-1 | TLS terminator for all tenants | channel-bound framing for machine links; MFA access for browsers | M16 merge | No |
| AR-4 | more pairing approvers | re-accept with Q11 in place | M17 merge | No |
| AR-6 | implicit core start under 0.1.23 (new finding) | re-accept with "no implicit start relied on; T1 proves it" | M12-S4 | No |
| AR-8..11 | new: redaction, Hub-readable recordings, injection, machine-reported actors | accept each with its condition | M16, M19, M22 | No |
| R6 residual | resume adapter gaps, Windows uncovered | accept for Linux and Hub; no 0.1.23 on Windows until covered | M12-S4 | No |
| OC-1 | GitHub option A/B | A (add 4 cards) | GitHub apply | No |
| OC-2, OC-3 | GitHub apply go-ahead; M08 object, #19, wiki | apply after merge, with a Q14 card; close M08 object and #19 | after merge | No |
| OC-4 | push and pull request | one push after final commits; merge commit | M11 closure | **Yes** |
| OC-5, OC-6, OC-19 | accept M11 as PARTIALLY COMPLETE; branding proofs SKIPPED; roadmap | accept | M11 closure | **Yes** |
| OC-7, OC-8 | staging machine; CI as staging | dedicated machine for B1; CI job for B2; CI only for non-executing steps | M12-S4 | No |
| OC-9..15 | storage S1-S7 | S1 (ext4), S2, S3 (`_npx` first), S5 yes; S4, S6, S7 owner checks first | any time | No |
| OC-16 | shared OS user | one client per machine until separated | M13 | No |
| OC-17, OC-18 | herdr-app 0.1.21 sync; file upstream issues | sync tag in M12; file R6 issue | M12 | No |

Only OC-4 and OC-5 (with OC-6 and OC-19 inside it) stand between the current state and M11 closure.
Every other item gates M12 or a later milestone.

## NOT CONFIRMED

- Which v2 boards draw the host key in both formats side by side (Q14): not checked for this file.
- Whether B3 is closed by the new Mermaid build: recorded in the build README, not verified here.
- The AR-6 finding is a reading of the 0.1.23 source as recorded in HERDR-CORE-COMPARISON.md:117-118
  and BLOCKERS.md:19; no test ran. THREAT-MODEL.md:333 says AR-6 is unchanged; the two disagree.
- No test was run for this file; every recommendation is a proposal.

---

## Part 5. Owner decisions of 2026-12-11 (register)

Source: the owner's "Milestone 11 owner decisions, final acceptance and controlled closure"
instructions of 2026-12-11, given after reviewing the export at `3246d9c1`. The decisions are
recorded as worded by the owner. They do not change OD-1 to OD-12. The architecture decisions are
also recorded, with where they are applied, in
[../../../design/ARCHITECTURE-DECISIONS.md](../../../design/ARCHITECTURE-DECISIONS.md) section
"Owner decisions of 2026-12-11 (M11 closure)".

### 5.1 M11 acceptance

| Id | Decision (owner, 2026-12-11) | State after this commit |
|---|---|---|
| OC-5 | M11 accepted as **PARTIALLY COMPLETE**, with all limitations kept. Not COMPLETE AND VERIFIED | applied in all ten reports |
| OC-6 | New backend branding compatibility proofs accepted as **SKIPPED for M11**; they run in M12 | gate 31 recounted ([MILESTONE-11-ACCEPTANCE.md](MILESTONE-11-ACCEPTANCE.md), section "Closure (2026-12-11)"); M12 work item in [M12-SCOPE.md](M12-SCOPE.md) |
| OC-19 | ROADMAP-v2 accepted as the **development baseline**, with the corrections of the owner's section 7 | applied in [../../../design/ROADMAP-v2.md](../../../design/ROADMAP-v2.md) |
| OC-4 | **One controlled push and one pull request** to `main`, only after all pre-push checks pass. No automatic merge; merge needs a separate approval | see the pre-push result in [PRE-PUSH-REVIEW.md](PRE-PUSH-REVIEW.md) section 6 |
| B1, B2 | stay **BLOCKED**; carried forward as **M12-S4 release gates** | unchanged |
| B3 | **CLOSED** for the 39 rendered Mermaid diagrams | reconciled across the reports and the roadmap |
| Gate 24 | stays PARTIALLY MET; every undrawn UI screen is a mandatory artifact-first task in the milestone that implements it | roadmap item 11; issue bodies of those milestones |

### 5.2 Architecture decisions

| Id | Decision (owner, 2026-12-11) |
|---|---|
| Q7a | **Approved.** Workspace is the tenancy and project grouping concept. Space is the terminal layout concept. Kept separate in APIs, schema and UI |
| Q7b | **Approved.** Mode B uses an allow-listed encrypted byte relay. SSH stays end to end from the Hub. Connector policy independently authorizes targets. Raw vault keys are never transferred to the connector |
| Q7c | **Approved.** One shared Rust library with separate connector and headless-agent run modes. Separate machine and device identities. Existing desktop identities and pairings are preserved |
| Q8 | **Approved with conditions.** Operational activity 5 years by default; task artifacts project lifetime plus 90 days; diagnostic logs 14 days by default; security audit 3 years by default, configurable minimum 1 year, subject to stricter client and legal requirements. Hot and warm boundaries are measured in M13 and reviewed before M18. Deletion propagates to authorized derivative stores, indexes, recordings and embeddings |
| Q9 | **Approved.** Authorized cross-organization personal history is assembled at query time. Independent client data is never copied automatically into personal storage. Keep Forever for client data needs that client's explicit authorization |
| Q10 | **Approved.** Personal AI prompt indexing stays disabled until explicitly enabled. Independent client prompt indexing is off by default |
| Q11 | **Approved.** At least 128-bit human-verifiable fingerprints for device pairing from M14, with complete cryptographic key verification and pinning |
| Q12 | **Approved with conditions.** Emergency access is scoped, time-limited, read-only, reason-bound, MFA-protected and audited. Independent client organizations need organization-owner approval by default. The Instance Administrator never automatically inherits access to client data |
| Q13 | **Approved.** A dedicated `nas_admin` grant. Administrative operations need authorization, step-up authentication and scoped approval. If the shared approval service is not available in M20, M20 implements the minimal approval control or keeps administrative operations disabled |
| Q14 | **Approved.** OpenSSH `SHA256:` fingerprints for SSH host keys, with a visual verification grid; grouped hexadecimal fingerprints for OpTermix-native device and machine keys. Identity verification is never truncated to the displayed fingerprint |

### 5.3 Risks: not accepted by the architecture approval

The owner: architecture approval is **not** blanket residual-risk acceptance.

| Id | State | Reviewed with test evidence in |
|---|---|---|
| AR-1 | gate retained; not re-accepted | M16 (before its merge) |
| AR-2 | **re-accepted by the owner 2026-12-24** (#250): people of one client only on Hub-owned machines, until separated | M13; the signature came after the merge of #295 to #300 |
| AR-3 | gate retained; not re-accepted; re-acceptance only after the three closing tests pass | before M15 stores a real key |
| AR-4 | gate retained; not re-accepted | M17 (with Q11 in place from M14) |
| AR-5 | unchanged (basis unchanged; no renewal needed) | — |
| AR-6 | gate retained; not re-accepted; basis changes under core 0.1.23 | M12-S4 (with test T1) |
| AR-7 | **accepted by the owner 2026-12-24 as a stop-gap** (#250): the proxy hop must be closed before a release offers PostgreSQL | M13; the signature came after the merge of #295 to #300 |
| AR-8 to AR-11 | proposed, **not accepted**; each keeps its condition | AR-11 before M16 ingestion; AR-8, AR-9 before M19; AR-10 before M22 |
| R6 residual | not accepted; R6 resume safety is a mandatory M12-S4 gate | M12-S4 (with T4) |

Further owner rules: no real credentials in the central SSH vault until its security gates pass;
tenant isolation, revocation and security-preserving rollback
([../../../design/database/ROLLBACK-SECURITY.md](../../../design/database/ROLLBACK-SECURITY.md))
are kept across every future database migration.

### 5.4 Upstream, GitHub, storage, roadmap

| Id | Decision (owner, 2026-12-11) | State after this commit |
|---|---|---|
| — | herdr-core **0.1.22** stays the shipped runtime baseline; 0.1.23 is not adopted and not executed on the production homelab | unchanged |
| OC-7, OC-8 | B1 execution tests need **dedicated disposable Linux and Windows staging environments**. **Ephemeral, secret-free CI** may do B2 source build and provenance verification. A normal hosted runner is **not** approved staging for executing the candidate. B2 provenance is not waived. R6 resume safety and R7 executable resolution stay mandatory gates | in ROADMAP-v2 M12 and M12-SCOPE |
| OC-17 | herdr-app 0.1.21 integration is **optional M12 work on an isolated branch**, after verifying the actual upstream version and establishing the upstream lock; OpTermix updater restrictions kept | in M12-SCOPE |
| OC-18 | R6 and R7 upstream issue drafts **prepared for review, not published** | [upstream-issue-drafts/](upstream-issue-drafts/README.md) |
| OC-1 | **Option A**: dedicated issues M22-S8, M22-S9, M23-S6, M26-S7, and **OWN-19** for Q14 | manifest, plan and fresh dry run updated ([GITHUB-DRY-RUN.md](GITHUB-DRY-RUN.md)) |
| OC-2 | updated manifest and fresh dry run prepared; **not applied** before the M11 pull request is merged **and** a separate apply authorization | nothing applied |
| OC-3 | proposed closure of the M08 milestone and of issue #19 [M10], after checking their evidence; wiki read first | [GITHUB-OC3-PROPOSAL.md](GITHUB-OC3-PROPOSAL.md); nothing applied |
| OC-9 | **planning** of an ext4 filesystem on the developer SSD for build outputs; no format, repartition or change of the share without separate approval | private infrastructure evidence, retained by the owner outside the public repository |
| OC-10 | identify the old BuildKit state and verify references before proposing removal | same file; nothing removed |
| OC-11 | prepare a selective `_npx` cleanup | same file; nothing removed |
| OC-12 | production system journal evidence **preserved** | no vacuum |
| OC-13 | **all Hub images preserved** until rollback dependencies are independently verified | nothing removed |
| OC-14 | desktop trash **not emptied** automatically | nothing removed |
| OC-15 | identify completed agent scratch sessions and propose archive or selective cleanup; never active sessions | same file; nothing removed |
| — | no destructive cleanup command; root disk usage rechecked before M12 heavy builds | M12 starting condition |
| OC-16 | **One client per Hub-owned execution machine** until verified per-person operating-system isolation is implemented | ROADMAP-v2 (M13, M17) |
| Section 7 | twelve roadmap reconciliation items | ROADMAP-v2 section 8 lists each |
| M12 | **PREPARED, NOT STARTED.** [M12-SCOPE.md](M12-SCOPE.md) is the initial specification after the M11 merge and a separate M12 authorization | unchanged |

### 5.5 Still open after 2026-12-11

| Item | Needed by |
|---|---|
| Merge approval of the M11 pull request, and the merge method (merge commit or squash; PRE-PUSH-REVIEW.md P-6) | M11 closure |
| GitHub apply authorization (OC-2), the OC-3 actions, filing the OC-18 drafts | after the merge |
| Storage actions OC-9 to OC-15 (each needs its own approval) | any time; before M12 heavy builds for free space |
| A dedicated staging environment (Linux and Windows) for B1 | M12-S4 |
| M12 authorization | after the merge |
| OC-20 later items (`REA_*` removal, CasaOS app id, trademark searches, vendor NAS API keys, `ssh-e2e`) | their milestones |
| F2 search under row-level security: the reviewed `SECURITY DEFINER` search function (proposal, [MILESTONE-11-BLOCKERS.md](MILESTONE-11-BLOCKERS.md) N5) | M13 |
| Wear OS density assumption (boards checked at 1 unit = 1 dp; [evidence/final-figcraft/WEAR-SAFE-AREA.md](evidence/final-figcraft/WEAR-SAFE-AREA.md)) | M27 |
| Invented sample names on about 20 boards: keep or replace | before any public use of the boards |

### 5.6 Follow-ups the decisions create (recorded, not done in M11)

Found while applying Q12 and Q14 to the design files; the boards were not redrawn in the closure
(no board, boards PDF or FigCraft change after the owner's review of `3246d9c1`). Each is an
artifact-first task of the milestone named.

| Item | What to change | Milestone |
|---|---|---|
| Q14 board `V2-Web-Add-Machine` | shows the Mode A host key mainly as grouped hex with `SHA256:` second; Q14 needs `SHA256:` plus a visual grid for SSH host keys | M14/M15 (before the add-machine screen is built) |
| Q14 boards `V2-Eco-SSH-Onboarding`, `V2-Eco-Add-Machine-Once` | show `SHA256:` only; whether a visual grid is drawn is NOT CONFIRMED | M15 |
| Q12 boards `V2-Admin-User-Detail`, `V2-Admin-Audit` (and possibly `V2-Admin-Security`) | emergency access for a client organization without an organization-owner approval step or MFA wording | M13/M17 |
| Q12 contracts | `openapi.yaml` `startEmergencyAccess` has no approval route and says step-up, not MFA; `design/database/ER-DIAGRAM.md` `emergency_access` has no approval or MFA fields; gaps listed in [../../../design/database/POSTGRESQL-SCHEMA.md](../../../design/database/POSTGRESQL-SCHEMA.md) section 17.1 | M13 |
