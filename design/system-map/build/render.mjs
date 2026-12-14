// Render Mermaid sources offline in headless Chrome. Network is blocked; securityLevel strict.
// usage: node render.mjs <dir-with-index.json> <mermaid.min.js>
import { createRequire } from 'node:module';
import fs from 'node:fs'; import path from 'node:path';
const { chromium } = createRequire(new URL('../../../web/package.json', import.meta.url).pathname)('playwright');
const [, , dir, lib] = process.argv;
const idx = JSON.parse(fs.readFileSync(path.join(dir, 'index.json'), 'utf8'));
const b = await chromium.launch({ channel: 'chrome' });
const ctx = await b.newContext({ deviceScaleFactor: 2, viewport: { width: 1400, height: 900 }, javaScriptEnabled: true });
const p = await ctx.newPage();
let blocked = 0; await p.route('**/*', (r) => { if (r.request().url().startsWith('file://') || r.request().url().startsWith('data:')) return r.continue(); blocked++; return r.abort(); });
await p.setContent('<!doctype html><html><body style="margin:0;background:#fff"><div id="o"></div></body></html>');
await p.addScriptTag({ content: fs.readFileSync(lib, 'utf8') });
await p.evaluate(() => window.mermaid.initialize({ startOnLoad: false, securityLevel: 'strict', theme: 'neutral', fontFamily: 'DejaVu Sans, sans-serif', flowchart: { htmlLabels: false }, maxTextSize: 200000 }));
const res = [];
for (const d of idx) {
  const src = fs.readFileSync(path.join(dir, d.name + '.mmd'), 'utf8');
  const r = await p.evaluate(async ({ id, src }) => { try { const { svg } = await window.mermaid.render(id, src); document.getElementById('o').innerHTML = svg; const e = document.querySelector('#o svg'); const bb = e.getBoundingClientRect();
      const issues = [];
      for (const n of e.querySelectorAll('g.node, g.cluster, g.actor, rect.actor')) {
        const shape = n.querySelector('rect, polygon, circle, ellipse, path'); const lab = n.querySelector('text, .label');
        if (!shape || !lab) continue; const s = shape.getBoundingClientRect(), l = lab.getBoundingClientRect();
        if (l.width > 0 && (l.left < s.left - 2 || l.right > s.right + 2)) issues.push('label wider than shape: ' + (lab.textContent || '').trim().slice(0, 60));
      }
      for (const t of e.querySelectorAll('text')) { const r = t.getBoundingClientRect(); if (r.width && (r.left < bb.left - 1 || r.right > bb.right + 1 || r.top < bb.top - 1 || r.bottom > bb.bottom + 1)) issues.push('text outside the drawing: ' + (t.textContent || '').trim().slice(0, 60)); }
      const vb = (e.getAttribute('viewBox') || '').split(/\s+/).map(Number);
      return { ok: true, svg, w: bb.width, h: bb.height, issues, edges: e.querySelectorAll('.edgePaths path, path.flowchart-link, line.messageLine0, line.messageLine1, path.relation, .relation').length, vb }; } catch (e) { return { ok: false, err: String(e && e.message || e) }; } }, { id: 'm' + d.n, src });
  if (r.ok) { fs.writeFileSync(path.join(dir, d.name + '.svg'), r.svg); await p.locator('#o svg').screenshot({ path: path.join(dir, d.name + '.png') }); }
  res.push({ ...d, ok: r.ok, err: r.err, w: Math.round(r.w || 0), h: Math.round(r.h || 0), edges: r.edges, issues: r.issues || [] });
  console.log(d.name, r.ok ? `ok ${Math.round(r.w)}x${Math.round(r.h)} edges=${r.edges} issues=${r.issues.length}` + (r.issues.length ? ' :: ' + r.issues.slice(0,3).join(' | ') : '') : 'FAIL ' + r.err);
}
fs.writeFileSync(path.join(dir, 'result.json'), JSON.stringify({ mermaid: '12.4.1', blockedRequests: blocked, results: res }, null, 1));
await b.close(); console.log('blocked network requests:', blocked);
