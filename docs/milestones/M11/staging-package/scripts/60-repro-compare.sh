#!/usr/bin/env bash
# R1 (reproducible build): compares binaries rebuilt from tag v0.1.23 (TEST-PLAN.md R1) with the
# published ones. Reads files only. Usage:
#   60-repro-compare.sh linux-x86_64 <rebuilt herdr-core>
#   60-repro-compare.sh linux-aarch64 <rebuilt herdr-core>
#   60-repro-compare.sh windows-x86_64 <rebuilt, unsigned herdr-core.exe>
# Linux: byte equality (SHA-256) and GNU build ID. Windows: the published exe is signed, so the
# comparison is the Authenticode PE digest of the unsigned rebuild against the digest the
# published signature covers (5913369367585d8496a62100c73889d4bd766b6d60cad9bc1780f94bca2d7c51),
# which excludes only the checksum field, the security directory entry and the signature itself.
here=$(cd -- "$(dirname -- "$0")" && pwd)
# shellcheck source=guard.sh
. "$here/guard.sh"
staging_guard
target=${1:?target}
built=${2:?rebuilt binary}
[ -f "$built" ] || staging_die "$built is not a file"
f=$(evidence_file "repro-$target")
run_logged "$f" sha256sum "$built"
got=$(sha256sum "$built" | cut -d' ' -f1)
case "$target" in
  linux-x86_64)
    want=10efdba04b80f46be9c13a68fc28f9293084456f778f60c49f1ed0e4e6eedbee
    want_id=7c1a75c677717ddbef3c34fdc90e092a54fc3fa3 ;;
  linux-aarch64)
    want=87417ce9148f3d6fe9e9da0db11e8f43281d5b4e7ec499cb23a940b16d203054
    want_id=0e73951c0c510b167cc165c4e200eb887dd910e4 ;;
  windows-x86_64)
    out="$STAGING_WORKDIR/repro-windows"
    mkdir -p "$out"
    python3 -I "$here/authenticode_check.py" "$built" "$out" > "$out/digest.txt" 2>&1 || true
    cat "$out/digest.txt" >> "$f"
    digest=$(sed -n 's/^computed PE digest : //p' "$out/digest.txt")
    if [ "$digest" = 5913369367585d8496a62100c73889d4bd766b6d60cad9bc1780f94bca2d7c51 ]; then
      printf 'PASS: the rebuild has the PE digest the published signature covers\n' | tee -a "$f"; exit 0
    fi
    printf 'MISMATCH: PE digest %s; record a section diff (objdump -h, diffoscope) before any verdict\n' "$digest" | tee -a "$f"
    exit 1 ;;
  *) staging_die "unknown target $target" ;;
esac
run_logged "$f" readelf -n "$built"
if [ "$got" = "$want" ]; then
  printf 'PASS: bit-for-bit equal to the published %s binary\n' "$target" | tee -a "$f"
  exit 0
fi
ids=$(readelf -n "$built" 2>/dev/null || true)
if grep -q "$want_id" <<< "$ids"; then
  printf 'PARTIAL: same build ID %s, different bytes; record a section diff\n' "$want_id" | tee -a "$f"
else
  printf 'MISMATCH: hash %s, build ID differs; record a section diff (readelf -S, diffoscope)\n' "$got" | tee -a "$f"
fi
exit 1
