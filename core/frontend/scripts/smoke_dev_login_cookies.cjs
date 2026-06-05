const puppeteer = require('puppeteer-core');

const EDGE = 'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe';
const URL = 'http://127.0.0.1:3001/';

(async () => {
  const browser = await puppeteer.launch({
    executablePath: EDGE,
    headless: 'new',
    args: ['--no-sandbox', '--disable-gpu', '--disable-dev-shm-usage'],
  });

  try {
    const page = await browser.newPage();
    await page.setViewport({ width: 1280, height: 800 });

    // Capture all responses with their Set-Cookie headers
    const setCookieEvents = [];
    page.on('response', async resp => {
      const headers = resp.headers();
      const setCookie = headers['set-cookie'];
      if (setCookie) {
        setCookieEvents.push({
          url: resp.url(),
          status: resp.status(),
          setCookie: setCookie.split(/\n+/),
        });
      }
    });

    // Capture all requests with their Cookie headers
    const cookieReqs = [];
    page.on('request', req => {
      const headers = req.headers();
      if (headers['cookie']) {
        cookieReqs.push({ url: req.url(), cookie: headers['cookie'] });
      }
    });

    console.log('--- 1. Initial navigation ---');
    await page.goto(URL, { waitUntil: 'domcontentloaded', timeout: 30000 });
    await new Promise(r => setTimeout(r, 6000));

    console.log('--- 2. Cookies BEFORE dev-login ---');
    let cookies = await page.cookies();
    console.log(JSON.stringify(cookies, null, 2));

    console.log('--- 3. Click "Entrar a PaverOS" ---');
    const clicked = await page.evaluate(() => {
      const buttons = Array.from(document.querySelectorAll('button'));
      const target = buttons.find(b => b.textContent && b.textContent.includes('Entrar a PaverOS'));
      if (target) { target.click(); return true; }
      return false;
    });
    console.log('Clicked:', clicked);

    await new Promise(r => setTimeout(r, 8000));

    console.log('--- 4. Cookies AFTER dev-login ---');
    cookies = await page.cookies();
    console.log(JSON.stringify(cookies, null, 2));

    console.log('--- 5. All Set-Cookie events captured ---');
    setCookieEvents.forEach((e, i) => {
      console.log(`[${i}] ${e.status} ${e.url}`);
      e.setCookie.forEach(c => console.log(`     Set-Cookie: ${c}`));
    });

    console.log('--- 6. All requests that SENT Cookie header ---');
    cookieReqs.forEach((r, i) => {
      console.log(`[${i}] ${r.url}  → Cookie: ${r.cookie.slice(0, 200)}`);
    });

    console.log('--- 7. Manual GET /auth/me with current cookies ---');
    const meResp = await page.evaluate(async () => {
      try {
        const r = await fetch('/api/v1/auth/me', { credentials: 'include' });
        const text = await r.text();
        return { status: r.status, body: text.slice(0, 300), headers: [...r.headers.entries()] };
      } catch (e) { return { error: String(e) }; }
    });
    console.log(JSON.stringify(meResp, null, 2));

  } finally {
    await browser.close();
  }
})().catch(e => { console.error('FATAL:', e); process.exit(1); });
