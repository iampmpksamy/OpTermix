# System Map v2 build (rendered Mermaid diagrams)

`build.sh <work-dir>` rebuilds `design/system-map/system-map-v2.html` and `SYSTEM-MAP-v2.pdf` from the design documents. It closes blocker B3 of Milestone 11 (Mermaid rendering), approved by the owner on 2026-12-11 for design artifact generation only.

## What it uses

| Item | Value |
|---|---|
| Renderer | `mermaid` 12.4.1 (npm `latest` on 2026-12-11), MIT, source `https://github.com/mermaid-js/mermaid` |
| Tarball | `https://registry.npmjs.org/mermaid/-/mermaid-12.4.1.tgz`, 28,061,266 bytes |
| sha512 (registry `dist.integrity`, re-computed locally: match) | `8uCLCSeow+N6CrNzAB54lbNFipC1DOPXZeOTeSlfvJaNUohg0A9eebmJNxs4Ik/OyEDqmF2thvyCzkwkmNnTtg==` |
| sha1 (registry `dist.shasum`: match) | `989d060cb9715fed849a74ad550911519300fcc5` |
| sha256 (local) | `451500a73f3f24f6c973ba489dd12cdefa393511d14c3425037b5ba022a34dd6` |
| Registry signatures and provenance | `npm audit signatures` in a throw-away project outside the repository (2026-12-11): 116 packages with verified registry signatures, 48 with verified attestations, 0 invalid, 0 missing. mermaid 12.4.1 carries an SLSA v1 provenance attestation. |
| Browser | Google Chrome through the Playwright install of `web/` (already present; nothing installed) |

Only `package/dist/mermaid.min.js` is extracted from the tarball. No `npm install` runs for the build, nothing is installed globally, and no application dependency changes.

## Isolation

- The diagrams are rendered in a headless Chrome page that has no origin (`setContent`), with every non-`file:`/`data:` request aborted. The renderer reports the number of blocked requests (0 on 2026-12-11).
- Mermaid runs with `securityLevel: 'strict'` and `htmlLabels: false`, so labels are SVG text (no HTML, no scripts, no click handlers).
- The work directory is outside the repository; delete it after the build.

## Steps

1. `extract.py <repo> <dir>` writes every ```` ```mermaid ```` block of `design/**/*.md` to `NN-<file>-<k>.mmd` with `index.json` (source path and line).
2. `render.mjs <dir> <mermaid.min.js>` renders each block to `.svg` and `.png`, and checks every diagram: parse success, labels wider than their shape, text outside the drawing, number of connections. Results in `result.json`. The build stops if any diagram fails or has an issue.
3. `build_sysmap.py <repo> <dir>` writes the HTML. Every Mermaid block becomes its inline SVG (searchable text) with a caption naming the source line; an appendix shows every diagram on its own page (landscape for wide ones).
4. `topdf.mjs` prints the PDF (A4, CSS page sizes honoured).

Run it through `scripts/heavy.sh` on the homelab host:

```sh
scripts/heavy.sh 1200 design/system-map/build/build.sh "$HOME/.tmp/sysmap-build"
```
