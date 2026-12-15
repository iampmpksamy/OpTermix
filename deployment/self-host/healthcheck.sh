#!/usr/bin/env bash
# OpTermix: is the Hub (gateway) up, and can it reach its herdr-core?
set -euo pipefail
cd "$(dirname "$0")"
# M12-S5 R2: OPTERMIX_PORT, else the REA_PORT of 0.12.x and older.
port=$( (grep -E '^OPTERMIX_PORT=' .env 2>/dev/null || true) | tail -n1 | cut -d= -f2)
port=${port:-$( (grep -E '^REA_PORT=' .env 2>/dev/null || true) | tail -n1 | cut -d= -f2)}; port=${port:-8787}
curl -fsS "http://127.0.0.1:${port}/api/v1/health" && echo
curl -sS "http://127.0.0.1:${port}/api/v1/ready" && echo
