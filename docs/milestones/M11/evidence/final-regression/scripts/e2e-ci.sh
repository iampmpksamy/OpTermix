#!/usr/bin/env bash
# CI's "Gateway end-to-end against a real herdr-core" step, with the debug Hub and a throwaway HOME.
cd <repo>
REA_GW_GIT_WRITE=@hub REA_GW_BIN=<repo>/gateway/target/debug/optermix-hub bash scripts/m07-gateway-run.sh start frci 18951 || exit 1
node gateway/tests/e2e.mjs http://127.0.0.1:18951 .tools/m07/frci/data/setup-token .tools/m07/frci/ws <scratch>/out/e2e.json; rc=$?
bash scripts/m07-gateway-run.sh stop frci; rm -rf .tools/m07/frci
exit $rc
