#!/usr/bin/env bash
# CI's "Browsers" step: a sandbox Hub serving this tree's web build, then Playwright. Arg: project
set -uo pipefail
cd <repo>
P=${1:-chrome}
REA_GW_GIT_WRITE=@hub REA_GW_BIN=<repo>/gateway/target/debug/optermix-hub REA_GW_WEB=<repo>/web/dist/web/browser \
  REA_HUB_CONNECTORS=1 REA_HUB_MOBILE=1 bash scripts/m07-gateway-run.sh start frweb 18970 || exit 1
W=<repo>/.tools/m07/frweb/ws; git -C $W init -q -b main; git -C $W config user.name CI; git -C $W config user.email ci@example.invalid
mkdir -p <scratch>/out/shots-$P
cd web
REA_BASE=http://127.0.0.1:18970 REA_SETUP_TOKEN_FILE=<repo>/.tools/m07/frweb/data/setup-token REA_WORKSPACE=$W REA_SHOTS=<scratch>/out/shots-$P \
  REA_PW_JSON=<scratch>/out/playwright-$P.json PLAYWRIGHT_BROWSERS_PATH=<repo>/.tools/pw-browsers \
  npx playwright test -c e2e --project=$P --output=<scratch>/out/pw-results-$P; rc=$?
cd ..; bash scripts/m07-gateway-run.sh stop frweb; rm -rf .tools/m07/frweb
exit $rc
