#!/usr/bin/env python3
"""Compile design/system-map/system-map-v2.html from the design documents (python-markdown).
usage: build_sysmap.py <repo> <rendered-dir>   (rendered-dir: output of extract.py + render.mjs)
Each mermaid block is replaced by its rendered SVG (inline, so its text stays searchable in the PDF).
An appendix shows all diagrams, one per page, with the source file and line."""
import markdown, pathlib, posixpath, re, html, sys, json
RD = pathlib.Path(sys.argv[2])
IDX = json.loads((RD / "index.json").read_text())
SVG = {(RD / (d["name"] + ".mmd")).read_text(): d for d in IDX}
_use = [0]
def wide(d):
    s = (RD / (d['name'] + '.svg')).read_text(); m = re.search(r'viewBox="[-\d.]+ [-\d.]+ ([\d.]+) ([\d.]+)"', s)
    return ' wide' if m and float(m.group(1)) / float(m.group(2)) > 1.45 else ''
def svg_for(src):
    d = SVG.get(src)
    if d is None or not (RD / (d["name"] + ".svg")).exists():
        raise SystemExit("no rendered SVG for a mermaid block; run extract.py and render.mjs first")
    _use[0] += 1; k = _use[0]
    s = (RD / (d["name"] + ".svg")).read_text()
    s = re.sub(r"([#\"'(])m(\d+)(?=[^0-9])", lambda m: f"{m.group(1)}m{m.group(2)}u{k}", s)
    return d, s
R = pathlib.Path(sys.argv[1]); D = R / "design"
parts = [("Product vision", "PRODUCT-VISION.md", True), ("AS-IS architecture (0.12.0, facts)", "system-map/AS-IS.md", True),
         ("TO-BE architecture (proposal, not built)", "system-map/TO-BE.md", True), ("Gap analysis", "system-map/GAP-ANALYSIS.md", True),
         ("Decision register", "ARCHITECTURE-DECISIONS.md", True)]
summ = [f for g in ["architecture", "database", "activity", "knowledge", "orchestration", "security", "api-contracts", "deployment"]
        for f in sorted((D / g).glob("*.md")) if f.name != "EXISTING-AGENT-CAPABILITY-AUDIT.md"]
md = markdown.Markdown(extensions=["tables", "fenced_code", "sane_lists"])
GH = "https://github.com/iampmpksamy/OpTermix/blob/main/"
def links(h, src):
    """Relative links of a design file become repository links on GitHub (main), so the PDF never holds a
    local file:// path of the build machine; anchors and absolute URLs are kept; links leaving the repository are dropped."""
    base = posixpath.dirname(src)
    def fix(m):
        q, url = m.group(1), m.group(2)
        if url.startswith(("#", "http://", "https://", "mailto:")): return m.group(0)
        path, _, frag = url.partition("#")
        rel = posixpath.normpath(posixpath.join(base, path)) if path else src
        if rel.startswith(".."): return "data-dropped-link=" + q + q
        return f"href={q}{GH}{rel}{'#' + frag if frag else ''}{q}"
    return re.sub(r"""href=(["'])(.*?)\1""", fix, h)
def conv(t, src):
    md.reset()
    def rep(m):
        d, s = svg_for(m.group(1))
        return f"\n<figure class='mmd'>{s}<figcaption>Diagram {d['n']} · {html.escape(d['source'])}:{d['line']} (Mermaid 12.4.1)</figcaption></figure>\n"
    t = re.sub(r"```mermaid\n([\s\S]*?)```", rep, t)
    return links(md.convert(t), src)
def summary(p):
    t = p.read_text(); secs = re.split(r"(?m)^(?=## )", t)
    head = secs[0]; first = secs[1] if len(secs) > 1 else ""
    acc = [s for s in secs if re.match(r"## .*(?i:acceptance)", s)]
    return head + first + (acc[0] if acc else "")
body = []; toc = []
for i, (title, rel, full) in enumerate(parts, 1):
    toc.append(f"<li><a href='#s{i}'>{html.escape(title)}</a></li>")
    body.append(f"<section id='s{i}'><div class='part'>Part {i} · <code>design/{rel}</code></div>{conv((D/rel).read_text(), 'design/' + rel)}</section>")
n = len(parts) + 1
toc.append(f"<li><a href='#s{n}'>Design summaries (first section and acceptance criteria of each file)</a></li>")
sb = "".join(f"<article><div class='part'>Summary · <code>{html.escape(str(p.relative_to(R)))}</code></div>{conv(summary(p), str(p.relative_to(R)))}</article>" for p in summ)
body.append(f"<section id='s{n}'><h1>Design summaries</h1>{sb}</section>")
n += 1
toc.append(f"<li><a href='#s{n}'>Appendix: all {len(IDX)} diagrams</a></li>")
app = "".join(f"<article class='dg{wide(d)}'><div class='part'>Diagram {d['n']} of {len(IDX)} · <code>{html.escape(d['source'])}:{d['line']}</code></div><figure class='mmd'>{svg_for((RD / (d['name'] + '.mmd')).read_text())[1]}</figure></article>" for d in IDX)
body.append(f"<section id='s{n}'><h1>Appendix: all {len(IDX)} diagrams</h1><p>Rendered offline from the Mermaid sources in the design documents with Mermaid 12.4.1 (npm registry integrity and provenance verified; see design/system-map/build/README.md). The PDF keeps the diagram text as text, so it is searchable.</p>{app}</section>")
css = """@page{size:A4;margin:16mm 14mm 18mm}body{font:10pt/1.45 'Inter','DejaVu Sans',sans-serif;color:#15181a}
h1{font-size:18pt;margin:0 0 8pt;color:#0b5e55}h2{font-size:13pt;margin:14pt 0 5pt;color:#0b5e55}h3{font-size:11pt;margin:10pt 0 4pt}
section{page-break-before:always}article{page-break-before:always}table{border-collapse:collapse;width:100%;font-size:8pt;margin:6pt 0;page-break-inside:auto}
td,th{border:1px solid #c9d0d0;padding:3pt 4pt;vertical-align:top;word-break:break-word}th{background:#e8f4f2}code{font:8pt 'DejaVu Sans Mono',monospace;background:#f1f4f4;padding:0 2pt}
pre{font:7.5pt 'DejaVu Sans Mono',monospace;background:#f6f8f8;border:1px solid #dde3e3;padding:6pt;white-space:pre-wrap;word-break:break-word}
.part{font:8pt 'DejaVu Sans Mono',monospace;color:#5a6466;margin-bottom:6pt}.mmd{margin:6pt 0;page-break-inside:avoid;text-align:center}.mmd svg{max-width:100%;height:auto;max-height:225mm}.mmd figcaption{font:7.5pt 'DejaVu Sans Mono',monospace;color:#5a6466;margin-top:3pt}.dg .mmd svg{max-height:240mm}@page wide{size:A4 landscape;margin:12mm}.dg.wide{page:wide}.dg.wide .mmd svg{max-height:165mm}
.cover{height:240mm;display:flex;flex-direction:column;justify-content:center}.cover h1{font-size:30pt}.cover p{font-size:12pt;max-width:140mm}"""
cover = ("<div class='cover'><h1>OpTermix System Map v2</h1><p><b>One Terminal. Infinite Agents. Anywhere.</b></p>"
         "<p>Milestone 11 · 2026-12-11 · branch milestone/m11-architecture</p><p>AS-IS parts state facts about release 0.12.0, with evidence. "
         "TO-BE parts are proposals: nothing in them is built. Decisions OD-1 to OD-12 are approved by the owner; other decisions are marked with their status.</p></div>")
doc = f"<!doctype html><html><head><meta charset='utf-8'><title>OpTermix System Map v2</title><style>{css}</style></head><body>{cover}<section><h1>Contents</h1><ol>{''.join(toc)}</ol></section>{''.join(body)}</body></html>"
(D / "system-map" / "system-map-v2.html").write_text(doc)
print("html bytes", len(doc), "summaries", len(summ))
