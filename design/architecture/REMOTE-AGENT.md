# OpTermix Agent: headless remote machine agent (target design)

**Status: PROPOSAL, NOT BUILT.** Written 2026-12-10 for Milestone 11, stage D. Modules C6
(machine enrollment) and E4 (machine link) of [../system-map/TO-BE.md](../system-map/TO-BE.md).
Implementing milestone: M16 ([../system-map/GAP-ANALYSIS.md](../system-map/GAP-ANALYSIS.md):39,
:63). Answers master prompt section 13 and Mode C of section 11. Related:
[EXECUTION-PLANE.md](EXECUTION-PLANE.md), [CONTROL-PLANE.md](CONTROL-PLANE.md),
[MACHINE-REGISTRY.md](MACHINE-REGISTRY.md), [SSH-VAULT.md](SSH-VAULT.md),
[NAS-MANAGER.md](NAS-MANAGER.md). The `remote_agents` table (master prompt section 14) belongs to
`design/database/`.

## 1. What this file decides

1. `optermix-agent` is the headless run mode of the existing connector library; `optermix-connector`
   is the desktop run mode (SC-6). One code base for the link, the operation gate, the local policy
   and the core supervisor.
2. A headless machine is **enrolled**, not paired: it gets a machine record and a machine key, and
   no user device record (master prompt section 11: device pairing and machine enrollment apart).
3. Enrollment follows the ten steps of master prompt section 13 (section 4). The enrollment token
   is single use, short lived and never the persistent credential.
4. The agent dials out over TLS and listens on no port.
5. Linux first, as a systemd system service that runs no part of itself as root.
6. Collectors and monitoring stay off until the client explicitly authorizes them, on the Hub and
   on the machine. Nothing is covert, hidden or unrestricted.

## 2. What exists today and is reused

| Fact | Evidence | Status |
|---|---|---|
| Connector: dials out only, never listens, runs only allow-listed `rea-connector.v1` operations under a local default-deny policy, builds every core call itself | `connector/src/lib.rs:1-8`; `connector/src/core_link.rs:1-8`; `connector/src/ops.rs:1-9` | DISABLED BY CONFIGURATION (FEM:106) |
| TLS with the OS trust store or a chosen CA file; never skipped | `connector/src/tls.rs:1-4` | same |
| Mutual proof on every connect against the pinned Hub key | `connector/src/link.rs:367-372` | same |
| Local policy file: the Hub never writes it; missing or broken denies everything | `connector/src/policy.rs:1-6` | same |
| Defaults after pairing: view and layout edit only | `protocol/rea-protocol/src/wire_connector.rs:260-264` | same |
| Kill switch acts within 2 s; heartbeat 15 s, dead after 45 s | `protocol/rea-protocol/src/limits.rs:50-51`, `:106-107` | same |
| Credential 90 days; key rotates every 30 days, old key valid 24 h | `protocol/rea-protocol/src/limits.rs:132-134` | same |
| The daemon stops for good when revoked or refused | `connector/src/daemon.rs:17-21`, `:481` | same |
| Pairing always as kind `desktop`, Windows or Linux | `connector/src/pairing.rs:145-146` | headless NOT IMPLEMENTED (FEM:290) |
| Approval creates the device and its machine in one transaction | `gateway/src/pairing.rs:577-579` | to be split for enrollment |
| Per-user autostart (systemd user unit or XDG autostart; Windows Run key) | `connector/src/autostart.rs:1-10` | desktop only |
| Key fingerprint: first 8 bytes of SHA-256 (64 bits), shown as four groups | `protocol/rea-protocol/src/ids.rs:247-252` | not reused for enrollment: OD-10 requires at least 128 bits (section 5) |
| The QR pairing link carries the Hub key fingerprint `k` | `web/src/app/core/pairing-link.ts:11-13` | pattern reused for the enrollment bundle |

FEM = [../audit/FEATURE-EVIDENCE-MATRIX.md](../audit/FEATURE-EVIDENCE-MATRIX.md).

## 3. One library, two run modes

| | `optermix-connector` (desktop) | `optermix-agent` (headless) |
|---|---|---|
| Joins as | user device (C4), and a machine record of kind `desktop` (SC-6) | machine only (C6), `link.kind = headless` |
| Identity | device key in the OS keystore | machine key, section 5 |
| Started by | the person's session; opt-in autostart | system service manager |
| Local policy | `policy.json`, changed by the person through the app | `policy.json` owned by root, readable by the agent, changed only by a local administrator with `optermix-agent policy set` |
| UI | the desktop's Ecosystem pages | command line: `status`, `policy`, `enroll`, `rotate`, `forget`, `uninstall` |
| Shared code | link, `rea-connector.v1`, op gate, core supervisor, outbox, TLS, backoff | same |

An existing paired desktop keeps its device key and gains no new identity (SC-6, decided by Q7c on 2026-12-11: separate machine and device identities, existing desktop identities and pairings preserved; master prompt
section 15).

## 4. Enrollment: the ten steps

```mermaid
sequenceDiagram
  autonumber
  participant A as Administrator
  participant H as Hub enrollment service
  participant I as Client installer on the machine
  participant G as optermix-agent
  A->>H: create enrollment request, org, client, name, capability ceiling, step-up
  H-->>A: enrollment bundle, Hub address, Hub key fingerprint, single-use token, expiry
  A->>I: hand bundle over out of band
  I->>G: install package, place bundle file readable by root only
  G->>G: generate machine key, store it 0600, show its fingerprint
  G->>H: outbound TLS, check Hub key against bundle fingerprint
  G->>H: enroll with token, machine public key, hello with OS and capabilities
  H->>H: token hash matches, unused, unexpired, mark consumed
  H-->>G: pending approval
  A->>H: compare fingerprint shown by the agent, approve, step-up
  H->>H: create machine record in org and client, issue machine credential
  H-->>G: approval signed by the Hub key
  G->>G: delete bundle file, write credential, start link
  H-->>A: machine online, visible to devices with grants
  loop every 15 s
    G->>H: heartbeat, capability changes, activity metadata from outbox
  end
  A->>H: later, rotate credential, narrow ceiling or revoke
  H-->>G: rotate request or close link 4403
```

Mapping to master prompt section 13: steps 1 and 2 are arrows 1 and 2; step 3 arrows 3 and 4;
step 4 arrow 5; step 5 arrows 6 and 7; step 6 arrows 8 to 10; step 7 arrows 11 and 12; step 8
arrows 13 and 14; step 9 the loop; step 10 the last two arrows.

## 5. Tokens, keys and credentials

| Item | Form | Life | Stored |
|---|---|---|---|
| Enrollment token | 32 random bytes, in a bundle file with the Hub address and Hub key fingerprint | single use; 15 minutes by default, at most 24 hours (proposal; today's pairing window is 10 minutes, `protocol/rea-protocol/src/limits.rs:125`) | Hub: SHA-256 only, as pairing codes today; machine: the bundle file, deleted after approval |
| Machine key | Ed25519, generated on the machine | rotated every 30 days, old key valid 24 h (today's values) | `/var/lib/optermix-agent/` mode 0600, owned by the agent user; a TPM or OS keystore later |
| Machine credential | the Hub's signed record of the machine key, with expiry | 90 days, renewed by use (today's value) | Hub: public key and record |
| Machine key fingerprint | at least 128 bits of SHA-256 of the public key (decided by Q14, owner 2026-12-11: grouped hexadecimal; the group layout, for example eight groups of four characters, is fixed with the screens), shown on the machine and on the approval screen (OD-10) | for the key's life | Hub: the full public key, pinned at approval; the fingerprint is for the person, the Hub verifies the full key |

- The token is never passed on a command line (visible in process lists) nor in an environment
  variable; it is read from the bundle file or standard input.
- The token proves only "an administrator asked for this enrollment". It authenticates nothing
  after approval. A leaked unused token lets someone *request* enrollment, which still needs the
  administrator's fingerprint check; the request screen shows the reported host name, OS and
  source address to help spot it.
- A token can be cancelled before use. Five failed uses close it, as pairing windows do
  (`protocol/rea-protocol/src/limits.rs:127`).
- The person compares a human-verifiable fingerprint of **at least 128 bits** (OD-10), not
  today's 64-bit pairing form; the Hub then verifies and pins the full public key, and the agent
  pins the Hub's full key from the bundle.

## 6. After enrollment

- **Outbound TLS only.** `wss://<hub>/api/v2/connector` as today, with the Hub key pinned from
  the bundle. No inbound port, no UPnP, no listening socket.
- **Heartbeats.** 15 s; the Hub marks the machine offline after 45 s of silence.
- **Capability report.** The hello reports OS, arch, versions, the core, the local policy and the
  available collectors. `Hello` refuses unknown fields
  (`protocol/rea-protocol/src/wire_connector.rs:408-427`), so new fields are sent only to a Hub
  that announced the enrollment feature ([SYNC-ENGINE.md](SYNC-ENGINE.md) section 11 describes
  the same negotiation rule).
- **Activity.** Command and session events, where a policy allows them, go into a durable SQLite
  outbox and are sent and acknowledged; never input, never queued instructions
  ([DATA-PLANE.md](DATA-PLANE.md)).
- **Credential rotation.** Automatic as for desktops; "rotate now" by an Admin sends a rotate
  request; the agent makes a new key, proves both, and the Hub retires the old one after 24 h.
- **Capability restriction.** Two ceilings, the lower wins: the Hub-side ceiling set by an Admin
  (grants cannot exceed it), and the machine's local policy. The Hub can narrow, never widen, the
  local policy; it never writes `policy.json` (`connector/src/policy.rs:1-3`).
- **Revocation.** An Admin revokes the machine: the link closes at once with 4403, every grant on
  the machine ends, the agent stops for good and reports "revoked" in `status`. The local
  administrator can also cut it: `remote_access=false` closes the link within 2 s.

## 7. Linux first: the service

| Item | Proposal |
|---|---|
| Package | a signed `.deb` first; other formats later (signing and channels: M30 per [../ARCHITECTURE-DECISIONS.md](../ARCHITECTURE-DECISIONS.md) SD-8) |
| Units | `optermix-agent.service` (the link) and `optermix-core@<user>.service` (herdr-core as the work user) |
| Link unit runs as | a dedicated system user `optermix-agent`, no login shell, no sudo rights |
| Link unit hardening | `NoNewPrivileges`, `ProtectSystem=strict`, `ProtectHome=yes`, `PrivateTmp`, `CapabilityBoundingSet=` empty, `StateDirectory=optermix-agent`, `RestrictAddressFamilies` to IP and Unix sockets (systemd options; checked against the target's systemd version in M16) |
| Core unit runs as | the work user an administrator named at install; not root |
| Core unit hardening | light: a shell needs the user's home and may need `sudo`; so no `NoNewPrivileges` or `ProtectHome` there |
| Link to core | the core's local socket, reachable by the agent through a shared group; NOT CONFIRMED that the upstream `herdr-core` lets the socket mode be set (`hc connect`, `connector/src/core_link.rs:1-2`) |
| Restart | `Restart=on-failure`, with `RestartPreventExitStatus` for deliberate stops, as the desktop unit does (`connector/src/daemon.rs:17-21`) |
| Uninstall | `optermix-agent uninstall` stops and removes both units, the state folder and the key, and tells the Hub if it can reach it |

The split keeps the link (which holds the machine key and talks to the network) sandboxed even
though terminals cannot be. A person in a terminal has exactly the rights of the work user, as
they would over SSH.

**Later platforms** (DESIGN ONLY, each with its own acceptance tests): Windows service; macOS
launchd daemon; NAS packages or containers where the vendor allows them ([NAS-MANAGER.md](NAS-MANAGER.md));
a container form must not mount the Docker socket.

## 8. Consent, and what the agent never does

- **Explicit client authorization before collectors or monitoring.** A collector (command events,
  NAS health, session recording) runs only when both hold: a recorded authorization on the Hub
  (who authorized it for the client, when, which collectors, which machine) and the collector
  switched on in the local policy. Default: all off. `optermix-agent status` lists every active
  collector.
- **No covert deployment.** Installation needs an administrator on the machine. The Hub cannot
  push an install, and nothing installs the agent as a side effect of another action.
- **No hidden persistence.** Two named units and one state folder. No cron entries, shell profile
  edits, kernel modules or self-restoring copies. Files are listed in the package and in `status`.
- **No unrestricted remote administration.** Only the allow-listed operations of the gate
  (`connector/src/ops.rs:1-9`); there is no "run this as root" operation. Terminals run as the work
  user, under grants and control leases.
- **Visible.** The service name, the state folder and the Hub address are plain; the machine shows
  "managed by OpTermix" in `status`.

## 9. Left open

- Decided (OD-10): today's comparison fingerprint is 64 bits
  (`protocol/rea-protocol/src/ids.rs:247-252`); enrollment uses at least 128 bits with full
  public-key verification and pinning; device pairing uses the same target from M14 (Q11, owner 2026-12-11). Decided by Q14 (2026-12-11): the display form is grouped hexadecimal for OpTermix-native device and machine keys, and verification is of the full key, never truncated to the displayed fingerprint. Formerly open: the
  display form (groups, words) and the release in which the pairing screens change.
- Token lifetime default (15 min) and maximum (24 h).
- Package formats beyond `.deb`; TPM use for the machine key.
- How several work users on one machine are offered (one core unit per user is the proposal).

## 10. Acceptance criteria (M16)

1. Enrollment on a clean Linux virtual machine completes the ten steps; the Hub shows a machine
   record and no device record.
2. The same token used twice, after expiry, or after cancel is refused; the second use is audited.
3. `ss -tlnp` on the machine shows no listening socket of the agent or the core reachable from the
   network.
4. With a wrong Hub key in the bundle the agent stops before sending its token.
5. Revocation closes the link within 5 s (30 s at most, OD-10) and the agent does not reconnect after a restart.
6. Narrowing the Hub ceiling refuses an operation the local policy allows; the reverse also holds.
7. No collector runs before both authorizations exist (test: no outbox rows).
8. `uninstall` leaves no unit, file or key of the agent behind (file list check).
9. A paired desktop from v0.12.0 keeps working with the same key after the upgrade.
10. The fingerprint on the approval screen and on the machine has at least 128 bits, and a
   machine presenting another key with the same first 64 bits is refused (OD-10).
11. With the Hub unreachable, the agent refuses new Hub-originated operations once its bounded
   leases expire (fail closed, OD-10).

## 11. Security considerations

- A compromised Hub can do on each machine what its local policy and the Hub ceiling allow
  ([../audit/SECURITY-GAP-ANALYSIS.md](../audit/SECURITY-GAP-ANALYSIS.md):59, AR-3). The local
  policy is the last word and fails closed.
- A compromised agent can lie about its own metadata and send false activity, but cannot reach
  other machines: it has no vault credential and no other machine's key. Its events are marked
  with its machine identity ([DATA-PLANE.md](DATA-PLANE.md)).
- The enrollment token is a bearer secret for a short time; it is stored hashed, single use, and
  needs a human fingerprint check to become anything.
- The TLS terminator in front of the Hub sees traffic (accepted risk AR-1,
  `docs/ECOSYSTEM-SECURITY.md:25`); the Hub key proof does not depend on it.

## 12. Owner decisions of 2026-12-11 (Q7c, Q11, Q14)

Source: owner decision, 2026-12-11, recorded in
[../ARCHITECTURE-DECISIONS.md](../ARCHITECTURE-DECISIONS.md) "Owner decisions of 2026-12-11".

- **Q7c (approved).** One shared Rust library with separate connector and headless-agent run modes
  (section 3). Machine and device identities are separate. Existing desktop identities and
  pairings are preserved (acceptance criterion 9 of section 10).
- **Q11 (approved).** Device pairing uses human-verifiable fingerprints of at least 128 bits from
  M14, with complete cryptographic key verification and pinning, the same target as machine
  enrollment here (section 5).
- **Q14 (approved).** Machine and device key fingerprints are shown as grouped hexadecimal. The
  Hub and the agent verify the full public key; the displayed fingerprint is never the whole check
  (acceptance criterion 10 of section 10 already tests a key that matches only a shorter prefix).
