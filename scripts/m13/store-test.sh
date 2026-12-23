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
INSERT INTO identity.memberships (id, organization_id, user_id, role_code, status, created_at) VALUES (uuidv7(), '0a000000-0000-7000-8000-00000000000a', '00000000-0000-7000-8000-0000000a0001', 'owner', 'active', now());
SQL
"${run[@]}" --network "container:$c" -e OPTERMIX_TEST_PG=postgres://optermix_app:store-test@127.0.0.1/optermix -e CI_STORE_TEST=1 --tmpfs /tmp "$rust" "$program" _on_postgres --test-threads=1 | tee "$out"
[[ ${PIPESTATUS[0]} == 0 ]] || exit 1
n=$(sed -nE 's/^test result: ok\. ([0-9]+) passed.*/\1/p' "$out"); [[ ${n:-0} -ge 1 ]] || { echo "store-test: no test ran"; exit 1; }
# What the tests left in the audit is a valid chain with one event for each change, and names no value.
[[ $("${sql[@]}" -XAtq -c 'SET SESSION AUTHORIZATION optermix_worker; SELECT count(*) FROM optermix.verify_audit()') == 0 ]] || { echo "store-test: the audit chain is broken"; exit 1; }
[[ $("${sql[@]}" -XAtq -c "SELECT string_agg(actor_kind || ':' || (detail->>'keys'), ' ' ORDER BY chain_seq) FROM activity.security_audit_events WHERE event_type = 'preferences.changed'") == 'user:["theme", "font"] device:["font"] user:["terminal_line_height", "terminal_line_height"]' ]] || { echo "store-test: unexpected audit events"; exit 1; }
# A role that is not safe is refused before anything is served.
"${sql[@]}" -XAtq -c 'ALTER ROLE optermix_app BYPASSRLS'
"${run[@]}" --network "container:$c" -e OPTERMIX_TEST_PG=postgres://optermix_app:store-test@127.0.0.1/optermix -e CI_STORE_TEST=1 --tmpfs /tmp "$rust" "$program" preferences_on_postgres > "$out" 2>&1
grep -q 'not safe to use: role optermix_app may bypass row-level security' "$out" || { echo "store-test: an unsafe role was accepted"; exit 1; }
echo "store-test: $n PostgreSQL test(s) pass, audit chain valid, unsafe role refused"
