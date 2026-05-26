// Load testing k6 — PaverBD escenarios principales
// Ejecutar: k6 run --vus 50 --duration 60s testing/load/k6_scenarios.js
// Stress:   k6 run --vus 200 --duration 5m testing/load/k6_scenarios.js
// Smoke:    k6 run --vus 1 --iterations 5 testing/load/k6_scenarios.js

import http from 'k6/http';
import { check, sleep, group } from 'k6';
import { Rate, Trend } from 'k6/metrics';

const errorRate = new Rate('errors');
const apiLatency = new Trend('api_latency_ms');

const BASE = __ENV.BASE_URL || 'http://localhost:8002';
const TEST_EMAIL = __ENV.TEST_EMAIL || 'test@paver.es';
const TEST_PASSWORD = __ENV.TEST_PASSWORD || 'TestPassword123!';

export const options = {
  thresholds: {
    'http_req_duration{type:auth}':  ['p(95)<800'],
    'http_req_duration{type:read}':  ['p(95)<400'],
    'http_req_duration{type:write}': ['p(95)<1500'],
    'errors': ['rate<0.01'],   // <1% errores
    'http_req_failed': ['rate<0.02'],
  },
  scenarios: {
    constant_load: {
      executor: 'constant-vus',
      vus: parseInt(__ENV.VUS || '50'),
      duration: __ENV.DURATION || '60s',
    },
  },
};

function login() {
  const r = http.post(`${BASE}/api/v1/auth/login`,
    JSON.stringify({ email: TEST_EMAIL, password: TEST_PASSWORD }),
    { headers: { 'Content-Type': 'application/json' }, tags: { type: 'auth' } });
  check(r, { 'login 200': (x) => x.status === 200 });
  return r.json('access_token') || '';
}

export default function () {
  group('AUTH', () => {
    const token = login();
    if (!token) {
      errorRate.add(1);
      return;
    }
    const authHeaders = {
      'Authorization': `Bearer ${token}`,
      'Content-Type': 'application/json',
    };

    group('READ — Dashboard summary', () => {
      const r = http.get(`${BASE}/api/v1/dashboard/summary`,
        { headers: authHeaders, tags: { type: 'read' } });
      check(r, { 'dashboard 200': (x) => x.status === 200 });
      apiLatency.add(r.timings.duration);
    });

    group('READ — Dies list', () => {
      const r = http.get(`${BASE}/api/v1/dies?limit=50`,
        { headers: authHeaders, tags: { type: 'read' } });
      check(r, { 'dies 200': (x) => x.status === 200 });
      apiLatency.add(r.timings.duration);
    });

    group('READ — Machines', () => {
      const r = http.get(`${BASE}/api/v1/machines`,
        { headers: authHeaders, tags: { type: 'read' } });
      check(r, { 'machines 200': (x) => x.status === 200 });
    });

    group('READ — Companies (MDM)', () => {
      const r = http.get(`${BASE}/api/v1/companies`,
        { headers: authHeaders, tags: { type: 'read' } });
      check(r, { 'companies 200': (x) => x.status === 200 });
    });

    group('HEALTH', () => {
      const r = http.get(`${BASE}/healthz/workers`);
      check(r, { 'workers 200': (x) => x.status === 200 });
    });
  });

  sleep(Math.random() * 2);
}
