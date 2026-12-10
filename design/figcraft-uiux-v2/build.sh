#!/usr/bin/env bash
# OpTermix UI/UX v2 -> FigCraft. Full rebuild: extract (headless Chromium) -> emit -> figcraft run ->
# export every page -> score. Copied from ../figcraft-uiux-v1 (unchanged scripts), pointed at
# ../ui-ux/v2/project. Run it through scripts/heavy.sh from the repository root.
set -euo pipefail
cd "$(dirname "$0")"  # work folder: ex/ (browser renders), fx/ (FigCraft exports)
P=$(cd ../ui-ux/v2/project && pwd)
rm -rf ex fx
timeout 1800 nice -n 10 node extract.mjs "$P" ex | tail -1 > extract-result.json
python3 emit.py "$P" ex full.json
timeout 1800 nice -n 10 figcraft-cli run full.json --out ../OpTermix-Master-v2.figcraft | grep -v '"ok":true' || true
mkdir fx
for p in "Ecosystem v2" "States & design system" "Orchestrator (web)" "Web app v2" "Administration v2" "Windows app v2" "Linux app v2" "macOS app v2" "Android v2" "iOS v2" "Tablet v2" "Wear OS v2"; do
  timeout 600 nice -n 10 figcraft-cli export ../OpTermix-Master-v2.figcraft --page "$p" --out "fx/$p/" --format png --scale 1 >/dev/null
done
python3 score.py
