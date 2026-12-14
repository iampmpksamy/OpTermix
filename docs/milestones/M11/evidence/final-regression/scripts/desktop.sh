#!/usr/bin/env bash
# The commands of scripts/test-linux.sh, with the logs and the app home outside the checkout's
# tracked evidence folder (docs/evidence/m06 is not overwritten). Arg: all | shell
set -uo pipefail
cd <repo>
export PATH=<repo>/.tools/bin:$PATH LIBCLANG_PATH=/usr/lib/llvm-18/lib  # .tools/env.sh, with the real home path
source scripts/rea-env.sh || exit 1
D=/tmp/m11fr/dk; mkdir -p $D/apphome $D/tt
export HERDR_APP_HOME=$D/apphome HC_SESSION=rea-m06-tests HERDR_TEST_TMPDIR=$D/tt PYTHONDONTWRITEBYTECODE=1
export HERDR_CORE_DIRS=<repo>/.tools/vendor-core-linux/0.1.22
mkdir -p .tools/test-core-bin
ln -sf <repo>/.tools/vendor-core-linux/0.1.22/herdr-core .tools/test-core-bin/herdr-core
ln -sf <repo>/.tools/vendor-core-linux/0.1.22/herdr-core .tools/test-core-bin/hc
export PATH=<repo>/.tools/test-core-bin:$PATH
if [ "${1:-all}" = shell ]; then
  exec cargo test --locked --release --target x86_64-unknown-linux-gnu -p herdr-shell --no-fail-fast
fi
echo "=== node --test scripts/delegate-plan.test.mjs"; node --test scripts/delegate-plan.test.mjs; r1=$?
echo "=== test_linux_files.py"; python3 -m unittest discover -s scripts -p 'test_linux_files.py' -v; r2=$?
echo "=== test_linux_packaging.py"; python3 -m unittest discover -s scripts -p 'test_linux_packaging.py' -v; r3=$?
echo "=== cargo test --release"; cargo test --locked --release --target x86_64-unknown-linux-gnu --no-fail-fast; r4=$?
echo "=== rc delegate=$r1 files=$r2 packaging=$r3 cargo=$r4"
exit $(( r1 || r2 || r3 ))
