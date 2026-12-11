# NAS Manager (target design)

**Status: PROPOSAL, NOT BUILT.** Written 2026-12-10 for Milestone 11, stage D. Module E9 (NAS
collectors) of [../system-map/TO-BE.md](../system-map/TO-BE.md) with C5, C3 and D3. Implementing
milestone: M20 ([../system-map/GAP-ANALYSIS.md](../system-map/GAP-ANALYSIS.md):68). Answers master
prompt section 20. Related: [MACHINE-REGISTRY.md](MACHINE-REGISTRY.md),
[REMOTE-AGENT.md](REMOTE-AGENT.md), [SSH-VAULT.md](SSH-VAULT.md),
[EXECUTION-PLANE.md](EXECUTION-PLANE.md), [DATA-PLANE.md](DATA-PLANE.md),
[KNOWLEDGE-PLANE.md](KNOWLEDGE-PLANE.md). The `nas_connections` and `file_operations` tables
(master prompt section 14) belong to `design/database/`.

## 1. What this file decides

1. A NAS is a machine record with role `nas-host` plus a NAS profile. It is reached by the same
   modes as any machine: headless agent where the platform can run it, otherwise SSH (Mode A or B),
   with a vendor API only where its public documentation was read.
2. Monitoring is read-only by default. Administrative changes are a separate grant capability, an
   approval and a step-up, each change audited and never queued or replayed.
3. Nothing gets the Docker socket or root. Reads that need root go through a fixed, local,
   visible helper the machine's administrator installs.
4. File operations are audited as activity. Client file contents are never indexed into knowledge
   automatically.
5. The platform matrix (section 3) is kept per platform version; nothing marked UNKNOWN is built
   until a source is read and cited.

## 2. What exists today

| Fact | Evidence | Status |
|---|---|---|
| No NAS manager or collector | [../audit/FEATURE-EVIDENCE-MATRIX.md](../audit/FEATURE-EVIDENCE-MATRIX.md):304 | NOT IMPLEMENTED |
| Role `nas-host` exists in the registry | `gateway/src/db.rs:87`; `protocol/rea-protocol/src/wire_sync.rs:96-102` | label only |
| The Hub runs as a CasaOS app on 6DAiNAS-OS, a CasaOS fork | `README.md:50`; `deployment/casaos/docker-compose.yml:1-2`; `design/herdr-rea-architecture.html:158` | IMPLEMENTED; the host itself is not a managed machine |
| The Hub container has no Docker socket, drops all capabilities, runs non-root | [../audit/SECURITY-GAP-ANALYSIS.md](../audit/SECURITY-GAP-ANALYSIS.md):78 | rule kept |
| Files on connector machines: confined to shared roots; the home folder refused unless forced; uploads up to 25 MiB, downloads up to 100 MiB | `connector/src/policy.rs:136`; `gateway/src/files_v2.rs:11-12`; `protocol/rea-protocol/src/limits.rs:189-190` | DISABLED BY CONFIGURATION |
| File audit rows hold no path or content | `gateway/src/files_v2.rs:29-30` | IMPLEMENTED |

## 3. Platform capability matrix

Sources read with a plain GET on 2026-12-10 (public pages, nothing about this project sent):

| Id | Source | What it states |
|---|---|---|
| S1 | TrueNAS documentation, "API Reference" (`https://www.truenas.com/docs/scale/api/`) | REST API deprecated in 25.04 and removed in 27; 25.04 and later use a versioned JSON-RPC 2.0 API over WebSocket; API keys are linked to a user account, and a service account with defined access rights is recommended |
| S2 | TrueNAS API page (`https://api.truenas.com/`) | the JSON-RPC 2.0 WebSocket API was introduced with 25.04; per-version documentation; also served by each system at `/api/docs/` |
| S3 | TrueNAS 25.04 documentation, "SSH" service page | SSH service; SFTP log settings on that service |
| S4 | TrueNAS 25.04 documentation, Shares and version notes | SMB shares, NFS, iSCSI; WebDAV listed as an application in the apps catalog; a Docker-based apps backend since 24.10 |
| S5 | Synology developer page (`https://www.synology.com/en-global/support/developer`) | File Station API Guide, DSM Login Web API Guide, DiskStation Administration CLI Guide, MIB Guide (SNMP) are published |
| S6 | Synology Knowledge Center pages "Terminal" and "WebDAV Server" (DSM 7) | the pages exist; their text is drawn by script and was not read |
| S7 | QNAP FAQ "How do I access my QNAP NAS using SSH" | SSH is enabled in Control Panel, Network & File Services, Telnet/SSH |
| S8 | Ubuntu Server documentation, "Set up Samba as a file server" | Samba file server; the navigation lists OpenSSH topics |

QNAP's documentation portal and other QNAP how-to pages returned no readable body to a plain GET.

**Connectivity.** K = known from the cited source; UNKNOWN = not confirmed by any source read.

| Platform | SSH | SFTP | SMB | WebDAV | OpTermix Agent | Vendor API |
|---|---|---|---|---|---|---|
| Ubuntu-based NAS | K (S8) | UNKNOWN | K (S8) | UNKNOWN | planned: the Linux agent of [REMOTE-AGENT.md](REMOTE-AGENT.md) | none (not a vendor product) |
| 6DAiNAS-OS | NOT CONFIRMED from the repository | UNKNOWN | UNKNOWN | UNKNOWN | depends on the base distribution and systemd: NOT CONFIRMED | an app-management CLI exists (`deployment/casaos/docker-compose.yml:2`); a documented API: UNKNOWN |
| Synology DSM | page exists (S6), details not read | UNKNOWN | UNKNOWN | WebDAV Server package exists (S6) | UNKNOWN (a DSM developer guide exists, S5; whether a third-party service may run is not read) | K: File Station API, DSM login Web API, SNMP MIB (S5) |
| QNAP QTS | K (S7) | UNKNOWN | UNKNOWN | UNKNOWN | UNKNOWN | UNKNOWN |
| TrueNAS 25.04 and later | K (S3) | K (S3) | K (S4) | as an app only (S4); a native share: UNKNOWN | UNKNOWN (appliance; installing host packages not read) | K: JSON-RPC 2.0 over WebSocket, versioned (S1, S2) |
| Other | UNKNOWN | UNKNOWN | UNKNOWN | UNKNOWN | if Linux with systemd: the Linux agent | UNKNOWN |

**Monitoring data per method.** For the Linux rows, the tools must be present on the machine;
their presence is checked by a diagnostic, never assumed.

| Data | Linux through the agent | Linux through SSH | TrueNAS API | Synology API | QNAP |
|---|---|---|---|---|---|
| Storage use | read-only collector (filesystem statistics) | same, as an unprivileged account | UNKNOWN which method | UNKNOWN | UNKNOWN |
| SMART, disk health | through the root helper (section 5) | through the same helper | UNKNOWN | UNKNOWN | UNKNOWN |
| RAID (mdadm) | read-only collector of kernel RAID status | same | not applicable (ZFS) | UNKNOWN | UNKNOWN |
| ZFS pools | read-only collector where ZFS tools exist | same | UNKNOWN which method | not applicable | UNKNOWN |
| Containers | through the root helper, fixed read-only queries | same | UNKNOWN which method (apps are Docker-based, S4) | UNKNOWN | UNKNOWN |
| Backup status | a designated status file or job result the administrator names | same | UNKNOWN | UNKNOWN | UNKNOWN |
| Services | service manager status, read-only | same | UNKNOWN | UNKNOWN | UNKNOWN |

The SNMP MIB guide (S5) suggests SNMP as a read-only source for Synology; SNMP is not among the
master prompt's methods and needs its own decision.

## 4. The NAS profile

Added to the machine record ([MACHINE-REGISTRY.md](MACHINE-REGISTRY.md) section 3):

| Field | Meaning |
|---|---|
| `platform`, `platform_version` | from the matrix rows; reported, then confirmed by an Admin |
| `methods` | which connectivity is configured: agent, SSH (Mode A or B), vendor API |
| `api_credential_ref` | a vault reference for a read-only API key, if a vendor API is used |
| `collectors` | each collector, on or off, with the client authorization that enabled it |
| `shares` | shares or roots, each mapped to a client and to grants |
| `thresholds` | alert limits (section 7) |

Vendor API keys are a new credential kind in the vault. The vault design covers SSH credentials
([SSH-VAULT.md](SSH-VAULT.md)); storing API keys there with the same encryption and lending rules
is a proposal for the owner to confirm. The key is created on the NAS for a dedicated read-only
account where the platform supports that (S1 for TrueNAS); the Hub never asks for an
administrator password to store.

## 5. Read-only monitoring, without root or the Docker socket

- **Collectors are typed operations.** Each one runs fixed programs with fixed arguments chosen
  by the agent or helper, never a command string sent by the Hub. The answer is a fixed JSON shape.
- **Default off.** A collector runs only after the client's explicit authorization is recorded on
  the Hub and the collector is switched on in the machine's local policy
  ([REMOTE-AGENT.md](REMOTE-AGENT.md) section 8).
- **The root helper.** SMART and container status need privileges. The proposal: a small helper,
  installed by the machine's administrator, owned by root, that answers a fixed list of read-only
  queries (SMART summary per listed disk, container list with state and health) and nothing else.
  The agent calls it through one local socket. Its query list is printed by
  `optermix-agent status`. Over SSH, the same helper is reached by a dedicated account whose only
  allowed command is the helper (an OpenSSH forced command), with the key from the vault.
- **Never** the Docker socket, in the Hub, the agent or any container of the product: access to it
  is control of the host. **Never** a root shell for the Hub or the agent.

## 6. Administrative changes

| Rule | How |
|---|---|
| Separate capability | new grant capability `nas_admin` (extends the SC-3 grant list that OD-9 confirmed; `nas_admin` itself **decided by Q13, owner 2026-12-11**: a dedicated grant); never implied by `view`, `files` or `control` |
| Approval | each change goes through the approval service (O6, [ORCHESTRATION-PLANE.md](ORCHESTRATION-PLANE.md)), scoped to person, machine, action and expiry; if the shared approval service is not available in M20, M20 implements the minimal approval control or keeps administrative operations disabled (Q13; section 12) |
| Step-up | required at the moment of the change |
| Typed actions only | first list: restart a named service, restart a named container, start a scrub or a SMART self-test; nothing else in M20 |
| Never queued or replayed | an administrative change is in the never-replayed list ([SYNC-ENGINE.md](SYNC-ENGINE.md) section 8); an unknown outcome is checked on the NAS before any retry |
| Maintenance history | each change, its approval and its result is an activity record linked to the machine |

Not offered in M20: package installation, user and permission changes, share creation, firmware
updates, arbitrary commands. The machine's own policy can still refuse any of the listed actions.

## 7. Alerts and maintenance history

- Alerts come from collector results against thresholds: storage above a limit, SMART failing,
  RAID or pool degraded, backup older than a limit, service down, collector silent.
- Each alert is an activity event (D3) and a row on the `alerts` sync topic
  ([SYNC-ENGINE.md](SYNC-ENGINE.md) section 3), visible to people with `view` on that machine.
  Acknowledging is a metadata edit.
- Maintenance history is the list of administrative changes, acknowledged alerts and diagnostic
  runs for the machine, read from the activity store. Default retention 5 years; collector
  metrics (infrastructure metrics) 180 days; both configurable (OD-7).
- The NAS, its collectors, alerts and history belong to the organization that holds the machine;
  for a client with its own organization (OD-4) that is the client organization.

## 8. Files on a NAS

- **Browsing and transfers** use the agent's confined file operations, or SFTP over Mode A or B
  with a vault credential. Roots map to shares; each root belongs to the NAS's client.
- **Client-specific permissions.** A `files` grant names the roots it covers; `files_write` is a
  separate capability (SC-3, confirmed by OD-9). People of another client see neither the roots nor their names.
- **Every file operation is audited** as an activity record (the `file_operations` table of
  `design/database/`): actor, device, machine, root, relative path, operation, size, result, time.
  Never the content. Today's audit rows avoid paths (`gateway/src/files_v2.rs:29-30`); storing
  paths in activity is allowed by SD-2 and follows its retention and redaction policy.
- **SMB and WebDAV** are listed because the platforms expose them. The Hub does not mount SMB or
  WebDAV shares in M20: that needs a new client library and credential handling, each with its
  own ADR.
- **Never indexed automatically.** The indexer (K1) never reads file contents from a NAS
  ([../system-map/TO-BE.md](../system-map/TO-BE.md) section 2.5). File operation metadata reaches
  knowledge only after redaction and only if the organization's policy allows.

## 9. Left open

- Whether vendor API keys live in the vault (proposed) or in a separate store.
- Whether SNMP is added as a read-only method.
- Which UNKNOWN cells M20 must turn into K before it starts (proposal: Ubuntu-based, TrueNAS,
  and 6DAiNAS-OS once its base distribution is confirmed).
- The root helper's packaging and signing.
- The first list of administrative actions.

## 10. Acceptance criteria (M20)

1. On an Ubuntu-based test NAS, with the agent enrolled and collectors authorized, the Hub shows
   storage use, SMART summary and mdadm or ZFS state; with authorization absent, no collector runs.
2. No product process holds the Docker socket or runs as root (process and mount listing on the
   test NAS and in the Hub container).
3. An administrative action without `nas_admin`, without approval, or without step-up is refused;
   with all three it runs once; repeating its `op_id` does not run it again.
4. A person of client B cannot list, browse or see alerts of client A's NAS.
5. Every file operation in the test run has an activity record and no record contains file bytes.
6. The knowledge index after the test run contains no text from any file on the test NAS.
7. Each matrix cell used by the implementation cites a source read in or after M20.

## 11. Security considerations

- A NAS often holds a client's whole data. Read-only by default, typed actions, and the separate
  `nas_admin` capability keep the Hub from becoming a root path to it.
- The root helper is the one privileged piece; it is local, visible, fixed-function, installed
  by the machine's own administrator, and removable without breaking the rest.
- Vendor API keys must be for read-only accounts where the vendor allows it; a key with
  administrator rights would make the Hub a vendor administrator.
- File paths can themselves be sensitive; they follow the activity plane's audience, retention
  and redaction rules ([DATA-PLANE.md](DATA-PLANE.md)).
- Platform facts change between versions (S1: an API removed in a major release). The matrix is
  checked against official sources for each supported version before release.

## 12. Owner decision of 2026-12-11 (Q13)

Source: owner decision, 2026-12-11, recorded in
[../ARCHITECTURE-DECISIONS.md](../ARCHITECTURE-DECISIONS.md) "Owner decisions of 2026-12-11".

**Q13 (approved).** A dedicated `nas_admin` grant is introduced. Administrative operations require
authorization, step-up authentication and scoped approval. If the shared approval service is not
yet available in M20, M20 either implements the required minimal approval control or keeps
administrative operations disabled.

What this means for this file:

- `nas_admin` joins the grant vocabulary in M14 (CONTROL-PLANE.md section 6.1); it is never
  implied by `view`, `files` or `control` (section 6).
- The approval service of section 6 is planned with the orchestrator (O6). M20 must not depend on
  an approval control that only a later milestone builds. Before M20 starts, one of two paths is
  chosen and written into the M20 plan: (a) M20 builds the minimal approval control that NAS
  administrative operations need (the approval rule of section 6: scoped to person, machine,
  action and expiry), or (b) M20 ships with administrative operations disabled and only read-only
  monitoring. If (a) is not ready, (b) applies.
- Acceptance criterion 3 of section 10 holds in both paths; in path (b) every administrative
  action is refused.
