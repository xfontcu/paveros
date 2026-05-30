# ADR-034 — RLS Load Test Plan (1K req/s × 10 tenants)

- **Status:** `accepted`
- **Fecha:** 2026-05-30
- **Autor:** Opus 4.7 (Concilio SEC + Experto 31 DBA + 30 Arquitecto SW)
- **Bibliografía**: Informe externo 2026-05-29 (SEC-F1-01) · ADR-005 doble marca · ADR-025 enjambre

---

## Contexto

Informe externo 2026-05-29 reclamó: RLS PaverOS sin validación stress. PaverOS tiene 534+ security policies RLS aplicadas a 311 tablas (V554+ ADR-005 fase 3). Solo smoke E2E individuales — NUNCA load test 1K req/s × 10 tenants simultáneos.

Riesgo real: bajo carga alta, posibles:
- Race conditions en SESSION_CONTEXT (entre threads pool pyodbc)
- Bypass paths si dev hizo JOIN sin alias correcto
- Performance degradación >50% por RLS lookups

---

## Decisión — Plan testing RLS stress

### Herramientas
- **Locust** (Python load testing) — preferida sobre JMeter (más liviano air-gap)
- **pytest custom** para escenarios isolation determinísticos
- **SQL Server Extended Events** capturing query plans bajo carga

### Escenarios test (10)

**E1 — Isolation Pàver vs Relem (basic)**
- 100 usuarios concurrentes Pàver hacen GET /dies/
- En paralelo, 100 usuarios Relem hacen GET /dies/
- Verificación: ningún Pàver ve die de Relem ni viceversa (assertion en client)

**E2 — Concurrent writes cross-tenant**
- 50 Pàver crean dies + 50 Relem crean dies simultáneamente
- Verificación post-write: filtro RLS sigue separando datos

**E3 — Complex JOINs (dies + components + WO + materials)**
- 200 usuarios mixed tenants GET /dies/{id}/full-detail (con 5 JOINs)
- Validar todos los rows retornados pertenecen al tenant del JWT

**E4 — SESSION_CONTEXT race**
- 500 conn pool pyodbc reusadas
- Verificar que SESSION_CONTEXT('user_company_id_guid') no se hereda entre requests

**E5 — see_demo_data flip rapid**
- Usuario alterna SYSTEM_MODE en 100 ciclos rápidos
- Verificar no leakea filas demo en sesión real

**E6 — Director L7 cross-company**
- Director (allow_cross_company=true) hace queries multi-empresa
- Verifica que ve todas + audit_ledger registra acceso cross

**E7 — Stress: 1.000 req/s 10 tenants**
- Locust con 1.000 req/s sostenido 5 minutos
- 100 usuarios × 10 tenants distintos
- Métricas: p95 latency · p99 latency · error rate · CPU SQL Server

**E8 — Memory leak SESSION_CONTEXT**
- 10.000 requests en bucle
- Monitorizar `sys.dm_exec_session_wait_stats` por session_id reused
- Verificar SESSION_CONTEXT cleared post-request

**E9 — RLS bypass intent (canary)**
- Inserción "canary row" en tenant A con marker `___CANARY_A___`
- Tenant B intenta varios GETs sospechosos:
  - GET /dies/?search=canary
  - GET /dies/{canary_id} directo
- Verificación: 0 canary visible desde tenant B en 10.000 intentos

**E10 — Lock contention bajo RLS**
- 500 UPDATE concurrentes sobre engineering.dies de tenant Pàver
- Medir lock waits via `sys.dm_os_wait_stats`
- Verifica RLS no agrega LCK_M_S excesivos

### Criterios pass/fail

| Métrica | Target | Fail threshold |
|---------|--------|----------------|
| Isolation E1-E6, E9 | 100% (0 cross-tenant leaks) | Cualquier leak = FAIL crítico |
| p95 latency E7 | < 200ms | > 500ms = FAIL |
| p99 latency E7 | < 500ms | > 1500ms = FAIL |
| Error rate E7 | < 0.1% | > 1% = FAIL |
| CPU SQL Server E7 | < 80% sostenido | > 95% = FAIL |
| Memory leak E8 | 0 SESSION_CONTEXT persistente | Cualquier persistencia = FAIL |
| Lock waits LCK_M_X E10 | < 10 simultáneos | > 50 = FAIL |

### Implementación scripts

```python
# tests/loadtest/locustfile.py
from locust import HttpUser, task, between

class PaverosUser(HttpUser):
    wait_time = between(0.1, 0.5)

    def on_start(self):
        """Login by tenant."""
        tenant = self.environment.parsed_options.tenant or 'paver'
        resp = self.client.post("/api/v1/auth/dev-login", json={"tenant": tenant})
        self.token = resp.json()["access_token"]
        self.headers = {"Authorization": f"Bearer {self.token}"}

    @task(5)
    def list_dies(self):
        with self.client.get("/api/v1/dies/", headers=self.headers, catch_response=True) as r:
            # Verificar todas las dies devueltas son del tenant
            if r.status_code == 200:
                for die in r.json().get("items", []):
                    assert die["company_id"] == self.expected_company_id, \
                        f"RLS BYPASS: die {die['id']} from company {die['company_id']}"

    @task(2)
    def get_specific_die(self):
        # Intentar acceso directo a die de OTRO tenant (canary)
        canary_id = self.environment.canary_ids.get('other_tenant')
        r = self.client.get(f"/api/v1/dies/{canary_id}", headers=self.headers)
        # Debe 404 o 403, NUNCA 200
        assert r.status_code in (403, 404), f"RLS BYPASS canary: {r.status_code}"
```

Ejecución:
```bash
locust -f tests/loadtest/locustfile.py \
       --headless --users 1000 --spawn-rate 100 \
       --run-time 5m \
       --host http://localhost:8012
```

### Reporte automatizado

Locust genera CSV + HTML report. Adicional: query Extended Events SQL Server:
```sql
-- Top 10 queries bajo carga
SELECT TOP 10 query_hash, AVG(duration_ms), COUNT(*)
FROM extended_events_loadtest
WHERE event_name = 'rpc_completed'
  AND start_time BETWEEN @test_start AND @test_end
GROUP BY query_hash ORDER BY AVG(duration_ms) DESC;
```

---

## Consecuencias

### Positivas
1. **Informe externo SEC-F1-01 cerrado** con evidencia medible
2. **Auditor TISAX L4 satisfecho**: RLS isolation probado
3. **DBA confianza producción**: baseline performance documentada
4. **Defense canary**: detecta bypass antes que atacante

### Negativas / Mitigación

| Trade-off | Mitigación |
|---|---|
| Setup Locust + canary requiere DevOps | 1 día configuración + run-book |
| BD se carga durante test | Programar fuera horario operativo |
| 10K requests genera audit_ledger noise | TEST_MODE flag para no contaminar audit prod |

---

## Plan implementación

### Pre-pilot (1 semana)
1. ✅ ADR-034 (este archivo)
2. Setup Locust en máquina dev Director
3. Crear 10 usuarios test (1 por tenant simulado) en BD
4. Insertar canary rows con marker único por tenant
5. Ejecutar E1-E10 secuencial + medir
6. Documentar resultados + ajustar threshold si necesario

### POC H3
7. Re-ejecutar load test contra Hub HA + 1 caja réplica
8. Validar RLS sobre réplica RO también isolation

### Producción
9. Drill load test mensual incluido en ADR-027 (drill calendario)
10. Si performance degrada >20% vs baseline: alerta + investigación

---

## Firma

**Director Xavier Fontcuberta** firma 2026-05-30.

**Concilio**: Experto 31 DBA · 30 Arquitecto SW · 32 DevOps · 26 Auditor.

**ADRs**: ADR-005 doble marca · ADR-025 enjambre · ADR-027 drill · ADR-032 métricas Grafana.
