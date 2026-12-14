#!/usr/bin/env bash
cd <repo>
bash scripts/m07-gateway-run.sh start frlt 18971 || exit 1
node gateway/tests/lifetime-e2e.mjs http://127.0.0.1:18971 .tools/m07/frlt/data/setup-token <repo>/.tools/m07/frlt rea-m07-frlt <repo>/.tools/vendor-core-linux/0.1.22/herdr-core <scratch>/out/lifetime-e2e.json; rc=$?
bash scripts/m07-gateway-run.sh stop frlt; rm -rf .tools/m07/frlt
exit $rc
