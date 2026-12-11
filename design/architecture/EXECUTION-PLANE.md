# Execution plane (target design)

**Status: PROPOSAL, NOT BUILT.** Milestone 11, stage D, written 2026-12-10 against release v0.12.0
(commit `01311af7`). Nothing here exists unless it is cited as today's code. No test, core or
container was run for this file.

**Corrected 2026-12-11** with the stage F static checks of herdr-core 0.1.23 (no binary was
executed; [../../docs/milestones/M11/evidence/stageF-core/CORE-0.1.23-VERIFICATION.md](../../docs/milestones/M11/evidence/stageF-core/CORE-0.1.23-VERIFICATION.md),
"stage F core checks" below) and risks R6 and R7 of
[../../docs/milestones/M11/MILESTONE-11-BLOCKERS.md](../../docs/milestones/M11/MILESTONE-11-BLOCKERS.md):
the `PATH` description (section 2.1), the resume switch (section 2.2) and the Windows signature
(section 12). Upstream paths written `core@v0.1.23:<path>:<line>` are under `crates/herdr-core/src/`
of tag `v0.1.23` unless they start with another folder.

It refines modules E1 to E9 of [../system-map/TO-BE.md](../system-map/TO-BE.md) (sections 2.3 and
4) and answers master prompt sections 10.3, 11 (connectivity modes) and 13 in part. It follows
SC-5 and SC-6 in [../ARCHITECTURE-DECISIONS.md](../ARCHITECTURE-DECISIONS.md), which no owner
decision named explicitly until 2026-12-11, when the owner decided them as Q7b and Q7c (section 14), and the owner decisions OD-2 (vault and scoped SSH
agent socket, M15), OD-6 (output-only recording), OD-8 (M16 connector relay and standalone
enrollment) and OD-10 (fail-closed bounded leases) in the same file. Details by other stage D agents: [REMOTE-AGENT.md](REMOTE-AGENT.md) (headless agent and
enrollment), [SSH-VAULT.md](SSH-VAULT.md) (credentials), [NAS-MANAGER.md](NAS-MANAGER.md),
[MACHINE-REGISTRY.md](MACHINE-REGISTRY.md). Upstream facts come from `../upstream/`.

## 1. What this file decides

1. Execution stays on the machines. The Hub relays, authorizes and records; it never becomes the
   authority for a live terminal (SD-6).
2. herdr-core is reached only through one Rust adapter crate, `optermix-core`; the binary stays
   unmodified.
3. The 0.1.23 `PATH` change is met by starting the core explicitly with a **constructed**
   environment, not by inheriting the caller's whole environment (R7, proven by test T1).
4. Program resume (OSC 7577) is a machine-side policy, off for remotely started terminals, and a
   resumed program is never counted as a retry. 0.1.23 has no switch to turn resume off (R6), so
   the OpTermix measure must be proven by test T4 in a VM before M12 ships 0.1.23.
5. Mode B carries encrypted SSH bytes only; the vault key never reaches the connector.
6. Every machine operation is typed; the machine checks its own policy and refuses anything else.

## 2. Runtime: `optermix-core` over herdr-core (E1)

**Today.** The Hub and connector reach the core through the `hc` feature of the protocol crate
(`protocol/rea-protocol/src/hc.rs`; `protocol/rea-protocol/Cargo.toml:20-21`). The connector calls a
fixed list of core methods: `terminal.list, get, run, kill, label, keep, read`, `doc.get, set`,
`machine.list`, plus `hello`, `events.subscribe`, `terminal.attach`
(`connector/src/core_link.rs:24-38`). The core is pinned at 0.1.22; 0.1.23 is UNTESTED
([../upstream/UPSTREAM-COMPATIBILITY-MATRIX.md](../upstream/UPSTREAM-COMPATIBILITY-MATRIX.md):48-49).
`optermix-core` is a target name with no component today
([../branding/BRAND-NAMESPACE-INVENTORY.md](../branding/BRAND-NAMESPACE-INVENTORY.md):86).

**Target.** A crate `optermix-core` that:

| Responsibility | Built from |
|---|---|
| Typed calls for every core method OpTermix uses, and nothing else | today's `CoreMethod` allow-list and `hc.rs` client |
| Version check against the upstream lock (one pin, one minimum) | [../upstream/UPSTREAM-INTEGRATION-PLAN.md](../upstream/UPSTREAM-INTEGRATION-PLAN.md) section 2 (`min_supported`) |
| Capability negotiation from `hc schema` once upstream marks it stable (today "preview") | EAC:307 ([../orchestration/EXISTING-AGENT-CAPABILITY-AUDIT.md](../orchestration/EXISTING-AGENT-CAPABILITY-AUDIT.md)) |
| Core start with a constructed environment (section 2.1) | `src/rea.rs:173-190`; `deployment/self-host/Dockerfile:50-51` |
| Mapping of upstream events (status, restarted, lost, exit) to OpTermix events | `gateway/src/corewatch.rs`; `protocol/rea-protocol/src/wire_connector.rs` |
| Upstream names (`herdr-core`, `hc`, `HC_SESSION`) kept inside the crate | SD-5 |

The Hub, the connector and the headless agent all use this crate. Upstream renames or method
changes land in one place.

### 2.1 The 0.1.23 `PATH` change (blocking for the upgrade)

OpTermix relies on an inherited `PATH`: the desktop puts the bundled core first on `PATH`
(`src/rea.rs:173-190`), the Hub image sets `PATH=/opt/optermix/core:…`
(`deployment/self-host/Dockerfile:51`). What 0.1.23 does instead (R7; read from source, stage F
core checks section 7.1, which corrects stage B's "resets `PATH`"):

| Start | What the core's terminals get | Source |
|---|---|---|
| **Implicit** (`hc connect`, what the Hub and the connector run, `protocol/rea-protocol/src/hc.rs:251-265`, `connector/src/core_link.rs:397-398`) | the core is spawned with `implicit = true` | `core@v0.1.23:client.rs:77-78`, `:98`, `:227-229` |
| Implicit, Linux (desktop and Hub container) | the environment starts empty plus an allow-list; `PATH` is first set to the system path, the login shell's environment is captured, then the final `PATH` is **the login shell's `PATH` first and the caller's folders appended last** (only those not already present). The bundled folder is still on `PATH`, but last: `hc` in a terminal is the bundled core only if no other `hc` comes earlier (for example an official Herdr in `~/.local/bin`) | `core@v0.1.23:platform/unix_login.rs:50-94` (`PATH` at `:92`), `:111-112`, `:139-157`; `platform/unix.rs:287-291` |
| Implicit, Windows | the environment is cleared and rebuilt from the user's registry environment; **the caller's `PATH` is dropped**, so the desktop's bundled core folder is not on a terminal's `PATH` unless it is in the registry `PATH` | `core@v0.1.23:platform/mod.rs:128-169`, `platform/windows_env.rs:14-38` |
| Both | variables OpTermix sets for its own process no longer reach terminals, except the listed core inputs; `HC_SESSION` survives | `core@v0.1.23:platform/mod.rs:76-99` (`HC_SESSION` at `:77`) |
| **Explicit** (`hc server start`, `hc server restart --fresh`) | keeps the caller's environment | `core@v0.1.23:cli.rs:572`, `client.rs:81-83` |

The real order on each platform is NOT CONFIRMED until test T1 runs (stage F core checks
section 9.1); T1 is BLOCKED on this host (OD-12, blocker B1).

**Proposal.** `optermix-core` starts the core explicitly with `hc server start`, and builds that
child's environment from an allow-list: `HOME`, `USER`, `SHELL`, locale, `HC_SESSION`, `PATH` with
the bundled core folder first and then the system path, and `TERM` values. It never passes the
Hub's or desktop's own variables (database URLs, vault settings, tokens). This keeps upstream's
security gain (no leaked variables, `../upstream/UPSTREAM-SECURITY-REVIEW.md`:78) and fixes `hc`
resolution. The fallback, a login profile line, is rejected for the Hub because it depends on the
shell. M12 must make every core start explicit, including the start that `hc connect` would
otherwise do implicitly, on Linux, Windows and in the Hub image. Acceptance is test T1 of the
stage F core checks (section 9.1: a decoy `hc` earlier on `PATH` must not win; `command -v hc`,
or `where hc` on Windows, names the bundled core), which extends test 3 of
`../upstream/HERDR-CORE-COMPARISON.md` section 5.

### 2.2 OSC 7577 resume policy

0.1.23 restarts a program in a kept terminal after a reboot, crash or core stop when the program
registered a resume command (`../upstream/HERDR-CORE-COMPARISON.md` section 3.1). Every terminal
the Hub and connector start is kept (`gateway/src/api.rs:483`; the connector refuses a run
without `keep:true`, `connector/src/core_link.rs:102-105`), so programs could restart without a
person acting. Resume is on in the Hub because its core runs unelevated as user `rea`
(`../upstream/HERDR-CORE-COMPARISON.md`:66).

**R6: 0.1.23 has no switch to turn resume off** (stage F core checks section 7.2). There is no
`config.toml` key and no environment switch. Resume is disabled only when the core runs as root
or another effective user, or its state folder is not private
(`core@v0.1.23:resume.rs:19-33`, `platform/unix_resume.rs:10-15`); it runs whenever a **kept**
terminal is recovered (`core@v0.1.23:kept.rs:103-108`). So "off by default" cannot be set in
core configuration: OpTermix needs its own measure (or an upstream change), and that measure must
be **proven by test T4 in a VM before M12 ships 0.1.23**. Without a working measure, 0.1.23 is not
adopted (risk U12, `../upstream/UPSTREAM-SECURITY-REVIEW.md`:103).

| Rule | Detail |
|---|---|
| Policy switch | a machine-side switch `resume_remote`, read by E4 like the other switches; default **off** for terminals started through the Hub or a task; terminals a person starts locally keep upstream's behaviour |
| Mechanism when off | NOT CONFIRMED which works; decided by test T4 (d) in a VM. Candidates: (a) not keeping Hub- and task-started terminals, or `hc keep <t> --off` after start (documented for 0.1.23, M11 scratchpad `upstream-raw/core/SKILL-v0.1.23.md:291`); both also give up shell recovery; (b) an environment that leaves the resume token empty inside the terminal. A per-terminal `env` override through `terminal.run` will **not** do it: the core drops a client override of `OSC7577_TOKEN` (`core@v0.1.23:api/run.rs:289-296`), so (b) would have to clear it inside the terminal, NOT CONFIRMED; (c) an upstream switch |
| After a resume | the core's `restarted` event becomes an activity event `terminal.program.resumed`; the Hub shows the program as resumed, not lost; a task attempt on that terminal moves to `UNKNOWN` and is reconciled ([ORCHESTRATION-PLANE.md](ORCHESTRATION-PLANE.md) section 7) |
| Never | the Hub never triggers a resume; a resume is never a retry; resume never replays input or prompts |
| Secret | `OSC7577_TOKEN` is never logged, forwarded or captured (`../upstream/HERDR-CORE-COMPARISON.md`:136); the recorder (E8) must suppress it |

## 3. Connectivity modes (master prompt section 11)

| | Mode A centralized SSH (E3) | Mode B connector relay (E5, SC-5) | Mode C headless agent (E4, SC-6) |
|---|---|---|---|
| Today | Hub core dials SSH with `on` (`gateway/src/api.rs:483`), keys placed by hand in the `home` volume ([../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):125) | NOT IMPLEMENTED; ADR-19 rejected relaying into a desktop's SSH machines | NOT IMPLEMENTED; the desktop connector exists (`connector/src/lib.rs:5`) |
| Who dials | Hub | connector dials out to the Hub; Hub's SSH runs inside a relayed stream | agent dials out over TLS (`rea-connector.v1` or its successor) |
| Credential | vault key, used inside the vault boundary for one connection | the same; the connector sees only encrypted SSH bytes | the machine key; no SSH credential |
| Terminals run in | the target's shell, through the Hub's core | same | the agent's own core |
| Machine consent | sshd and the authorized key | connector allow-list of `host:port` tied to grants | agent policy and kill switch |

### 3.1 Mode A: the key never leaves the vault

The Hub's core runs OpenSSH (`gateway/src/hostkey.rs:4-6`). The vault (C7) serves, for one
connection, an SSH agent socket named by `IdentityAgent` in a Hub-owned OpenSSH configuration; it
answers signing requests for that one credential only, so the private key stays inside the vault
process. The owner approved this scoped SSH agent socket architecture (OD-2). A new machine may be
onboarded once with a password, which installs a vault key and leaves the machine with
passwordless access; the password is not stored (OD-2, M15). Detail and key hierarchy:
[SSH-VAULT.md](SSH-VAULT.md) section 5. NOT CONFIRMED there
and here: that herdr-core passes that configuration through unchanged and re-dials only when the
Hub asks; M15 tests it first. Host keys are verified
against the registry before the first byte of authentication (today's host-key confirmation,
`gateway/src/hostkey.rs`).

### 3.2 Mode B: connector relay

```mermaid
sequenceDiagram
  participant H as Hub core and SSH client
  participant V as Vault C7
  participant L as Hub link endpoint
  participant C as Connector in the target network
  participant T as Target sshd
  H->>L: open relay stream to target id (grant relay checked)
  L->>C: relay.open host and port from the allow-list
  C->>C: check allow-list and own policy
  C->>T: TCP connect
  C-->>L: opened
  H->>V: sign SSH authentication for this connection
  V-->>H: signature only
  H-->>T: SSH session end to end, bytes carried by L and C
```

- The connector's allow-list is a local file the machine owner controls; the Hub can propose
  entries, the connector owner confirms them, as pairing confirms fingerprints.
- The core's own one-hop forwarding (`D/x/t3`) stays rejected (SC-5). **Q7b (owner, 2026-12-11):** connector policy independently authorizes every target, and raw vault keys are never transferred to the connector (section 14).
- The Hub's OpenSSH reaches the relay through a `ProxyCommand` helper that opens a relay stream
  ([SSH-VAULT.md](SSH-VAULT.md) section 6). That herdr-core's machine transport accepts this is
  NOT CONFIRMED; M16 test.
- Byte budget and stream limits reuse the link's (`protocol/rea-protocol/src/limits.rs:41-45`).

### 3.3 Mode C: headless agent

One Rust library with two run modes, `optermix-connector` and `optermix-agent` (SC-6; decided by Q7c, owner 2026-12-11, section 14). The agent
runs its own core, keeps the same typed operations, policy file and kill switch as the desktop
connector, and connects out with its machine key. No inbound port. Enrollment, service packaging
and key storage: [REMOTE-AGENT.md](REMOTE-AGENT.md).

## 4. Persistent terminals

A terminal lives in its owning core and survives client loss and Hub restart; a core restart
ends it on 0.1.22 (recorded 2026-11-24, `lifetime-e2e.mjs` 10/10, EAC:103-105). Control leases
with epochs stay on the owning core (`docs/ARCHITECTURE-DECISIONS.md:209-236`). Typed input is
dropped, never queued or replayed, on every hop (`gateway/src/attach_v2.rs:17-22`;
`gateway/src/relay.rs:18-27`). None of this changes. New: a terminal started for a task carries
labels `optermix.task` and `optermix.attempt` so reconciliation can find it; the label allow-list
(`protocol/rea-protocol/src/labels.rs:23-24`) gains these two names.

## 5. Provider adapters on the execution machine (E7)

Adapters run inside the connector or agent, next to the provider's login, which stays on the
machine (TO-BE section 3). They implement the O1 contract
([ORCHESTRATION-PLANE.md](ORCHESTRATION-PLANE.md) section 3) from local sources only: the login
shell (`command -v`, `--version`), the core's OSC 7501 status, the terminal's output, Git state.
They never read provider credential files. Approval delivery uses the existing verified-adapter
registry (`connector/src/answers.rs:80-85`), which ships empty; an entry is added per provider
and version only with a recorded run.

## 6. File and Git operations (E6)

Today's typed operations stay (`Files`, `Git` in `protocol/rea-protocol/src/wire_connector.rs:2126-2127`;
web routes `gateway/src/api_v2.rs:103-116`), with their confinement: shared roots, home refused
unless forced (`connector/src/policy.rs:136`), dotfile writes refused (`gateway/src/api.rs:40-45`),
Git writes behind `git_write` (`protocol/rea-protocol/src/wire_connector.rs:248-253`). Changes:

- Each operation is checked against the grant's folder roots in the Hub and the policy's roots on
  the machine.
- Each produces an activity event (`file.changed`, `git.committed`, …) with path and outcome but
  never file content ([DATA-PLANE.md](DATA-PLANE.md)).
- Repository hooks run when Git runs from the browser (known issue, [../audit/CODEBASE-AUDIT.md](../audit/CODEBASE-AUDIT.md):438).
  Proposal: remote commits run with hooks disabled unless the machine policy enables hooks for
  that repository.

## 7. NAS connectors (E9, summary)

Read-only collectors by default (health, storage, SMART, RAID, Docker, backup status), running in
a headless agent on the NAS or reaching it through Mode A or B. They never get root or the Docker
socket by default. Detail: [NAS-MANAGER.md](NAS-MANAGER.md).

## 8. Activity capture (E8, summary)

Shell integration events (structured command history, on after an explicit workspace setup
authorization, OD-1), agent-adapter events (AI prompts, responses, tool calls, OD-6), output-only
PTY recording only where a recording policy allows it (off by default, OD-1 and OD-6; never raw
keystrokes or authentication input), with a visible indicator, local redaction, and a SQLite outbox with sequence numbers, shipped
over the machine link. Ingestion and storage: [DATA-PLANE.md](DATA-PLANE.md) section 4.

## 9. What is authoritative on the machine

| Data or decision | Authority | Hub holds |
|---|---|---|
| Live terminals, processes, scrollback, layout ("spaces") | the machine's core | an in-memory mirror |
| Control leases | the machine's core | a mirror |
| What the Hub may make the machine do | the machine's policy file and kill switch | a read-only copy |
| Relay allow-list (Mode B) | the connector's file | proposals |
| Provider logins | the machine | nothing |
| Highest fencing token and seen idempotency keys per task | the machine executor's local store | its own lease rows |
| Captured but not yet acknowledged events | the machine's outbox | nothing until acknowledged |

## 10. Left open

- Mechanism for `resume_remote` off (2.2; R6, decided by test T4 in a VM before M12 ships 0.1.23),
  and the shell-integration hooks per shell (M19).
- Whether Mode B may also use credentials kept on the connector's own machine (TO-BE section 12).
- Separating terminals of people who share the Hub container's OS user
  ([../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):49). Options for the owner: (a) run
  Hub-owned work only for the Instance Administrator and send everyone else to Mode A or C
  targets; (b) one OS user per person in the Hub container. This file recommends (a) for M17.
  Under OD-9 the Instance Administrator's Hub-owned terminals are infrastructure work; no client
  content may be placed on them.

## 11. Acceptance criteria (M12 core upgrade; M15 Mode A with vault; M16 Modes B and C; M19 capture)

1. With core 0.1.23, `hc` in a new terminal resolves to the bundled core on desktop Linux, desktop
   Windows and the Hub image, also with a decoy `hc` earlier on the login shell's `PATH`, and a
   test variable set in the Hub's environment is absent in the terminal (test T1, R7).
2. With `resume_remote` off, a Hub-started or connector-started program that registers OSC 7577
   does not restart after a core stop; with it on, it restarts and the Hub shows `resumed`, and a
   task on it goes to `UNKNOWN` (test T4, R6; recorded in a VM before M12 ships 0.1.23).
3. Mode A: a connection succeeds with a vault key; the key bytes appear in no process environment,
   file, log or API answer outside the vault (search of the test host).
4. Mode B: a relay to a target not on the allow-list is refused by the connector even when the Hub
   asks; the connector's captured traffic shows only SSH ciphertext.
5. Mode C: the agent works with no inbound port open (firewall test), and its kill switch stops all
   operations within today's 2 s (`protocol/rea-protocol/src/limits.rs:107`).
6. Every machine operation not in the typed list is refused by the machine (extends
   `connector/tests/malicious_hub.rs`).

## 12. Security considerations

- A compromised Hub can do what each machine's policy allows (AR-3,
  [../audit/SECURITY-GAP-ANALYSIS.md](../audit/SECURITY-GAP-ANALYSIS.md):59); defaults stay
  deny-by-default for control, start, files and Git writes.
- Mode B widens reach into private networks: allow-lists are per `host:port`, owner-confirmed,
  and every relay open is audited on both ends.
- Starting the core with a constructed environment must not re-introduce the leaks upstream
  removed.
- Resume is a new persistence path that starts code without a person; it stays off for remote
  starts, and since 0.1.23 has no switch for it (R6), 0.1.23 is not shipped until T4 proves the
  OpTermix measure.
- A machine disconnected or partitioned from the Hub acts only under bounded leases (control,
  execution, cached grants) and fails closed when they expire (OD-10).
- The upstream binary is accepted only by the hash in the lock file. The Linux archives and the
  manifests carry no signature, attestation or provenance (`../upstream/UPSTREAM-SECURITY-REVIEW.md`;
  stage F core checks section 5). The Windows `herdr-core.exe` 0.1.23 **carries an Authenticode
  block** (signer `CN=herdr`, short-lived certificate, timestamp countersignature present);
  its **validity was not checked** (no verifier on this host; test W1 in a Windows VM).

## 13. Final validation update (2026-12-11)

This section supersedes the open points of sections 2.2 and 12 where they differ. Evidence: [../../docs/milestones/M11/evidence/stageF-core/CORE-0.1.23-VERIFICATION.md](../../docs/milestones/M11/evidence/stageF-core/CORE-0.1.23-VERIFICATION.md) section "Final validation (2026-12-11)" F0-F5, and the staging package [../../docs/milestones/M11/staging-package/README.md](../../docs/milestones/M11/staging-package/README.md).

- **Windows signature (section 12):** checked offline on 2026-12-11 without running the file. The Authenticode signature of `herdr-core.exe` 0.1.23 (and of `conpty.dll`, `OpenConsole.exe`, and of `herdr-core.exe` 0.1.22) is valid. Signer `CN=herdr` (Microsoft ID Verified CA, chain to Microsoft Identity Verification Root CA 2020), timestamped 2026-12-01; the signer certificate itself expired 2026-12-03, which a valid timestamp covers. This is origin evidence for the Windows exe only: it does not tie the exe to a source commit, and the Linux binaries remain unsigned. M12 requires a valid signature of this identity on every Windows core it ships, plus the pinned SHA-256 of archive and binary; test W1 on Windows itself stays BLOCKED (B1).
- **Resume off (section 2.2, R6), recommended mechanism:** a downstream adapter with no root and no permission change. (1) Every start command OpTermix builds begins with `unset OSC7577_TOKEN;` (the three `in_shell` builders: `gateway/src/registry.rs:75`, `connector/src/agents.rs:196`, `src/remote_shell.rs:15`); (2) the Hub's own core gets the documented `shell` setting that clears the token before the login shell starts, so recovered shells carry no token; (3) resume records and resumed programs are audited. An upstream switch is requested (issue draft in the staging package, not filed). It is proven or disproven by staging test T4 (cases D, E, F); until then 0.1.23 is not adopted. Windows is not covered by this adapter.
- **PATH order (R7):** the explicit-start adapter must also remove `SSH_CONNECTION`, `SSH_CLIENT` and `SSH_TTY` from the environment it passes (on Linux the core keeps the caller's environment only without them, `core@v0.1.23:unix_login.rs:46-48`), and the Hub passes `PATH` in its own `terminal.run` calls. Proven by staging test T1.

## 14. Owner decisions of 2026-12-11 (Q7b, Q7c)

Source: owner decision, 2026-12-11, recorded in
[../ARCHITECTURE-DECISIONS.md](../ARCHITECTURE-DECISIONS.md) "Owner decisions of 2026-12-11".

- **Q7b (approved).** Mode B uses an allow-listed encrypted byte relay. SSH remains end-to-end from
  the Hub. Connector policy must independently authorize targets. Raw vault keys are not
  transferred to the connector. In section 3.2 this is the connector's own allow-list and policy
  check (`C->>C`), which the Hub cannot override, and the vault lending only a signature to the
  Hub. Acceptance criterion 4 of section 11 tests the first part; SSH-VAULT.md section 13 item 7
  and the M15 marker-key scan test the second. Still open (not covered by Q7b): whether a
  connector may use SSH credentials kept on its own machine (SSH-VAULT.md section 12).
- **Q7c (approved).** One shared Rust library with separate connector and headless-agent run modes
  (section 3.3). Machine and device identities are separate. Existing desktop identities and
  pairings are preserved: an existing paired desktop keeps its key and pairing
  ([REMOTE-AGENT.md](REMOTE-AGENT.md) section 3).
- **AR-6 (2026-12-11).** The explicit core start of sections 2.1 and 13 is also the evidence for
  the AR-6 review at M12-S4 ([../security/THREAT-MODEL.md](../security/THREAT-MODEL.md)
  section 13): the basis of AR-6 changes under 0.1.23, and staging test T1 must show the bundled
  core wins. On 0.1.22 nothing changes.
