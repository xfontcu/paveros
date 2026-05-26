// Stress test específico de Operator Machine Sessions (camino crítico kiosko)
// Simula 30 operarios + 60 máquinas + heartbeats cada 30s
// Ejecutar: k6 run testing/load/k6_oms_stress.js

import http from 'k6/http';
import { check, sleep } from 'k6';
import { Rate } from 'k6/metrics';

const errorRate = new Rate('errors');
const BASE = __ENV.BASE_URL || 'http://localhost:8002';

export const options = {
  scenarios: {
    operators_kiosk: {
      executor: 'constant-arrival-rate',
      rate: 30,                  // 30 ops/sec
      timeUnit: '1s',
      duration: '2m',
      preAllocatedVUs: 50,
      maxVUs: 200,
    },
    heartbeats: {
      executor: 'constant-arrival-rate',
      rate: 60,                  // 60 hbs/sec (60 maquinas)
      timeUnit: '30s',
      duration: '2m',
      preAllocatedVUs: 50,
      maxVUs: 100,
    },
  },
  thresholds: {
    'http_req_duration{operation:checkin}':   ['p(95)<500'],
    'http_req_duration{operation:heartbeat}': ['p(95)<200'],
    'http_req_failed': ['rate<0.01'],
  },
};

export default function () {
  // Checkin OMS
  const checkin = http.post(`${BASE}/api/v1/oms/checkin`,
    JSON.stringify({
      operator_employee_code: `OP${Math.floor(Math.random() * 30)}`,
      machine_code: `M-${String(Math.floor(Math.random() * 60)).padStart(3, '0')}`,
    }),
    { headers: { 'Content-Type': 'application/json' }, tags: { operation: 'checkin' } }
  );
  check(checkin, { 'checkin OK': (x) => [200, 201, 401].includes(x.status) });
  errorRate.add(checkin.status >= 500);

  sleep(1);

  // Heartbeat
  const hb = http.post(`${BASE}/api/v1/oms/heartbeat`,
    JSON.stringify({ session_id: 'test-session', timestamp: new Date().toISOString() }),
    { headers: { 'Content-Type': 'application/json' }, tags: { operation: 'heartbeat' } }
  );
  check(hb, { 'heartbeat OK': (x) => [200, 202, 401].includes(x.status) });
}
