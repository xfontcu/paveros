const puppeteer = require('puppeteer-core');
const path = require('path');

const EDGE = 'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe';
const URL = process.argv[2] || 'http://192.168.0.41:3001/';

// User agents reales actuales para probar comportamiento cross-browser
const UAs = {
  'Chrome 120 (Windows)':  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
  'Firefox 121 (Windows)': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:121.0) Gecko/20100101 Firefox/121.0',
  'Safari 17 (macOS)':     'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15',
  'Edge 120 (Windows)':    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36 Edg/120.0.0.0',
};

(async () => {
  const results = {};
  for (const [name, ua] of Object.entries(UAs)) {
    console.log(`\n=== ${name} ===`);
    const browser = await puppeteer.launch({
      executablePath: EDGE,
      headless: 'new',
      args: ['--no-sandbox', '--disable-gpu', '--disable-dev-shm-usage', '--incognito'],
    });
    const errors = [];
    const consoleErrs = [];
    try {
      const ctx = await browser.createBrowserContext();
      const page = await ctx.newPage();
      await page.setUserAgent(ua);
      await page.setViewport({width: 1280, height: 800});
      page.on('pageerror', err => errors.push(err.message));
      page.on('console', msg => { if (msg.type() === 'error') consoleErrs.push(msg.text()); });
      try {
        await page.goto(URL, {waitUntil: 'networkidle2', timeout: 25000});
      } catch (e) { errors.push('goto: '+e.message); }
      await new Promise(r => setTimeout(r, 3000));
      const loginVisible = await page.evaluate(() => !!document.querySelector('form input[type="password"], form input[name*="pass"]'));
      const bootLoaderGone = await page.evaluate(() => !document.getElementById('paver-boot-loader'));
      const title = await page.title();
      const rootText = await page.evaluate(() => document.getElementById('root')?.innerText?.slice(0,200) || '<empty>');
      results[name] = {loginVisible, bootLoaderGone, title, errors, consoleErrs: consoleErrs.filter(e => !e.includes('403') && !e.includes('Token de autent') && !e.includes('Failed to load resource')), rootText};
      console.log(`  login: ${loginVisible} | boot-loader-gone: ${bootLoaderGone} | title: ${title}`);
      if (errors.length) console.log(`  PAGE ERRORS: ${errors.join(' | ')}`);
      if (results[name].consoleErrs.length) console.log(`  CONSOLE ERRORS (no-403): ${results[name].consoleErrs.slice(0,3).join(' | ')}`);
      await ctx.close();
    } finally {
      await browser.close();
    }
  }
  console.log('\n=== RESUMEN ===');
  let pass = 0, fail = 0;
  for (const [name, r] of Object.entries(results)) {
    const ok = r.loginVisible && r.bootLoaderGone && r.errors.length === 0;
    console.log(`  ${ok ? '✅' : '❌'} ${name}: login=${r.loginVisible}, errors=${r.errors.length}, console=${r.consoleErrs.length}`);
    ok ? pass++ : fail++;
  }
  console.log(`\nTotal: ${pass} PASS / ${fail} FAIL`);
  process.exit(fail === 0 ? 0 : 1);
})().catch(e => { console.error('FATAL:', e); process.exit(2); });
