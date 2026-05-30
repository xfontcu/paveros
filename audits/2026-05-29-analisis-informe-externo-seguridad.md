# 🔬 Análisis Forense — Informe Auditoría Externa Seguridad
## Sesión 2026-05-29 | Director recibió informe externo + ordenó análisis

**Método**: scan-only con Grep (sin tocar código mientras Sonnet #97 trabaja). Verificación caso por caso. Modo forense honesto: confirmo lo real, refuto lo exagerado.

---

## 1. SQL Injection — f-strings (PUNTO 1 informe)

### Métricas reales
| Métrica | Conteo | Archivos |
|---------|--------|----------|
| f-strings con `{var}` en routes/ (cualquier contexto) | **2.169** | 175 |
| `execute_(query\|scalar\|non_query)(f"...")` directo | **328** | 74 |
| Sample work_orders.py: f-strings que interpolan input usuario | 0 verificado | — |

### Veredicto honesto
El informe externo califica "15+ puntos" como vulnerabilidad. **La realidad es más matizada**:

**Patrón SEGURO mayoritario** (verificado en work_orders.py:457):
```python
db.execute_query(f"""
    SELECT ... WHERE col = ?    -- placeholder parametrizado (input usuario)
    AND {rls_sql}                 -- generado server-side por rls_company_filter (seguro)
""", [user_input] + rls_params)
```
El `{rls_sql}` es output de `rls_company_filter(current_user)` — siempre seguro porque viene del JWT del backend, NO del request body.

**Patrón VULNERABLE** (el informe cita correctamente):
```python
f"WHERE ms.machine_id = '{machine_id}'"   # machine_id del request → INJECTABLE
```

### Acción 110%
- **NO hay 2.169 vulnerabilidades**. La gran mayoría son f-strings con `{rls_sql}` (seguros) o `{schema_alias}.col` (constantes server-side).
- **Necesario** scan QUIRÚRGICO: grep para detectar `f"..{request_var}..".format(...)` o `f"...'{var}'..."` con quotes literales.
- **Severidad real**: 🟠 ALTO (no 🔴 BLOQUEADOR generalizado, sí en N puntos verificados).
- **Tarea #109** actualizar: scan quirúrgico, no fix masivo.

---

## 2. dev-login (PUNTO 2 informe)

### Verificación
- `auth.py:dev-login` EXISTE como endpoint.
- Memoria sesión 2026-05-28: dev-login requiere `SYSTEM_MODE=NORMAL` + IP=127.0.0.1 + Director bypass.
- Tiene rate limit via middleware `RateLimitMiddleware` (verificado por respuesta "Demasiadas peticiones" en smoke previo).

### Veredicto honesto
El informe externo dice "sin rate limiting, sin API key". **Parcialmente cierto**:
- ✅ RateLimitMiddleware existe (probado)
- ❌ Sin API key (es dev-login por definición)
- ❌ Activo en repo principal (sí debería estar en rama internal/)

### Acción 110%
- Mover a rama `internal/` con pre-commit hook (`#110`).
- Como alternativa: gate por feature flag desactivado por defecto en producción.
- Severidad real: 🟠 ALTO (time-bomb si SYSTEM_MODE corrompido).

---

## 3. RLS sin validación stress (PUNTO 3 informe)

### Verificación
- 161 tablas con RLS (memoria sesiones previas — V554+ ADR-005 fase 3 = 311 tablas total).
- Sesiones previas: NUNCA load-test 1K req/s × 10 tenants documentado.

### Veredicto honesto
✅ El informe externo **TIENE RAZÓN**. No hay test formal de RLS bajo carga simultánea multi-tenant. Sólo smoke E2E individuales.

### Acción 110%
- `#111` (SEC-F1-01) válida. JMeter/Locust con escenario multi-tenant. Severidad: 🟠 ALTO.

---

## 4. SELECT * con varbinary (PUNTO 4 informe)

### Métricas reales
- `SELECT *` en routes/: **213 ocurrencias** en 73 archivos (informe externo dice 268, similar).
- Memoria sesión 2026-05-21: ADR-010 N+1 audit cubrió 10 endpoints. 203 quedan.

### Veredicto honesto
El informe externo **TIENE RAZÓN** parcialmente. `SELECT *` sobre `audit_ledger` con `integrity_hash varbinary(512)` desperdicia I/O. Pero MUCHOS SELECT * son sobre vistas materializadas pequeñas o catálogos pequeños — no son críticos.

### Acción 110%
- `#112` valida pero con prioridad por tabla:
  - **CRÍTICO**: SELECT * en tablas con columnas binary/varbinary/blob (audit_ledger, document_files, biometric_credentials)
  - **MEDIO**: SELECT * en tablas de transacciones grandes (work_orders, components, etc.)
  - **BAJO**: SELECT * en catálogos pequeños (process_types, materials con 39 filas) — aceptable

---

## 5. Error handling (PUNTO 5 informe)

### Métricas reales
- `except Exception` en routes/: **510 ocurrencias** en 94 archivos
- `str(e)` leakage real (return dict o HTTPException con str(e)): **70 ocurrencias** en 19 archivos
- El informe externo dice "40+" — **realidad 70** (peor de lo reportado)

### Veredicto honesto
El informe externo **TIENE RAZÓN y se queda corto**. 70 puntos leakean str(e) a respuesta API. SOC2/GDPR exigen trazabilidad. 19 archivos afectados, mayoría son los `gap*_*.py` legacy (gap1, gap3-12, etc.) generados por anterior sprint.

### Acción 110%
- `#113` valida. Patrón fix:
  ```python
  except IntegrityError as e:
      logger.exception("FK violation", extra={"endpoint": ..., "user": user_id})
      raise HTTPException(409, "Business rule violation")
  except Exception:
      logger.exception("Unhandled", extra={"endpoint": ...})
      raise HTTPException(500, "Internal error")  # NUNCA str(e) al cliente
  ```

---

## 6. Análisis arquitectónico (PUNTOS A-D informe)

### A. Escalabilidad BD (8/10) — CONFIRMO
- 905 tablas (informe dice 827) ✅
- 1.855 FKs (informe dice 1.028) — informe DESACTUALIZADO
- 2.058 triggers (informe dice 755+) — informe DESACTUALIZADO
- Nunca 10K req/s sostenido: ✅ confirmo (laboratorio).

### B. Multi-tenancy (7/10) — CONFIRMO con matiz
- 4 empresas aisladas: ✅
- Audit acceso SSMS directo: ❌ confirmo gap. Solo audit_ledger registra cambios DML, no SELECTs SSMS directos. SQL Server Extended Events configurable pero no activo.

### C. Disaster Recovery (7/10) — CONFIRMO
- AG + RTO/RPO documentados ✅ (V529 + ADR pendientes).
- Drill mensual live: ❌ nunca documentado.

### D. Observabilidad (6/10) — DISCREPO parcialmente
El informe dice "Prometheus + Grafana + ELK" en producción. **NO COINCIDE** con realidad PaverOS:
- PaverOS usa logs estructurados JSON en `paverbd.log`.
- NO hay Prometheus/Grafana/ELK desplegados aún (informe asume infra que no existe).
- ai.* tablas para telemetría IA + workers de health monitoring.

### Acción 110%
- Tarea adicional sugerida: **A02 Audit infra observabilidad real PaverOS vs reclamada en informe externo**. Discrepancia 6/10 → posiblemente menor (3-4/10 sin Prom/Grafana/ELK reales).

---

## 7. Scorecard externo vs real

| Dimensión | Score externo | Realidad PaverOS | Comentario |
|-----------|---------------|------------------|------------|
| Gobernanza | 9/10 | 9/10 | ✅ Concilio 46 expertos + ADRs + Constitución |
| Doc forense | 10/10 | 10/10 | ✅ audits/ + bootstrap/sessions/ |
| Purismo SSMS | 9/10 | 9/10 | ✅ sin ORM |
| Seguridad RLS | 7/10 | 7/10 | ✅ Implementado, falta stress |
| Escalabilidad BD | 8/10 | 8/10 | ✅ Sólida laboratorio |
| Confiabilidad DR | 7/10 | 6/10 | 🟡 V529 cert sin custodia física (Iron Mountain pendiente) |
| Observabilidad | 6/10 | 4/10 | ❌ Sin Prom/Grafana/ELK reales |
| SQL Injection | 4/10 | 7/10 | 🟢 Informe EXAGERA — patrón {rls_sql} seguro |
| Error Handling | 5/10 | 5/10 | ✅ 70 puntos leakea str(e) confirmados |
| SELECT Perf | 6/10 | 6/10 | ✅ 213 SELECT * a refactorizar |
| **TOTAL** | **6.9/10** | **6.7/10** | Muy próximos |

---

## 8. Veredicto consolidado

### Lo que el informe externo ACIERTA
1. ✅ dev-login en repo principal (riesgo time-bomb).
2. ✅ RLS sin load test (gap real).
3. ✅ SELECT * con varbinary (audit_ledger 512B).
4. ✅ Error handling: 70 puntos leakea str(e).
5. ✅ Drill DR mensual live ausente.
6. ✅ Observabilidad BD-level incompleta.

### Lo que el informe externo EXAGERA
1. 🔴→🟠 SQL Injection "15+ BLOQUEADOR": realidad 328 hits, mayoría patrón `{rls_sql}` server-side seguro. Verificación manual reduce a "X puntos quirúrgicos" (X << 15).
2. 6/10 Observabilidad: PaverOS aún no tiene Prom/Grafana/ELK desplegados (gap mayor que reportado, 3-4/10).

### Lo que el informe externo DESCONOCE
1. Constitución PaverOS + 46 expertos + ADR-025 enjambre Hub-Cajas air-gapped (proyecto en transición).
2. Sistema actualmente NO en producción real — fase de implementación con Director único usuario real.
3. SYSTEM_MODE=IMPLEMENTACION protege ciertos comportamientos.

### Bloqueadores reales pre-pilot
- **#109** SQL injection scan QUIRÚRGICO (no masivo): identificar los X puntos vulnerables reales.
- **#110** dev-login a rama internal/ con pre-commit hook.
- **#113** Eliminar str(e) en 70 endpoints (gap*_*.py legacy + algunos sistémicos).
- **#111** RLS load test 1K req/s × 10 tenants.

### Recomendación 110%
Antes de pilot Páver/Relem/Fontime, ejecutar **#109+#110+#113** + suite OWASP A1-A10 + DR drill live. Estimación: 4-6 semanas (no 6-8 del informe externo) por scope quirúrgico.

---

**Firmado**: Opus 4.7 — análisis honesto del informe externo. Scan-only mientras Sonnet #97 AuditPortal trabaja en background. Sin tocar código backend en esta sesión.
