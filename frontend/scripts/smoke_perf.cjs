const puppeteer = require('puppeteer-core');
const EDGE = 'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe';
const URL = process.argv[2] || 'http://192.168.0.41:3001/';

(async () => {
  const browser = await puppeteer.launch({
    executablePath: EDGE,
    headless: 'new',
    args: ['--no-sandbox', '--disable-gpu'],
  });
  const page = await browser.newPage();
  const reqTimings = [];
  page.on('response', async resp => {
    try {
      const req = resp.request();
      const timing = req.timing();
      const start = timing?.requestTime || 0;
      const finish = timing?.responseEnd || 0;
      reqTimings.push({
        url: resp.url(),
        status: resp.status(),
        method: req.method(),
      });
    } catch {}
  });
  const t0 = Date.now();
  await page.goto(URL, {waitUntil: 'networkidle2', timeout: 60000});
  const tNav = Date.now() - t0;
  await new Promise(r => setTimeout(r, 5000));
  const tIdle = Date.now() - t0;

  const apiCalls = reqTimings.filter(r => r.url.includes('/api/'));
  const slow = [];
  // Medir endpoints individuales que la app llama al cargar
  for (const ep of ['/api/v1/auth/me', '/api/v1/companies', '/api/v1/departments']) {
    const t = Date.now();
    const resp = await page.evaluate(async (e) => {
      const r = await fetch(e, {credentials: 'include'});
      return {status: r.status};
    }, ep);
    slow.push({endpoint: ep, status: resp.status, ms: Date.now() - t});
  }

  console.log('=== PERF REPORT ===');
  console.log(`Navegación inicial (networkidle2): ${tNav}ms`);
  console.log(`Total con 5s idle: ${tIdle}ms`);
  console.log(`Requests totales: ${reqTimings.length}, API: ${apiCalls.length}`);
  console.log('\n--- Endpoints individuales (medidos AHORA) ---');
  slow.forEach(s => console.log(`  ${s.ms}ms  HTTP ${s.status}  ${s.endpoint}`));
  console.log('\n--- API calls observadas durante carga ---');
  apiCalls.slice(0, 15).forEach(r => console.log(`  HTTP ${r.status}  ${r.method} ${r.url}`));
  await browser.close();
})().catch(e => { console.error('FATAL:', e); process.exit(1); });
