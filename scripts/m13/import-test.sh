#!/usr/bin/env bash
# M13-S4 (#109): the import from SQLite (`optermix-hub to-postgres`), run from the Hub image against a throwaway database
# made as an install does. Generated data only. MIGRATION-PLAN.md section 9 items 1, 3 to 5.
#   scripts/m13/import-test.sh <hub image>       e.g. optermix-hub:ci-uid10001
set -uo pipefail
# With pipefail a pipe into `grep -q` can fail although it matched: grep stops reading and the writer dies of it. `matches` reads everything.
matches() { local t; t=$(cat); grep "$@" <<< "$t"; }
cd "$(dirname "$0")/../.."
hub=${1:?usage: import-test.sh <hub image>}
docker image inspect "$hub" >/dev/null 2>&1 || { echo "no image $hub" >&2; exit 2; }
source scripts/m13/pg-test-db.sh
work=$(mktemp -d); trap 'docker rm -fv "$c" >/dev/null 2>&1; rm -f "$out"; rm -rf "$work"' EXIT
chmod 755 "$work"
pass=0; fail=0
ok() { if [[ $1 == 0 ]]; then pass=$((pass + 1)); echo "PASS $2"; else fail=$((fail + 1)); echo "FAIL $2"; fi; }
q() { "${sql[@]}" -XAtq -v ON_ERROR_STOP=1 -c "$1"; }
scripts/m13/pg-migrate.sh "${sql[@]}" >/dev/null || exit 1
q "ALTER ROLE optermix_migrator PASSWORD 'import-test'; ALTER ROLE optermix_app PASSWORD 'import-test'"
make() { python3 -I scripts/m13/gen_sqlite.py --dbrs gateway/src/db.rs --out "$work/$1.db" --variant "${2:-$1}" --audit "${3:-300}" >/dev/null && chmod 644 "$work/$1.db" "$work/$1.db.hub.key"; }
run() { # <fixture> [options]; the folder is read-only for the importer
  local f=$1; shift
  docker run --rm --network "container:$c" --read-only --cap-drop ALL -v "$work:/in:ro" -e "OPTERMIX_HUB_MIGRATE_URL=postgres://${ROLE:-optermix_migrator}:import-test@127.0.0.1/optermix" \
    --entrypoint /opt/optermix/optermix-hub "$hub" to-postgres "/in/$f.db" "/in/${KEY:-$f}.db.hub.key" "$@" > "$work/report" 2> "$work/error"
}
empty() { [[ $(q "SELECT (SELECT count(*) FROM identity.users) + (SELECT count(*) FROM identity.devices) + (SELECT count(*) FROM infrastructure.machines) + (SELECT count(*) FROM activity.security_audit_events)
  + (SELECT count(*) FROM activity.audit_chain_heads) + (SELECT count(*) FROM pg_class WHERE relnamespace = 'import_stage'::regnamespace) + (SELECT count(*) FROM platform.schema_migrations WHERE kind <> 'ddl')") == 0 ]]; }
refused() { # <error> <what> <fixture> [options]
  local e=$1 w=$2; shift 2
  ! run "$@" && grep -q "$e" "$work/error" && empty; local rc=$?
  ok $rc "$w: $e, the target stays empty"; [[ $rc == 0 ]] || tail -n 3 "$work/error" | cut -c1-300
}

for v in good dup-device key31 bad-id bad-json bad-fingerprint old-audit schema2; do make $v || exit 1; done
refused E_SCHEMA_VERSION "schema 2" schema2
refused E_DUP_DEVICE "one device in both tables" dup-device
refused E_KEY_LENGTH "a key of 31 bytes" key31
refused E_BAD_ID "an id that is not one" bad-id
refused E_BAD_JSON "broken JSON" bad-json
refused E_FINGERPRINT "a fingerprint of another key" bad-fingerprint
refused E_AUDIT_TIME "an audit time of 1970" old-audit
head -c 32 /dev/urandom > "$work/other.db.hub.key"; chmod 644 "$work/other.db.hub.key"
KEY=other refused E_HUB_KEY "the key of another Hub" good
ROLE=optermix_app refused E_TARGET_ROLE "signed in as the Hub's role" good
cp "$work/good.db" "$work/open.db"; cp "$work/good.db.hub.key" "$work/open.db.hub.key"; echo x > "$work/open.db-wal"; chmod 644 "$work"/open*
refused E_LIVE_PATH "a database that is in use" open
head -c 60000 "$work/good.db" > "$work/cut.db"; cp "$work/good.db.hub.key" "$work/cut.db.hub.key"; chmod 644 "$work"/cut*
! run cut && grep -qE "malformed|E_[A-Z]+" "$work/error" && empty; ok $? "a cut-off copy is refused, the target stays empty"
docker run --rm --network "container:$c" -v "$work:/data:ro" -e OPTERMIX_HUB_MIGRATE_URL=postgres://x:x@127.0.0.1/x --entrypoint /opt/optermix/optermix-hub "$hub" to-postgres /data/good.db /data/good.db.hub.key > "$work/report" 2>&1; grep -q E_LIVE_PATH "$work/report"; ok $? "a file in the Hub's own data folder: E_LIVE_PATH"
# Failures after the work has begun
q "REVOKE INSERT ON identity.user_preferences FROM optermix_migrator"
refused E_TRANSFORM_FAILED "a write that fails half-way" good
q "GRANT INSERT ON identity.user_preferences TO optermix_migrator"
q "CREATE FUNCTION public.spoil() RETURNS trigger LANGUAGE plpgsql AS \$\$ BEGIN IF NEW.revoked_at IS NOT NULL THEN NEW.revoked_at := NULL; END IF; RETURN NEW; END \$\$; CREATE TRIGGER spoil BEFORE INSERT ON identity.devices FOR EACH ROW EXECUTE FUNCTION public.spoil()"
refused E_COMPARE "a revoked device that arrives as valid" good
grep -q 'revoked differs' "$work/error"; ok $? "the message names the column"
q "DROP TRIGGER spoil ON identity.devices; DROP FUNCTION public.spoil()"

# The large fixture: 100,000 audit rows, ids above 128 bits
make plain good 100000 && python3 -I scripts/m13/legacy_ids.py --src "$work/plain.db" --out "$work/big.db" >/dev/null && cp "$work/plain.db.hub.key" "$work/big.db.hub.key" && chmod 644 "$work"/big*
sum=$(sha256sum < "$work/big.db"); files=$(ls "$work")
run big --dry-run && empty; ok $? "a dry run does everything and leaves the target empty"
run big; ok $? "the import"; tail -n 3 "$work/error" | cut -c1-300
python3 -I -c '
import json,sys; t=open(sys.argv[1]).read(); r=json.loads(t[t.index("\n{"):]); assert r["differences"]==0 and r["fields_compared"]>600000 and r["rows"]["audit"]==100000 and not r["dry_run"]
print("  %d fields compared, %d s" % (r["fields_compared"], r["seconds"]))' "$work/report"; ok $? "every field of every row compared, no difference"
[[ $(sha256sum < "$work/big.db") == "$sum" && $(ls "$work") == "$files" ]]; ok $? "the copy is byte-identical and has no new file beside it"
[[ $(q "SELECT count(*) FROM pg_class WHERE relnamespace = 'import_stage'::regnamespace") == 0 ]]; ok $? "no raw row stays in the database"
! run big && grep -q E_TARGET_NOT_EMPTY "$work/error"; ok $? "a second import is refused: E_TARGET_NOT_EMPTY"
[[ $(q "SET SESSION AUTHORIZATION optermix_worker; SELECT count(*) FROM optermix.verify_audit()") == 0 ]]; ok $? "the audit chains verify in the database"
"${sql[@]}" -XAtq < scripts/m13/sql/audit-export.sql | python3 -I scripts/m13/audit-chain-check.py | matches -q '^PASS'; ok $? "and outside it"
live=$(python3 -I -c 'import sqlite3,sys; d=sqlite3.connect("file:%s?mode=ro&immutable=1" % sys.argv[1], uri=True); print(d.execute("SELECT count(*) FROM machines").fetchone()[0])' "$work/big.db")
as_owner() { "${sql[@]}" -XAtq -v ON_ERROR_STOP=1 -c "SELECT set_config('optermix.user_id', (SELECT id::text FROM identity.users), false), set_config('optermix.org_id', (SELECT id::text FROM identity.organizations), false)" -c 'SET SESSION AUTHORIZATION optermix_app' -c "$1" | tail -n 1; }
[[ $(as_owner "SELECT count(*) FROM infrastructure.machines") == "$live" ]]; ok $? "the owner sees all $live machines through row security"
[[ $(as_owner "SELECT count(*) FROM optermix.startup_problems()") == 0 ]]; ok $? "the start-up check finds nothing"
[[ $(as_owner "INSERT INTO activity.security_audit_events (id, received_at, occurred_at, organization_id, event_type, outcome, actor_kind, detail) SELECT uuidv7(), now(), now(), id, 'legacy.audit', 'success', 'system', '{}' FROM identity.organizations; SELECT count(*) FROM (SELECT 1) x") == 1 \
   && $(q "SET SESSION AUTHORIZATION optermix_worker; SELECT count(*) FROM optermix.verify_audit()") == 0 ]]; ok $? "the Hub's next event continues the imported chain"
! as_owner "SELECT optermix.adopt_imported_audit()" >/dev/null 2>&1; ok $? "the Hub cannot replace a chain"
echo "import-test: $pass pass, $fail fail"
[[ $fail == 0 ]]
