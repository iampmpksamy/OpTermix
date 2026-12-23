# OpTermix migration rollback: security-preserving procedure

**Status: DESIGN, with a PROTOTYPE regression test executed on generated fixtures** (2026-12-10,
first run 22:14-22:15 UTC, final run 23:43:46-23:43:51 UTC, both all PASS; throwaway container; [../../docs/milestones/M11/evidence/final-postgres/RESULTS.md](../../docs/milestones/M11/evidence/final-postgres/RESULTS.md)
section 7). Nothing here ran against the live Hub, its data or a copy of it. Companion of
[ROLLBACK-PLAN.md](ROLLBACK-PLAN.md) (sections 3 to 5, which this file tightens),
[MIGRATION-PLAN.md](MIGRATION-PLAN.md) (stages, `T0`, fencing) and
[POSTGRESQL-SCHEMA.md](POSTGRESQL-SCHEMA.md) (tables, roles). Written for the owner's requirement
"Database rollback security" of the M11 final validation (2026-12-11).

## 1. The problem, as measured

Stage F check 15 (recorded 2026-12-10,
[../../docs/milestones/M11/evidence/stageF-postgres/POSTGRES-PROTOTYPE-RESULTS.md](../../docs/milestones/M11/evidence/stageF-postgres/POSTGRES-PROTOTYPE-RESULTS.md)
section 4, check 15): after `T0` a device was revoked on PostgreSQL; in the SQLite file that a
rollback would put back, the same device was **not** revoked. Restoring the file alone would make
the revoked device valid again. The same holds for every security change made after `T0`: a
changed password, a revoked browser session, a rotated device key.

The final validation repeated this with the revised schema and measured it: restoring the verified
copy alone after `T0` would have re-enabled **5 credentials** that PostgreSQL refuses (a revoked
desktop, a revoked phone, two replaced keys of one desktop, a revoked browser session, and the old
owner password). The rule of this file turns that into a refusal (section 6, test R.N1).

## 2. Rules

| # | Rule |
|---|---|
| RS1 | **Fail closed.** The previous Hub is never started on a file in which any credential that PostgreSQL refuses at that moment would be accepted. A rollback that cannot prove this is refused, not started "with a warning" |
| RS2 | The verified pre-migration copy is never modified. The rollback writes a **new** file from a copy of it; `restore.sh` puts that file in place (`deployment/self-host/restore.sh:11-15`) |
| RS3 | Every security-relevant change after `T0` is recorded in a **security journal** (`platform.security_journal`) by database triggers, in the **same transaction** as the change. No code path of the Hub can change a device, session, password, membership, grant, service identity, credential reference or emergency access without a journal row |
| RS4 | The journal is replayed into the copy, and then an **independent oracle** compares every credential in PostgreSQL with the result, using the previous Hub's own acceptance rules. The journal makes the result complete; the oracle makes it safe even if the journal or the replay is wrong |
| RS5 | **Relaxations are never replayed automatically** (an un-revoked device, an extended expiry, added scopes). They are listed for the owner |
| RS6 | A **restriction of the migrated owner** that schema 3 cannot express (the owner's membership removed or role lowered, the owner's grant revoked or narrowed, the owner suspended, removed or no longer Instance Administrator) **blocks** the rollback: in schema 3 the owner can do everything, so the rollback would widen that person's access |
| RS7 | People, devices and grants with **no schema-3 form are not created** in the copy. In particular a device paired after `T0` by anyone other than the migrated owner is **not** imported: schema 3 gives every device the owner's authority (there is one owner, `gateway/src/db.rs:31`), so importing it would raise that person to owner. Such devices stay unknown to the previous Hub, which refuses them (safe direction) |
| RS8 | Security audit records: the PostgreSQL rows stay the authoritative record in the encrypted dump kept by ROLLBACK-PLAN.md section 4.1; the copy receives one lossy `audit` row per journal row (`rollback_replayed`) and one `rollback_reconciled` row with the counts |
| RS9 | The previous Hub starts at least `AUTH_SKEW_MS` (120 s, `protocol/rea-protocol/src/limits.rs:121`) after the new Hub stopped, so no captured signed request or nonce from the new Hub can pass its time check (ROLLBACK-PLAN.md section 4.3, last row) |

RS7 **corrects** ROLLBACK-PLAN.md section 4.3, row "New desktop or phone paired: yes": that is
true only for devices of the migrated owner.

## 3. The security journal

Table (built in the prototype, [../../docs/milestones/M11/evidence/final-postgres/sql/02-schema.sql](../../docs/milestones/M11/evidence/final-postgres/sql/02-schema.sql)):
`platform.security_journal (seq identity, recorded_at, txid, organization_id, kind, subject_table,
subject_id, subject_wire_id, user_id, actor_user_id, detail jsonb)`. `detail` holds the operation,
the new row and the old row. `subject_wire_id` is the id the previous Hub knows (the legacy id of
F4 when there is one, [POSTGRESQL-SCHEMA.md](POSTGRESQL-SCHEMA.md) section 2).

- **Written by** an `AFTER INSERT OR UPDATE OR DELETE` trigger on `identity.devices`,
  `identity.authentication_sessions`, `identity.users`, `identity.memberships`,
  `infrastructure.machine_grants`, `identity.service_identities`,
  `infrastructure.credential_references` and `identity.emergency_access`
  ([../../docs/milestones/M11/evidence/final-postgres/sql/03-rls-grants.sql](../../docs/milestones/M11/evidence/final-postgres/sql/03-rls-grants.sql)).
  The trigger runs with the caller's rights; the import itself (role `optermix_migrator`) is not
  journalled, so the journal starts empty at `T0`. Pure "last seen" updates are skipped.
- **Kinds:** `device_added`, `device_revoked`, `device_unrevoked`, `device_key_rotated`,
  `device_credential_changed`, `device_changed`, `device_deleted`; `session_added`,
  `session_revoked`, `session_changed`, `session_deleted`; `user_added`, `password_changed`,
  `user_status_changed`, `instance_admin_changed`, `user_changed`, `user_deleted`;
  `membership_added`, `membership_removed`, `membership_role_changed`, `membership_changed`;
  `grant_issued`, `grant_revoked`, `grant_changed`, `grant_deleted`; `service_identity_*`;
  `credential_added`, `credential_rotated`, `credential_revoked`, `credential_*`;
  `emergency_access_granted`, `emergency_access_ended`.
- **Access:** append-only. `optermix_app`, `optermix_worker` and `optermix_ctx` may `INSERT` and
  nothing else; `optermix_migrator` (the rollback tool) may read; nobody has `UPDATE`.
- **`T0`:** at cutover the journal's highest `seq` is written into `platform.schema_migrations`
  (`version = 'cutover-T0'`); the rollback replays the rows after it.
- **For M13, not in the prototype:** a hash chain over journal rows (as the audit chain), retention
  until a roll-forward has re-attached the post-`T0` data and at least the audit retention, and a
  start-up check that the triggers exist on all eight tables.

## 4. Replay rules

What each kind does to the copy (prototype:
[../../docs/milestones/M11/evidence/final-postgres/scripts/rollback_secure.py](../../docs/milestones/M11/evidence/final-postgres/scripts/rollback_secure.py)).

| Owner's category | Journal kinds | Into schema 3 | If not possible |
|---|---|---|---|
| Device revocations | `device_revoked`, `device_deleted` | `devices.revoked` / `mobile_devices.revoked` and `revoked_reason` set | a device absent from the copy stays unknown, so refused |
| Credential rotations (device keys) | `device_key_rotated` | desktop: `pubkey`, `pubkey_fpr`, `prev_pubkey`, `prev_valid_until`, `key_rotated`, `expires`; phone: `pubkey`, `pubkey_fpr` | — |
| Credential rotations (vault, SSH) | `credential_rotated`, `credential_revoked` | no schema-3 form (no vault) | listed; the owner removes the old public key from the target hosts before the previous Hub starts (procedure step 6) |
| Expiry and scope changes | `device_credential_changed` | only an **earlier** expiry is applied | later expiry or wider scopes: RS5, listed |
| User revocations | `password_changed` (owner) | `owner.hash` set to the new Argon2id string | — |
| | `user_status_changed`, `instance_admin_changed`, `user_deleted` of the owner | — | **blocked** (RS6) |
| | the same for any other person | nothing: no schema-3 form, so no access | — |
| Browser sessions | `session_revoked`, `session_deleted` | `sessions.revoked = 1` | session absent: nothing to do |
| | `session_added` | not replayed: everyone signs in again | — |
| Membership removals, permission changes | `membership_removed`, `membership_role_changed`, `grant_revoked`, `grant_changed`, `grant_deleted` of the owner | — | **blocked** (RS6) |
| | the same for anyone else | nothing: no schema-3 form, so no access (safe direction) | — |
| New pairings | `device_added` of the owner | new `devices` / `mobile_devices` row, same wire id, key and fingerprint | — |
| | `device_added` of anyone else | **not** imported (RS7) | refused by the previous Hub as unknown |
| Relaxations | `device_unrevoked` and widening changes | **never** (RS5) | listed for the owner |
| Emergency access, service identities | `emergency_access_*`, `service_identity_*` | no schema-3 form | nothing to do (no access path exists there) |
| Security audit records | every kind | one `audit` row `rollback_replayed`, plus `rollback_reconciled` | PostgreSQL rows kept in the encrypted dump (RS8) |
| Post-cutover writes | (not journal) preferences, machine names | by `rev`: a PostgreSQL row with a higher `rev` replaces the copy's | everything else per ROLLBACK-PLAN.md section 4.3; M13 replays from `sync_events` |
| Unknown kind | anything else | — | **blocked**: fail closed |

## 5. The verification oracle

Independent of the journal. For the moment `now` at which the file is built:

- every device row of the copy that the previous Hub would accept (`revoked` NULL and `now <
  expires`: `gateway/src/devices.rs:220-226`; keys: the current key, or the previous key while
  `now < prev_valid_until`: `devices.rs:205-215`, `gateway/src/link.rs:1000-1008`) must exist in
  PostgreSQL, belong to the migrated owner, be unrevoked and unexpired there, its owner active, and
  **every** key the copy would accept must also be accepted by PostgreSQL;
- every browser session the copy would accept (`revoked = 0`, `now < expires`:
  `gateway/src/auth.rs:273`, `:295`) must exist, be live and belong to the owner in PostgreSQL;
- `owner.hash` must equal the owner's `password_hash` in PostgreSQL, and the owner must be active.

Any difference is a **resurrected credential**: the tool exits with `E_ROLLBACK_UNSAFE` and leaves no
file behind. A journal row that cannot be expressed is `E_ROLLBACK_BLOCKED`, also without a file.

The oracle applies the previous Hub's rules to the stored rows; it does not start the previous
Hub. Starting it and proving the refusals over the wire is the drill of ROLLBACK-PLAN.md section 6,
step 6 (M13).

## 6. Procedure (replaces ROLLBACK-PLAN.md sections 4.2 to 4.4 where they differ)

1. Freeze: stop the new Hub (ROLLBACK-PLAN.md 4.1); take the encrypted dump and base backup.
2. Run the rollback tool on the verified copy with `--since` the `cutover-T0` journal position.
3. If **BLOCKED**: do not roll back silently. The owner chooses: stay on PostgreSQL and fix forward;
   PITR to just before the problem (ROLLBACK-PLAN.md section 5); or the fallback of ROLLBACK-PLAN.md
   4.4 step 2 (revoke every device and session in the copy, set a new owner password, pair again),
   which removes all access instead of widening any.
4. If **REFUSED** by the oracle: the replay is wrong; fix the tool or the journal, never the oracle;
   repeat. The same fallback as step 3 is allowed.
5. If **WRITTEN**: show the owner the report (replayed, not replayed, listed relaxations, vault
   credentials rotated after `T0`).
6. The owner confirms that every SSH credential rotated or revoked after `T0` has its old public
   key removed from the target hosts.
7. Wait until `AUTH_SKEW_MS` has passed since the new Hub stopped (RS9); put the file in place with
   `restore.sh`; start the previous image; run the checks of ROLLBACK-PLAN.md 4.4 step 4.

## 7. Prototype regression test (executed 2026-12-10, fixtures)

`docs/milestones/M11/evidence/final-postgres/scripts/t-rollback.sh`: migrate the generated legacy
fixture with the stage F importer (revised), mark `T0`, make the post-`T0` changes of
`sql/t-rollback-post-t0.sql`, then:

| Test | Result |
|---|---|
| R.N1 naive restore of the verified copy after `T0` | **refused** by the oracle (5 resurrected credentials listed), no file |
| R.S1 secure rollback | written; 13 journal rows; R.01-R.18 all PASS: the desktop and the phone revoked after `T0` are refused, both replaced keys of the rotated desktop are refused, the new password is the stored one, the revoked session stays revoked, the post-`T0` session is absent, the owner's new desktop is live, the removed person's device is absent, a device revoked before `T0` stays refused, preference and machine name follow PostgreSQL, audit rows added, schema 3 with integrity and foreign keys ok, legacy ids kept |
| R.F1 replay of one revocation made to fail | **refused** by the oracle (1 resurrected device), no file |
| R.B1 the owner's own grant revoked after `T0` | **blocked** (`E_ROLLBACK_BLOCKED`), no file |

The verified copy's SHA-256 was the same before and after every run.

**NOT RUN / NOT CONFIRMED:** the previous Hub image was not started on the result (the oracle
reads the rows with the Hub's rules instead); no real signatures (fixture keys are random bytes);
no real clients; the PostgreSQL `sync_events` replay of ordinary writes (only preferences and
machine names by `rev`); the journal hash chain; vault credentials; a copy of the owner's database.

## 8. M13 acceptance gate (mandatory, production migration)

The first PostgreSQL release does not ship, and the live Hub is not migrated, until all of these
pass on the M13 code (the prototype above is evidence for the design only):

1. **RG-1 Revocation survives rollback.** On the M13 drill (ROLLBACK-PLAN.md section 6): a desktop
   and a phone revoked after `T0`, a browser session revoked after `T0` and the password changed
   after `T0` are refused by the **previous Hub image** after rollback (over the wire, real
   signatures); a key rotated after `T0` with an ended grace period is refused.
2. **RG-2 Naive restore refused.** Restoring the verified copy without replay is refused by the tool
   (oracle), and the drill shows it would have re-enabled the revoked device.
3. **RG-3 Replay failure refused.** With the replay of one revocation made to fail, the tool refuses
   and leaves no file.
4. **RG-4 Owner restriction blocks.** A post-`T0` restriction of the migrated owner blocks the
   rollback.
5. **RG-5 Other people never gain access.** A device paired after `T0` by another person is refused
   by the previous Hub after rollback.
6. **RG-6 Journal completeness.** For every security-changing API route of M13, a test asserts one
   journal row in the same transaction; the Hub refuses to start if a journal trigger is missing.
7. **RG-7 Audit.** The rollback adds `rollback_replayed` and `rollback_reconciled` audit rows; the
   encrypted dump holds the PostgreSQL audit chain, which still verifies.
8. **RG-8 Ordinary writes.** Preferences, machine and device names, Hub settings changed after `T0`
   follow PostgreSQL; everything not replayed is in the report.

**Built 2026-12-23 (M13-S5):** `optermix-hub to-sqlite`; what was measured and what is still open:
`docs/milestones/M13/M13-S5-ROLLBACK.md`. Two rules became more exact there. RS6: a grant that ended because the owner forgot the
machine, or that was given again, is no restriction. Section 4: narrowed scopes are applied, not only an earlier end.

## 9. Scope: every future database migration (owner, 2026-12-11)

Source: owner decision, 2026-12-11 (M11 closure instructions, section 3, and roadmap item 4),
recorded in [../ARCHITECTURE-DECISIONS.md](../ARCHITECTURE-DECISIONS.md) "Owner decisions of
2026-12-11". Tenant isolation, revocation and security-preserving rollback requirements are
preserved across **every future database migration**, not only the first PostgreSQL migration of
M13.

So the rules RS1 to RS5 (section 2) and the gate RG-1 to RG-8 (section 8) apply to every later
schema migration and every later data migration, in every milestone. For a later migration:

- "`T0`" is the start of that migration, and "the previous Hub" is the release before it.
- A security change made after `T0` (revocation, key rotation, password change, a narrowed grant,
  membership or emergency grant) must survive a rollback, or the rollback is refused (RS1).
- The migration's own tests show that row-level security still isolates every tenant table it
  adds or changes (POSTGRESQL-SCHEMA.md section 14, items 3 and 13) and that revocation still acts
  within the OD-10 target.

Nothing here was run for this section; it extends the scope of the existing gate, not its tests.
