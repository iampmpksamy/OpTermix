#!/usr/bin/env bash
# Rollback security regression (ROLLBACK-SECURITY.md section 6). Needs: optermix_mig migrated from the legacy
# fixture by migrate.py, and the verified copy + its manifest in $W/data. Steps:
#  1 cutover marker T0 and post-T0 changes (sql/t-rollback-post-t0.sql)
#  2 naive rollback (restore the verified copy only): must be REFUSED by the oracle (exit 4)
#  3 secure rollback (journal replay + oracle): must be WRITTEN (exit 0); then check_rollback_target.py
#  4 secure rollback with the replay of the desktop revocation made to fail: must be REFUSED (exit 4), no file
#  5 a restriction of the owner after T0 (the owner's own grant revoked): must be BLOCKED (exit 3), no file
set -uo pipefail
H=$(cd "$(dirname "$0")" && pwd); P=$H/pg.sh; S=$H/../sql
W=${W:?scratchpad work folder}; O=$W/out; D=$W/data; DB=${DB:-optermix_mig}
SRC=$D/fixture-legacy.db; MAN=$SRC.legacy.json
r() { python3 -I -c "import json,sys;print(json.load(open('$MAN'))['roles']['$1'])"; }
d1=$(r paired_desktop); m1=$(r mobile_with_nonces); d2=$(r rotated_desktop); mc=$(r machine_with_cache)
echo "# step 1 post-T0 changes $(date -u +%FT%TZ)"
$P postgres "$DB" -v d1="$d1" -v m1="$m1" -v d2="$d2" -v mc="$mc" < "$S/t-rollback-post-t0.sql" | tee "$O/rb-post-t0.txt" | grep -v '^\s*$'
D2OLD=$(grep -o "d2 keys before rotation: [0-9a-f]*" "$O/rb-post-t0.txt" | awk '{print $5}')
OLD=$($P postgres "$DB" -tA -c "SELECT encode(prev_public_key,'hex') FROM identity.devices WHERE legacy_id = '$d2'")
OLDER=$(python3 -I -c "import sqlite3;print(bytes(sqlite3.connect('file:$SRC?mode=ro',uri=True).execute('SELECT prev_pubkey FROM devices WHERE id=?',('$d2',)).fetchone()[0]).hex())")
S1=$($P postgres "$DB" -tA -c "SELECT token_hash FROM identity.authentication_sessions WHERE revoked_at IS NOT NULL ORDER BY revoked_at DESC LIMIT 1")
rm -f "$D"/rb-*.db
echo "# step 2 naive rollback $(date -u +%FT%TZ)"
python3 -I "$H/rollback_secure.py" --verified-copy "$SRC" --db "$DB" --out "$D/rb-naive.db" --naive --report "$O/rb-naive.json"; rc=$?
[ $rc = 4 ] && [ ! -e "$D/rb-naive.db" ] && echo "PASS R.N1 naive restore after T0 is refused by the oracle (exit 4, no file)" || echo "FAIL R.N1 naive restore :: exit $rc"
echo "# step 3 secure rollback $(date -u +%FT%TZ)"
python3 -I "$H/rollback_secure.py" --verified-copy "$SRC" --db "$DB" --out "$D/rb-secure.db" --report "$O/rb-secure.json"; rc=$?
[ $rc = 0 ] && echo "PASS R.S1 secure rollback written (exit 0)" || echo "FAIL R.S1 secure rollback :: exit $rc"
python3 -I "$H/check_rollback_target.py" --target "$D/rb-secure.db" --verified-copy "$SRC" --manifest "$MAN" --d2-old-key "$OLD" --d2-older-key "$OLDER" --s1 "$S1"
echo "# step 4 replay failure $(date -u +%FT%TZ)"
SEQ=$($P postgres "$DB" -tA -c "SELECT seq FROM platform.security_journal WHERE kind = 'device_revoked' AND subject_wire_id = '$d1'")
python3 -I "$H/rollback_secure.py" --verified-copy "$SRC" --db "$DB" --out "$D/rb-skip.db" --skip-seq "$SEQ" --report "$O/rb-skip.json"; rc=$?
[ $rc = 4 ] && [ ! -e "$D/rb-skip.db" ] && echo "PASS R.F1 replay of the revocation made to fail (journal seq $SEQ): refused (exit 4, no file)" || echo "FAIL R.F1 :: exit $rc"
echo "# step 5 owner restriction $(date -u +%FT%TZ)"
$P postgres "$DB" -tA <<SQL
SELECT organization_id AS org, user_id AS o FROM identity.memberships ORDER BY created_at LIMIT 1 \gset
\c - optermix_app
BEGIN; SELECT set_config('optermix.org_id', :'org', true), set_config('optermix.user_id', :'o', true) \g /dev/null
UPDATE infrastructure.machine_grants SET revoked_at = now(), rev = rev + 1
 WHERE id = (SELECT id FROM infrastructure.machine_grants WHERE grantee_user_id = :'o' AND revoked_at IS NULL ORDER BY id LIMIT 1) RETURNING 'owner grant revoked after T0';
COMMIT;
SQL
python3 -I "$H/rollback_secure.py" --verified-copy "$SRC" --db "$DB" --out "$D/rb-blocked.db" --report "$O/rb-blocked.json"; rc=$?
[ $rc = 3 ] && [ ! -e "$D/rb-blocked.db" ] && echo "PASS R.B1 a restriction of the owner after T0 blocks the rollback (exit 3, no file)" || echo "FAIL R.B1 :: exit $rc"
sha256sum "$SRC" | awk '{print "verified copy sha256 at end " $1}'
