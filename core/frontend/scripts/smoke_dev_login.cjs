const puppeteer = require('puppeteer-core');
const fs = require('fs');
const path = require('path');

const OUT_DIR = 'C:\\Users\\xfontcuberta\\Temp';
const EDGE = 'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe';
const URL = 'http://127.0.0.1:3001/';

(async () => {
  const log = [];
  const consoleMsgs = [];
  const pageErrors = [];
  const reqFailed = [];
  const reqResponses = [];

  console.log('[smoke-dev-login] launching Edge headless');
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

    console.log(`[smoke-dev-login] navigating to ${URL}`);
    await page.goto(URL, { waitUntil: 'networkidle2', timeout: 30000 });

    // Wait for React to mount + system-mode fetch
    await new Promise(r => setTimeout(r, 5000));

    // Screenshot before
    await page.screenshot({ path: path.join(OUT_DIR, 'paver_dev_login_01_before.png') });

    // Find dev-login button "Entrar a PaverOS"
    const devButtonClicked = await page.evaluate(() => {
      const buttons = Array.from(document.querySelectorAll('button'));
      const target = buttons.find(b => b.textContent && b.textContent.includes('Entrar a PaverOS'));
      if (target) { target.click(); return true; }
      return false;
    });
    log.push(`Dev-login button found and clicked: ${devButtonClicked}`);

    if (!devButtonClicked) {
      console.log('[smoke-dev-login] FAILED: button "Entrar a PaverOS" not found');
      log.push('FAIL: button not found');
    } else {
      // Wait for navigation / SPA route change
      console.log('[smoke-dev-login] waiting 10s after click for login flow');
      await new Promise(r => setTimeout(r, 10000));

      // Screenshot after
      await page.screenshot({ path: path.join(OUT_DIR, 'paver_dev_login_02_after.png') });

      const currentUrl = page.url();
      const title = await page.title();
      const rootText = await page.evaluate(() => {
        const root = document.getElementById('root');
        return root ? root.innerText.slice(0, 1000) : '<no root>';
      });
      const bodyClass = await page.evaluate(() => document.body.className);

      log.push(`After click URL: ${currentUrl}`);
      log.push(`Title: ${title}`);
      log.push(`Body class: ${bodyClass}`);
      log.push(`Root innerText (first 1000 chars):`);
      log.push(rootText);

      // Check if user data in localStorage
      const userData = await page.evaluate(() => localStorage.getItem('paver_user'));
      log.push(`localStorage paver_user: ${userData ? userData.slice(0, 300) : '<empty>'}`);

      // Check for white screen (root empty or very small text)
      const hasContent = rootText.length > 50;
      log.push(`Has visible content: ${hasContent}`);
    }

  } finally {
    await browser.close();
  }

  console.log('=== DEV-LOGIN SMOKE RESULT ===');
  console.log(log.join('\n'));

  if (pageErrors.length) {
    console.log('\n=== PAGE ERRORS ===');
    pageErrors.forEach(e => console.log(`ERROR: ${e.message}\n${e.stack||''}`));
  }
  if (reqFailed.length) {
    console.log('\n=== FAILED REQUESTS ===');
    reqFailed.forEach(r => console.log(`${r.url} -> ${JSON.stringify(r.failure)}`));
  }
  if (reqResponses.length) {
    console.log('\n=== HTTP >= 400 ===');
    reqResponses.forEach(r => console.log(`${r.status} ${r.url}`));
  }

  fs.writeFileSync(path.join(OUT_DIR, 'paver_dev_login_report.txt'),
    log.join('\n')
    + '\n\n--- CONSOLE ---\n' + consoleMsgs.map(m => `[${m.type}] ${m.text}`).join('\n')
    + '\n\n--- PAGE ERRORS ---\n' + pageErrors.map(e => `${e.message}\n${e.stack||''}`).join('\n\n')
    + '\n\n--- FAILED REQUESTS ---\n' + reqFailed.map(r => `${r.url} -> ${JSON.stringify(r.failure)}`).join('\n')
    + '\n\n--- HTTP >=400 ---\n' + reqResponses.map(r => `${r.status} ${r.url}`).join('\n')
  );
})().catch(e => { console.error('FATAL:', e); process.exit(1); });
