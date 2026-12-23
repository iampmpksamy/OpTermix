#!/usr/bin/env bash
# M13-S5 (#110), RG-6: every credential change of a Hub on PostgreSQL is in the security journal (gateway/tests/m13-journal.mjs).
#   scripts/m13/journal-test.sh       needs gateway/target/debug/optermix-hub and Node 22
set -uo pipefail
cd "$(dirname "$0")/../.." || exit 1
hub=$(realpath -e "${HUB:-gateway/target/debug/optermix-hub}") || exit 2
export M13_PG_PUBLISH=1 HISTFILE=
source scripts/m13/pg-test-db.sh
work=$(mktemp -d); trap 'docker rm -fv "$c" >/dev/null 2>&1; rm -f "$out"; rm -rf "$work"' EXIT
scripts/m13/pg-migrate.sh "${sql[@]}" >/dev/null || exit 1
"${sql[@]}" -Xq -c "ALTER ROLE optermix_migrator PASSWORD 'rollback'; ALTER ROLE optermix_app PASSWORD 'rollback'" || exit 1
at=$(docker port "$c" 5432/tcp | head -n 1); ( umask 077; echo "postgres://optermix_app:rollback@$at/optermix" > "$work/url" )
mkdir -p "$work/data" "$work/ws"; chmod 700 "$work/data"
port=$(python3 -I -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')
NEW_HUB=$hub WORK=$work PORT=$port PG_APP_FILE=$work/url PG_MIGRATOR=postgres://optermix_migrator:rollback@$at/optermix PG_CONTAINER=$c node gateway/tests/m13-journal.mjs
