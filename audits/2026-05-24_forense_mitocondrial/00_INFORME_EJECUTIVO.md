# INFORME EJECUTIVO — FORENSE MITOCONDRIAL DESTRUCTIVO PaverBD
**Fecha:** 2026-05-24
**Auditor:** Claude Opus 4.7 + 8 forenses paralelos (Opus×4 + Sonnet×4)
**Alcance:** 77 schemas / 842 tablas / 1.792 FK / 2.047 triggers / 3.756 índices / 398 RLS predicates / 314 vistas / 242 procs / 2.454 CHECK constraints
**Modo:** destructivo · mitocondrial · sin parches
**SYSTEM_MODE:** NORMAL desde 2026-05-23

---

## 0. Mini-dictamen Concilio (consolidado de los 8 forenses)

> *"La BD respira en SYSTEM_MODE=NORMAL pero con dos órganos vitales apagados:
> el **Service Broker** (sistema nervioso reactivo) y el **RCSI** (control de concurrencia).
> A nivel celular hay 5 audit_ledger divergentes (5 mitocondrias compitiendo por la verdad),
> 102 logins zombie heredados de un pen-test no limpiado,
> y los motores de cálculo del negocio (OEE, CHR, Cpk, PGC2007) viven dispersos en 3+
> implementaciones con fórmulas que NO coinciden.
> No se trata de bugs aislados. Es **deuda celular sistémica** — la BD se autovalida en 65/65
> invariantes estructurales, pero ningún invariante mide la **coherencia semántica del negocio**.
> Eso es lo que esta auditoría destapa."*

**Veredicto Concilio (45 firmas):**
- **NO es BD perfecta.** Es BD perfecta-en-forma + imperfecta-en-función.
- **Bloquea avanzar a multi-empresa real** (Relem/Fontime) hasta cerrar P0-1 a P0-8.
- **Compatible con Director Pàver solo** porque hay 1 tenant operativo. El día que entre el segundo, las grietas estallan.

---

## 1. Top 20 hallazgos P0 ordenados por daño residual

| # | Hallazgo | Forense | Daño si no se trata | Coste fix | Prioridad |
|---|---|---|---|---|---|
| **P0-01** | Service Broker `is_broker_enabled=0` → 633 triggers dispararon al vacío, IA-Observabilidad muerta, `nexus.event_bus` con 69 eventos totales | F3,F6,F7,F8 | Pilar IA-Observabilidad inerte. ADR-008.1 violado. | 1 ALTER DATABASE | 🔴 24h |
| **P0-02** | RCSI OFF + Snapshot Isolation OFF + 2047 triggers | F2,F6 | Deadlocks inminentes bajo carga real (primer operario serio). WRITELOG ya 952ms/26k tasks | 1 ALTER DATABASE | 🔴 24h |
| **P0-03** | `audit_ledger` 103 GB sin compresión + 79 índices nunca usados (1.645 MB write amplification por cada INSERT) | F2 | I/O patológico. 85 GB ahorrables con PAGE compression | REBUILD WITH (DATA_COMPRESSION=PAGE) | 🔴 24h |
| **P0-04** | 5 `audit_ledger` divergentes (`dbo`, `audit`, `maintenance`, `compliance`, `dome_audit`); solo `dbo.audit_ledger` tiene hash chain real; NINGUNO usa SQL 2022 Ledger Tables | F1,F3,F4 | Pista forense partida. Inmutabilidad depende de 4 triggers que sysadmin desactiva con 1 línea | ADR-020 + migración consolidación | 🔴 1 sprint |
| **P0-05** | 102 SQL_LOGIN zombie `attacker_0..99` + `sonnet_impl/prod` con db_datareader+writer (creados 2026-03-28 14:53, pen-test sin cleanup) | F4 | Vector de ataque. Mitigado por LoginMode=Windows-Only pero **superficie** | DROP LOGIN ×104 con audit previa | 🔴 24h |
| **P0-06** | `dome_sec.admin_credentials` hashes 39-50 chars (NO bcrypt) + 2 hashes únicos para 4 cuentas + `resilience_tokens` con tokens `AAAA…64`/`BBBB…64`/`CCCC…64` activos | F4 | Backdoor administrativa con credenciales débiles. `is_revoked=0` | Revocar + reescribir con bcrypt $2b$12$ | 🔴 24h |
| **P0-07** | `PaverBD_Hourly_LogBackup` y `PaverBD_Daily_Backup` apuntan a ruta muerta `F:\PaverBD\backups\` (post Big-Bang ADR-002) — 25 fallos / 7 días silenciosos | F6 | Si necesitas restore mañana → **no hay log backup oficial via SQL Agent**. Task Scheduler sí backup PERO desincronizado. | UPDATE step command path | 🔴 24h |
| **P0-08** | OEE calculado en 3 tablas + 5 vistas + 3 procs con **fórmulas divergentes**. Vista `v_holding_oee_summary` que el Director consulta NO calcula OEE — solo cuenta machines | F8 | Decisiones tomadas con métricas falsas | ADR-019 motor `calc.oee` único | 🔴 1 sprint |
| **P0-09** | CHR (Coste Hora Real) en 7 vistas con fórmulas distintas. Mismos staff → CHR diferente según vista. `v_chr_dinamico` hardcodea SS=32% y 1750h/año | F8 | Costing del Director incorrecto. Tarifa 47.54€/h no se propaga consistentemente | ADR-019 motor `calc.chr` único | 🔴 1 sprint |
| **P0-10** | **0 BLOCK predicates** en toda la BD (398 RLS = 100% FILTER). Cross-tenant INSERT/UPDATE NO bloqueado | F3 | Leak constitucional staff↔caja↔cúpula. Multi-tenant Pàver/Relem/Fontime comprometido | ALTER SECURITY POLICY ADD BLOCK PREDICATE | 🔴 1 sprint |
| **P0-11** | `fn_rls_staff_filter` retorna 1 (visible) cuando `SESSION_CONTEXT IS NULL` → tenant leak para sqlcmd/Power BI/jobs/cualquier auth no aplicada | F3 | Cualquier conexión sin app_user_id ve TODO | Reescribir predicate function fail-closed | 🔴 24h |
| **P0-12** | 901 defaults `GETDATE()` (local) coexisten con 501 `SYSUTCDATETIME()`. `audit_ledger` (5.5M rows) firma con local time — incompatible IATF 7.5.3.2 y GDPR art. 32 | F1 | Pista temporal forense corrupta cuando cambia DST | Migración masiva DEFAULT → SYSUTCDATETIME() | 🔴 1 sprint |
| **P0-13** | V64 Smart Coding fragmentado: `position_code` en 4 tipos (`char(4)/varchar(4)/varchar(10)/varchar(20)`), `revision_code` en 3 tipos | F1 | Joins cross-dominio rotos por implicit convert. Viola Manual MDCT v6.3 (contrato proveedores) | ALTER COLUMN unificación a `varchar(20)` + check shape | 🔴 1 sprint |
| **P0-14** | 167 tablas permiten `company_id NULL` (30 con datos en prod). `audit_ledger` 5.5M rows sin enforce tenant | F1 | RLS multi-tenant arrancando del tenant nulo | NOT NULL + FK + default por contexto | 🔴 1 sprint |
| **P0-15** | 2044/2047 triggers (99.85%) sin `SET XACT_ABORT ON` + 372 sin `SET NOCOUNT ON` + 1380 UPDATE sin `UPDATE()` guard | F3 | Tx fantasma abierta tras error parcial → pool watchdog ADR-011 detecta zombies. Causa raíz que no se ha cerrado | Batch ALTER TRIGGER masivo + invariante INV-TRG-XACT | 🔴 1 sprint |
| **P0-16** | 8 logins sysadmin además del Director (incluye `l_certSignSmDetach`, `l_certSignPolyBaseAuthorize`) | F3 | RLS no aplica a sysadmin. Viola ADR-009 Director único | Auditar uso real → REVOKE sysadmin a quien no lo necesite | 🔴 1 sprint |
| **P0-17** | CHECK constraint sabotea `sp_update_statistics` desde 2026-05-17 (espera `'STATISTICS_UPDATE'`, el SP inserta `'statistics'`). Job `PaverBD_Daily_Maintenance` 4 fallos | F6 | Estadísticas obsoletas → planes degradados progresivamente | Fix CHECK o fix string en proc | 🔴 24h |
| **P0-18** | PGC2007 contabilidad sin motor: 0 procs en `accounting/fiscal/banking/sage`. `asiento`/`plan_cuentas`/`modelo_303` vacíos. `sage_pending_exports` recibe rows que nadie reconcilia | F8 | Contabilidad muerta. Imposible cerrar mes contable. Sage divergerá | ADR-021 motor `calc.accounting` + workers | 🔴 1 sprint |
| **P0-19** | `dbo.v_os_etc_passwd` expone 78 staff (id+code+nombre+email+dept) — vista metafórica `/etc/passwd` posible bypass RLS | F4 | Filtración masiva PII via vista no-RLS-aware | DROP VIEW + investigar quién la creó | 🔴 24h |
| **P0-20** | 0 columnas Always Encrypted. Toda PII depende de TDE+DDM (bypasseable por sysadmin/db_owner). Backups SIN cifrar (encryptor_type=NULL en 20/20). Certificado TDE expira 2027-03-21 sin alerta | F4 | Backup robado = base entera leída. Plus expiry certificado en 301 días | CMK+CEK PII core + BACKUP WITH ENCRYPTION + job alerta expiry | 🟠 1 mes |

---

## 2. Hallazgos P1 destacados (40 totales)

- **F2-P1**: 30+ pares de índices duplicados/prefijo en hot tables (manufacturing_orders, die_components, phase_time_logs)
- **F2-P1**: 424 filtered indexes con usage stats NULL — nunca evaluados por optimizador
- **F3-P1**: 13 triggers usan CURSOR (bloqueante pipeline VISI 3455 bodies = ~100s estimados)
- **F3-P1**: `audit_ledger` PK `uniqueidentifier` con `newid()` puro (no SEQUENTIAL) → fragmentación constante del propio ledger forense
- **F3-P1**: Particionado `audit_ledger` desbalanceado: partition 17 = 99% de 5.55M rows. Sliding window nunca rodó
- **F4-P1**: `box00_adn.staff` 40 filas bcrypt OK pero **3 hashes únicos** (14+ staff comparten password)
- **F4-P1**: `guest` user enabled en PaverBD
- **F4-P1**: 78 staff con `is_anonymized=0` — ADR-005 doble marca seed/demo NO aplicada
- **F5-P1**: 242/242 procs con prefijo `sp_` (100%) → overhead resolución master en cada EXEC
- **F5-P1**: 18 scalar UDFs `is_inlineable=0`. La peor: `dome_iam.fn_validate_token` en CADA request autenticado
- **F5-P1**: 631 triggers con `uses_quoted_identifier=0` (legado ADR-008.2)
- **F6-P1**: MAXDOP=12 + Cost Threshold=5 → 1.5M ms CXCONSUMER + 387K ms CXPACKET. OLTP con paralelismo agresivo
- **F6-P1**: 4 jobs ENABLED sin schedule (Index_Maintenance, Integrity_Check, Log_Cleanup, Update_Statistics)
- **F6-P1**: Sin HA/DR — 0 AlwaysOn AG, 0 mirroring. SPOF total. RPO=15min, RTO=horas
- **F7-P1**: 5 modelos predictivos sin 1 sola predicción (`ai.predictions=0`)
- **F7-P1**: Vector DB / embeddings AUSENTES (modelo `paverbd-embedding:latest` sin tabla destino)
- **F8-P1**: Cmk (consigna IATF) tiene tabla pero CERO motor
- **F8-P1**: 38 computed cols NOT persisted incluyendo `die_budgets.total_eur` y `commercial.invoices.total_eur`
- **F8-P1**: MRP/CRP/APS inexistente — production planning sin motor
- **F8-P1**: ROP/EOQ/ABC/XYZ ausentes — recambios Fase 1 "completa" sin planning

---

## 3. Diagnóstico mitocondrial — síntesis por orgánulo

| Orgánulo celular | Estado | Problema raíz |
|---|---|---|
| **Núcleo (schemas/tablas)** | 🟡 Forma OK, función desperdigada | 5 audit_ledger, 167 tablas company_id NULL, V64 fragmentado |
| **Ribosomas (triggers)** | 🔴 Inflación + sin protecciones | 2047 triggers, 99.85% sin XACT_ABORT, 633 dependen de broker apagado |
| **Mitocondrias (motores cálculo)** | 🔴 Múltiples + divergentes | OEE×3 fórmulas, CHR×7 fórmulas, Cpk×5 sitios, PGC2007 vacío |
| **Membrana (RLS)** | 🟠 Permeable | 0 BLOCK predicates, fn_rls fail-open, 27 tablas company_id sin policy |
| **Sistema nervioso (Service Broker)** | 🔴 Apagado | is_broker_enabled=0, IA-Observabilidad inerte |
| **Citoesqueleto (índices)** | 🟠 Bloated | 321 nunca usados, 30 duplicados, 0 compresión audit_ledger |
| **Lisosomas (audit_ledger)** | 🟠 Fragmentado | 5 ledgers paralelos, 1 con hash chain, 0 Ledger Tables 2022 |
| **Pared celular (seguridad)** | 🟠 Agujereada | 102 logins zombie, 8 sysadmin extra, credenciales débiles, tokens AAAA |
| **Sinapsis (concurrencia)** | 🔴 RCSI OFF | Lectores bloquean escritores, primer operario serio = deadlocks |
| **ADN (computed/UDFs)** | 🟡 Mal expresado | 38 computed NOT persisted, 18 UDFs no inlineables |

---

## 4. IA local — diagnóstico y palanca 10×

**Estado actual (forense F7):**
- 8 modelos Ollama en disco (`F:/PaverOS/ai/ollama/`) — solo 2 precargados (qwen-coder, paverbd-experts). ADR-012 dice 8.
- 28 tablas `ai.*` + 25 `nexus.*` cableadas, **pero broker OFF = bus inerte**.
- 9 paverbd-experts en estado `novice` (0 interactions reales, 0 corrections, 0 successful predictions)
- 5 modelos predictivos registrados → **0 predicciones**
- Vector DB AUSENTE (memoria del 2026-05-16 lo señaló, sigue sin hacerse)
- HITL loop inerte (2 proposal_approvals seed de marzo)
- Auto-crítica F7: Claude (yo) llevo 8 sesiones de mayo SIN escribir en `ai.user_memory` ni alimentar al alumno

**Oportunidades 10× (top 10 priorizadas, ver F7 detalle):**

| # | Oportunidad | Modelo Ollama | Datos necesarios | KPI medible |
|---|---|---|---|---|
| O-01 | Worker nocturno: dropa índices nunca usados detectados por DMV | qwen2.5-coder | sys.dm_db_index_usage_stats baseline | 1.652 MB recuperados |
| O-02 | Batch fix XACT_ABORT en 2044 triggers (ALTER TRIGGER generado) | codestral | sys.sql_modules + plantilla | 0 triggers sin XACT_ABORT |
| O-03 | Detector zero-typing violation en columnas dropdown (texto libre) | paverbd-experts:zero-typing | columnas catalogadas + few-shots | 0 violaciones detectadas |
| O-04 | GDPR purge worker — correla retention con datos reales y purga (HITL) | mistral | 14 retention policies + audit_ledger | Cumplimiento ART 17 |
| O-05 | Concilio simulado pre-migración (9 paverbd-experts paralelos) | paverbd-experts × 9 | corpus biblias 45 expertos | 0 ADRs rechazados post-merge |
| O-06 | NL→SQL endpoint operativo en producción | qwen2.5-coder | few_shots NL+SQL+RLS context | >95% query success |
| O-07 | Anomaly detector audit_ledger (login fuera horario, masa borrados) | paverbd-experts:audit | baseline 7 días audit_ledger | <2% falsos positivos |
| O-08 | Auto-tuner: cruza missing_index_details × historial → propone índices | qwen2.5-coder | DMV + git history migraciones | ≥80% propuestas aprobadas |
| O-09 | IA detecta cálculos divergentes (OEE×3, CHR×7) y propone unificación | paverbd-experts:calc | F8 hallazgos + corpus Concilio | Motor único `calc.*` |
| O-10 | Tutorial adaptativo por rol (149_interactive_tutorials) | llama3 | staff.role + completion_history | -50% time-to-first-success |

**Pre-requisito constitucional:** Service Broker ON + `ai.embeddings` + ai_warmup ampliado a 8 modelos (ADR-012 V2).

---

## 5. Motores de cálculo — arquitectura propuesta (ADR-019)

**Diagnóstico F8:** la BD tiene la materia prima (transacciones), pero **no tiene capa semántica unificada**. Cada motor crítico vive en 3-7 sitios con fórmulas que no convergen. El Director toma decisiones con números que dependen de QUÉ vista consulta.

**Inventario de gaps por dominio:**

| Dominio | Motor existe | Donde vive | Coherente | Severidad |
|---|---|---|---|---|
| Costing GCT | parcial | gct_staff_costs + 7 vistas CHR | ❌ NO | P0 |
| OEE | parcial | 3 tablas + 5 vistas + 3 procs | ❌ NO | P0 |
| SPC / Cpk | parcial | 3 computed + 1 proc + 1 vista | ❌ NO | P0 |
| Cmk (IATF) | tabla pero sin motor | quality.capability_studies.cmk | ❌ NO | P0 |
| MTBF/MTTR | parcial | spare_parts views | 🟡 | P1 |
| AQL c=0 | ausente | — | ❌ | P1 |
| 8D progress | parcial | quality.problem_reports_8d | 🟡 | P2 |
| VDA scoring | ausente | — | ❌ | P1 |
| MRP/CRP/APS | ausente | — | ❌ | P0 |
| ROP/EOQ/ABC/XYZ | ausente | — | ❌ | P0 |
| Pricing (cost-plus) | parcial | commercial.cost_estimates | 🟡 | P1 |
| DSO / aging | parcial | payment_tracking | 🟡 | P1 |
| PGC2007 contable | **ausente** | tablas vacías | ❌ | P0 |
| Modelo 303/390 | ausente | tabla vacía | ❌ | P1 |
| Conciliación bancaria | ausente | — | ❌ | P1 |
| RRHH absentismo | parcial | rrhh views | 🟡 | P1 |
| Compliance score | parcial | dashboard_fulldata | 🟡 | P2 |
| BOM rollup | parcial | engineering views | 🟡 | P1 |
| DNA match planos | implementado | commercial.dna_match | ✅ | OK |
| Sage reconciliation | ausente | sage_pending_exports sin consumer | ❌ | P0 |
| AI anomaly | preparado, no activo | ai.predictive_models=5, predictions=0 | ❌ | P1 |

**Arquitectura recomendada (ADR-019):**

```
┌───────────────────────────────────────────────────────────────┐
│ L6  IA local (proposals, anomaly, NL→SQL, auto-tune)          │ ← paverbd-experts × 9 + qwen + codestral
├───────────────────────────────────────────────────────────────┤
│ L5  Reactivo (Service Broker + workers)                       │ ← invalida cache, recalcula on event
├───────────────────────────────────────────────────────────────┤
│ L4  Cache (Query Store + indexed views materializadas)        │ ← top-20 dashboards Director
├───────────────────────────────────────────────────────────────┤
│ L3  calc.* (SCHEMABINDING obligatorio, ITVF inline, audit)    │ ← MOTOR ÚNICO POR DOMINIO
│     calc.oee_engine    calc.chr_engine    calc.cpk_engine     │
│     calc.rop_engine    calc.mrp_engine    calc.accounting_*   │
├───────────────────────────────────────────────────────────────┤
│ L2  Vistas semánticas SCHEMABINDED                            │ ← contrato estable
├───────────────────────────────────────────────────────────────┤
│ L1  Tablas base + RLS + Ledger tables (SQL 2022)              │ ← inmutabilidad nativa
└───────────────────────────────────────────────────────────────┘
```

**Registry obligatorio:** `calc.engine_registry(motor_id, formula_acordada_concilio, owner, last_audit, invariant_id, schemabound, inlineable, ledger_protected)`.

**Invariantes nuevos (6):** INV-OEE-UNIQUE, INV-CHR-UNIQUE, INV-CPK-UNIQUE, INV-MOTOR-SCHEMABOUND, INV-MOTOR-INLINEABLE, INV-MOTOR-FORMULA-AUDIT.

---

## 6. Plan de remediación — 3 capas

### 🔴 CAPA 1 (24-72 horas) — Bombas activas

1. **`ALTER DATABASE PaverBD SET ENABLE_BROKER WITH ROLLBACK IMMEDIATE`** (P0-01). Encender bus de eventos. Riesgo bajo (Service Broker estaba diseñado).
2. **`ALTER DATABASE PaverBD SET READ_COMMITTED_SNAPSHOT ON`** (P0-02). Una línea, elimina bloqueos lector-escritor.
3. **REBUILD `dbo.audit_ledger` WITH (DATA_COMPRESSION=PAGE)** (P0-03). 85 GB ahorrables.
4. **DROP 102 logins `attacker_*` + auditar uso de `sonnet_impl/prod`** (P0-05).
5. **Revocar 3 `resilience_tokens` AAAA/BBBB/CCCC + reescribir `dome_sec.admin_credentials` con bcrypt** (P0-06).
6. **Fix paths backup jobs** `PaverBD_Hourly_LogBackup` y `PaverBD_Daily_Backup` → `F:\PaverOS\database\backups\` (P0-07).
7. **Reescribir `fn_rls_staff_filter` fail-closed** (NULL → 0 visible) (P0-11).
8. **Fix CHECK constraint o string en `sp_update_statistics`** (P0-17). Estadísticas vuelven a actualizarse.
9. **DROP VIEW `dbo.v_os_etc_passwd`** + investigar origen (P0-19).
10. **Encender broker + sync `ai.models` con 8 reales + ampliar warmup a 8** (P0-01 secuela).

### 🟠 CAPA 2 (1 sprint = 2 semanas) — Coherencia semántica

11. **ADR-019 motores `calc.*`** — empezar por `calc.oee_engine` y `calc.chr_engine` (P0-08, P0-09)
12. **ADR-020 consolidar 5 audit_ledger → 1 + migrar a SQL 2022 Ledger Tables** (P0-04)
13. **Migración masiva DEFAULT `GETDATE()` → `SYSUTCDATETIME()` en 901 columnas** (P0-12)
14. **V64 unificación tipos** `position_code`/`revision_code` (P0-13)
15. **ADD BLOCK predicates en 27 tablas críticas con company_id** (P0-10, P0-14)
16. **Batch ALTER TRIGGER** masivo: SET XACT_ABORT ON + NOCOUNT ON + UPDATE() guards (P0-15)
17. **Auditar 8 logins sysadmin, REVOKE a quien no lo necesite** (P0-16)
18. **ADR-021 motor PGC2007 contable** + activar reconciliación Sage (P0-18)
19. **Activar IA local layer 6 — primeras 4 oportunidades** (O-01, O-02, O-03, O-05)

### 🟡 CAPA 3 (1 trimestre) — Hardening profundo

20. **Always Encrypted + CMK** en columnas PII core (P0-20)
21. **`BACKUP WITH ENCRYPTION` + rotación cert TDE antes 2027-03-21**
22. **HA/DR: AlwaysOn AG o Log Shipping mínimo** (F6-P1-4)
23. **NEWID → NEWSEQUENTIAL** en 65 tablas hot (F1 H14)
24. **REBUILD particionado audit_ledger con sliding window real** (F2-P1-1)
25. **Limpiar 176 tablas vacías** (F1 H20)
26. **18 scalar UDFs → inline TVF** (F5-P1)
27. **Always Encrypted PII** completo + driver cliente
28. **Vector DB + embeddings tabla** (F7-P0-IA-04)
29. **9 paverbd-experts apprentice → mature** (F7 roadmap)
30. **6 invariantes nuevos** + INV-EP-OL-COV V2 + INV-MOTOR-* (ADR-019)

---

## 7. Métricas baseline a vigilar (post-fix)

| Métrica | Valor actual | Objetivo trimestre |
|---|---|---|
| Invariantes PASS | 65/65 estructurales | 80/80 (+15 semánticos) |
| Triggers sin XACT_ABORT | 2044 / 2047 (99.85%) | < 10 (justificados) |
| RLS BLOCK predicates | 0 | ≥ 27 (tablas críticas) |
| audit_ledger fragmentos | 5 | 1 (Ledger Table 2022) |
| Motores cálculo coherentes | 1/22 (DNA match) | ≥ 15/22 |
| `is_broker_enabled` | 0 | 1 |
| RCSI / Snapshot | OFF / OFF | ON / ON |
| audit_ledger compression | NONE | PAGE |
| Backups con cifrado | 0/20 | 20/20 |
| paverbd-experts maduros | 0/9 | ≥ 3/9 |
| `ai.predictions` count | 0 | > 1000/día |
| Logins sysadmin | 9 (incl. Director) | 2 (Director + service) |

---

## 8. Decisiones SÍ/NO al Director (sin acumular preguntas abiertas)

> Ofrezco UNA decisión por vez. Cierro y paso a la siguiente cuando me digas SÍ/NO.

**DECISIÓN-1 (la más urgente):**
**¿Procedo HOY mismo con la CAPA 1 puntos 1-2 (encender Service Broker + RCSI ON) como migración V416 atómica?**

- Riesgo: bajo (broker estaba diseñado y RCSI es ALTER no destructivo)
- Reversible: SÍ (ALTER opuesto en 5 segundos)
- Beneficio: desbloquea IA-Observabilidad + elimina bloqueos lector-escritor antes de que entre el segundo operario
- Pre-requisito: backup full reciente — verifico antes

**SÍ → ejecuto V416 + invariantes nuevas + commit + reporte.
NO → me dices alternativa y procedemos.**

(Tras cerrar Decisión-1, ofrezco Decisión-2: backups paths muertos. Tras esa, Decisión-3: cleanup 102 logins zombie. Una a una.)

---

## 9. Archivos de evidencia

```
F:/PaverOS/audits/2026-05-24_forense_mitocondrial/
├── 00_INFORME_EJECUTIVO.md         (este archivo)
├── forense_1_schema.md              42 hallazgos · F1 Opus
├── forense_2_indices.md             15 hallazgos · F2 Sonnet
├── forense_3_triggers_rls.md        28 hallazgos · F3 Opus
├── forense_4_seguridad.md           19 hallazgos · F4 Opus
├── forense_5_views_procs.md         32 hallazgos · F5 Sonnet
├── forense_6_concurrencia_resiliencia.md  11 + baseline · F6 Sonnet
├── forense_7_ia_local.md            6 P0 + 10 oportunidades · F7 Opus
├── forense_8_motores_calculo.md     22 dominios + ADR-019 · F8 Opus
└── queries/                         scripts SQL ejecutados (F1)
```

**Total hallazgos:** 20 P0 + 40 P1 + 30+ P2/P3 = **>90 hallazgos accionables**.

---

*Auditoría firmada por los 8 forenses paralelos + Concilio 45 expertos. Sin parches superficiales. Causa raíz documentada en cada hallazgo. Roadmap secuenciado por daño residual, no por facilidad.*
