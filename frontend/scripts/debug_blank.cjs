/* Debug pantalla blanca PaverBD frontend — captura errores consola + screenshot */
const { chromium } = require('@playwright/test');
(async () => {
  const browser = await chromium.launch({ headless: true });
  const ctx = await browser.newContext({ ignoreHTTPSErrors: true });
  const page = await ctx.newPage();
  const errors = [];
  const warnings = [];
  page.on('console', msg => {
    if (msg.type() === 'error') errors.push(`[CONSOLE ERROR] ${msg.text()}`);
    if (msg.type() === 'warning') warnings.push(`[WARN] ${msg.text()}`);
  });
  page.on('pageerror', err => errors.push(`[PAGE ERROR] ${err.message}\n${err.stack}`));
  page.on('requestfailed', req => errors.push(`[REQ FAIL] ${req.url()} - ${req.failure().errorText}`));
  page.on('response', resp => { if (resp.status() >= 400) errors.push(`[HTTP ${resp.status()}] ${resp.url()}`); });
  try {
    await page.goto('http://localhost:3002/', { waitUntil: 'networkidle', timeout: 20000 });
  } catch (e) {
    errors.push(`[GOTO] ${e.message}`);
  }
  await page.waitForTimeout(3000);
  const html = await page.content();
  const bodyText = await page.evaluate(() => document.body.innerText || '');
  await page.screenshot({ path: 'C:/Users/xfontcuberta/Temp/paverbd_blank.png', fullPage: true });
  console.log('=== ERRORES CONSOLA ===');
  errors.forEach(e => console.log(e));
  console.log('\n=== WARNINGS (5 primeros) ===');
  warnings.slice(0, 5).forEach(w => console.log(w));
  console.log('\n=== BODY TEXT (200 chars) ===');
  console.log(bodyText.substring(0, 200) || '(VACIO — pantalla blanca confirmada)');
  console.log('\n=== HTML body inicio ===');
  const bodyMatch = html.match(/<body[^>]*>([\s\S]{0,500})/);
  console.log(bodyMatch ? bodyMatch[1] : 'no body');
  await browser.close();
})();
