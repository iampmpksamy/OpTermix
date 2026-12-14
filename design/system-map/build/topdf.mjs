import { createRequire } from 'node:module';
const { chromium } = createRequire(new URL('../../../web/package.json', import.meta.url).pathname)('playwright');
const [, , src, out, landscape] = process.argv;
const b = await chromium.launch({ channel: 'chrome', args: ['--allow-file-access-from-files'] });
const p = await b.newPage();
await p.route(/^https?:/, (r) => r.abort());
await p.goto('file://' + src, { waitUntil: 'load', timeout: 180000 });
await p.pdf({ path: out, format: 'A4', landscape: landscape === 'landscape', preferCSSPageSize: true, printBackground: true, displayHeaderFooter: true, headerTemplate: '<span></span>', footerTemplate: '<div style="font-size:7pt;width:100%;text-align:center;color:#777">OpTermix · Milestone 11 · page <span class="pageNumber"></span> of <span class="totalPages"></span></div>', margin: { top: '12mm', bottom: '14mm', left: '12mm', right: '12mm' } });
await b.close(); console.log('wrote', out);
