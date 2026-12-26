#!/usr/bin/env python3
"""M13 (#79): design/database/ER-DIAGRAM.md section 10 item 1: the diagrams against the catalog of a migrated database.

  <psql> -XAtq -f scripts/m13/sql/er-catalog.sql | python3 -I scripts/m13/er-check.py design/database/ER-DIAGRAM.md

Every table of the seven schemas must be drawn and every drawn entity must exist; the same for each pair of tables joined by a foreign
key. What differs on purpose is listed in section 11 of the file, between the marks `er-check: begin` and `er-check: end`."""
import re
import sys

SCHEMAS = ("identity", "infrastructure", "synchronization", "activity", "orchestration", "knowledge", "platform")


def main():
    text = open(sys.argv[1], encoding="utf8").read()
    tables, keys = set(), set()
    for line in sys.stdin.read().split():
        kind, *names = line.split("|")
        tables.add(names[0]) if kind == "table" else keys.add(frozenset(names))
    entities, solid, dashed = set(), set(), set()
    known = {t.split(".")[1]: t for t in tables}
    def full(name):
        if name in known:  # knowledge_chunks is knowledge.knowledge_chunks, not knowledge.chunks
            return known[name]
        for s in SCHEMAS:
            if name.startswith(s + "_"):
                rest = name[len(s) + 1:]
                return f"{s}.{rest}" if f"{s}.{rest}" in tables else rest
        return name
    for block in re.findall(r"```mermaid\nerDiagram\n(.*?)```", text, re.S):
        for line in block.splitlines():
            line = line.strip()
            if m := re.match(r"(\w+)\s+[|}o]+(--|\.\.)[|{o]+\s+(\w+)", line):
                a, b = full(m[1]), full(m[3])
                entities |= {a, b}
                (solid if m[2] == "--" else dashed).add(frozenset((a, b)))
            elif m := re.match(r"(\w+)\s*\{", line):
                entities.add(full(m[1]))
    listed = {}
    if m := re.search(r"er-check: begin(.*?)er-check: end", text, re.S):
        for kind, names in re.findall(r"^\| (table not drawn|key not drawn|drawn, not built|line without key) \| `([^`]+)`", m[1], re.M):
            listed.setdefault(kind, set()).add(frozenset(names.split(" - ")))
    one = lambda s: {frozenset([x]) for x in s}
    found = {
        "table not drawn": one(tables - entities),
        "key not drawn": keys - solid,
        "drawn, not built": one(entities - tables),
        "line without key": {p for p in solid - keys if p <= tables},
    }
    bad = 0
    for kind, items in found.items():
        for x in sorted(items - listed.get(kind, set()), key=sorted):
            bad += 1
            print(f"DIFFERENT {kind}: {' - '.join(sorted(x))}")
        for x in sorted(listed.get(kind, set()) - items, key=sorted):
            bad += 1
            print(f"OUTDATED {kind}: {' - '.join(sorted(x))} is listed, but does not differ")
    print(f"er-check: {len(tables)} tables, {len(keys)} joined pairs, {sum(map(len, listed.values()))} listed differences, {bad} not listed")
    return 1 if bad or not tables or not entities else 0


sys.exit(main())
