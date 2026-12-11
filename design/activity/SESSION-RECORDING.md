# Terminal session recording (target design)

**Status: PROPOSAL, NOT BUILT.** Milestone 11, stage D, 2026-12-10. Repository at v0.12.0.
Answers the "Terminal Session Recording" half of master prompt section 17. Today: NOT
IMPLEMENTED (`design/audit/FEATURE-EVIDENCE-MATRIX.md:298`). No recorder was built or run for
this file. Owner decisions OD-1 and OD-6 (`design/ARCHITECTURE-DECISIONS.md`, answering Q1 and
Q6): **full terminal session recording is off by default, output-only in its first release
(M19, OD-8), enabled by policy, with a visible indicator.** Client machines are recorded only
through authorized client-specific policies. Raw keystroke logging is off and recording of
authentication input is prohibited. Recording is separate from structured command history and AI
prompt history ([COMMAND-AUDITING.md](COMMAND-AUDITING.md)), which are on after an explicit
workspace setup authorization (OD-1); output recording replaces neither (OD-6).

Related: [ACTIVITY-INTELLIGENCE.md](ACTIVITY-INTELLIGENCE.md) (events, retention classes),
[COMMAND-AUDITING.md](COMMAND-AUDITING.md) (command markers come from there), the activity and
data plane overview in `design/architecture/*-PLANE.md`, the vault key hierarchy in the
SSH-VAULT file in `design/architecture/`.

## 0. This reverses a shipped promise

Every client tells people today that typing and terminal text are not stored:

| Where | Text today |
|---|---|
| Desktop welcome screen, `defaults/frame/welcome/main.js:22` | never synced: "Shell history", "Terminal text: shown live only on a device you open it on, never stored on the Hub" |
| Desktop Settings › Ecosystem, `defaults/frame/settings/ecosystem.js:1262` | the same list |
| Android Settings, `android/app/src/main/kotlin/com/optermix/app/ui/Settings.kt:202-204` | "Terminal text … This app keeps none of it"; "shell history … stay on the machine" |
| Web Settings, `web/src/app/pages/settings.html:278`, `:302` | "Terminal text, passwords and keys are never written to the audit log" |
| UI/UX v1 and System Map pages | "is what I type logged? No" (`design/references/DOCUMENT-TRACEABILITY.md:235`) |

**Rule:** these texts change, in every client, in the release that can first record, and before
any recording policy, and before structured command or AI prompt history, can be turned on. The
new text says: submitted commands and AI prompts are kept as history once your workspace has
authorized it; full terminal output is recorded only where your organization or client turns it
on; when either is on you will see it; what is never recorded (keystrokes, passwords and other
authentication input); who can see history and watch a recording. A Hub refuses to enable a recording
policy while any paired client is older than the first version with the new text and the
indicator (capability `recording_indicator`, section 6). Superseded rule: SD-2 in
[../ARCHITECTURE-DECISIONS.md](../ARCHITECTURE-DECISIONS.md).

## 1. What this file decides, and what it leaves open

| Decides | Leaves open |
|---|---|
| Recording happens on the **machine link** (connector, headless agent, or the Hub's run mode for its own core) | The AEAD and compression libraries and versions: chosen in M19 from official sources |
| **Output only**: typed input is never recorded in the first release | Input recording later, only if the core exposes the terminal's echo state (NOT CONFIRMED) |
| Format: asciicast v2 event lines inside encrypted, compressed segments; export as standard `.cast` v2 | asciicast v3 export (player support NOT CONFIRMED) |
| Policy levels workspace, client, machine and session (OD-1), under an organization master switch; the machine's switch is the last word | Retention per class is decided (OD-7: 90 days, configurable); the day boundaries of the hot, warm and cold stages |
| Redaction on the machine before storage and again before indexing or export | The pattern list contents beyond the starting set |

## 2. Where recording happens

| Option | Sees | Against it | Verdict |
|---|---|---|---|
| In the core (herdr-core) | everything: input, output, echo state | herdr-core is upstream; a recorder inside it is a fork the upstream plan avoids (`design/upstream/UPSTREAM-INTEGRATION-PLAN.md`); every core update would need re-porting | no; ask upstream later for echo state in terminal facts |
| In the Hub relay (`gateway/src/relay.rs`, `gateway/src/attach_v2.rs`) | only streams a remote client opened through the Hub | misses terminals nobody watches remotely and all local desktop work; plaintext of every stream in one process; a Hub outage loses data | no |
| **In the machine link (E8)** | every terminal of its core, through one extra `observe` channel per recorded terminal | one more channel per terminal; no typed input (an advantage here) | **chosen** |

Why the machine link: it already opens observe channels on its core (`connector/src/streams.rs:5`,
`:688`); it enforces the machine's own policy; it can redact before bytes leave the machine; it
has the durable outbox; it is OpTermix code, not upstream. For Hub-owned machines (the Hub core
and Mode A and Mode B targets, whose terminals run in the Hub's core) the same recorder runs as a
run mode of the Hub against its own core. A Mode C machine records in `optermix-agent`.

```mermaid
flowchart LR
  CORE["optermix-core terminal (PTY)"] -->|"observe channel, output bytes"| REC["Recorder in machine link"]
  HOOK["optermix-shell side channel"] -->|"command started/completed"| REC
  REC -->|"redact, coalesce 10 ms, segment"| SEG["Segment: asciicast v2 lines"]
  SEG -->|"compress, AEAD with recording key"| OUT["Local outbox (encrypted)"]
  OUT -->|"machine link upload"| HUB["Hub recording service (D4)"]
  HUB --> OBJ[("Object storage")]
  HUB --> PG[("PostgreSQL: recording row, manifest hash")]
```

Timing: the recorder stamps output with its own monotonic clock at receipt, coalesced into
10 ms buckets (herdr-core 0.1.22 sends one frame per write, about 41,000 frames per second of
`yes`, `connector/src/streams.rs:28-29`). Playback timing is therefore accurate to tens of
milliseconds, not to the program's own writes. Whether an observe attach in the middle of a
session first delivers a full redraw of the screen is NOT CONFIRMED; M19 starts with a spike, and
if it does not, the first segment begins with the screen as `terminal.read` returns it.

## 3. Format

asciicast v2, read 2026-12-10 at https://docs.asciinema.org/manual/asciicast/v2/: a JSON header
line (`version: 2`, `width`, `height`, optional `timestamp`, `env`, `theme`) followed by event
lines `[time, code, data]`, with `time` in seconds since the start and codes `o` (output),
`i` (input), `m` (marker), `r` (resize, `"{COLS}x{ROWS}"`). The page says recorders "should not
capture" input "unless explicitly requested by the user" and that players ignore unknown codes.
asciicast v3 (https://docs.asciinema.org/manual/asciicast/v3/, same date) uses intervals between
events, a `term` object and an `x` exit event.

Chosen: **v2 lines** because absolute times let each segment be decoded and sought on its own.

| Element | Use |
|---|---|
| Header | `version: 2`, `width`, `height`, `timestamp`; `env` holds only `TERM` and `SHELL`; plus an `optermix` object: `recording_id`, `terminal_session_id`, `machine_id`, `policy_version`, `redaction_rules_version` (players ignore unknown header fields in v3; for v2 this is NOT CONFIRMED, so export drops the `optermix` object into the manifest instead) |
| `o` | output after redaction |
| `i` | **never written** |
| `r` | resizes reported by the core |
| `m` | markers: `cmd:<event_id>` at `command.started`, `end:<event_id>` at completion, `suppressed:<reason>`, `paused`, `resumed`. The label is an id, not the command text: the player resolves it through the activity API with the viewer's own rights, so a command line deleted or redacted later disappears from playback too |

A **segment** holds up to 60 s or 1 MiB of event lines (proposal). Each segment repeats the header
fields needed to decode it and starts with its offset from the recording start.

## 4. Compression, encryption, integrity

1. **Compress then encrypt**, per segment: a general-purpose compressor (zstd is the candidate;
   library chosen in M19).
2. **Keys.** Each recording has a random data key. The machine link encrypts segments with it
   using an AEAD cipher; the associated data is `recording_id || segment_index || is_final`, so a
   segment cannot be moved, swapped or dropped from the end unnoticed. The data key is wrapped by
   the object-storage key-encryption key (`design/architecture/DATA-PLANE.md` section 8). For
   recordings that key needs an asymmetric form, proposed here: the machine holds only its public
   half, seals the data key with it, and forgets the data key when the recording ends, so the
   machine cannot decrypt a finished recording. The private half lives with the other Hub keys
   (TO-BE section 6), never in the database.
3. **Integrity.** A manifest lists each segment's ciphertext SHA-256 and a running hash chain;
   the machine signs the final manifest with its machine key; the Hub stores the manifest hash in
   the `recording.completed` security event. Verification (on view, on export, and in a weekly
   job) recomputes every hash and reports the first bad segment.
4. **Crypto-shred.** Deleting the sealed data key makes a recording unreadable even if an object
   copy survives in a backup; the objects are deleted too.

## 5. Storage, access, retention, export

- **Storage.** Encrypted object storage or suitable NAS storage (TO-BE section 7; OD-3): an
  encrypted folder on a volume first, S3-compatible optional. Recordings and transcripts never go
  into PostgreSQL rows. Object names are `recordings/<organization_id>/<yyyy>/<mm>/<recording_id>/<n>.seg`
  and `manifest.json`; no person, machine or client names in paths. PostgreSQL keeps the
  recording row (ids, times, policy, sizes, manifest hash, state).
- **Access.** View: Owner, Admin and Auditor where the client policy allows; an Operator only
  their own sessions and only if policy allows (TO-BE section 10). Every view and every seek
  session is a `recording.viewed` security event. Playback streams decrypted segments to the
  player for one viewer for a limited time (proposal: 15 minutes, renewed while watching); the
  player shows the viewer's name on screen. No download without export rights. The Instance
  Administrator has no access to recordings through that role; only audited emergency access
  (OD-9), under the Q12 conditions (owner, 2026-12-11): scoped, time-limited, read-only, reason-bound, MFA-protected, audited, and approved by the Organization Owner by default for independent client organizations.
- **Retention.** 90 days by default, configurable per policy (OD-7). The storage lifecycle of
  DATA-PLANE section 7 applies (hot, warm, cold archive, export, authorized deletion, quota
  monitoring, retention warnings). Legal hold stops deletion and is a security event; deletion
  removes objects, the sealed key, transcript chunks, embeddings, cached summaries and search
  index entries (OD-7).
- **Export.** Owner, or Admin where policy allows, with step-up. The export is redacted with the
  current rules, as `.cast` v2 plus a manifest with hashes and the original manifest hash;
  `recording.exported` is recorded with the requester and the hash of what left.
- **Searchable markers.** Command markers are searchable through command events. Transcripts
  are **not** indexed (`design/architecture/KNOWLEDGE-PLANE.md` section 2). A short excerpt
  around one marker may be rendered on demand for a reader with recording access (output
  rendered through a terminal emulator into lines, redacted again with the newest rules,
  section 8); it is not stored.
- **Never replayed as input.** No route, protocol message or UI action sends recorded bytes, a
  marker or a command line to a terminal. The player is a viewer; copying text goes to the
  person's clipboard only. A "run again" button is not designed and must not be added.

## 6. Indicator on every client

| Client | Indicator |
|---|---|
| Web, desktop, Android phone and tablet, later iOS | a red "REC" badge in the terminal header and in every terminal list row, with "who can watch" on tap; also when only observing |
| Desktop native window on its own core | reads the core label `optermix.recording` (labels as in `herdr.seen`, `gateway/src/agents.rs:10-18`) through its local subscription, so it works without the Hub |
| Wear OS | a recording count on the machine card; no terminal view |
| `opx` CLI | a line on attach: `This terminal is recorded (policy <name>)` |
| The shell itself | optional prompt prefix from the `optermix-shell` hook, for people at the machine's console outside OpTermix |

A client must declare the capability `recording_indicator` during protocol negotiation. A client
without it cannot attach to a recorded terminal (refused with a message to update), and the
machine link does not start recording a terminal that such a client is attached to.

## 7. Policies and consent

| Level | Setting | Default |
|---|---|---|
| Organization | `recording.allowed` (master switch) | off |
| Workspace | `mode` as for client, for the workspace's machines and sessions (OD-1) | off |
| Client | `mode`: `off`, `optional` (a person opts in per session), `default_on` (private sessions allowed), `required` (no private mode). A client machine is recorded only under an authorized client-specific policy (OD-1) | off |
| Machine (its own policy, last word) | desktop switch `record`, agent config `recording = false` | off |
| Session | private mode, chosen at terminal start or later, where the client mode allows | not private |

Effective rule: record only if the organization allows it, the machine allows it, the workspace
and client modes are not `off`, and the session is not private (or private mode is not allowed).
No setting at any level enables keystroke or authentication-input recording (OD-1, OD-6). Every change is a
`policy.changed` security event; each terminal's recording row stores the policy versions used.

**Consent.** Before the first attach to a recorded terminal under a policy version, each person
sees the notice (what is recorded, what is not, who can watch, for how long) and accepts or
leaves; acceptance is a security event. In `required` mode, declining means not attaching. People
at the machine's console outside OpTermix see only the optional prompt prefix: this limit is
stated in the policy screen.

## 8. Secret suppression and redaction

| Layer | What it does | Where |
|---|---|---|
| Output only | typed input, including passwords typed at hidden prompts, is never recorded | design |
| Sensitive-command windows | when the shell hook reports a command on the sensitive list (for example `printenv`, `env`, `cat` of `.env` files, `kubectl get secret`, `vault read`, `ssh-keygen`, `pass`, `gpg -d`), output is replaced by `m suppressed:sensitive_command` until `command.completed` | machine |
| Prompt windows | when output matches a credential prompt (`password:`, `passphrase`, `PIN`, `verification code`, case-insensitive, English only at first), the rest of that line and the next output line are suppressed. This reads screen text only to **hide** text, never to create events | machine |
| Known patterns | PEM and OpenSSH private key blocks, `Authorization: Bearer …`, credentials in URLs (`scheme://user:pass@`), assignments to names containing PASSWORD, SECRET, TOKEN or KEY, JSON Web Token shapes, cloud and forge token prefixes on a versioned list; replaced with `[REDACTED:<kind>]`, timing kept | machine, over a rolling window of 4 KiB to catch values split across frames |
| Pause | a person may pause for up to 5 minutes if the client policy allows; a `paused` marker is written | machine |
| Second pass | the newest rules run again before any excerpt, index entry (markers) or export | Hub |

Limits, stated in the product as written here:

- Pattern matching finds only formats it knows. Unknown token formats, base64 or compressed
  blobs, secrets in a screenshot, secrets drawn by full-screen programs out of order, and secrets
  split by cursor movement or colour codes can pass through.
- Prompt detection is a guess from text; other languages and custom prompts are missed.
- Without the shell hook, sensitive commands are not detected at all.
- Redaction also removes harmless text that looks like a secret.
- The echo state of the terminal is not available to the recorder (NOT CONFIRMED that the core
  exposes it), so input recording is not offered.
- OpTermix never claims that a recording is free of secrets; access controls and retention are
  the main protection, redaction is the second.

## 9. Recording lifecycle

```mermaid
stateDiagram-v2
  [*] --> Off
  Off --> Recording: policy allows and terminal starts or policy turns on
  Recording --> Paused: person pauses or sensitive window
  Paused --> Recording: timer ends or command completes
  Recording --> Off: private mode or policy off
  Recording --> Finalizing: terminal ends
  Off --> Finalizing: had segments
  Finalizing --> Stored: manifest signed, uploaded, hash in security log
  Stored --> Deleted: retention or authorized deletion
  Deleted --> [*]
```

## 10. Security considerations

- Recording misuse is threat 15 (High, `design/audit/SECURITY-GAP-ANALYSIS.md:105`): mitigated by
  off-by-default, consent, indicators, per-view audit, restricted export, retention.
- A compromised Hub can read recordings it can decrypt; a compromised machine can stop or falsify
  its own recordings. Neither can be prevented; both are detectable only partly (gaps, signature).
- Transcript excerpts are the widest exposure after playback itself: never indexed, rendered on
  demand for an authorized reader, redacted twice.
- Recorded output can contain hostile text (escape sequences, prompt injection). The player
  renders it in a terminal emulator with no clipboard, title or hyperlink side effects; the
  indexer treats it as data (MCP-SERVER section 7).

## 11. Acceptance criteria (M19)

| # | Test |
|---|---|
| SR-1 | With recording on, a terminal session plays back in the web player with correct output, resizes and command markers; seeking to a marker lands within 100 ms of the command start (acceptance test 15) |
| SR-2 | `sudo -k; sudo true` with a password typed at the prompt: the password appears nowhere in segments, transcript, index or export (acceptance test 16) |
| SR-3 | `cat` of a file holding an OpenSSH private key block stores `[REDACTED:private_key]` |
| SR-4 | A client without `recording_indicator` is refused attach to a recorded terminal; a desktop with the switch `record` off is never recorded even when every Hub policy says `required` |
| SR-5 | Changing one byte in a stored segment fails verification at playback and names the segment |
| SR-6 | Deleting a recording removes segments, sealed key, transcript chunks and embeddings; a restored old backup copy cannot be decrypted |
| SR-7 | No API route, protocol message or UI control sends recording content to a terminal (route table test plus protocol message list check) |
| SR-8 | The texts of section 0 are changed in every client before a recording policy can be enabled (string check in CI) |
| SR-9 | Exported `.cast` plays in the asciinema player version chosen in M19 |

## 12. Not confirmed

- Whether herdr-core delivers a screen redraw on a mid-session observe attach.
- Whether the core exposes PTY echo state.
- Whether asciicast v2 players accept extra header fields.
- Ghostty and asciinema player behaviour with the redaction markers.
