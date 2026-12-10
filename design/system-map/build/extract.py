#!/usr/bin/env python3
"""Extract every ```mermaid block from design/**/*.md into <out>/NN-<slug>.mmd plus index.json."""
import pathlib, re, json, sys
R = pathlib.Path(sys.argv[1]); out = pathlib.Path(sys.argv[2]); out.mkdir(parents=True, exist_ok=True)
idx = []
for p in sorted((R / "design").rglob("*.md")):
    t = p.read_text()
    for k, m in enumerate(re.finditer(r"```mermaid\n([\s\S]*?)```", t), 1):
        line = t[:m.start()].count("\n") + 1
        slug = re.sub(r"[^a-z0-9]+", "-", str(p.relative_to(R / "design")).lower().removesuffix(".md")).strip("-")
        n = len(idx) + 1
        name = f"{n:02d}-{slug}-{k}"
        (out / f"{name}.mmd").write_text(m.group(1))
        idx.append({"n": n, "name": name, "source": str(p.relative_to(R)), "line": line, "block": k})
(out / "index.json").write_text(json.dumps(idx, indent=1))
print(len(idx), "diagrams")
