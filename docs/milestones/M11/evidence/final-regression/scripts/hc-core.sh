#!/usr/bin/env bash
# protocol/rea-protocol/tests/hc_core.rs, as its header says: inside an M08 sandbox device.
cd <repo>
export M08_SANDBOX_ROOT=<repo>/.tools/m08/fhc M08_SCOPE=0
bash scripts/m08-sandbox.sh exec s3 hc cargo test --locked --manifest-path protocol/rea-protocol/Cargo.toml --features hc,crypto --test hc_core -- --ignored --test-threads=1; rc=$?
bash scripts/m08-sandbox.sh core-stop s3 hc; bash scripts/m08-sandbox.sh destroy s3
exit $rc
