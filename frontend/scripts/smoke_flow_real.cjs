const puppeteer = require('puppeteer-core');
const fs = require('fs');
const EDGE = 'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe';
const URL = process.argv[2] || 'http://192.168.0.41:3001/';
const OUT_DIR = 'C:\\Users\\xfontcuberta\\Temp';

(async () => {
  console.log(`[flow] navegando a ${URL}`);
  const browser = await puppeteer.launch({
    executablePath: EDGE,
    headless: 'new',
    args: ['--no-sandbox', '--disable-gpu'],
  });
  const page = await browser.newPage();
  await page.setViewport({width: 1280, height: 900});

  const apiHits = [];
  const pageErrors = [];
  page.on('pageerror', e => pageErrors.push(e.message));
  page.on('response', resp => {
    if (resp.url().includes('/api/')) {
      apiHits.push({url: resp.url(), status: resp.status(), method: resp.request().method(), ts: Date.now()});
    }
  });

  // === FASE 1: cargar página ===
  const t0 = Date.now();
  await page.goto(URL, {waitUntil: 'networkidle2', timeout: 30000});
  const tLoad = Date.now() - t0;
  console.log(`[FASE 1] Carga inicial networkidle2: ${tLoad}ms`);

  await page.screenshot({path: `${OUT_DIR}\\flow_1_login.png`});

  // === FASE 2: localizar botón "Acceso rapido (modo implementacion)" ===
  const buttons = await page.$$eval('button, a', els => els.map(el => ({text: (el.innerText || '').trim(), tag: el.tagName})));
  const accesoRapidoBtn = buttons.find(b => /acceso.{0,5}r[aá]pido/i.test(b.text) || /implementaci/i.test(b.text));
  console.log(`[FASE 2] Botón acceso rápido encontrado: ${accesoRapidoBtn ? JSON.stringify(accesoRapidoBtn) : 'NO ENCONTRADO'}`);
  if (!accesoRapidoBtn) {
    console.log('[botones disponibles en login]:');
    buttons.filter(b => b.text).forEach(b => console.log(`  - "${b.text}"`));
    await browser.close();
    return;
  }

  // === FASE 3: click el botón ===
  const clickTime = Date.now();
  console.log(`[FASE 3] Clicando botón "${accesoRapidoBtn.text}"...`);
  await page.evaluate((targetText) => {
    const els = Array.from(document.querySelectorAll('button, a'));
    const el = els.find(e => (e.innerText || '').trim() === targetText);
    if (el) el.click();
  }, accesoRapidoBtn.text);

  // Esperar 2s a que renderice modo implementación
  await new Promise(r => setTimeout(r, 2000));

  // === FASE 3b: click "Entrar a PaverBD" ===
  const entrarBtnTime = Date.now();
  console.log(`[FASE 3b] Clicando botón "Entrar a PaverBD"...`);
  await page.evaluate(() => {
    const els = Array.from(document.querySelectorAll('button, a'));
    const el = els.find(e => /Entrar.{0,5}PaverBD/i.test((e.innerText || '').trim()));
    if (el) el.click();
    else console.error('NO encontrado botón Entrar a PaverBD');
  });

  // === FASE 4: esperar dashboard (no más en /login) ===
  let dashboardLoaded = false;
  let firstChange = null;
  for (let i = 0; i < 60; i++) {
    const url = page.url();
    if (!url.includes('/login') || (await page.evaluate(() => document.body.innerText.length > 500))) {
      if (!firstChange) firstChange = Date.now() - entrarBtnTime;
      const text = await page.evaluate(() => document.body.innerText.slice(0, 300));
      if (text.length > 500 || (!/Iniciar Sesion|Email|Entrar a PaverBD/i.test(text))) {
        dashboardLoaded = true;
        break;
      }
    }
    await new Promise(r => setTimeout(r, 500));
  }
  const tDashboard = Date.now() - entrarBtnTime;
  console.log(`[FASE 4] URL tras click: ${page.url()}`);
  console.log(`[FASE 4] Tiempo hasta dashboard cargado: ${tDashboard}ms (primer cambio en ${firstChange}ms)`);
  console.log(`[FASE 4] Dashboard renderizado: ${dashboardLoaded}`);

  await page.screenshot({path: `${OUT_DIR}\\flow_2_dashboard.png`, fullPage: false});

  const rootText = await page.evaluate(() => document.body.innerText.slice(0, 800));
  console.log(`\n--- Body innerText (primeros 800 chars) ---\n${rootText}`);

  console.log(`\n=== API CALLS DURANTE FLUJO (${apiHits.length}) ===`);
  apiHits.forEach((h, i) => {
    const elapsedFromClick = h.ts - entrarBtnTime;
    console.log(`  [+${elapsedFromClick}ms] HTTP ${h.status} ${h.method} ${h.url}`);
  });

  if (pageErrors.length) {
    console.log(`\n=== PAGE ERRORS (${pageErrors.length}) ===`);
    pageErrors.forEach(e => console.log(`  ${e}`));
  }

  console.log(`\n=== RESUMEN ===`);
  console.log(`  Carga inicial:       ${tLoad}ms`);
  console.log(`  Click → primer cambio: ${firstChange}ms`);
  console.log(`  Click → dashboard:   ${tDashboard}ms`);
  console.log(`  API hits totales:    ${apiHits.length}`);
  console.log(`  Errores JS:          ${pageErrors.length}`);

  await browser.close();
})().catch(e => { console.error('FATAL:', e); process.exit(1); });
