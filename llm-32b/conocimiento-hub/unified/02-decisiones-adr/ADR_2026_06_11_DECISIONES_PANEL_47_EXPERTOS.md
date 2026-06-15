# ADR — DECISIONES PANEL 47 EXPERTOS (UNANIMIDAD)
**Fecha**: 2026-06-11 | **Autoridad**: Xavier Fontcuberta delegó explícitamente las 5 decisiones críticas al panel de 47 expertos con requisito de unanimidad y cumplimiento de todas las obsesiones.
**Método**: 3 portavoces (Grupos 1-3 / 4-6 / 7-10), votación independiente, síntesis por convergencia. **Resultado: UNANIMIDAD 47/47 en todas las decisiones (en sus variantes conformes).**

---

## DECISIONES FASE 4 (OPERACIONALES) — RESUELTAS

### D1 — RLS scope: **APROBADO** (47/47)
El predicado RLS queda con UNA dimensión: `user_company_id_guid`. Es decisión arquitectónica PERMANENTE, no simplificación temporal.
**Condiciones vinculantes**: (a) este ADR declara formalmente que `system_mode` e `is_active` son capa BACKEND, fuera del perímetro RLS — por diseño, no por omisión; (b) test automatizado de leakage cross-company en suite diaria (fail-closed: usuario REAL jamás recibe filas demo aunque backend falle); (c) inventario trimestral de principals con db_owner y justificación escrita de cada uno; (d) verificación no-regresión SSMS (`sys.partitions.rows` vs `COUNT(*)`) en muestra de las ~300 tablas RLS tras cualquier cambio.
**Obsesiones**: 1-2, 9-12, 16, 37, 40, 42-43.

### D2 — Audit threshold: **RECHAZADO lock inmediato → APROBADA variante baseline-first** (47/47)
NO se fija 50 rows/4h hoy. **Días 1-2/10: modo OBSERVE-ONLY** (alerta provisional solo-notificación, sin bloqueo) capturando baseline real. **Lock en Día 3-10** con valor = p95/p99 observado + margen 50%, versionado como migración (no config suelta) y documentado en ADR. La telemetría del periodo de observación se conserva como evidencia auditable (ISO 9001 9.1).
**Obsesiones**: 1, 5-7, 33, 36, 39, 41.

### D3 — Backup test windows: **APROBADA variante sin-outage** (47/47)
Aritmética decisiva: 99.9% uptime = 43 min/mes; 3 outages ×30min = 90 min → la propuesta original viola la obsesión 33. **Variante unánime**: Días 5/15/25 → `RESTORE VERIFYONLY` + restore completo a BD alterna `PaverBD_RESTORE_TEST` (CERO outage producción), cronometrado contra RTO 30 min, con verificación post-restore de hash-chain + conteos (dies=54, triggers≈2.043, perms). **UN simulacro de failover real al mes** (Día 25 o fin de semana) con ventana <30min anunciada 48h antes y plan de backout escrito. **Un test fallido = blocker P0** (FASE 4 se pausa). Lección fundante: backup POST-SOFTDELETE de 2KB — verificar existencia del .bak NO basta, hay que restaurar de verdad.
**Obsesiones**: 3-4, 8, 16, 33, 35-36, 38, 45.

### D4 — CPU/Memory thresholds: **RECHAZADO lock CPU>8% → APROBADA variante post-baseline** (47/47)
CPU>8% como lock se auto-sabotea: el propio REBUILD de índices (obsesión 34, el que dejó fragmentación en 1.16%) lo dispararía. **Variante unánime**: baseline Días 1-7/14 (cubriendo ciclo semanal + cargas M-2110 + batch RBAC), lock Día 8 con p95 + margen 50-100%, documentado y versionado. Provisional durante baseline: alerta solo-notificación a CPU>25% sostenido 15 min. Re-baseline trimestral escrito en este ADR.
**Obsesiones**: 1-2, 7, 33-34, 37, 39, 41.

### D5 — Email alertas: **RECHAZADO gmail-only permanente → APROBADA variante buzón operacional** (47/47)
Apuntar 30+ jobs a un Gmail personal es el parche canónico y un hallazgo seguro ISO 27001/SOC 2. **Variante unánime**: (1) crear DL/buzón operacional `alertas-paveros@` con Xavier como ÚNICO miembro hoy (coste cero, mismo efecto, arquitectura permanente) — transitorio aceptable: x.fontcu@gmail.com máximo 30 días con caducidad documentada; (2) **toda alerta crítica se escribe ADEMÁS en tabla de BD** (email = notificación, BD = verdad); (3) emails SIN datos de negocio (sin part numbers, clientes, GUIDs — confidencialidad Daimler/Bosch); (4) smoke test diario del pipeline de alertas (una alerta que no llega es indistinguible de "todo bien").
**Obsesiones**: 1, 7, 15-16, 33, 38, 45-46.

---

## DECISIONES FASE 3 (ESTRATÉGICAS) — RECOMENDACIÓN UNÁNIME

### E1 — Matriz RBAC 49 roles / 600+ perms: **APROBADA — BLOQUEANTE #1, EJECUTAR PRIMERO** (47/47)
RBAC=6 perms actual = sistema sin segregación de facto; cada día así es evidencia inválida para IATF. Condiciones: backup PRE-RBAC600 ✓ (POST-ESTADO-CANONICO sirve), batch en transacción única con rollback automático (verificar que el script real lo cumple, no asumirlo), verificación triple post-batch (conteo perms / segregación approve≠execute y write≠audit / 0 huérfanos / dome.admin solo ROL25), test de segregación como suite PERMANENTE no puntual.

### E2 — M-2110: **REAL obligatorio, simulación RECHAZADA como evidencia** (47/47)
Tras E1. Planos PDF = verdad, 0 data fabricada, trazabilidad documento→fila, todo con rastro en audit_ledger. La SIMULACIÓN queda aprobada SOLO para formación/demos/testing, etiquetada, jamás presentada a auditor (presentar demo como evidencia = fraude de certificación).

### E3 — Switchover STAGING→PRODUCTION: **APROBADO gate-based, D12 es objetivo NO compromiso** (47/47)
Gates innegociables: restore-tests PASS, RBAC operativo testeado, camino crítico REAL (auth/dies/BOM/lifecycle) fuera de los 210 endpoints HTTP 500, schema drift STAGING↔PRODUCTION cerrado, rollback del switchover ENSAYADO (no solo escrito), reinicio backend lo ejecuta el Director, ventana elegida por Xavier. Si un gate falla, la fecha desliza; la fecha nunca fuerza un gate.

### E4 — Auditor externo (TUV/DNV, €3K-5K): **APROBADO con secuencia** (47/47)
Iniciar contacto/selección YA (lead time 4-8 semanas), modalidad gap-analysis/pre-audit. Fecha de auditoría SOLO tras: FASE 4 completada con métricas + M-2110 REAL con ≥30 días evidencia + pre-auditoría interna PASS **verificada** (lección V754: anunciado ≠ verdadero). Gasto lo firma Xavier.

### E5 — Monitoreo: **Prometheus light APROBADO, ELK diferido** (47/47)
Retención ≥90 días para baselines; la retención 365d IATF vive en audit_ledger (BD), NO en Prometheus. ELK reevaluable post-certificación con ADR nuevo. Para 1 servidor+1 backend+1 frontend, ELK es un transatlántico para cruzar un río.

---

## SECUENCIA VINCULANTE (consenso de los 3 grupos)
**E1 (RBAC) → E2 (M-2110 REAL) → baselines D2/D4 → E3 (switchover por gates) → E4 (auditor externo)**
E1 no es una decisión más: es el prerequisito de las otras nueve.

## DOCTRINA TRANSVERSAL (firmada por los 47)
1. Lo no-verificado-tres-veces no existe (cicatrices: triggers=0, V754 fantasma, backup 2KB).
2. Patrón conforme: baseline → ADR → lock reversible → re-baseline periódico.
3. Email = notificación; BD = verdad; auditor externo = antídoto estructural al sesgo de auto-verificación.
4. Cada pieza nueva se documenta 1:1 en GrupoPaver para herencia de paverbd-unified:72b (obsesiones 46-47).
5. Los expertos votan; el Director decide — este ADR ejecuta la delegación explícita de Xavier (2026-06-11).

---

## ESTADO DE IMPLEMENTACIÓN (2026-06-11 23:30 UTC)

- **E1 RBAC**: ✅ EJECUTADA (V761: 369 perms, 49 roles, gates segregación PASS intra-transacción, verificación triple 3/3). Pre-checks salvaron 3 bugs del batch original (assigned_by uniqueidentifier, 15 permisos faltantes, role_codes truncados).
- **D1 RLS**: ✅ ADR formalizado + V762 aplicada al perímetro biométrico (fail-closed, clave user_company_id_guid, BLOCK predicates, test 4 escenarios con usuario sin bypass).
- **E2 M-2110**: ✅ BOM alineado con planos PDF (die/punch, posiciones reales, drawing_number=plano). Activo en modo REAL.
- **D3 doctrina backup**: ✅ aplicada hoy mismo — 3 backups con VERIFYONLY+CHECKSUM, corrupto 2KB cuarentenado.
- **BONUS mitocondrial**: V763 — fix sistémico de 196 triggers de auditoría vulnerables a crash por @op NULL (detectado en vivo durante E2).
- **SUITE FINAL**: 36/36 PASS ×2 pasadas + stack completo (backend healthy, nginx 443 sirviendo, proxy /api/v1 operativo).
- **Pendientes**: D2/D4 baselines (arrancan con FASE 4 Día 1), D5 DL (acción Xavier), E3 gates, E4 contacto auditor (acción Xavier), E5 Prometheus (FASE 4).
