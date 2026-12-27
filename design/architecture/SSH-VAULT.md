# SSH credential vault (target design)

**Status: PROPOSAL, NOT BUILT.** Written 2026-12-10 for Milestone 11, stage D. Modules C7 (vault)
and E3 (centralized SSH) of [../system-map/TO-BE.md](../system-map/TO-BE.md). Implementing
milestone: M15 ([../system-map/GAP-ANALYSIS.md](../system-map/GAP-ANALYSIS.md):40). Answers master
prompt section 12. Related: [CONTROL-PLANE.md](CONTROL-PLANE.md),
[EXECUTION-PLANE.md](EXECUTION-PLANE.md), [MACHINE-REGISTRY.md](MACHINE-REGISTRY.md),
[REMOTE-AGENT.md](REMOTE-AGENT.md), [DATA-PLANE.md](DATA-PLANE.md) (security audit log, backups).
Tables (`ssh_connections`, `credential_references`, master prompt section 14) belong to
`design/database/`.

## 1. What this file decides

1. The vault keeps SSH credentials encrypted with authenticated encryption. The key that
   decrypts them (the key-encryption key, KEK) lives outside the database and outside database
   backups.
2. Only the Hub's vault module uses a credential, and only to authenticate one SSH connection the
   authorization chain allowed. No caller, client, log or export ever receives a private key.
3. The first vault release (M15) has both generated Ed25519 keys and **import of an existing
   private key** (OD-2, which replaces the Q2 default of generated keys first). Import is a
   separate permission and a separately authorized action, with **explicit key selection**: the
   person picks each key; nothing scans or sweeps a machine's keys. M15 also imports existing SSH
   configuration (section 3.1) and onboards a machine once with a password, after which it has
   passwordless access (install method (b) below).
4. The credential lifecycle is the state diagram in section 3.
5. Mode B (connector relay) carries the Hub's SSH session end to end; the connector never holds a
   vault key (SC-5).
6. The threat boundary is stated in section 10: a compromised running Hub exposes every vault
   target.

## 2. What exists today

| Fact | Evidence | Status |
|---|---|---|
| No vault. Keys for Hub-SSH machines are whatever was placed in the container's `home` volume | [../audit/FEATURE-EVIDENCE-MATRIX.md](../audit/FEATURE-EVIDENCE-MATRIX.md):118; [../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):125 | NOT IMPLEMENTED; how keys arrive: NOT CONFIRMED |
| The Hub core dials with the system OpenSSH and its config, keys and `known_hosts` | `gateway/src/hostkey.rs:4-6` | IMPLEMENTED AND VERIFIED (FEM:117) |
| Host key shown and confirmed before an add; a changed key is refused | `gateway/src/hostkey.rs:8-22` | same; display kept by Q14 (owner, 2026-12-11): OpenSSH SHA256 fingerprint with a visual verification grid (section 15) |
| The image sets no explicit `StrictHostKeyChecking yes` | [../audit/FEATURE-EVIDENCE-MATRIX.md](../audit/FEATURE-EVIDENCE-MATRIX.md):117 | open issue |
| `backup.sh` copies the database and `hub.key` together, in clear | `deployment/self-host/backup.sh:3-9`; [../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):124 | must change before a vault exists |
| The Hub identity seed never leaves its file and process; no API returns it | `gateway/src/hubkey.rs:1-6` | pattern to reuse |
| The connector reads secrets into a zeroizing buffer | `connector/src/pairing.rs:142-144`; `connector/src/keystore/mod.rs:12-13` | pattern to reuse |
| A desktop's own SSH machines use the person's keys on that desktop | [../audit/FEATURE-EVIDENCE-MATRIX.md](../audit/FEATURE-EVIDENCE-MATRIX.md):119 | stays in local mode |

FEM = [../audit/FEATURE-EVIDENCE-MATRIX.md](../audit/FEATURE-EVIDENCE-MATRIX.md).

## 3. Credential lifecycle

```mermaid
stateDiagram-v2
  [*] --> Generated: generate, Admin, step-up
  [*] --> ImportPending: import requested, vault_import, step-up
  ImportPending --> Imported: separate approval by an Owner
  ImportPending --> Discarded: denied or expired
  Generated --> AwaitingInstall
  Imported --> AwaitingInstall
  AwaitingInstall --> Verified: test login, pinned host key
  AwaitingInstall --> Discarded: abandoned
  Verified --> Active: bound to machine records
  Active --> Rotating: rotate, Admin or schedule
  Rotating --> Active: new key verified, old key removed
  Active --> Revoked: revoke
  Rotating --> Revoked: revoke
  Revoked --> Retired: material destroyed
  Discarded --> [*]
  Retired --> [*]
```

| Step | What happens | Rules |
|---|---|---|
| Generate | the vault module makes an Ed25519 key pair; the private part is encrypted at once | the answer holds `credential_ref`, public key and fingerprint only |
| Import | a person selects one existing key explicitly and uploads it once; the client never lists, reads or uploads other files of the key folder (OD-2). The client seals it to a one-time public key of the vault and sends only the ciphertext, so neither the Hub process nor the TLS terminator ever sees the private key (reconciled in stage D with [../security/THREAT-MODEL.md](../security/THREAT-MODEL.md) and [../api-contracts/API-OVERVIEW.md](../api-contracts/API-OVERVIEW.md)) | own permission `vault_import` (Owner by default); step-up; names the machines it is for; held encrypted and unusable in `ImportPending` until an Owner approves in a separate audited action; a passphrase is used once to decrypt and never stored; the screen says the key still exists where it came from and suggests rotation |
| Approved key types | generated: Ed25519. Imported: Ed25519, ECDSA, RSA of at least 3072 bits | DSA and shorter RSA refused; list reviewed in M15 against the OpenSSH release in use |
| Install public key | (a) the Admin adds the shown line to `authorized_keys`; (b) one-time password provisioning, the initial password-based onboarding of OD-2: the Admin types the target account's password once, the Hub uses it for one connection to append the key, then forgets it, and the machine has passwordless access from then on; (c) through a credential already active (rotation); (d) on a Mode C machine, the agent may install it for its run-as user if its local policy allows | the password is never stored, logged or queued; the appended line carries restrictions the target supports (section 10) |
| Verify | the Hub logs in with the new key against the pinned host key and checks the core is reachable | failure leaves `AwaitingInstall`, with a diagnostic code |
| Active use | lent for one connection (section 5) | grant `vault_use` on that machine, plus the rest of the chain |
| Rotate | new key generated, installed through the old one, verified; then the old line is removed from `authorized_keys` and the old key revoked | both keys valid only during the rotation; a failed removal is shown, never hidden |
| Revoke | the key is unusable at once; open sessions using it close (OD-10 target 5 s, 30 s at most); the Hub removes the line from `authorized_keys` where it can still reach the target | a target the Hub cannot reach is listed "revoked in the vault, still installed on the target" until confirmed |
| Retire | ciphertext and wrapped data key destroyed; metadata kept for the audit log | irreversible; Owner or Admin, step-up |

### 3.1 Import of existing SSH configuration (OD-2, M15)

A person may import an existing OpenSSH client configuration (`~/.ssh/config` form) that they
select explicitly, as text. The Hub parses only the client options it supports (`Host`,
`HostName`, `Port`, `User`, `ProxyJump`, `IdentityFile` as a *name* only) into proposed machine
records and jump chains, shown for review before anything is created. Rules:

- `IdentityFile` lines never cause a key to be read or uploaded; each named key is offered for a
  separate, explicit import (section 3) or replaced by a generated key.
- Options that run local commands (`ProxyCommand`, `LocalCommand`, `Match exec`, `KnownHostsCommand`)
  are not imported; they are listed as skipped.
- Host keys are never taken from the imported text: each new record goes through host-key
  confirmation and pinning.
- The import is an audited action of an Owner or Admin with step-up; the text itself is not kept
  after the review.

## 4. Encryption and key management

**Envelope encryption, three levels.**

| Key | Protects | Lives | Rotation |
|---|---|---|---|
| Root KEK | organization keys | a file outside the data volume, mounted read-only for the Hub user (for example a Compose secret); never in PostgreSQL, never in `backup.sh` output | Instance Administrator (OD-9); re-wraps organization keys. Holding the root KEK file is infrastructure custody: it gives no right to lend, read or export an organization's credentials |
| Organization key | data keys of one organization | PostgreSQL, wrapped by the root KEK | Admin; re-wraps data keys; deleting it destroys the organization's credentials (crypto-shredding) |
| Data key | one credential | PostgreSQL, wrapped by the organization key | with each credential rotation |

- Algorithm: an AEAD from a maintained Rust crate, chosen in M15 (candidates: XChaCha20-Poly1305,
  AES-256-GCM). No version is named here.
- Associated data binds each ciphertext to its credential id, organization id and key version, so
  a row copied to another credential or organization fails to decrypt.
- Later options for the root KEK, each a new ADR: unlock by passphrase at start (no unattended
  restart), TPM, an external key service.

**Recovery.** When the vault is first enabled, the instance administrator downloads a recovery
kit once: the root KEK encrypted with a recovery passphrase they choose (key derived with
Argon2id, as passwords are today: `gateway/src/auth.rs:53-55`). The Hub keeps no copy of the
passphrase. If both the KEK file and the recovery kit are lost, every vault credential is lost:
the recovery is to generate new keys and install them by password provisioning. The design says
so on the screen, not only here.

Accepted by the owner on 2026-12-27 with the boards `V2-Web-Vault-*`: (1) the vault stores no
credential until the saved kit was opened once with its passphrase; (2) a new kit is made together
with a new root KEK, which re-wraps the organization keys. The old kit no longer opens the vault,
and stays needed for database backups made before the change.

**Backups.** A database backup holds ciphertext and wrapped keys only. The root KEK is backed up
only as the recovery kit, kept apart from database backups. A restore needs both. Today's
`backup.sh` puts `hub.key` with the database (`deployment/self-host/backup.sh:3-9`); the backup
design of D7 ([DATA-PLANE.md](DATA-PLANE.md)) must separate and encrypt backups before the vault
ships ([../system-map/GAP-ANALYSIS.md](../system-map/GAP-ANALYSIS.md):40).

## 5. Use by the Hub only: lending a credential

The Hub core runs OpenSSH (`gateway/src/hostkey.rs:4-6`). The design lends a key without ever
writing it to disk. The owner approved this scoped SSH agent socket architecture (OD-2):

1. The Hub writes, per machine, an OpenSSH client configuration it owns: the host, port, user,
   `UserKnownHostsFile` generated from the registry's pinned host keys, `StrictHostKeyChecking yes`,
   `IdentitiesOnly yes`, and `IdentityAgent` pointing at a socket the vault module serves.
2. When an authorized connection starts, the vault module opens that socket for a short window and
   answers SSH agent signing requests for that one credential only. It never answers a request to
   list other keys or to export one.
3. After authentication the window closes. A reconnect asks again, through the same checks.

NOT CONFIRMED: that `herdr-core` re-dials only when the Hub asks, and passes the configuration
through unchanged. The core is an upstream binary
([../upstream/HERDR-CORE-COMPARISON.md](../upstream/HERDR-CORE-COMPARISON.md)). M15 verifies this
first; if it fails, the fallback is an SSH client inside the Hub, which needs its own ADR.

```mermaid
sequenceDiagram
  autonumber
  participant O as Operator client
  participant H as Hub API
  participant Z as Authorization
  participant V as Vault module
  participant C as Hub core with OpenSSH
  participant T as Target sshd
  O->>H: open terminal on mc_x
  H->>Z: identity, membership, role, grant vault_use and control, device, machine policy
  Z-->>H: allowed
  H->>V: lend credential_ref for mc_x, one connection
  V->>V: decrypt in memory, open agent socket window
  H->>C: dial mc_x
  C->>T: SSH, host key checked against registry pin
  T-->>C: authentication challenge
  C->>V: sign request through agent socket
  V-->>C: signature only
  V->>V: close window, zero key memory, write audit entry
  T-->>O: terminal through the Hub
```

## 6. Jump hosts and connector access

- **Jump hosts.** A machine's `ssh.jump` is an ordered list of registry entries. Each hop has its
  own pinned host key and its own credential reference, lent separately. OpenSSH `ProxyJump`
  uses the per-hop configuration. Depth limit proposed: 3 hops. Agent forwarding stays off.
- **Connector relay (Mode B, SC-5).** The OpenSSH configuration uses a `ProxyCommand` that opens a
  byte stream through the Hub to the relaying link, which connects to the allow-listed `host:port`
  only. The SSH session, its key exchange and authentication run between the Hub and the target.
  The connector sees ciphertext and never holds a vault key.
- Whether a connector may also use credentials stored on its own machine is left open (TO-BE
  section 12). Proposal: not in M15; the desktop's local mode already covers that case.

## 7. Diagnostics

A typed, read-only check list, run by the Hub on request: resolve the name, TCP connect (direct,
through each jump, or through the relay), read the SSH banner version, compare the host key with
the pin, list the offered authentication methods, try authentication with the lent credential,
check the core. Each step returns a code (`dns_failed`, `tcp_refused`, `host_key_changed`,
`auth_denied`, `core_missing`, ...) and a short reason. Never a key, a password, a full server
reply or a command output.

## 8. Short-lived SSH certificates (later)

Later milestone, after M15: a Hub SSH certificate authority (a separate Hub key) signs
certificates valid for minutes, for one principal, on targets configured with `TrustedUserCAKeys`.
No standing key is installed per machine; revocation is expiry. Needs target configuration and a
separate ADR; DESIGN ONLY.

## 9. Secrets kept apart

| Kind | Private part lives | Who can use it | How it is revoked |
|---|---|---|---|
| User credentials | the person (password; passkey authenticator later). Hub: Argon2id hash, hashed session tokens (`gateway/src/auth.rs:53-59`) | the person at sign-in and step-up | password change revokes other sessions; session revoke; membership removal |
| Device keys | desktop OS keystore (`connector/src/keystore/mod.rs:1-13`); Android Keystore, not exportable (`android/app/src/main/kotlin/com/optermix/app/device/DeviceKey.kt`) | that app on that device | device revoke: requests refused, sockets closed |
| Machine keys | the machine: agent state folder, mode 0600, or a keystore ([REMOTE-AGENT.md](REMOTE-AGENT.md)) | the connector or agent on that machine | machine revoke in C6: link closed, grants end |
| SSH credentials | the vault: ciphertext in PostgreSQL under the key hierarchy of section 4 | the vault module only, lent per connection | section 3: revoke, then retire |
| AI provider credentials | the execution machine, in the provider program's own storage | that program | at the provider; the Hub holds nothing (TO-BE section 6) |
| Hub keys: identity (`hub.key`), root KEK, object-storage key, backup key, database role passwords, later SSH CA | the Hub host, each a separate secret file | the Hub module that needs it | identity rotation is not designed (open); KEK rotation in section 4 |
| Service identity tokens | the integration | read-only scopes in the token | token revoke |

## 10. Threat boundary

**A compromised running Hub exposes every vault target.** A process that can ask the vault module
to sign can log in to every machine with an active credential. Encryption at rest does not help
against it. This is the price of centralized SSH and is accepted only with the reductions below
([../audit/SECURITY-GAP-ANALYSIS.md](../audit/SECURITY-GAP-ANALYSIS.md):92, threat 2, Critical).

| Reduction | Effect |
|---|---|
| The vault is its own process and OS user **from M15** (reconciled in stage D with [../security/THREAT-MODEL.md](../security/THREAT-MODEL.md) section 7 and [../deployment/DEPLOYMENT-ARCHITECTURE.md](../deployment/DEPLOYMENT-ARCHITECTURE.md)): a container with no network, reached by the Hub only through a unix socket, with a narrow interface (lend, generate, import, rotate, revoke, retire), the only reader of the KEK | a bug or compromise elsewhere in the Hub cannot read key memory; the re-worded AR-3 ("never the private keys") holds only with this |
| Signing only, per connection, short window | no key file to copy; misuse needs a live compromise |
| `authorized_keys` restrictions on installed lines: source address of the Hub, no agent forwarding, no port forwarding, no X11 (options in the OpenSSH `sshd` manual; checked per target version in M15) | a stolen signature path cannot pivot further from the target |
| Every lend is a security audit event (D2): who, device, machine, credential id, time | misuse is visible; tamper evidence in M18 |
| Grants and rate limits per credential | a compromised session reaches only its granted machines |
| Mode C machines need no SSH credential | prefer the agent where the target allows it |
| Short-lived certificates (section 8) | no standing keys |

Other boundaries: a stolen database or database backup without the KEK reveals no key. KEK plus
database reveals all; keep them on separate media. A stolen or lost client device holds no SSH
key from the vault.

## 11. Never exposed

| Channel | How it is prevented |
|---|---|
| API answers | no answer type has a field for key material; the vault module's interface returns references, public keys and fingerprints only |
| Front-end state, sync | the `credentials` topic carries references only ([SYNC-ENGINE.md](SYNC-ENGINE.md) section 3) |
| Logs and error texts | key material is held in a type with no `Debug`, `Display` or `Serialize`, zeroed on drop; errors carry codes |
| Activity, security audit | the credential id and action only |
| Embeddings, knowledge, exports | the vault tables sit in their own schema; the knowledge and export roles have no read right on it (`design/database/`) |
| Crash dumps, swap | core dumps off for the Hub process; locking key pages in memory is left open |
| Backups | ciphertext only; KEK separate (section 4) |

## 12. Left open

KEK unlock mode beyond a file; who may approve imports on a one-person organization; whether
connectors may use their own credentials (Q7b of 2026-12-11 forbids only raw vault keys on the connector); Hub identity key rotation; memory locking; the exact
`authorized_keys` options per target OS.

## 13. Acceptance criteria (M15)

1. Generate, install by password provisioning, verify and connect from two different devices of
   two people with `vault_use` grants; a person without the grant is refused.
2. A scan of API answers, sync events, Hub logs, activity rows, exports and the knowledge index
   after a full lifecycle finds no planted marker key.
3. A database backup restored without the KEK cannot decrypt any credential; restored with the
   recovery kit, it can.
4. Rotation leaves exactly one key line on the target; revocation closes open sessions within 5 s.
5. A changed host key refuses the connection with `host_key_changed`.
6. Import without the separate approval leaves the key unusable; denial destroys it.
7. Mode B: a packet capture on the connector machine shows only SSH ciphertext.
8. Import uploads only the one key the person selected: a test key folder with several planted
   keys shows exactly one ciphertext arriving and no other file read (OD-2).
9. An imported SSH configuration with `ProxyCommand` and `IdentityFile` lines creates proposed
   records only after review, skips the command options, and reads no key file.
10. Password onboarding: after one password-based connection the target accepts the vault key,
   the password appears nowhere in storage, logs or queues, and later connections are
   passwordless.

## 14. Security considerations

Summarised from sections 10 and 11: the vault concentrates access; the KEK must be off the
database volume and out of database backups; every use is audited; nothing ever returns key
material; recovery without the kit means re-provisioning, and the owner must know that before
enabling the vault.

## 15. Owner decisions of 2026-12-11 (Q7b, Q14, vault gate)

Source: owner decision, 2026-12-11, recorded in
[../ARCHITECTURE-DECISIONS.md](../ARCHITECTURE-DECISIONS.md) "Owner decisions of 2026-12-11".

- **Q14 (approved).** SSH host keys keep the OpenSSH SHA256 fingerprint with a visual
  verification grid (today's form, `gateway/src/hostkey.rs:10-14`), because the target's
  administrator can print the same form with standard tools. OpTermix-native device and machine
  keys use grouped hexadecimal fingerprints. Cryptographic identity verification is never
  truncated to the displayed fingerprint: the Hub pins and compares the full host key (the
  generated `UserKnownHostsFile`, section 5) and the full device or machine public key. Display
  only: M14 (machine registry screens) and M15 (vault onboarding).
- **Q7b (approved).** In Mode B the connector relays encrypted bytes only; raw vault keys are never
  transferred to the connector; the connector's own policy independently authorizes each target
  (section 6; [EXECUTION-PLANE.md](EXECUTION-PLANE.md) section 14).
- **Vault gate (owner, 2026-12-11, section 3).** Real credentials are not enabled in the central SSH
  vault until its security gates pass: the acceptance criteria of section 13, the AR-3 review with
  test evidence ([../security/THREAT-MODEL.md](../security/THREAT-MODEL.md) sections 7 and 13), and
  the second factor before a real key (THREAT-MODEL.md lines 29-31). The 2026-12-11 architecture
  approval does not accept AR-3.
