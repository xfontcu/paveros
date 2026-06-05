const puppeteer = require('puppeteer-core');
const fs = require('fs');
const path = require('path');

const OUT_DIR = 'C:\\Users\\xfontcuberta\\Temp';
const EDGE = 'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe';
const URL = process.argv[2] || 'http://127.0.0.1:3001/';

(async () => {
  const log = [];
  const consoleMsgs = [];
  const pageErrors = [];
  const reqFailed = [];
  const reqResponses = [];

  console.log('[smoke] launching Edge headless via puppeteer-core');
  const browser = await puppeteer.launch({
    executablePath: EDGE,
    headless: 'new',
    args: ['--no-sandbox', '--disable-gpu', '--disable-dev-shm-usage'],
  });

  try {
    const page = await browser.newPage();
    await page.setViewport({ width: 1280, height: 800 });

    page.on('console', msg => consoleMsgs.push({type: msg.type(), text: msg.text()}));
    page.on('pageerror', err => pageErrors.push({message: err.message, stack: err.stack}));
    page.on('requestfailed', req => reqFailed.push({url: req.url(), failure: req.failure()}));
    page.on('response', resp => {
      if (resp.status() >= 400) reqResponses.push({url: resp.url(), status: resp.status()});
    });

    console.log(`[smoke] navigating to ${URL}`);
    const t0 = Date.now();
    try {
      await page.goto(URL, { waitUntil: 'networkidle2', timeout: 25000 });
    } catch (e) {
      log.push(`goto ERROR: ${e.message}`);
    }
    log.push(`navigation done in ${Date.now()-t0}ms`);

    // Wait extra 4s for React to mount / Auth restore
    await new Promise(r => setTimeout(r, 4000));

    // Screenshot
    const shotPath = path.join(OUT_DIR, 'paver_smoke.png');
    await page.screenshot({ path: shotPath, fullPage: false });
    log.push(`screenshot saved: ${shotPath}`);

    // DOM snapshot
    const html = await page.content();
    fs.writeFileSync(path.join(OUT_DIR, 'paver_smoke_dom.html'), html);
    log.push(`DOM size: ${html.length} bytes`);

    // Check if React mounted (boot loader still present == not mounted)
    const bootLoaderStill = await page.evaluate(() => !!document.getElementById('paver-boot-loader'));
    const bootErrorVisible = await page.evaluate(() => {
      const el = document.getElementById('paver-boot-error');
      return el && el.style.display !== 'none';
    });
    const rootText = await page.evaluate(() => document.getElementById('root')?.innerText?.slice(0, 500) || '<empty>');
    const title = await page.title();

    log.push(`title: ${title}`);
    log.push(`boot-loader still present: ${bootLoaderStill}`);
    log.push(`boot-error visible: ${bootErrorVisible}`);
    log.push(`root innerText (first 500 chars):\n${rootText}`);

    // Try to detect visible login form
    const hasLoginForm = await page.evaluate(() => !!document.querySelector('form input[type="password"], form input[name*="pass"]'));
    log.push(`login form visible: ${hasLoginForm}`);

  } finally {
    await browser.close();
  }

  console.log('=== SMOKE RESULT ===');
  console.log(log.join('\n'));
  if (consoleMsgs.length) {
    console.log('\n=== CONSOLE MESSAGES ===');
    consoleMsgs.forEach(m => console.log(`[${m.type}] ${m.text}`));
  }
  if (pageErrors.length) {
    console.log('\n=== PAGE ERRORS ===');
    pageErrors.forEach(e => console.log(`ERROR: ${e.message}\n${e.stack||''}`));
  }
  if (reqFailed.length) {
    console.log('\n=== FAILED REQUESTS ===');
    reqFailed.forEach(r => console.log(`${r.url} -> ${JSON.stringify(r.failure)}`));
  }
  if (reqResponses.length) {
    console.log('\n=== HTTP >= 400 RESPONSES ===');
    reqResponses.forEach(r => console.log(`${r.status} ${r.url}`));
  }

  fs.writeFileSync(path.join(OUT_DIR, 'paver_smoke_report.txt'),
    log.join('\n') + '\n\n--- CONSOLE ---\n' + consoleMsgs.map(m=>`[${m.type}] ${m.text}`).join('\n')
    + '\n\n--- PAGE ERRORS ---\n' + pageErrors.map(e=>e.message+'\n'+(e.stack||'')).join('\n\n')
    + '\n\n--- FAILED REQUESTS ---\n' + reqFailed.map(r=>`${r.url} -> ${JSON.stringify(r.failure)}`).join('\n')
    + '\n\n--- HTTP >=400 ---\n' + reqResponses.map(r=>`${r.status} ${r.url}`).join('\n')
  );
  console.log('\nReport: ' + path.join(OUT_DIR, 'paver_smoke_report.txt'));
})().catch(e => { console.error('FATAL:', e); process.exit(1); });
