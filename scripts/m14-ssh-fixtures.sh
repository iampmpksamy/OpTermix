#!/usr/bin/env bash
# M14-S5 (#120): SSH servers for the tests of the vault (M15). Everything about them is made for one run and is worth nothing elsewhere:
# host keys, the account's key, its password. Nobody's own keys or ~/.ssh are read.
#   scripts/m14-ssh-fixtures.sh up <run>       makes them and prints the folder that describes them (0700)
#   scripts/m14-ssh-fixtures.sh rekey <run> <server>    a new host key, as after a reinstall or an attack
#   scripts/m14-ssh-fixtures.sh down <run>     removes the containers, networks, volumes and the folder of that run, by name
#   scripts/m14-ssh-fixtures.sh selftest       makes two runs, checks what they promise, and takes them down
# The servers (account `rea` everywhere):
#   key    lets in the run's key and no password
#   pass   lets in the password, and any key that is appended to authorized_keys: the "password once" way
#   jump   as `key`; the only way to `inner`
#   inner  as `key`; has no port on this computer and no way out
# In the folder: servers (name host port), id_ed25519, password, known_hosts (the right host keys).
# Environment: SSH_FIXTURE_SUBNETS="<front> <inside>" on a host without free Docker address pools; SSH_FIXTURE_CORE=<herdr-core> to
# have the core on every server as `hc`.
set -euo pipefail
umask 077
BASE=debian:bookworm-slim@sha256:8fc23199a66929a35c183c2592c022cd5a99f07fd512fc0e1b9cee4b7329fe2c
IMAGE=optermix-ssh-fixture:1
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)
HOME_OF_RUNS=${SSH_FIXTURE_DIR:-$ROOT/.tools/m14-ssh}
SERVERS=(key pass jump inner)

image() {
  docker image inspect "$IMAGE" >/dev/null 2>&1 && return
  docker build -q -t "$IMAGE" - >/dev/null <<EOF
FROM $BASE
RUN apt-get update && apt-get install -y --no-install-recommends openssh-server && rm -rf /var/lib/apt/lists/* /etc/ssh/ssh_host_* \\
 && mkdir -p /run/sshd && useradd -m -s /bin/bash rea && ln -s herdr-core /usr/local/bin/hc
CMD ["/bin/sh", "-c", "install -d -m 700 -o rea -g rea /home/rea/.ssh; install -m 600 -o rea -g rea /fixture/authorized_keys /home/rea/.ssh/authorized_keys; [ ! -s /fixture/account ] || chpasswd < /fixture/account; install -m 600 /fixture/host_ed25519 /etc/ssh/fixture_host_key; exec /usr/sbin/sshd -D -e -h /etc/ssh/fixture_host_key -o PasswordAuthentication=\$PASSWORDS -o KbdInteractiveAuthentication=no -o PermitRootLogin=no -o AllowUsers=rea -o AllowTcpForwarding=\$FORWARD -o X11Forwarding=no"]
EOF
}

names() { [[ ${1:-} =~ ^[a-z0-9-]{1,24}$ ]] || { echo "a run is a-z, 0-9 and -" >&2; exit 2; }; run=$1; dir=$HOME_OF_RUNS/$run; pre=optermix-ssh-$run; }

up() {
  names "$1"; [[ ! -e $dir ]] || { echo "the run $run is there already" >&2; exit 2; }
  image; mkdir -p "$dir"; trap 'down "$run" >/dev/null 2>&1' ERR
  ssh-keygen -q -t ed25519 -N '' -C "fixture-$run" -f "$dir/id_ed25519"
  od -An -N18 -tx1 /dev/urandom | tr -d ' \n' > "$dir/password"
  read -r front inside <<<"${SSH_FIXTURE_SUBNETS:-}"
  docker network create ${front:+--subnet "$front"} "$pre-front" >/dev/null
  docker network create --internal ${inside:+--subnet "$inside"} "$pre-inside" >/dev/null
  local s
  for s in "${SERVERS[@]}"; do
    local f=$dir/$s; mkdir "$f"
    ssh-keygen -q -t ed25519 -N '' -C "host-$s-$run" -f "$f/host_ed25519"
    : > "$f/account"; cp "$dir/id_ed25519.pub" "$f/authorized_keys"
    local passwords=no forward=no net=$pre-front port=(-p 127.0.0.1:0:22)
    # The password goes in as a file: a setting could be read with `docker inspect`.
    [[ $s != pass ]] || { passwords=yes; printf 'rea:%s\n' "$(cat "$dir/password")" > "$f/account"; : > "$f/authorized_keys"; }
    [[ $s != jump ]] || forward=yes
    [[ $s != inner ]] || { net=$pre-inside; port=(); }
    docker run -d --name "$pre-$s" --label "optermix-ssh-fixture=$run" --hostname "$s" --network "$net" "${port[@]}" -e "PASSWORDS=$passwords" -e "FORWARD=$forward" \
      -v "$f:/fixture:ro" ${SSH_FIXTURE_CORE:+-v "$SSH_FIXTURE_CORE:/usr/local/bin/herdr-core:ro"} "$IMAGE" >/dev/null
  done
  docker network connect "$pre-inside" "$pre-jump"
  : > "$dir/servers"; : > "$dir/known_hosts"
  for s in "${SERVERS[@]}"; do
    local host=127.0.0.1 p=22 as
    if [[ $s == inner ]]; then host=inner; docker network disconnect "$pre-inside" "$pre-inner"; docker network connect --alias inner "$pre-inside" "$pre-inner"; as=inner
    else p=$(docker port "$pre-$s" 22/tcp | head -n 1 | sed 's/.*://'); as="[127.0.0.1]:$p"; fi
    printf '%s %s %s\n' "$s" "$host" "$p" >> "$dir/servers"
    printf '%s %s\n' "$as" "$(cut -d' ' -f1,2 "$dir/$s/host_ed25519.pub")" >> "$dir/known_hosts"
  done
  local i
  for s in "${SERVERS[@]}"; do for i in $(seq 100); do docker logs "$pre-$s" 2>&1 | grep -c 'Server listening' >/dev/null && break; [[ $i != 100 ]] || { echo "$s does not start" >&2; false; }; sleep 0.1; done; done
  trap - ERR; echo "$dir"
}

rekey() {
  names "$1"; local s=${2:?server}; [[ " ${SERVERS[*]} " == *" $s "* && -d $dir/$s ]] || { echo "no server $s in $run" >&2; exit 2; }
  rm -f "$dir/$s/host_ed25519" "$dir/$s/host_ed25519.pub"; ssh-keygen -q -t ed25519 -N '' -C "host-$s-$run" -f "$dir/$s/host_ed25519"
  local before; before=$(docker port "$pre-$s" 22/tcp 2>/dev/null | head -n 1 || true)
  docker restart -t 1 "$pre-$s" >/dev/null
  local after; after=$(docker port "$pre-$s" 22/tcp 2>/dev/null | head -n 1 || true)
  # Docker may give another port after a restart: the name in known_hosts moves with it, the old key stays, so that it does not match.
  [[ $before == "$after" ]] || sed -i "s/\\[127.0.0.1\\]:${before##*:} /[127.0.0.1]:${after##*:} /" "$dir/known_hosts"
  [[ $before == "$after" ]] || sed -i "s/^$s 127.0.0.1 .*/$s 127.0.0.1 ${after##*:}/" "$dir/servers"
}

down() {
  names "$1"; local s
  for s in "${SERVERS[@]}"; do docker rm -fv "$pre-$s" >/dev/null 2>&1 || true; done
  docker network rm "$pre-front" "$pre-inside" >/dev/null 2>&1 || true
  [[ -n $run && $dir == "$HOME_OF_RUNS/$run" ]] && rm -rf -- "$dir"
}

selftest() {
  local a=self-a-$$ b=self-b-$$ pass=0 fail=0 A B
  # shellcheck disable=SC2064 # the names are of this function: they have to be in the trap now
  trap "down '$a'; down '$b'" EXIT
  ok() { if [[ $1 == 0 ]]; then pass=$((pass + 1)); echo "PASS $2"; else fail=$((fail + 1)); echo "FAIL $2"; fi; }
  A=$(up "$a"); local nets=${SSH_FIXTURE_SUBNETS2:-}; B=$(SSH_FIXTURE_SUBNETS=$nets up "$b")
  # go <folder> <server> <command> [more ssh options]
  go() {
    local d=$1 s=$2 c=$3 host port; shift 3; read -r _ host port < <(sed -n "/^$s /p" "$d/servers")
    ssh -F /dev/null -o IdentitiesOnly=yes -o IdentityAgent=none -o ConnectTimeout=6 -o StrictHostKeyChecking=yes -o "UserKnownHostsFile=$d/known_hosts" -o GlobalKnownHostsFile=/dev/null -p "$port" "$@" "rea@$host" "$c" 2>"$HOME_OF_RUNS/$a/err" </dev/null
  }
  local K=(-o BatchMode=yes -i "$A/id_ed25519") ask=$A/ask
  printf '#!/bin/sh\ncat "%s"\n' "$A/password" > "$ask"; chmod 700 "$ask"
  word() { SSH_ASKPASS=$ask SSH_ASKPASS_REQUIRE=force go "$A" "$1" "$2" -o PreferredAuthentications=password -o PubkeyAuthentication=no -o NumberOfPasswordPrompts=1; }
  local out r
  out=$(go "$A" key hostname "${K[@]}") && [[ $out == key ]]; ok $? "key: the run's key opens it"
  ! word key true; ok $? "key: the password does not"
  ! go "$A" pass true "${K[@]}"; ok $? "pass: the key is not there at first"
  out=$(word pass hostname) && [[ $out == pass ]]; ok $? "pass: the password opens it"
  word pass "echo '$(cat "$A/id_ed25519.pub")' >> ~/.ssh/authorized_keys" && go "$A" pass true "${K[@]}"; ok $? "pass: a key that was appended with it opens it from then on"
  r=$A/hop; printf '#!/bin/sh\nexec ssh -F /dev/null -o BatchMode=yes -o IdentitiesOnly=yes -o IdentityAgent=none -o StrictHostKeyChecking=yes -o UserKnownHostsFile="%s" -i "%s" -p %s -W "$1" rea@127.0.0.1\n' "$A/known_hosts" "$A/id_ed25519" "$(sed -n 's/^jump 127.0.0.1 //p' "$A/servers")" > "$r"; chmod 700 "$r"
  out=$(go "$A" inner hostname "${K[@]}" -o "ProxyCommand=$r %h:%p") && [[ $out == inner ]]; ok $? "inner: reached through jump"
  [[ -z $(docker port "optermix-ssh-$a-inner") ]] && ! docker exec "optermix-ssh-$a-inner" bash -c 'timeout 3 bash -c "</dev/tcp/1.1.1.1/443"' 2>/dev/null; ok $? "inner: no port on this computer and no way out"
  ! go "$B" key true -o BatchMode=yes -i "$A/id_ed25519" && ! cmp -s "$A/id_ed25519" "$B/id_ed25519" && ! cmp -s "$A/password" "$B/password" && ! cmp -s "$A/key/host_ed25519.pub" "$B/key/host_ed25519.pub"; ok $? "nothing of one run opens another"
  rekey "$a" key; for _ in $(seq 50); do go "$A" key true "${K[@]}" && break; grep -c 'HOST IDENTIFICATION HAS CHANGED' "$A/err" >/dev/null && break; sleep 0.1; done
  grep -c 'HOST IDENTIFICATION HAS CHANGED' "$A/err" >/dev/null; ok $? "a new host key is refused"
  # TM-26: no secret in the settings or logs of the containers, or in what this script leaves readable for others
  local s all; all=$(for s in "${SERVERS[@]}"; do docker inspect "optermix-ssh-$a-$s"; docker logs "optermix-ssh-$a-$s" 2>&1; done)
  local leak=0; grep -cF "$(cat "$A/password")" <<<"$all" >/dev/null && leak=1; grep -c 'PRIVATE KEY' <<<"$all" >/dev/null && leak=1
  while read -r l; do grep -cF "$l" <<<"$all" >/dev/null && leak=1; done < <(grep -v -- '-----' "$A/id_ed25519"); [[ $leak == 0 && $(stat -c %a "$A") == 700 && -z $(find "$A" -type f -perm /077) ]]; ok $? "no key or password in settings or logs; the folder is only the user's (TM-26)"
  ! git -C "$ROOT" status --porcelain --untracked-files=all 2>/dev/null | grep -c 'm14-ssh/' >/dev/null; ok $? "git does not see the folder"
  down "$a"; down "$b"
  [[ -z $(docker ps -aq --filter "name=optermix-ssh-$a" --filter "name=optermix-ssh-$b")$(docker network ls -q --filter "name=optermix-ssh-$a" --filter "name=optermix-ssh-$b") && ! -e $A && ! -e $B ]]; ok $? "nothing is left of either run"
  echo "ssh-fixtures: $pass pass, $fail fail"; [[ $fail == 0 ]]
}

case ${1:-} in
  up) up "${2:-}" ;;
  rekey) rekey "${2:-}" "${3:-}" ;;
  down) down "${2:-}" ;;
  selftest) set +e; selftest ;;
  *) sed -n 2,18p "$0"; exit 2 ;;
esac
