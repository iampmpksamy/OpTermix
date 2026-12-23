#!/usr/bin/env bash
# M13-S4b (#109): the Hub's storage operations against a real PostgreSQL. The same steps run on SQLite in `cargo test`.
# Builds the test program in the Rust image of the Hub's Dockerfile, then runs it beside a throwaway database that has no
# network, signed in as optermix_app.
#   scripts/m13/store-test.sh
# Environment: M13_TARGET, a folder kept for the build between runs (default: a new one, removed at the end).
set -uo pipefail
cd "$(dirname "$0")/../.."
source scripts/m13/pg-test-db.sh
work=${M13_TARGET:-$(mktemp -d)}
same() { [[ $2 == "$3" ]] || { printf 'store-test: unexpected %s:\n  %s\n' "$1" "$2"; exit 1; }; }
trap 'docker rm -fv "$c" >/dev/null 2>&1; rm -f "$out"; [[ -n ${M13_TARGET:-} ]] || docker run --rm --network none -v "$work:/w" --entrypoint find "$image" /w -mindepth 1 -delete >/dev/null 2>&1; [[ -n ${M13_TARGET:-} ]] || rm -rf "$work"' EXIT
rust=$(sed -nE 's/^FROM (rust:[^ ]+) AS gateway/\1/p' deployment/self-host/Dockerfile)
mkdir -p "$work/target" "$work/cargo"
run=(docker run --rm --cpus "${M13_CPUS:-3}" --user "$(id -u):$(id -g)" -v "$PWD:/src:ro" -v "$work/target:/target" -v "$work/cargo:/cargo" -e CARGO_HOME=/cargo -e CARGO_TARGET_DIR=/target -w /src/gateway)
program=$("${run[@]}" "$rust" cargo test --locked --no-run --message-format=json 2>"$work/log" | python3 -I -c '
import json,sys
for l in sys.stdin:
    if l.startswith("{"):
        m=json.loads(l)
        if m.get("reason")=="compiler-artifact" and m.get("executable") and m["profile"]["test"]: print(m["executable"])')
[[ -n $program ]] || { tail -n 30 "$work/log"; exit 1; }
scripts/m13/pg-migrate.sh "${sql[@]}" >/dev/null || exit 1
"${sql[@]}" -XAtq -v ON_ERROR_STOP=1 <<'SQL' || exit 1
ALTER ROLE optermix_app PASSWORD 'store-test';
INSERT INTO identity.organizations (id, name, slug, created_at, updated_at) VALUES ('0a000000-0000-7000-8000-00000000000a', 'default', 'default', now(), now());
INSERT INTO identity.users (id, username, is_instance_admin, status, created_at, updated_at) VALUES ('00000000-0000-7000-8000-0000000a0001', 'owner', true, 'active', now(), now()),
  ('00000000-0000-7000-8000-000000000099', 'other', false, 'active', now(), now());
UPDATE identity.users SET password_hash = 'hash-1' WHERE username = 'owner';
INSERT INTO platform.hub_instance (id, hub_id, name, public_key, connectors_enabled, mobile_enabled, created_at, rev) VALUES (1, uuidv7(), 'Hub', decode(repeat('00', 32), 'hex'), false, false, now(), 1);
INSERT INTO identity.memberships (id, organization_id, user_id, role_code, status, created_at) VALUES (uuidv7(), '0a000000-0000-7000-8000-00000000000a', '00000000-0000-7000-8000-0000000a0001', 'owner', 'active', now());
-- the devices and the machine of gateway/src/store/devices.rs, `ids()`
INSERT INTO identity.devices (id, legacy_id, user_id, kind, capability_class, name, os, arch, app_version, connector_version, key_alg, public_key, public_key_fpr, key_store, scopes, created_at, approved_at, expires_at)
SELECT coalesce(id, optermix.wire_to_uuid(wire, 'dv_')), wire, (SELECT id FROM identity.users WHERE username = 'owner'), 'desktop', 'full', 'PC', 'linux', 'x86_64', '0.15.0', '0.15.0', 'ed25519', key, fpr, 'file', '{connector}',
       to_timestamp(at / 1000.0), to_timestamp(at / 1000.0), to_timestamp(1907776000123 / 1000.0)
  FROM (VALUES (NULL::uuid, 'dv_zzzzzzzzzzzzzzzzzzzzzzzzzz', decode(repeat('01', 32), 'hex'), '72CD-6E84-22C4-07FB', 1899913600123), ('02020202-0202-0202-0202-020202020202', NULL, decode(repeat('02', 32), 'hex'), '7587-7BB4-1D39-3B5F', 1899913600124)) v(id, wire, key, fpr, at);
INSERT INTO identity.devices (id, user_id, kind, capability_class, name, os, app_version, key_alg, public_key, public_key_fpr, key_store, scopes, created_at, approved_at, expires_at)
SELECT '05050505-0505-0505-0505-050505050505', id, 'desktop', 'full', 'theirs', 'linux', '0.15.0', 'ed25519', decode(repeat('05', 32), 'hex'), 'f', 'file', '{connector}', now(), now(), to_timestamp(2000000000) FROM identity.users WHERE username = 'other';
-- the desktop of gateway/src/store/machines.rs, `desk()`
INSERT INTO identity.devices (id, user_id, kind, capability_class, name, os, app_version, key_alg, public_key, public_key_fpr, key_store, scopes, created_at, approved_at, expires_at)
SELECT '31313131-3131-3131-3131-313131313131', id, 'desktop', 'full', 'Desk', 'linux', '1', 'ed25519', decode(repeat('31', 32), 'hex'), 'f', 'file', '{connector}', now(), now(), now() FROM identity.users WHERE username = 'owner';
-- the phones of gateway/src/store/phones.rs, `ids()`
INSERT INTO identity.devices (id, user_id, kind, form, capability_class, name, os, os_version, model, app_version, key_alg, public_key, public_key_fpr, key_store, scopes, created_at, approved_at, expires_at)
SELECT id, (SELECT id FROM identity.users WHERE username = 'owner'), 'mobile', form, class, 'Phone', 'android', '16', 'M1', '0.15.0', 'p256', decode(repeat(key, 65), 'hex'), 'FP', 'strongbox', '{mobile}',
       to_timestamp(at / 1000.0), to_timestamp(at / 1000.0), to_timestamp(1907776000123 / 1000.0)
  FROM (VALUES ('41414141-4141-4141-4141-414141414141'::uuid, 'phone', 'handheld', '04', 1899913600123), ('42424242-4242-4242-4242-424242424242', 'watch', 'glance', '05', 1899913600124)) v(id, form, class, key, at);
INSERT INTO infrastructure.machines (id, organization_id, owner_user_id, owner_device_id, display_name, role, route, state, created_at)
SELECT '09090909-0909-0909-0909-090909090909', organization_id, user_id, optermix.wire_to_uuid('dv_zzzzzzzzzzzzzzzzzzzzzzzzzz', 'dv_'), 'PC', 'desktop', 'connector', 'online', now() FROM identity.memberships;
SQL
"${run[@]}" --network "container:$c" -e OPTERMIX_TEST_PG=postgres://optermix_app:store-test@127.0.0.1/optermix -e CI_STORE_TEST=1 --tmpfs /tmp "$rust" "$program" _on_postgres --test-threads=1 | tee "$out"
[[ ${PIPESTATUS[0]} == 0 ]] || exit 1
n=$(sed -nE 's/^test result: ok\. ([0-9]+) passed.*/\1/p' "$out"); [[ ${n:-0} -ge 1 ]] || { echo "store-test: no test ran"; exit 1; }
# What the tests left in the audit is a valid chain with one event for each change, and names no value.
[[ $("${sql[@]}" -XAtq -c 'SET SESSION AUTHORIZATION optermix_worker; SELECT count(*) FROM optermix.verify_audit()') == 0 ]] || { echo "store-test: the audit chain is broken"; exit 1; }
same "audit events" "$("${sql[@]}" -XAtq -c "SELECT string_agg(actor_kind || ':' || (detail->>'keys'), ' ' ORDER BY chain_seq) FROM activity.security_audit_events WHERE detail->>'text' IS DISTINCT FROM 'every event' AND event_type = 'preferences.changed'")" \
  'user:["theme", "font"] device:["font"] user:["terminal_line_height", "terminal_line_height"]'
# Names, outcomes, chains and actors of the sign-in events, as design/database/EVENT-SCHEMA.md has them.
same "sign-in events" "$("${sql[@]}" -XAtq -c "SELECT string_agg(DISTINCT concat_ws(':', event_type, outcome, actor_kind, CASE WHEN organization_id IS NULL THEN 'hub' ELSE 'org' END) COLLATE \"C\", ' ' ORDER BY concat_ws(':', event_type, outcome, actor_kind, CASE WHEN organization_id IS NULL THEN 'hub' ELSE 'org' END) COLLATE \"C\") FROM activity.security_audit_events WHERE detail->>'text' IS DISTINCT FROM 'every event' AND event_type ~ '^(auth|hub)[.]'")" \
  'auth.factor.added:success:user:org auth.factor.removed:success:user:org auth.factor.reset:success:user:org auth.password.change_failed:failure:user:org auth.password.changed:success:user:org auth.recovery_code.renewed:success:user:org auth.recovery_code.used:success:user:org auth.session.revoked:success:user:org auth.signin.failed:failure:unknown:hub auth.signin.succeeded:success:user:org auth.stepup.failed:failure:device:org auth.stepup.failed:failure:user:org auth.stepup.granted:success:device:org auth.stepup.granted:success:user:org hub.connectors.changed:success:user:hub hub.mobile.changed:success:user:hub hub.renamed:success:user:hub'
# Every security change is in the journal that a rollback needs (ROLLBACK-SECURITY.md RS3, RG-6).
same "security journal" "$("${sql[@]}" -XAtq -c "SELECT string_agg(kind || '=' || n, ' ' ORDER BY kind) FROM (SELECT kind, count(*) AS n FROM platform.security_journal WHERE kind IN ('password_changed','session_added','session_revoked') AND actor_user_id IS NOT NULL GROUP BY kind) j")" \
  'password_changed=1 session_added=7 session_revoked=6'
same "device events" "$("${sql[@]}" -XAtq -c "SELECT string_agg(event_type || ':' || actor_kind || ':' || (actor_device_id IS NOT NULL)::int || (machine_id IS NOT NULL)::int, ' ' ORDER BY chain_seq) FROM activity.security_audit_events WHERE detail->>'text' IS DISTINCT FROM 'every event' AND event_type LIKE 'device.%' AND event_type NOT LIKE 'device.pair%' AND detail->>'text' NOT LIKE '%replaced%'")" \
  'device.renamed:user:00 device.connected:device:11 device.key.rotated:device:11 device.revoked:device:11 device.revoked:user:00 device.renamed:user:00 device.revoked:device:10'
same "machine of a revoked device" "$("${sql[@]}" -XAtq -c "SELECT state || ' ' || rev FROM infrastructure.machines WHERE id = '09090909-0909-0909-0909-090909090909'")" 'revoked 2'
same "device journal" "$("${sql[@]}" -XAtq -c "SELECT string_agg(kind, ' ' ORDER BY seq) FROM platform.security_journal WHERE subject_table = 'identity.devices' AND detail->'new'->>'key_alg' = 'ed25519' AND detail->'new'->>'name' NOT IN ('PC ✓', 'Desk')")" \
  'device_added device_added device_added device_changed device_changed device_changed device_key_rotated device_key_rotated device_revoked device_revoked'
same "phone journal" "$("${sql[@]}" -XAtq -c "SELECT string_agg(kind, ' ' ORDER BY seq) FROM platform.security_journal WHERE subject_table = 'identity.devices' AND detail->'new'->>'key_alg' = 'p256' AND detail->'new'->>'name' <> 'My phone'")" \
  'device_added device_added device_changed device_credential_changed device_changed device_revoked'
same "pairing events" "$("${sql[@]}" -XAtq -c "SELECT string_agg(event_type || ':' || outcome || ':' || actor_kind || '=' || n, ' ' ORDER BY event_type COLLATE \"C\", actor_kind) FROM (SELECT event_type, outcome, actor_kind, count(*) AS n FROM activity.security_audit_events WHERE detail->>'text' IS DISTINCT FROM 'every event' AND event_type LIKE 'device.pair%' GROUP BY 1, 2, 3) e")" \
  'device.paired:success:user=3 device.pairing.bad_code:failure:system=5 device.pairing.denied:denied:user=2 device.pairing.replayed:denied:system=2 device.pairing.requested:success:system=9 device.pairing.window_closed:success:system=1 device.pairing.window_closed:success:user=1 device.pairing.window_opened:success:user=6'
# A paired machine has what an imported one has: one live link, to its present device, and its owner's grant.
same "links and grants of a paired machine" "$("${sql[@]}" -XAtq -c "SELECT (SELECT string_agg(device_id::text || ':' || (revoked_at IS NULL), ' ' ORDER BY created_at) FROM infrastructure.machine_links WHERE machine_id = '91919191-9191-9191-9191-919191919191') || ' ' || (SELECT string_agg(machine_id::text || ':' || cardinality(capabilities) || ':' || reason, ' ') FROM infrastructure.machine_grants WHERE machine_id = '91919191-9191-9191-9191-919191919191')")" \
  '81818181-8181-8181-8181-818181818181:false 8a8a8a8a-8a8a-8a8a-8a8a-8a8a8a8a8a8a:true 91919191-9191-9191-9191-919191919191:10:pairing'
# Every machine that is not forgotten has one live link and one live grant, a forgotten one has neither; an SSH machine has its connection.
same "links, grants and connections" "$("${sql[@]}" -XAtq -c "SELECT string_agg(m.route || ':' || (m.deleted_at IS NOT NULL) || ':' || (SELECT count(*) FROM infrastructure.machine_links l WHERE l.machine_id = m.id AND l.revoked_at IS NULL) || ':' || (SELECT count(*) FROM infrastructure.machine_grants g WHERE g.machine_id = m.id AND g.revoked_at IS NULL) || ':' || (SELECT count(*) FROM infrastructure.ssh_connections s WHERE s.machine_id = m.id), ' ' ORDER BY m.route COLLATE \"C\", m.created_at) FROM infrastructure.machines m WHERE m.id NOT IN ('91919191-9191-9191-9191-919191919191', '09090909-0909-0909-0909-090909090909')")" \
  'connector:true:0:0:0 hub-core:false:1:1:0 hub-ssh:false:1:1:1 hub-ssh:false:1:1:1'
# A role that is not safe is refused before anything is served.
"${sql[@]}" -XAtq -c 'ALTER ROLE optermix_app BYPASSRLS'
"${run[@]}" --network "container:$c" -e OPTERMIX_TEST_PG=postgres://optermix_app:store-test@127.0.0.1/optermix -e CI_STORE_TEST=1 --tmpfs /tmp "$rust" "$program" preferences_on_postgres > "$out" 2>&1
grep -q 'not safe to use: role optermix_app may bypass row-level security' "$out" || { echo "store-test: an unsafe role was accepted"; exit 1; }
echo "store-test: $n PostgreSQL test(s) pass, audit chain valid, unsafe role refused"
