#!/usr/bin/env bash
# Integrity: checks every archive, manifest and extracted binary against the SHA-256 values of
# INTEGRITY.md, checks archive members, and extracts the binaries into $STAGING_WORKDIR/bin/
# by streaming (no execute bit is set here). Stops at the first mismatch.
#
# Input: STAGING_ARTIFACTS=<folder> holding the files under their release names:
#   0.1.23/manifest.json  0.1.23/herdr-core-linux-x86_64.tar.gz  0.1.23/herdr-core-linux-aarch64.tar.gz
#   0.1.23/herdr-core-windows-x86_64.zip
#   0.1.22/manifest.json  0.1.22/herdr-core-linux-x86_64.tar.gz  0.1.22/herdr-core-windows-x86_64.zip
#   src/herdr-core-v0.1.23.tar.gz (optional)
here=$(cd -- "$(dirname -- "$0")" && pwd)
# shellcheck source=guard.sh
. "$here/guard.sh"
staging_guard
[ -d "${STAGING_ARTIFACTS:-}" ] || staging_die "STAGING_ARTIFACTS is not a folder"
A=$STAGING_ARTIFACTS
B="$STAGING_WORKDIR/bin"
f=$(evidence_file integrity)

fail=0
check() { # check <file> <sha256>
  local got
  got=$(sha256sum "$1" | cut -d' ' -f1)
  if [ "$got" = "$2" ]; then
    printf 'PASS %s %s\n' "$got" "$1" | tee -a "$f"
  else
    printf 'FAIL %s %s (want %s)\n' "$got" "$1" "$2" | tee -a "$f"
    fail=1
  fi
}

check "$A/0.1.23/manifest.json" 01c2465db2f58efc7fe0d7c338c9865c7bfa097599cbe5b4112219ff53a14da3
check "$A/0.1.23/herdr-core-linux-x86_64.tar.gz" c2779a183d8dae5183e08a3492b7fcb24e95d5da26386428365a884a9c02066d
check "$A/0.1.23/herdr-core-linux-aarch64.tar.gz" 7ea2d4a3ed1d5b8b93331f72666aabf6e219dc73c1791a84ab4ff4a6ef93483d
check "$A/0.1.23/herdr-core-windows-x86_64.zip" 453e31fdb4827b087ae0e8e596e73882fe66be0d6c9e9d27afe4a90f8b31d723
check "$A/0.1.22/manifest.json" 9779fcb2274e002151d525063136b3c7bb9dee2a094826ed4e57a1fca65b3a7b
check "$A/0.1.22/herdr-core-linux-x86_64.tar.gz" 3054ec3992ce80c5715d721caa9dcefa6056721d15dc113f4750afce763ba5df
check "$A/0.1.22/herdr-core-windows-x86_64.zip" 37cae9d6c522e205efcdb55a42d354285f41b8cbb4c6e60fb505b73b151966c9
if [ -f "$A/src/herdr-core-v0.1.23.tar.gz" ]; then
  check "$A/src/herdr-core-v0.1.23.tar.gz" b33962af7a7e76dfba22d2fdcc28f28ea775bee153e160e1df988ebd391eaabe
fi
[ "$fail" = 0 ] || { printf 'STOP: archive mismatch, nothing extracted\n' | tee -a "$f"; exit 1; }

# Member safety: regular files and folders only, no absolute names, no "..", no links.
members_ok() { # members_ok <listing>
  ! grep -Eq '(^|/)\.\.(/|$)|^/|\\' <<< "$1"
}
for t in "$A"/0.1.2[23]/herdr-core-linux-*.tar.gz; do
  types=$(tar -tvzf "$t" | cut -c1 | sort -u | tr -d '\n')
  names=$(tar -tzf "$t")
  printf '%s types=%s\n%s\n' "$t" "$types" "$names" >> "$f"
  case "$types" in -|d-|-d) ;; *) printf 'FAIL member types %s in %s\n' "$types" "$t" | tee -a "$f"; exit 1 ;; esac
  members_ok "$names" || { printf 'FAIL member names in %s\n' "$t" | tee -a "$f"; exit 1; }
done
for z in "$A"/0.1.2[23]/herdr-core-windows-x86_64.zip; do
  names=$(unzip -Z1 "$z")
  printf '%s\n%s\n' "$z" "$names" >> "$f"
  members_ok "$names" || { printf 'FAIL member names in %s\n' "$z" | tee -a "$f"; exit 1; }
  if unzip -Z -l "$z" | grep -Eq '^l'; then printf 'FAIL link in %s\n' "$z" | tee -a "$f"; exit 1; fi
done

# Extract by streaming; the files get mode 0600 (umask 077), never an execute bit here.
mkdir -p "$B/0.1.23-linux-x86_64" "$B/0.1.23-linux-aarch64" "$B/0.1.22-linux-x86_64" \
  "$B/0.1.23-windows-x86_64" "$B/0.1.22-windows-x86_64"
tar -xzOf "$A/0.1.23/herdr-core-linux-x86_64.tar.gz" herdr-core > "$B/0.1.23-linux-x86_64/herdr-core"
tar -xzOf "$A/0.1.23/herdr-core-linux-aarch64.tar.gz" herdr-core > "$B/0.1.23-linux-aarch64/herdr-core"
tar -xzOf "$A/0.1.22/herdr-core-linux-x86_64.tar.gz" herdr-core > "$B/0.1.22-linux-x86_64/herdr-core"
for v in 0.1.23 0.1.22; do
  for m in herdr-core.exe conpty/conpty.dll conpty/x64/OpenConsole.exe; do
    mkdir -p "$B/$v-windows-x86_64/$(dirname "$m")"
    unzip -p "$A/$v/herdr-core-windows-x86_64.zip" "$m" > "$B/$v-windows-x86_64/$m"
  done
done

check "$B/0.1.23-linux-x86_64/herdr-core" 10efdba04b80f46be9c13a68fc28f9293084456f778f60c49f1ed0e4e6eedbee
check "$B/0.1.23-linux-aarch64/herdr-core" 87417ce9148f3d6fe9e9da0db11e8f43281d5b4e7ec499cb23a940b16d203054
check "$B/0.1.22-linux-x86_64/herdr-core" b8a6ed378e1c8be04452aa23cf12ddec87f1479627d6b4f9ed7ab65abe8f619f
check "$B/0.1.23-windows-x86_64/herdr-core.exe" 8694237ae5e205e4c625aa1dbb8d3eb232f4d14e8b718ef7015f276c53d0a50a
check "$B/0.1.23-windows-x86_64/conpty/conpty.dll" 39fba2713e2495117b1591ae8c32a3b904bea7aa66069cf7815e2844c76d75d8
check "$B/0.1.23-windows-x86_64/conpty/x64/OpenConsole.exe" b7fd936c2668b87b9ecf7b3366dc6568afc1c6f981874cba3e955a1c35cf8160
check "$B/0.1.22-windows-x86_64/herdr-core.exe" 9ad0b288251befa6ec6000fbc27e46073af5f9f19717be3bf762e9b876070f7b
check "$B/0.1.22-windows-x86_64/conpty/conpty.dll" 39fba2713e2495117b1591ae8c32a3b904bea7aa66069cf7815e2844c76d75d8
check "$B/0.1.22-windows-x86_64/conpty/x64/OpenConsole.exe" b7fd936c2668b87b9ecf7b3366dc6568afc1c6f981874cba3e955a1c35cf8160
run_logged "$f" find "$B" -type f -perm /111
[ "$fail" = 0 ] || { printf 'STOP: binary mismatch\n' | tee -a "$f"; exit 1; }
printf 'PASS: integrity (evidence %s)\n' "$f"
