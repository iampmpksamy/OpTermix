#!/usr/bin/env bash
# M14: from the last release on PostgreSQL to this tree, with real devices (gateway/tests/m14-upgrade.mjs). Its own migrations make the database.
#   scripts/m14-upgrade-test.sh <optermix-hub 0.16.0>       needs gateway/target/debug/optermix-hub and Node 22
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
old=$(realpath -e "${1:?usage: m14-upgrade-test.sh <previous optermix-hub>}") || exit 2
hub=$(realpath -e "${HUB:-gateway/target/debug/optermix-hub}") || exit 2
export M13_PG_PUBLISH=1 HISTFILE=
source scripts/m13/pg-test-db.sh
work=$(mktemp -d); trap 'docker rm -fv "$c" >/dev/null 2>&1; rm -f "$out"; rm -rf "$work"' EXIT
"${sql[@]}" -Xq -c "ALTER ROLE optermix_migrator PASSWORD 'upgrade'; ALTER ROLE optermix_app PASSWORD 'upgrade'" || exit 1
at=$(docker port "$c" 5432/tcp | head -n 1); ( umask 077; echo "postgres://optermix_app:upgrade@$at/optermix" > "$work/url" )
OPTERMIX_HUB_MIGRATE_URL=postgres://optermix_migrator:upgrade@$at/optermix "$old" migrate-postgres >/dev/null || exit 1
mkdir -p "$work/data" "$work/ws"; chmod 700 "$work/data"
port=$(python3 -I -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')
NEW_HUB=$hub OLD_HUB=$old WORK=$work PORT=$port PG_APP_FILE=$work/url PG_MIGRATOR=postgres://optermix_migrator:upgrade@$at/optermix PG_CONTAINER=$c node gateway/tests/m14-upgrade.mjs
