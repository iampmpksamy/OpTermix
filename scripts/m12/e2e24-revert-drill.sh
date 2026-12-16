#!/usr/bin/env bash
# E2E-24 (#233) part B (docs/milestones/M12/E2E-23-24-PLAN.md 4.2): a test merge of an
# upstream-compatibility draft branch, then its revert, in a temporary worktree. Never touches
# main, the checkout you run it from, or the remote: it only fetches. Writes one JSON record.
#
#   scripts/m12/e2e24-revert-drill.sh <upstream branch on origin> <evidence.json>
#
# Checks: after the test merge the lock names the candidate (the merge changed the pins); after
# `git revert -m 1` of that one merge commit `scripts/upstream-pins check` passes and the tree is
# byte-identical to origin/main. The local branch e2e24/merge-drill-<time> is left for the owner to
# push (optional, for a CI run by workflow_dispatch) or delete.
set -euo pipefail
[ $# -eq 2 ] || { echo "usage: $0 <upstream branch> <evidence.json>" >&2; exit 2; }
BRANCH=$1 OUT=$(realpath -m "$2")
case $BRANCH in upstream/*) ;; *) echo "the branch must be an upstream-compatibility branch (upstream/...)" >&2; exit 2 ;; esac
ROOT=$(git rev-parse --show-toplevel)
cd "$ROOT"
git fetch -q origin main "$BRANCH"
MAIN=$(git rev-parse origin/main)
lock_of() { git show "$1:upstream/upstream-lock.toml" | sha256sum | cut -d' ' -f1; }
core_version() { git show "$1:upstream/upstream-lock.toml" | python3 -I -c '
import sys, tomllib
print(next(c["version"] for c in tomllib.loads(sys.stdin.read())["component"] if c["name"] == "herdr-core"))'; }
LOCK_MAIN=$(lock_of origin/main) V_MAIN=$(core_version origin/main) V_CAND=$(core_version "origin/$BRANCH")
[ "$V_MAIN" != "$V_CAND" ] || { echo "the branch does not change the core version ($V_MAIN): nothing to revert" >&2; exit 1; }

TEST=e2e24/merge-drill-$(date -u +%Y%m%dT%H%M%SZ)
WT=$(mktemp -d)
trap 'git -C "$ROOT" worktree remove --force "$WT" 2>/dev/null || true' EXIT
git worktree add -q -b "$TEST" "$WT" origin/main
cd "$WT"
git -c user.name="E2E-24 drill" -c user.email=drill@invalid merge -q --no-ff "origin/$BRANCH" -m "E2E-24 test merge of $BRANCH (drill, never main)"
MERGE=$(git rev-parse HEAD) V_MERGED=$(core_version HEAD)
set +e; pins_merged=$(python3 -I scripts/upstream-pins check 2>&1); rc_merged=$?; set -e
git -c user.name="E2E-24 drill" -c user.email=drill@invalid revert --no-edit -m 1 "$MERGE" >/dev/null
REVERT=$(git rev-parse HEAD)
set +e; pins_reverted=$(python3 -I scripts/upstream-pins check 2>&1); rc_reverted=$?; set -e
same_tree=$([ "$(git rev-parse HEAD^{tree})" = "$(git rev-parse origin/main^{tree})" ] && echo true || echo false)
LOCK_AFTER=$(lock_of HEAD)

ok() { [ "$V_MERGED" = "$V_CAND" ] && [ $rc_reverted -eq 0 ] && [ "$same_tree" = true ] && [ "$LOCK_AFTER" = "$LOCK_MAIN" ] \
  && [ "$(git -C "$ROOT" rev-parse origin/main)" = "$MAIN" ]; }
result=$(ok && echo PASS || echo FAIL)
mkdir -p "$(dirname "$OUT")"
printf '%s' "$pins_merged" > "$WT.merged.txt"; printf '%s' "$pins_reverted" > "$WT.reverted.txt"
main_now=$(git -C "$ROOT" rev-parse origin/main)
RESULT=$result MAIN=$MAIN MAIN_NOW=$main_now BRANCH=$BRANCH TEST=$TEST V_MAIN=$V_MAIN V_CAND=$V_CAND V_MERGED=$V_MERGED \
MERGE=$MERGE REVERT=$REVERT RC_MERGED=$rc_merged RC_REVERTED=$rc_reverted SAME_TREE=$same_tree \
LOCK_MAIN=$LOCK_MAIN LOCK_AFTER=$LOCK_AFTER PINS_MERGED=$WT.merged.txt PINS_REVERTED=$WT.reverted.txt \
python3 -I - "$OUT" <<'PY'
import json, os, sys
e = os.environ
tail = lambda f, n: open(f).read().splitlines()[-n:]
json.dump({
    "test": "E2E-24 part B: test merge and revert", "result": e["RESULT"],
    "main": e["MAIN"], "main_unchanged": e["MAIN_NOW"] == e["MAIN"],
    "upstream_branch": e["BRANCH"], "test_branch": e["TEST"],
    "core_version": {"main": e["V_MAIN"], "candidate": e["V_CAND"], "after_merge": e["V_MERGED"]},
    "merge_commit": e["MERGE"], "revert_commit": e["REVERT"],
    "upstream_pins_after_merge": {"exit": int(e["RC_MERGED"]), "last_lines": tail(e["PINS_MERGED"], 20)},
    "upstream_pins_after_revert": {"exit": int(e["RC_REVERTED"]), "last_lines": tail(e["PINS_REVERTED"], 5)},
    "tree_equals_main_after_revert": e["SAME_TREE"] == "true",
    "lock_sha256": {"main": e["LOCK_MAIN"], "after_revert": e["LOCK_AFTER"]},
}, open(sys.argv[1], "w"), indent=1)
open(sys.argv[1], "a").write("\n")
PY
rm -f "$WT.merged.txt" "$WT.reverted.txt"
echo "e2e24 revert drill: $result ($TEST, merge $MERGE, revert $REVERT) -> $OUT"
[ "$result" = PASS ]
