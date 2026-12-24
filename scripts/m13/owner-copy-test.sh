#!/usr/bin/env bash
# M13-S4 (#109), MIGRATION-PLAN.md section 9 item 2: a copy of a real Hub's backup goes to PostgreSQL and back.
# Only with that Hub's owner's go-ahead. Every container is without a network, the backup is only read, the working copy is
# deleted at the end, and the output holds counts, results and error codes: no name, address, id or key.
#   scripts/m13/owner-copy-test.sh <backup folder (gateway.db, hub.key, SHA256SUMS)> <new Hub image> <the previous Hub's image>
# Both images must run as the user who runs this. M13_PG_IMAGE names the database image.
set -uo pipefail
cd "$(dirname "$0")/../.." || exit 1
backup=$(realpath -e "${1:?usage: owner-copy-test.sh <backup folder> <new image> <previous image>}") || exit 2
new=${2:?new Hub image}; old=${3:?previous Hub image}
umask 077
source scripts/m13/pg-test-db.sh
work=$(mktemp -d); h=$c-hub
trap 'docker rm -fv "$h" "$c" >/dev/null 2>&1; rm -f "$out"; rm -rf "$work"' EXIT
pass=0; fail=0
ok() { if [[ $1 == 0 ]]; then pass=$((pass + 1)); echo "PASS $2"; else fail=$((fail + 1)); echo "FAIL $2 $(grep -ohE '\bE_[A-Z_]+' "$work/log" 2>/dev/null | sort -u | tr '\n' ' ')"; fi; }
q() { "${sql[@]}" -XAtq -v ON_ERROR_STOP=1 -c "$1"; }
sums() { (cd "$1" && sha256sum gateway.db hub.key); }
box=(--network "container:$c" --read-only --tmpfs /tmp:size=64m --tmpfs /run/rea:size=8m,uid="$(id -u)",mode=0700 --tmpfs /workspace:size=8m,uid="$(id -u)" --cap-drop ALL --security-opt no-new-privileges --memory 1g --cpus 2
  -e REA_GW_BIND=127.0.0.1:8787 -e REA_GW_HC=/bin/false -e HISTFILE=)
tool() { # <data folder> <command ...>: the Hub's program, as optermix_migrator
  local d=$1; shift
  docker run --rm "${box[@]}" -v "$work/in:/in:ro" -v "$work/back:/back" -v "$d:/data" -e OPTERMIX_HUB_MIGRATE_URL=postgres://optermix_migrator:copy@127.0.0.1/optermix "$new" "$@" > "$work/report" 2> "$work/log"
}
hub() { # <image> <data folder> [docker options]: true once the Hub answers, false when it ends
  local i=$1 d=$2; shift 2; docker rm -fv "$h" >/dev/null 2>&1
  docker run -d --name "$h" "${box[@]}" -v "$d:/data" "$@" "$i" >/dev/null || return 1
  for _ in $(seq 60); do
    docker exec "$h" /opt/optermix/optermix-hub healthcheck >/dev/null 2>&1 && { docker logs "$h" > "$work/log" 2>&1; return 0; }
    [[ $(docker inspect -f '{{.State.Running}}' "$h") == true ]] || break; sleep 0.5
  done
  docker logs "$h" > "$work/log" 2>&1; return 1
}
stop() { docker stop -t 20 "$h" >/dev/null 2>&1; docker rm -fv "$h" >/dev/null 2>&1; }
hub_says() { docker exec "$h" bash -c 'exec 3<>/dev/tcp/127.0.0.1/8787; printf "GET /api/v2/hub HTTP/1.0\r\nHost: 127.0.0.1\r\n\r\n" >&3; cat <&3' | python3 -I -c 'import json,sys; t=sys.stdin.read(); d=json.loads(t[t.index("{"):t.rindex("}")+1]); assert d["hub_id"] and d["hub_pubkey"] and d["hub_fpr"]; print(d["hub_id"], d["hub_pubkey"], d["hub_fpr"])'; }
# What identifies the Hub and lets somebody in, one JSON line per row, read without the Hub's program.
credentials() { python3 -I - "$1" <<'PY'
import json, sqlite3, sys
d = sqlite3.connect("file:%s?mode=ro&immutable=1" % sys.argv[1], uri=True)
rows = [["hub", *r] for r in d.execute("SELECT hub_id, lower(hex(pubkey)) FROM hub")]
rows += [["owner", *r] for r in d.execute("SELECT username, hash FROM owner")]
for t in ("devices", "mobile_devices"):
    rows += [["device", *r] for r in d.execute(f"SELECT id, lower(hex(pubkey)), pubkey_fpr, revoked, expires FROM {t}")]
rows += [["session", r[0], r[1] != 0, r[2]] for r in d.execute("SELECT id, revoked, expires FROM sessions")]
print("\n".join(sorted(json.dumps(r) for r in rows)))
PY
}
credentials_pg() { q "SELECT json_build_array('hub', optermix.uuid_to_wire(hub_id, 'hb_', hub_legacy_id), encode(public_key, 'hex')) FROM platform.hub_instance
  UNION ALL SELECT json_build_array('owner', username, password_hash) FROM identity.users
  UNION ALL SELECT json_build_array('device', optermix.uuid_to_wire(id, 'dv_', legacy_id), encode(public_key, 'hex'), public_key_fpr, round(extract(epoch FROM revoked_at) * 1000)::bigint, round(extract(epoch FROM expires_at) * 1000)::bigint) FROM identity.devices
  UNION ALL SELECT json_build_array('session', token_hash, revoked_at IS NOT NULL, extract(epoch FROM expires_at)::bigint) FROM identity.authentication_sessions" | python3 -I -c 'import json,sys; print("\n".join(sorted(json.dumps(json.loads(l)) for l in sys.stdin)))'; }

(cd "$backup" && sha256sum -c --quiet SHA256SUMS) >/dev/null 2>&1; ok $? "the backup is whole"
before=$(sums "$backup"); mkdir "$work/in" "$work/data" "$work/back" "$work/olddata"
cp "$backup/gateway.db" "$backup/hub.key" "$work/in/"; cp "$work/in/"* "$work/data/"
credentials "$work/in/gateway.db" > "$work/was" || exit 1
# Revoked and expired browser sessions stay behind (MIGRATION-PLAN.md, M4).
python3 -I -c 'import json,sys,time; [print(l, end="") for l in open(sys.argv[1]) for r in [json.loads(l)] if r[0] != "session" or (not r[2] and r[3] > time.time())]' "$work/was" > "$work/moves"
python3 -I -c '
import collections,json,sys,time; n=collections.Counter(); now=time.time()
for r in map(json.loads, open(sys.argv[1])):
    n[r[0]]+=1
    if r[0]=="device": n["device, revoked"]+=r[4] is not None
    if r[0]=="session": n["session, still valid"]+=not r[2] and r[3]>now
print("  in the copy: " + ", ".join("%s %d" % i for i in sorted(n.items())))' "$work/was"
q "ALTER ROLE optermix_migrator PASSWORD 'copy'; ALTER ROLE optermix_app PASSWORD 'copy'"
echo "postgres://optermix_app:copy@127.0.0.1/optermix" > "$work/data/url"

# To PostgreSQL
none=$work/none; mkdir "$none"
tool "$none" migrate-postgres; ok $? "the schema"
tool "$none" to-postgres /in/gateway.db /in/hub.key --dry-run && [[ $(q "SELECT count(*) FROM identity.users") == 0 ]]; ok $? "a dry run leaves the database empty"
tool "$none" to-postgres /in/gateway.db /in/hub.key; ok $? "the import"
python3 -I -c '
import json,sys; t=open(sys.argv[1]).read(); r=json.loads(t[t.index("{\n"):]); assert r["differences"]==0 and not r["dry_run"] and r["fields_compared"]>0
print("  %d fields compared, %d s; rows: %s" % (r["fields_compared"], r["seconds"], ", ".join("%s %d" % i for i in sorted(r["source_rows"].items()))))' "$work/report"; ok $? "every field compared, no difference"
[[ $(sums "$work/in") == "$before" ]]; ok $? "gateway.db and hub.key keep their SHA-256"
credentials_pg > "$work/is" && cmp -s "$work/moves" "$work/is"; ok $? "checked apart from the importer: the Hub's id and key, the password hash, every device's id, key, fingerprint and revocation, every live session"
tool "$work/data" close-sqlite; ok $? "the old file is closed"
closed=$(sums "$work/data"); cp "$work/data/gateway.db" "$work/data/hub.key" "$work/olddata/"
! hub "$old" "$work/olddata" && grep -q 'newer gateway (schema 1000)' "$work/log" && [[ $(sums "$work/olddata") == "$closed" ]]; ok $? "the previous Hub refuses the closed file and changes no byte"
stop
hub "$new" "$work/data" -e OPTERMIX_HUB_DATABASE_URL_FILE=/data/url && grep -q 'database: PostgreSQL' "$work/log"; ok $? "the new Hub starts on PostgreSQL"
on_pg=$(hub_says); [[ -n $on_pg ]] && grep -qF "\"${on_pg%% *}\"" "$work/was"; ok $? "and says it is the same Hub"
stop
[[ $(sums "$work/data") == "$closed" ]]; ok $? "it leaves the closed file alone"
credentials_pg | cmp -s "$work/moves" -; ok $? "its start changed no credential"
[[ $(q "SET SESSION AUTHORIZATION optermix_worker; SELECT count(*) FROM optermix.verify_audit()") == 0 ]]; ok $? "the audit chains verify"

# And back
tool "$none" to-sqlite /in/gateway.db /in/hub.key /back/gateway.db; ok $? "the way back writes a file"
cp "$work/in/hub.key" "$work/back/"; credentials "$work/back/gateway.db" | cmp -s "$work/was" -; ok $? "with the same credentials"
hub "$old" "$work/back"; ok $? "the previous Hub starts on it"
[[ -n $on_pg && $(hub_says) == "$on_pg" ]]; ok $? "and is the same Hub"
stop
[[ $(sums "$backup") == "$before" ]]; ok $? "the backup was not changed"
echo "owner-copy-test: $pass pass, $fail fail"
[[ $fail == 0 ]]
