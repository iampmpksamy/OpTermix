#!/usr/bin/env bash
# Authenticode, offline, on any Linux staging machine (the Windows check W1-b runs on Windows).
# Reads the bytes of the extracted Windows files (10-verify-integrity.sh); never runs them.
# For each file: PE digest = signed digest, messageDigest = hash of SpcIndirectDataContent,
# RSA signature over the signed attributes, timestamp covers the signature, TSA signature,
# certificate chain at the timestamp time to a root from FIXTURES (checked by fingerprint here),
# code-signing EKU on the signer. Revocation: CRLs from FIXTURES if present.
# Needs: python3, openssl. Input: STAGING_FIXTURES=<folder> with roots/*.crt (DER) and crl/*.crl.
here=$(cd -- "$(dirname -- "$0")" && pwd)
# shellcheck source=guard.sh
. "$here/guard.sh"
staging_guard
[ -d "${STAGING_FIXTURES:-}" ] || staging_die "STAGING_FIXTURES is not a folder"
B="$STAGING_WORKDIR/bin"
O="$STAGING_WORKDIR/authenticode"
mkdir -p "$O"
f=$(evidence_file authenticode)
fail=0
note() { printf '%s\n' "$*" | tee -a "$f"; }

# Trust anchors: only roots whose SHA-256 fingerprint is the one recorded in INTEGRITY.md.
declare -A ROOT_FP=(
  [root2020]=5367f20c7ade0e2bca790915056d086b720c33c1fa2a2661acf787e3292e1270
  [root2011]=847df6a78497943f27fc72eb93f9a637320a02b561d0a91b09e87a7807ed7c61
  [root2010]=df545bf919a2439c36983b54cdfc903dfa4f37d3996d8d84b4c31eec6f3c163e
)
for r in "${!ROOT_FP[@]}"; do
  src="$STAGING_FIXTURES/roots/$r.crt"
  [ -f "$src" ] || staging_die "missing fixture $src"
  got=$(sha256sum "$src" | cut -d' ' -f1)
  [ "$got" = "${ROOT_FP[$r]}" ] || staging_die "root $r fingerprint $got is not ${ROOT_FP[$r]}"
  openssl x509 -inform DER -in "$src" -out "$O/$r.pem"
done
note "roots: fingerprints match INTEGRITY.md"

# verify_one <name> <file> <signer CN> <code root> <tsa root>
verify_one() {
  local name=$1 file=$2 cn=$3 croot=$4 troot=$5
  local d="$O/$name"
  mkdir -p "$d"
  python3 -I "$here/authenticode_check.py" "$file" "$d" > "$d/check.txt" 2>&1 || true
  cat "$d/check.txt" >> "$f"
  for want in "PE DIGEST MATCH    : True" "SPC DIGEST MATCH   : True" \
    "TIMESTAMP COVERS SIGNATURE: True" "TSA DIGEST MATCH   : True"; do
    grep -qF "$want" "$d/check.txt" || { note "FAIL $name: missing '$want'"; fail=1; }
  done
  local gen ts
  gen=$(sed -n 's/^TST genTime *: \([0-9]\{14\}\).*/\1/p' "$d/check.txt")
  [ -n "$gen" ] || { note "FAIL $name: no timestamp"; fail=1; return; }
  ts=$(date -u -d "${gen:0:4}-${gen:4:2}-${gen:6:2} ${gen:8:2}:${gen:10:2}:${gen:12:2}" +%s)
  note "$name timestamp $gen (epoch $ts)"
  local leaf="" tsa="" c sub bc eku txt
  : > "$d/untrusted.pem"
  : > "$d/tsa-untrusted.pem"
  for c in "$d"/sig-cert-*.der; do
    openssl x509 -inform DER -in "$c" -out "$c.pem"
    sub=$(openssl x509 -in "$c.pem" -noout -subject)
    if [[ "$sub" == *"CN = $cn" ]]; then leaf="$c.pem"; else cat "$c.pem" >> "$d/untrusted.pem"; fi
  done
  for c in "$d"/tsa-cert-*.der; do
    openssl x509 -inform DER -in "$c" -out "$c.pem"
    bc=$(openssl x509 -in "$c.pem" -noout -ext basicConstraints 2>/dev/null || true)
    if [[ "$bc" == *CA:TRUE* ]]; then cat "$c.pem" >> "$d/tsa-untrusted.pem"; else tsa="$c.pem"; fi
  done
  [ -n "$leaf" ] || { note "FAIL $name: no signer certificate with CN = $cn"; fail=1; return; }
  [ -n "$tsa" ] || { note "FAIL $name: no TSA certificate"; fail=1; return; }
  openssl x509 -in "$leaf" -noout -pubkey > "$d/leaf.pub"
  openssl x509 -in "$tsa" -noout -pubkey > "$d/tsa.pub"
  openssl dgst -sha256 -verify "$d/leaf.pub" -signature "$d/signature.bin" "$d/signed-attrs.der" >> "$f" 2>&1 \
    && note "PASS $name signer signature" || { note "FAIL $name signer signature"; fail=1; }
  openssl dgst -sha256 -verify "$d/tsa.pub" -signature "$d/tsa-signature.bin" "$d/tsa-signed-attrs.der" >> "$f" 2>&1 \
    && note "PASS $name TSA signature" || { note "FAIL $name TSA signature"; fail=1; }
  openssl verify -attime "$ts" -CAfile "$O/$croot.pem" -untrusted "$d/untrusted.pem" -purpose any -show_chain "$leaf" >> "$f" 2>&1 \
    && note "PASS $name chain to $croot at the timestamp" || { note "FAIL $name chain"; fail=1; }
  openssl verify -attime "$ts" -CAfile "$O/$troot.pem" -untrusted "$d/tsa-untrusted.pem" -purpose timestampsign "$tsa" >> "$f" 2>&1 \
    && note "PASS $name TSA chain to $troot" || { note "FAIL $name TSA chain"; fail=1; }
  openssl x509 -in "$leaf" -noout -subject -issuer -serial -dates -ext extendedKeyUsage >> "$f" 2>&1
  eku=$(openssl x509 -in "$leaf" -noout -ext extendedKeyUsage)
  if [[ "$eku" == *"Code Signing"* ]]; then note "PASS $name code-signing EKU"; else note "FAIL $name EKU"; fail=1; fi
  # Revocation: the signer serial must not be on any fixture CRL issued by its issuer.
  local serial crl listed=0
  serial=$(openssl x509 -in "$leaf" -noout -serial | cut -d= -f2)
  for crl in "$STAGING_FIXTURES"/crl/*.crl; do
    [ -f "$crl" ] || continue
    txt=$(openssl crl -inform DER -in "$crl" -noout -text)
    if grep -qi "Serial Number: *$serial\$" <<< "$txt"; then listed=1; note "FAIL $name serial $serial is on $crl"; fi
  done
  [ "$listed" = 0 ] && note "INFO $name serial $serial on no fixture CRL (only as good as the CRL dates)"
  [ "$listed" = 0 ] || fail=1
}

verify_one core-0.1.23 "$B/0.1.23-windows-x86_64/herdr-core.exe" herdr root2020 root2020
verify_one core-0.1.22 "$B/0.1.22-windows-x86_64/herdr-core.exe" herdr root2020 root2020
verify_one conpty-0.1.23 "$B/0.1.23-windows-x86_64/conpty/conpty.dll" "Microsoft Corporation" root2011 root2010
verify_one openconsole-0.1.23 "$B/0.1.23-windows-x86_64/conpty/x64/OpenConsole.exe" "Microsoft Corporation" root2011 root2010

if command -v osslsigncode >/dev/null 2>&1; then
  run_logged "$f" osslsigncode verify -CAfile "$O/root2020.pem" -TSA-CAfile "$O/root2020.pem" -in "$B/0.1.23-windows-x86_64/herdr-core.exe"
fi
[ "$fail" = 0 ] || { note "RESULT: FAIL"; exit 1; }
note "RESULT: PASS (offline; the Windows-native check W1-b is separate)"
