#!/usr/bin/env bash
# M13-S2 (#107): POSTGRESQL-SCHEMA.md section 14 item 3 over the wire: no route of a real Hub shows, admits or changes anything of
# another organization in the same database (gateway/tests/m13-isolation.mjs).
# With an argument it runs another test of gateway/tests in the same way: m14-rights (M14-S1, #116).
#   scripts/m13/isolation-test.sh [test]       needs gateway/target/debug/optermix-hub and Node 22
set -uo pipefail
cd "$(dirname "$0")/../.." || exit 1
test=gateway/tests/${1:-m13-isolation}.mjs; [[ -f $test ]] || { echo "no $test" >&2; exit 2; }
hub=$(realpath -e "${HUB:-gateway/target/debug/optermix-hub}") || exit 2
export M13_PG_PUBLISH=1 HISTFILE=
source scripts/m13/pg-test-db.sh
work=$(mktemp -d); trap 'docker rm -fv "$c" >/dev/null 2>&1; rm -f "$out"; rm -rf "$work"' EXIT
scripts/m13/pg-migrate.sh "${sql[@]}" >/dev/null || exit 1
"${sql[@]}" -Xq -c "ALTER ROLE optermix_app PASSWORD 'isolation'" || exit 1
at=$(docker port "$c" 5432/tcp | head -n 1); ( umask 077; echo "postgres://optermix_app:isolation@$at/optermix" > "$work/url" )
mkdir -p "$work/data" "$work/ws"; chmod 700 "$work/data"
port=$(python3 -I -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')
NEW_HUB=$hub WORK=$work PORT=$port PG_APP_FILE=$work/url PG_CONTAINER=$c node "$test"
