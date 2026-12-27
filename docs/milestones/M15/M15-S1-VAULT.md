# M15-S1 (#124): the vault process, its key and the recovery kit

State 2026-12-27: part 1, the process, and part 2, the Hub's side. No installer starts the vault and no screen shows it yet, and no SSH key can be stored in it.

## What is there

`optermix-hub vault <folder> <socket> <uid of the Hub>` runs as a user of its own, needs no network and no database, and answers only the user the
Hub runs as. The Hub keeps what the vault wraps; the vault keeps the root keys.

| Request | Does |
|---|---|
| `status` | the ids of the root keys here, and whether each kit was opened once |
| `create` | a new root key and its kit; nothing can use the key until its kit was checked |
| `check` | opens a kit whose key is here |
| `restore` | puts back the root key the database names, from its kit |
| `new_org_key` | a new organization key, wrapped |
| `rewrap` | organization keys from one root key to another |
| `discard` | a root key whose kit was never opened goes |
| `keep_only` | the database uses this root key now: the others are deleted |

- Root key: 32 random bytes in `vault-<id>.key`, 0600, in a folder that only the vault's user can open. Encryption: AES-256-GCM (`ring`), bound to the root key and
  the organization, so a row copied to another organization does not open.
- Kit: the root key under Argon2id (64 MiB, 3 passes) and AES-256-GCM, as text that can be printed. The cost is fixed by the version, not read from the file.
- A change of the root key: `create`, `check`, `rewrap`, then the Hub writes the new id and the new wrapped keys in one transaction, then `keep_only`. A crash
  at any point leaves both files, and the database says which one counts.
- The file name has the key's id. The board shows `vault.key`; the screen will show the real name.

## The Hub's side

`OPTERMIX_HUB_VAULT_SOCKET` names the socket; without it, or on SQLite, there is no vault. Migration 0020 keeps the ids of the root keys and the wrapped organization
keys. Everything but the state is for the Instance Administrator, with the password and a code: without a second factor the answer is `needs_second_factor`. The
boards have no state for that; the page will use the refusal's own text.

| Route | Does |
|---|---|
| `GET /api/v2/vault` | `off`, `unchecked`, `on`, `key_missing`, `unreachable` or `unavailable`; for everybody else only `on` or `not_ready` |
| `POST /api/v2/vault/kit` | a kit, shown once. The vault goes on with the key it has |
| `POST /api/v2/vault/kit/check` | the saved kit opens: its key comes into use; the kit in use is only tested |
| `POST /api/v2/vault/open` | the key file is lost: back from the kit |
| `POST /api/v2/vault/empty` | neither key nor kit: the wrapped keys are deleted, the vault is off |

## Tests

`scripts/m13/isolation-test.sh m15-vault` (16, in CI): a real Hub with PostgreSQL and the real vault as another user in a container without a network, through every route and state,
including a lost key file and a search for keys, kits and passphrases in a dump of the database and in both logs.


`cargo test vault::` (7) and `scripts/m15/vault-process-test.sh` (10, real users in a container without a network; both in CI). SSH-VAULT section 13 item 3 is shown for organization
keys: what was stored does not open on an empty host, opens after `restore`, and another kit is refused. With credentials and a backup made by the backup service: open.

## Threat review

| Threat | Answer |
|---|---|
| Another user of the host asks the vault | the kernel says who connects; every other user is closed out without an answer |
| **Somebody with a terminal on the Hub's own machine asks it** | that terminal runs as the Hub's user, so the vault answers. No answer has a key in the clear, but such a person could use whatever the Hub may use, and `keep_only` could delete unused root keys. **Open, to settle before the first real credential (AR-3):** who may have a terminal there, or a secret between the Hub and the vault that terminals cannot read |
| The vault runs as the Hub's user or as root by mistake | it refuses to start |
| Memory read or dumped | `PR_SET_DUMPABLE` off: no dump, no debugger of the same user. Root on the host can read it (section 10) |
| Key material left in memory | root, organization and passphrase keys are wiped when dropped. The JSON reader may leave a copy of a passphrase; swap is not locked (section 12, open) |
| A kit is guessed | at least 16 characters and 64 MiB per try |
| A made-up kit file | size, version and length are checked before any work; one request at a time |
| TM-26 secret scan | no answer, error or log line has a key or a passphrase (test `only_the_hub_is_answered_and_nothing_secret_comes_back`) |

## Next in this slice

The container in the installer and the CasaOS tile, a backup and
restore with the kit, and the screens as drawn.

Rollback: leave `OPTERMIX_HUB_VAULT_SOCKET` empty. A Hub before migration 0020 does not start on the new schema; the way back to SQLite leaves the vault out. The gate
RG-1 to RG-8 for 0020 is run before the release.
