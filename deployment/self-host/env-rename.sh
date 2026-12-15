#!/usr/bin/env bash
# OpTermix M12-S5 R2 (#100, G4 step 3; owner decision Q4, 2026-12-15): rewrite an .env from the
# REA_* names of 0.12.x and older to the OPTERMIX_* names (REA_GW_<X> and REA_HUB_<X> become
# OPTERMIX_HUB_<X>, any other REA_<X> becomes OPTERMIX_<X>), keeping every value and every other
# line byte for byte. install.sh runs it only after the person said yes.
#
#   env-rename.sh <file>   first copies <file> to <file>.rea-backup (mode 0600; refused when that
#                          backup exists), then rewrites the names in place
#
# Refused, with nothing changed: no REA_* name in the file, or an OPTERMIX_* name already set (a
# mix is for the person to sort out: the Hub refuses to start when both names differ).
set -euo pipefail
f=${1:?usage: env-rename.sh <file>}
[[ -f $f ]] || { echo "env-rename: $f does not exist" >&2; exit 2; }
key='^[[:space:]]*(export[[:space:]]+)?#?[[:space:]]*'
grep -qE "${key}REA_[A-Z0-9_]+=" "$f" || { echo "env-rename: $f has no REA_* setting; nothing to do"; exit 0; }
if grep -qE "${key}OPTERMIX_[A-Z0-9_]+=" "$f"; then
  echo "env-rename: $f already has OPTERMIX_* settings beside REA_* ones; edit it by hand (nothing was changed)" >&2; exit 3
fi
b=$f.rea-backup
[[ ! -e $b ]] || { echo "env-rename: $b exists; move it away first (nothing was changed)" >&2; exit 3; }
mode=$(stat -c %a "$f")
(umask 077 && cp -p "$f" "$b")
chmod 600 "$b"
tmp=$(mktemp "$f.XXXXXX")
sed -E \
  -e 's/^([[:space:]]*(export[[:space:]]+)?#?[[:space:]]*)REA_(GW|HUB)_([A-Z0-9_]+)=/\1OPTERMIX_HUB_\4=/' \
  -e 's/^([[:space:]]*(export[[:space:]]+)?#?[[:space:]]*)REA_([A-Z0-9_]+)=/\1OPTERMIX_\3=/' "$b" > "$tmp"
chmod "$mode" "$tmp"
mv "$tmp" "$f"
echo "env-rename: $f now uses the OPTERMIX_* names; the previous file is $b"
