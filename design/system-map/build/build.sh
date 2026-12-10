#!/usr/bin/env bash
# Rebuild design/system-map/SYSTEM-MAP-v2.pdf with rendered Mermaid diagrams.
# usage: design/system-map/build/build.sh <work-dir outside the repo>
# Needs: node + the web/ Playwright install, Google Chrome, python3 with python-markdown.
# Downloads one file: the pinned Mermaid tarball, checked against the integrity below. Nothing is installed.
set -euo pipefail
MERMAID_VERSION=12.4.1
MERMAID_SHA512=sha512-8uCLCSeow+N6CrNzAB54lbNFipC1DOPXZeOTeSlfvJaNUohg0A9eebmJNxs4Ik/OyEDqmF2thvyCzkwkmNnTtg==
MERMAID_SHA256=451500a73f3f24f6c973ba489dd12cdefa393511d14c3425037b5ba022a34dd6
W=${1:?work dir}; HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/../../.." && pwd)
mkdir -p "$W/pkg"
TGZ="$W/pkg/mermaid-$MERMAID_VERSION.tgz"
[ -f "$TGZ" ] || (cd "$W/pkg" && npm pack "mermaid@$MERMAID_VERSION" --ignore-scripts >/dev/null)
echo "$MERMAID_SHA256  $TGZ" | sha256sum -c -
[ "sha512-$(openssl dgst -sha512 -binary "$TGZ" | base64 -w0)" = "$MERMAID_SHA512" ] || { echo "sha512 mismatch" >&2; exit 1; }
rm -rf "$W/x" "$W/diagrams"; mkdir -p "$W/x"
tar -xzf "$TGZ" -C "$W/x" package/dist/mermaid.min.js
python3 "$HERE/extract.py" "$REPO" "$W/diagrams"
node "$HERE/render.mjs" "$W/diagrams" "$W/x/package/dist/mermaid.min.js"
python3 -c "import json,sys;r=json.load(open(sys.argv[1]))['results'];bad=[x['name'] for x in r if not x['ok'] or x['issues']];print('rendered',sum(x['ok'] for x in r),'of',len(r));sys.exit(1 if bad else 0)" "$W/diagrams/result.json"
python3 "$HERE/build_sysmap.py" "$REPO" "$W/diagrams"
node "$HERE/topdf.mjs" "$REPO/design/system-map/system-map-v2.html" "$REPO/design/system-map/SYSTEM-MAP-v2.pdf"
