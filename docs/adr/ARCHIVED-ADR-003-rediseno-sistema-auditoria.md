# ADR-003 — Rediseño del sistema de auditoría (canonicalización + 6 condiciones)

- **Status:** `superseded` — **REVOCADO 2026-05-15** por información incompleta detectada post-firma (ver bloque siguiente)
- **Firma textual original del Director (cita literal):** *"Firmo ADR-001 opción A, ADR-002, ADR-003 oleadas 1-4"*
- **Revocación textual del Director (cita literal sesión 2026-05-15):** *"sí, plan D"* (en respuesta a propuesta Opus de superseder ADR-003 sin reemplazo inmediato)
- **Supersede:** **PENDIENTE** — ADR-005 a redactar en próxima sesión tras exploración exhaustiva del corpus completo (BD_DECISIONES_ARQUITECTONICAS faltantes, legacy/126 archivos, ~25 tablas audit "olvidadas", sql_per_domain, código backend completo)
- **Fecha propuesta:** 2026-05-15
- **Autor(es):** Opus 4.7 (síntesis del Concilio formal — 1ª ronda 12 expertos técnicos + 2ª ronda 33 expertos no consultados)
- **Concilio convocado:** 45 expertos del corpus `V27_Concilio_Marcaje_Tiempos_45Expertos.md`. Resultado: **unanimidad entre los expertos cuya obsesión documentada aplica al caso** (no extrapolación de los 45 a fuerza, no votación inventada para los irrelevantes).
- **Drop / sunset date:** N/A — esta es decisión arquitectónica permanente, no transitoria.
- **Supersede:** N/A — primer ADR sobre sistema de auditoría.

> ⚠️ **REVOCADO el mismo día (2026-05-15)** por descubrimiento de información incompleta:
>
> - **`nexus.change_log` ya existe** desde 2026-03-20 como **canónica oficial documentada** en `BD_DECISIONES_ARQUITECTONICAS/AUDIT_TRAIL_ARCHITECTURE.md` (15-abril). Este ADR proponía crear `security.audit_ledger_canonical` que sería redundante.
> - **8ª tabla audit detectada** post-firma: `security.audit_trail` (usada por 6 archivos rrhh_*.py — confundida con la inexistente `security.audit_ledger`).
> - **~25 tablas audit "olvidadas"** detectadas en backend que mis Frentes C/D no encontraron (rls_audit_log, ddl_audit_log, cupula_audit_log, copilot_audit_log, component_lifecycle_log, etc.). Universo real es ~30+ tablas, no 6.
> - **Bifurcación documentación↔código** confirmada: `AuditMiddleware:139` hardcoded a `maintenance.audit_ledger` (95% del tráfico) en lugar de `nexus.change_log` (canónica documentada). Esquema documentado ≠ esquema real implementado.
>
> **Causa raíz del fallo del ADR-003**: yo (Opus) redacté el ADR sin explorar `BD_DECISIONES_ARQUITECTONICAS/` ni `production/docs/legacy/` previamente. Lección documentada como nueva norma operativa permanente: `feedback_explorar_corpus_existente.md` en memoria del agente.
>
> **Decisión correcta (Plan D)**: NO redactar ADR-005 inmediatamente con info incompleta — eso repetiría el patrón. Próxima sesión empezar con exploración exhaustiva del corpus completo, después redactar ADR-005 con propuesta arquitectónica completa (probable: refactorizar `nexus.change_log` con INSTEAD OF triggers + hash-chain + refactor AuditMiddleware + decisión sobre las ~30 tablas audit).
>
> **El contenido de este ADR-003 (6 dilemas + 6 condiciones + 16 deudas DT-AUDIT-XX) queda como referencia histórica del análisis preliminar — no implementar nada.**

---

## Contexto y problema

El sistema de auditoría de PaverBD/PaverOS es un caos arquitectónico documentado por 3 rounds del Concilio en sesiones 2026-05-15:

### A — 6 tablas de auditoría paralelas con DOS mecanismos de escritura desacoplados

| Tabla | Filas | Esquema | Append-only | Origen escritura |
|---|---|---|---|---|
| `dbo.audit_ledger` | 5.549.645 | 16 cols, hash-chain (`previous_hash`+`current_hash`), `schema_name` | NO | 614/628 triggers `tr_*_audit` (BD-side). 99.8% del volumen es `biometric_audit_log` |
| `dome_audit.audit_log` | 56.182 | 10 cols, sin hash, sin JSON, `affected_row_count` | NO | 681/683 triggers `trg_audit_*` (BD-side). **Write-only: cero consumidores** |
| `maintenance.audit_ledger` | 254 | 18 cols, IP + session_context + integrity_hash | **SÍ** (2 triggers `INSTEAD OF`: `TR_audit_append_only_update`, `TR_audit_no_delete`) | AuditMiddleware Python (con 6 bugs) |
| `dome_iam.audit_log` | 19 | 10 cols, IAM-specific | NO | 7 triggers; última escritura 2026-05-05 (abandonada) |
| `audit.audit_ledger` | 2 | 13 cols, polimórfico (`entity_type`+`entity_id`) | NO | 0 escritores; legado |
| `compliance.audit_ledger` | **0** | 10 cols con esquema limpio (`operation_type`, `changed_columns`) | NO | 0 escritores; pre-migración abandonada (creada 2026-05-10) |

Plus tabla relacionada: `maintenance.audit_ledger_archive` (archivado), `dome_sec.data_access_log` (probable destino correcto del endpoint `/access-log` zombie).

### B — AuditMiddleware Python con 6 bugs documentados

1. **CRÍTICO histórico (resuelto, datos perdidos)**: `varchar(10)` truncó `"SOFT_DELETE"` (11 chars) → todos los DELETEs de marzo 2026 fallaron silenciosamente
2. **CRÍTICO histórico (resuelto, datos perdidos)**: columna `record_id` no existía en versión intermedia → POSTs de mayo 2026 fallaron
3. **CRÍTICO PERMANENTE de seguridad**: filtro `if staff_id and company_id` (línea 110) **NO audita requests sin JWT válido**. Los fallos de auth — exactamente lo que más necesita auditarse — son lo único que NO se captura
4. **MODERADO**: `_extract_table_and_record` mal mapea rutas no estándar → 28 filas con `table_name='production'` y 10 con `'ai'` (fakes)
5. **MENOR**: no captura PATCH
6. **DISEÑO**: pool síncrono desde contexto async → contención latente

### C — Endpoint zombie `GET /api/v1/access-log` con 5 bugs

Lee de `nexus.audit_ledger` (tabla NO existe), string SQL sin prefijo `f` enviando `{rls_sql}` literal, docstring mal posicionado, patrón SQL injection latente, lógica `WHERE OR/AND` con precedencia rota que rompe RLS. **Código muerto** — nunca se ha invocado con éxito.

### D — Triple escritura desacoplada que no captura información útil

- BD-side dbo: 628 triggers, **solo 7 capturan JSON forense** (old_values/new_values). Los 621 restantes solo registran "alguien hizo INSERT en X" sin saber qué — auditoría sin valor forense en el 99% de casos
- BD-side dome_audit: 683 triggers, **NO capturan JSON nunca**, write-only sin lectores
- Backend Python middleware: 254 filas, 6 bugs

## Decision drivers

1. **Preferencia Director "perfección no velocidad / cero parches"** (memoria `feedback_perfection_paveros.md`)
2. **PaverBD/PaverOS está en desarrollo, no producción real** (memoria `project_paverbd_estado_real.md`) — sin presión operacional para soluciones rápidas
3. **Patrón formal del corpus** — `Caja08_GMAO_Biblia.md` sección 7 "Deudas Técnicas Documentadas" (DT-XXX | Descripción | Para versión)
4. **Jurisprudencia interna** — `security.notary_validations` (V238) como precedente exitoso de append-only + hash-chain (verificado en BD: 3 triggers + sp_verify_notary_chain)
5. **Infraestructura GDPR/RLS existente** — `security.gdpr_pseudo_salt`, `dbo.fn_gdpr_pseudo_id`, `dbo.fn_rls_filter_by_company_guid`, `security.sp_gdpr_anonymize_staff` (todos verificados existentes)
6. **Concilio formal** — 12+33 expertos consultados, unanimidad entre los relevantes, 6 condiciones críticas adicionales detectadas por la 2ª ronda

## Decisión

**Rediseño completo del sistema de auditoría según las sentencias del Concilio sobre 6 dilemas + 6 condiciones críticas.**

### Sentencia por dilema

| Dilema | Decisión |
|---|---|
| **1. Tabla canónica** | **Crear NUEVA `security.audit_ledger_canonical`** (Opción δ del debate). Combinar lo mejor de las 3 existentes (append-only de `maintenance` + hash-chain de `dbo` + esquema limpio de `compliance`) replicando el patrón de `security.notary_validations` (precedente verificado) |
| **2. Drops + archivo** | **DROP** `dome_audit.audit_log` + `dome_iam.audit_log` + `audit.audit_ledger`. **KEEP archivado** `dbo.audit_ledger` (5.5M filas con hash-chain) → migrar a `security.audit_ledger_archive` en formato Parquet+JSON schema (condición C). **KEEP** `maintenance.audit_ledger` como contexto operacional auxiliar del middleware Python. **REINIT** `compliance.audit_ledger` (vacía) puede dropearse o repurposarse |
| **3. Append-only** | **OBLIGATORIA en canónica** vía triggers `INSTEAD OF UPDATE` y `INSTEAD OF DELETE` (mismo patrón que `security.notary_validations`). Incluye **mecanismo de disputa** (condición A) — ver Condiciones |
| **4. Hash-chain** | **OBLIGATORIA SHA-256** en canónica. Implementación **asincrónica vía Service Broker** si benchmark da >3% latencia (condición B). Service Broker verificado habilitado (`is_broker_enabled=1`) |
| **5. Bug 3 AuditMiddleware** | **Auditar SIEMPRE** incluso requests sin JWT, con flag `is_authenticated TINYINT` (1=válido, 0=sin JWT, -1=inválido). Trigger automático que dispara alerta si `<= 0` |
| **6. Endpoint zombie `/api/v1/access-log`** | **ELIMINAR código completo**. Si algún cliente lo usa, redirigir a nuevo `GET /api/v1/audit` sobre canónica |

### Las 6 condiciones críticas del Concilio ampliado

| Cond | Origen | Decisión |
|---|---|---|
| **A — Tabla `audit_disputes`** | Exp. 31 RRHH | Append-only puro crea indefensión laboral si supervisor registra evento erróneo (operario no puede borrar). **Crear tabla `security.audit_disputes`** con FK a `security.audit_ledger_canonical` + flag `is_disputed BIT` en canónica + workflow de revisión. Patrón ya existente parcial en `phase_time_logs` (V357 dispute fields) — extender |
| **B — Hash asincrónico** | Exp. 4 DevOps | Si benchmark hash SHA-256 inline supera 3% de latencia en INSERTs, implementar via Service Broker (verificado habilitado) — hash calculado en background con retry, fila marcada `hash_pending=1` hasta cierre |
| **C — Archivo Parquet+JSON** | Exp. 23 Continuidad Digital | Antes de dropear los 5.5M de `dbo.audit_ledger`, exportar a Parquet + JSON schema en write-once storage. Garantiza legibilidad 50 años sin SQL Server |
| **D — Replicación global offline-capable** | Exp. 29 Extracomunitario | **Diferida a futura ADR**. El proyecto está en desarrollo sin plantas remotas activas; planificar pero no implementar ahora |
| **E — 4 campos ISA-95 en canónica** | Exp. 37 ISA-95 | `production_event_type`, `work_request_id`, `segment_response_id` + `entity_type`. Verificado: ya existen en `phase_time_logs` y `operator_machine_sessions` (V240) — replicar mismo contrato en canónica |
| **F — Verificación biométrica** | Exp. 44 Biometría | Roadmap de integración. Infraestructura ya existe (verificado: `security.biometric_signatures`, `dome_biometric.webauthn_keys`, `sp_verify_biometric_assertion`, etc.). Auditar `biometric_verification_id` en canónica + alertar si auth crítico no biométrico |

## Consecuencias

### Positivas

- **1 tabla canónica única** (no 6 paralelas) → fin de la fragmentación de auditoría
- **Append-only constitucional** garantizado por triggers `INSTEAD OF` (no convención)
- **Hash-chain SHA-256** → integridad criptográfica forense (defendible IATF/VDA 6.3)
- **Infraestructura GDPR/RLS reusada** (`fn_gdpr_pseudo_id`, `fn_rls_filter_by_company_guid`) → cero código duplicado
- **Bug 3 cerrado** → auditoría de intentos sin JWT (cierra agujero seguridad)
- **Código zombie eliminado** → menos superficie de bugs latentes
- **Mapeo ISA-95 desde día 1** → integración ERP futura sin retrabajos
- **Cierre de gap de gobierno G1** (carpeta ADR no existía antes de esta sesión)

### Negativas / Trade-offs

- **Trabajo significativo**: nueva tabla + ~10 triggers + Service Broker + workflow disputas + refactor middleware + DROPs de 3 tablas + 684 triggers + migración 5.5M filas a Parquet + cambios en backend (audit endpoint nuevo)
- **Riesgo durante migración**: 5.5M filas históricas con hash-chain pueden corromperse si la migración a Parquet falla. **Mitigación**: backup completo + checksum + plan rollback
- **Dependencia futura**: si Parquet se vuelve obsoleto en 50 años, tendremos que re-migrar. **Mitigación**: el formato es estándar abierto + JSON schema sirve como fallback
- **Service Broker añade complejidad operativa** si se usa hash asincrónico (configurar contracts, message types, queues)

### Deuda técnica generada (patrón Caja08 §7)

| Deuda | Descripción | Para versión destino |
|---|---|---|
| `DT-AUDIT-01` | DROP `dome_audit.audit_log` + 684 triggers `trg_audit_*` (write-only obsoleto) | V###_drop_dome_audit_after_archive |
| `DT-AUDIT-02` | DROP `dome_iam.audit_log` + 7 triggers (abandonada 2026-05-05) | V###_drop_dome_iam_audit |
| `DT-AUDIT-03` | DROP `audit.audit_ledger` (2 filas legado fantasma) | V###_drop_audit_legacy |
| `DT-AUDIT-04` | Migrar `dbo.audit_ledger` (5.5M filas) → `security.audit_ledger_archive` en Parquet+JSON | V###_archive_dbo_to_parquet |
| `DT-AUDIT-05` | Crear `security.audit_ledger_canonical` con triggers append-only + hash-chain | V###_create_canonical_audit |
| `DT-AUDIT-06` | Crear `security.audit_disputes` + flag `is_disputed` + workflow REST | V###_create_audit_disputes |
| `DT-AUDIT-07` | Refactor `app/middleware/audit.py` — fix bugs 3, 4, 5, 6; redirigir a canónica | sprint backend post-ADR-003 |
| `DT-AUDIT-08` | DELETE endpoint `/api/v1/access-log` + ruta `audit_portal.py:347-366` | sprint backend post-ADR-003 |
| `DT-AUDIT-09` | Replicación global offline-capable plantas extracomunitarias | **DIFERIDA** a ADR futura cuando haya planta remota activa |
| `DT-AUDIT-10` | Roadmap integración biométrica completa en canónica (verificación crítica) | sprint futuro post-DT-AUDIT-05 |
| `DT-AUDIT-11` | Refactor de los 9 triggers más críticos detectados en Frente B (4 patrones simultáneos): `tr_visi_sync_log_audit`, `tr_audit_ledger_audit`, `tr_component_lifecycle_log_audit`, `tr_machine_maintenance_log_audit`, `tr_phase_time_logs_audit`, 4 de quality.homologation_* | sprint inmediato post-ADR-003 |
| `DT-AUDIT-12` | Lote masivo: añadir `SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; GO` antes de `CREATE OR ALTER` para los **1277 triggers con QI=0**. Sin lógica funcional, refactor mecánico, validable con `OBJECTPROPERTY('ExecIsQuotedIdentOn')=1` | sprint mecánico |
| `DT-AUDIT-13` | Añadir `IF @@ROWCOUNT = 0 RETURN;` al inicio de los **633 triggers AFTER INSERT/UPDATE/DELETE** sin esa guarda. Validar previamente que no rompan auditoría legítima de UPDATEs sin filas afectadas (debe ser intencional) | sprint cuidadoso |
| `DT-AUDIT-14` | Convertir los **177 triggers en tablas audit/log mutables** a `INSTEAD OF UPDATE/DELETE` que bloqueen modificación. 52 tablas afectadas (ai, compliance, dbo, maintenance, quality). Equivale a aplicar el principio constitucional append-only a TODA la capa de auditoría, no solo a la canónica | sprint estructural |
| `DT-AUDIT-15` | Arreglar los **196 triggers con `CASE WHEN` sin `ELSE`** que asignan a variable usada en INSERT NOT NULL. Patrón fix: añadir `ELSE 'NOOP'` o, mejor, validar que `inserted`/`deleted` no estén vacíos antes del CASE | sprint cuidadoso |
| `DT-AUDIT-16` | Arreglar los **223 triggers con `record_id` hardcoded a 0**. Cada uno requiere extraer el id real de las filas afectadas vía `INSERT...SELECT FROM inserted UNION deleted`. Cierra el "auditoría inútil" sistémico (nadie sabe qué fila se modificó en el 99% de la BD) | sprint refactor |

> Cada DT-AUDIT-XX se materializa como migración separada para granularidad de rollback. NO mezclar en una sola V### gigante (lección de V378).
>
> **Hallazgo crítico Frente B (auditoría meta de 2030 triggers BD)**: el bug del trigger `tr_phase_time_logs_audit` que rompía el endpoint checkout NO era caso aislado. Es **patrón sistémico masivo**: 1277 triggers con QI=0, 633 sin guarda @@ROWCOUNT, 196 con CASE sin ELSE, 223 con record_id hardcoded, 177 audit/log mutables. **152 tablas tienen 100% de sus triggers vulnerables**. Esto eleva el alcance de ADR-003 de "consolidar 6 audit_ledger" a "rediseñar la capa de auditoría completa" — incluyendo los ~700 triggers que escriben a tablas audit fuera del scope original (ai, compliance, quality, etc.).

## Verificación / Compliance

Cuando este ADR pase a `accepted` e implementen las DT-AUDIT-XX:

- **Invariante INV-XXX1**: `security.audit_ledger_canonical` debe tener 2 triggers `INSTEAD OF` (UPDATE + DELETE) que devuelvan error
- **Invariante INV-XXX2**: cada fila de canónica debe tener `integrity_hash` no nulo + `previous_hash` que coincida con hash de fila anterior (validable via `security.sp_verify_canonical_chain` clonado de `sp_verify_notary_chain`)
- **Invariante INV-XXX3**: las tablas dropeadas (`dome_audit.audit_log`, `dome_iam.audit_log`, `audit.audit_ledger`) NO deben existir en `sys.tables`
- **Invariante INV-XXX4**: el endpoint `/api/v1/access-log` no debe existir en backend (verificar con grep)
- **Invariante INV-XXX5**: AuditMiddleware debe escribir filas con `is_authenticated IN (-1, 0, 1)` — todas presentes según muestreo
- **Invariante INV-XXX6**: 0 filas en `security.audit_ledger_canonical` con `production_event_type IS NULL` post-mapeo ISA-95

Smoke E2E post-implementación: ejecutar 3 endpoints (checkin/checkout/dispute) + verificar SSMS que la fila aparece en canónica con todos los campos esperados.

## Pros y cons de las opciones consideradas

### Opción α — `dbo.audit_ledger` como canónica
- ✅ Robusta (5.5M filas, hash-chain, schema_name, 8 índices)
- ✅ Cero migración inicial
- ❌ NO append-only → viola requisito constitucional IATF
- ❌ 99.8% del volumen es 1 sola tabla biométrica → no es realmente canónica general

### Opción β — `maintenance.audit_ledger` como canónica
- ✅ ÚNICA append-only verdadera (precedente correcto)
- ✅ Esquema rico (18 cols con IP, session_context, integrity_hash)
- ❌ Solo 254 filas → migrar 5.5M de dbo es trabajo grande
- ❌ Bugs históricos del middleware contaminaron el dataset

### Opción γ — `compliance.audit_ledger` como canónica
- ✅ Esquema limpio (operation_type, changed_columns) creado 2026-05-10
- ❌ Vacía (0 filas)
- ❌ Sin triggers, sin políticas, sin uso → riesgo de tabla zombie eternamente

### Opción δ — NUEVA `security.audit_ledger_canonical` (ELEGIDA)
- ✅ Combina append-only (β) + hash-chain (α) + esquema limpio (γ)
- ✅ Replica patrón verificado de `security.notary_validations`
- ✅ Reusa `fn_gdpr_pseudo_id` + `fn_rls_filter_by_company_guid` (cero código duplicado)
- ✅ Decisión "clean start" sin arrastrar deuda de las 3 anteriores
- ❌ Mayor trabajo inicial (crear todo + migrar 5.5M)
- ❌ Riesgo de migración (mitigado por backup + checksum + Parquet)

### Opción ε — dual canónica (operacional + compliance)
- ✅ Separación clara: operacional general vs regulatorio GDPR
- ❌ Reintroduce parte del problema "múltiples tablas" que queremos eliminar
- ❌ Sin caso de uso claro que justifique 2 tablas vs 1 con flag

## Más información

- **Sesión origen**: `session_2026_05_15_paverbd_v378_v380_pausa.md` (memoria Opus, adendum)
- **Informe ejecutivo previo**: `F:\PaverBD\memory\OPUS_INFORME_V378_V380_GOBIERNO_2026_05_15.md`
- **Bug-report del trigger checkout**: `F:\PaverBD\memory\BUG_REPORT_TRIGGER_AUDIT_2026_05_15.md`
- **V381 propuesto (NO aplicar)**: `F:\PaverBD\memory\V381_PROPUESTO_fix_trigger_audit_NO_APLICAR.sql` — relacionado pero ahora superseded conceptualmente por este ADR-003 (V381 era fix puntual; ADR-003 es rediseño que lo absorbe)
- **Patrón corpus aplicable**: `Caja08_GMAO_Biblia.md` sección 7 (Deudas Técnicas Documentadas) — usado en sección "Deuda técnica generada" arriba
- **Precedente patrón append-only + hash-chain**: `security.notary_validations` (V238 + 3 triggers) — replicar para canónica
- **Concilio 1ª ronda**: 12 expertos técnicos consultados (Arq BD, Ciberseguridad, IATF, Backend Dev, Auditor Forense, etc.) — unanimidad
- **Concilio 2ª ronda**: 33 expertos no consultados (RRHH, DevOps, Continuidad Digital, ISA-95, Biometría, etc.) — confirma unanimidad + añade 6 condiciones críticas
- **Nota sobre los 47 vs 45**: el corpus documenta 45 expertos formales. El "+2" (BD especialista + SecOps) son nominales sin rol documentado (gap G4 detectado en sesión)

## Próximos pasos

1. Director firma este ADR (cambia `status` de `proposed` a `accepted`)
2. Para cada DT-AUDIT-XX, redactar V### específica + dual check STAGING antes de PROD
3. Implementación por oleadas (orden sugerido):
   - **Oleada 1 (fundacional)**: DT-AUDIT-05 (canónica) + DT-AUDIT-06 (disputes)
   - **Oleada 2 (migración)**: DT-AUDIT-04 (archive Parquet) + DT-AUDIT-07 (refactor middleware)
   - **Oleada 3 (limpieza)**: DT-AUDIT-01/02/03 (drops) + DT-AUDIT-08 (eliminar endpoint zombie)
   - **Oleada 4 (saneamiento masivo, paralelizable)**:
     - DT-AUDIT-12 (lote QI=0, mecánico, ~1277 triggers en lotes de 50-100)
     - DT-AUDIT-11 (los 9 críticos top, prioritario por impacto similar al bug checkout)
     - DT-AUDIT-15 (CASE sin ELSE, 196 triggers, fix repetitivo)
     - DT-AUDIT-16 (record_id hardcoded, 223 triggers, auditoría útil al fin)
     - DT-AUDIT-13 (guarda ROWCOUNT, 633 triggers, validación caso a caso)
     - DT-AUDIT-14 (177 triggers audit mutables → INSTEAD OF, principio append-only universal)
   - **Diferidas**: DT-AUDIT-09 (replicación global cuando haya planta) + DT-AUDIT-10 (biometría profunda)
4. Actualizar Biblias V27 con el nuevo sistema audit como pilar constitucional (afecta IATF y VDA 6.3)
5. Auditoría meta cíclica: cada release ejecutar el script de Frente B y verificar que no aparecen triggers nuevos vulnerables a los 5 patrones
