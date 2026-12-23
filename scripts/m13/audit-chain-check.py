#!/usr/bin/env python3
"""Check audit chains outside PostgreSQL: reads the lines of scripts/m13/sql/audit-export.sql on stdin.

Canonical form: RFC 8785. For whole numbers and ASCII keys (all the database accepts) that is json.dumps with
sorted keys, no spaces and unescaped text."""
import hashlib, json, sys

last, n, bad = {}, 0, []
for line in filter(str.strip, sys.stdin):
    r = json.loads(line)
    prev = bytes.fromhex(r["prev"] or "")
    doc = json.dumps(r["event"], sort_keys=True, separators=(",", ":"), ensure_ascii=False).encode()
    n += 1
    if hashlib.sha256(prev + doc).hexdigest() != r["hash"]:
        bad.append(f"{r['chain']} {r['seq']}: hash")
    if r["chain"] in last and last[r["chain"]] != (r["seq"] - 1, r["prev"]):
        bad.append(f"{r['chain']} {r['seq']}: link")
    last[r["chain"]] = (r["seq"], r["hash"])
ok = n > 0 and not bad
print(f"{'PASS' if ok else 'FAIL'} S6.90 the same hashes outside the database: {n} events, {len(last)} chains {bad[:3] or ''}")
sys.exit(not ok)
