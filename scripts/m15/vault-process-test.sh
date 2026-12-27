#!/usr/bin/env bash
# M15-S1 (#124): the vault as a real process with a user of its own, in throwaway containers without a network.
#   scripts/m15/vault-process-test.sh <optermix-hub program> [image with bash and a matching libc]
# Uses made-up users 12001 (vault) and 12002 (Hub) and a temporary folder; touches nothing else.
set -euo pipefail
bin=$(realpath "${1:?the optermix-hub program}"); image=${2:-ubuntu:24.04@sha256:541f4bc68ba6724c7bbf055e3f8e9fd1be134f690a5521a22e7904249ed82f09}
name=optermix-vault-test-$$
cleanup() { docker rm -f "$name" >/dev/null 2>&1 || true; docker volume rm "$name" >/dev/null 2>&1 || true; }
trap cleanup EXIT
pass=0; fail=0
is() { if [[ $2 == "$3" ]]; then echo "PASS  $1"; pass=$((pass + 1)); else echo "FAIL  $1: expected '$3', got '$2'"; fail=$((fail + 1)); fi; }
as() { local u=$1; shift; docker exec -u "$u:$u" "$name" "$@" 2>&1; }
code() { local rc=0; "$@" >/dev/null 2>&1 || rc=$?; echo $rc; }
docker volume create "$name" >/dev/null
docker run -d --name "$name" --network none --cap-drop ALL --cap-add CHOWN --cap-add SETUID --cap-add SETGID --cap-add KILL --cap-add DAC_OVERRIDE \
  --security-opt no-new-privileges -v "$bin:/hub:ro" -v "$name:/v" "$image" sleep 900 >/dev/null
docker exec "$name" bash -c 'mkdir -p /v/keys /run/vault && chmod 700 /v/keys && chmod 755 /run/vault && chown 12001:12001 /v/keys /run/vault'
up() { docker exec -d -u 12001:12001 "$name" /hub vault /v/keys /run/vault/s 12002; for _ in $(seq 50); do [[ $(code as 12002 /hub vault-check /run/vault/s) == 0 ]] && return; sleep 0.1; done; }
# One request as the user $1, without the program's own client: what a terminal of the Hub could do.
ask() { as "$1" perl -MIO::Socket::UNIX -e '$s=IO::Socket::UNIX->new(Peer=>"/run/vault/s") or die "no connection\n"; $SIG{PIPE}="IGNORE"; print $s $ARGV[0],"\n"; $s->flush; $a=<$s>; print defined $a ? $a : "closed\n"' "$2"; }

is "refused as root" "$(code docker exec "$name" /hub vault /v/keys /run/vault/s 12002)" 1
is "refused as the Hub's own user" "$(code as 12001 /hub vault /v/keys /run/vault/s 12001)" 1
up
is "the Hub's user is answered" "$(as 12002 /hub vault-check /run/vault/s)" '{"keys":[]}'
is "another user is not" "$(ask 12003 '{"op":"status"}')" closed
made=$(ask 12002 '{"op":"create","passphrase":"copper lantern orbit velvet","now_ms":1}')
id=$(python3 -I -c 'import json,sys; print(json.loads(sys.argv[1])["id"])' "$made")
is "the key file is private" "$(docker exec "$name" stat -c '%a %u' "/v/keys/vault-$id.key")" "600 12001"
is "the Hub's user cannot read the key" "$(code as 12002 cat "/v/keys/vault-$id.key")" 1
pid=$(docker exec "$name" bash -c 'for p in /proc/[0-9]*; do [[ $(tr "\0" " " < $p/cmdline 2>/dev/null) == "/hub vault "* ]] && basename $p; done; true')
is "its memory is closed to its own user too (no dump, no debugger)" "$(code as 12001 head -c1 "/proc/$pid/mem")-$(docker exec "$name" stat -c %u "/proc/$pid/mem")" "1-0"
kit=$(python3 -I -c 'import json,sys; print(json.dumps(json.loads(sys.argv[1])["kit"]))' "$made")
is "the kit opens" "$(ask 12002 "{\"op\":\"check\",\"kit\":$kit,\"passphrase\":\"copper lantern orbit velvet\"}")" "{\"id\":\"$id\"}"
as 12001 bash -c "kill -9 $pid" || true; sleep 0.3
is "after a kill nothing answers" "$(code as 12002 /hub vault-check /run/vault/s)" 1
up
is "started again: the same key, still checked" "$(as 12002 /hub vault-check /run/vault/s)" "{\"keys\":[{\"id\":\"$id\",\"checked\":true}]}"
echo "$pass passed, $fail failed"; [[ $fail == 0 ]]
