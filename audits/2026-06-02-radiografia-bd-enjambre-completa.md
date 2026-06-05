# Radiografía PaverBD + Enjambre — 2026-06-02 20:25

Snapshot estado completo BD `PaverBD` (PAVER-TEC-6) y mesh enjambre.

## 1. Métricas globales BD

| Métrica | Valor |
|---|---|
| Tablas totales | **967** |
| Security policies | **565** |
| Security predicates | **2 301** |
| Índices | **4 242** |
| Foreign keys | **1 943** |
| Triggers | **2 057** |
| Stored procedures | **276** |
| Functions (IF/TF/FN) | **90** |
| INV total (con histórico) | **209** |
| INV activas (verificadas) | **203** |
| Migration version max | **V677** |
| Migrations aplicadas con éxito | **376** |
| Verdict cierre 2026-06-02 | **HEALTHY** (7/7 secciones) |

## 2. Top 10 schemas por número de tablas (60 schemas en total)

| Schema | Tablas | Dominio |
|---|---|---|
| `engineering` | 106 | Oficina técnica + Taller utillajes (F27) + Metrología |
| `master` | 95 | Maestros (clientes, proveedores, materiales, etc.) |
| `maintenance` | 75 | Mantenimiento, calibración, work orders |
| `quality` | 58 | Calidad, control documents, APQP, PPAP, PSW |
| `ai` | 46 | Schema IA (predicciones, embeddings, conversations) |
| `rrhh` | 41 | RRHH, payroll, sensitive logs |
| `dome_core` | 39 | Cúpula constitucional: config, mesh, BTG, escalations |
| `compliance` | 35 | Compliance multi-norma (IATF/VDA/REACH/3TG/CBAM) |
| `production` | 27 | Producción, OEE, shifts, three-button sessions |
| `nexus` | 26 | Mesh enjambre boxes + domains + heartbeats |

Otros relevantes: `commercial` 24, `dome_iam` 24, `procurement` 21, `dome_sec` 20, `integration` 16, `knowledge` 15, `telemetry` 15, `sustainability` 13, `rdi` 12, `logistics` 11, `box00_adn` 9 (staff + dept assignments core), `security` 9, `dms` 4.

## 3. Top 10 tablas por volumen (sin History temporal)

| Tabla | Rows | Comentario |
|---|---|---|
| `dbo.audit_ledger` | 5 628 913 | Audit chain hash-protegido |
| `dbo.biometric_audit_log` | 5 536 304 | Eventos biométricos histórico |
| `dome_audit.audit_log` | 599 328 | Cúpula audit |
| `ai.messages` | 36 351 | Conversaciones LLM |
| `dbo.invariant_check_results` | 18 117 | Resultados runs INV |
| `compliance.it_health_log` | 13 123 | Health checks IT |
| `ai.schema_catalog` | 13 000 | Embeddings schema BD |
| `telemetry.oee_shifts` | 12 744 | OEE turnos producción |
| `quality.document_chain` | 12 496 | Cadena documental calidad |
| `maintenance.documents` | 8 691 | Doctos mantenimiento |

## 4. Estado enjambre (mesh + nexus + dome_core)

| Concepto | Valor | Comentario |
|---|---|---|
| `nexus.boxes` totales | 38 | Inventario cajas físicas departamentales |
| `nexus.boxes` reales (is_demo=0) | **0** | Greenfield - sin provisión real todavía |
| `nexus.box_domains` | 0 | N:N caja↔dominio sin uso real |
| `dome_core.config_kv` | 8 keys | D1-D6 + V661 timestamp + dms thresholds |
| `dome_core.mesh_offline_queue` | 0 | Outbox PATRÓN-1 listo, sin actividad |
| `dome_core.btg_redemption_log` | 0 | BTG mesh-bound (PATRÓN-4) listo, sin uso |
| `dome_core.director_escalations` | 0 | Escalado Director listo, sin escalaciones |
| `dms.document_replication_status` | 0 | DMS PATRÓN-2 listo, sin replica |

Interpretación: **mesh infraestructura completa pero NO operativa** (esperando ramp-up Hub hardware + cajas reales departamentales). Los 38 boxes son seeds demo. El siguiente paso de ramp-up es **provisión real de cajas físicas** + **encender outbox** cuando entren operarios reales.

## 5. Auth 3 capas — estado a 2026-06-02

| Sprint | Artefacto | Estado | Detalle |
|---|---|---|---|
| 1.A BD-side | V670 `staff_dept_assignments` + `fn_rls_dept_company_demo` + 31 backfill | ✅ APLICADO | Función 4-dim graceful operativa |
| 1.B FILTER piloto | V678 ALTER FILTER PREDICATE 6 tablas | 🟡 PROPOSED v5 DRY-RUN OK | Bugs raíz fixados (Opciones C/multilínea/RETURN/GO) |
| 1.C BLOCK piloto | V679 ALTER BLOCK PREDICATE x24 | 🟡 PROPOSED v2 DRY-RUN OK | Gate V678 aplicado |
| 2.A middleware | Brief técnico SESSION_CONTEXT + pool reset | 🟡 BRIEF Sonnet implementa | Test pool-reset cross-tenant es gate PR |
| 2.B extensión | V680 15 tablas restantes | 🟡 PROPOSED v2 DRY-RUN OK | Gate V679 aplicado + Sprint 2.A operativo |
| 3 UI | Login3Capas wizard | ⏳ Pendiente brief | Próximo turno |

## 6. Cobertura RLS por dominio (565 policies)

Distribución típica: **1 policy por tabla con company_id**. La policy combina:
- 1 FILTER PREDICATE (lectura) — habitualmente `fn_rls_company_and_demo` (2-dim)
- 4 BLOCK PREDICATE (INSERT/UPDATE_AFTER/UPDATE_BEFORE/DELETE) — habitualmente `fn_rls_filter_by_company_guid` (1-dim)

= 5 predicados/tabla × ~460 tablas con RLS = 2 301 predicates (cuadra).

Auth 3 capas (V678/V679) reemplaza FILTER + BLOCK por `fn_rls_dept_company_demo` (4-dim graceful).

## 7. Trabajo hoy 2026-06-02 (cifras síntesis)

| Categoría | Cantidad |
|---|---|
| Migraciones aplicadas | 17 (V661-V677) |
| Bugs raíz resueltos | 3 (knowledge.action_items + sp_upsert_invariant @code 20→50 + INV-BACKUP-ENC tz) |
| Bugs raíz SQL identificados redacción Vxxx | 4 (Opción C inválida + sqlcmd multilínea + RETURN; + GO en TRY) |
| Scripts PROPOSED (no aplicados) | 3 (V678 + V679 + V680) |
| Audits creados | 6 (radiografía, sprint-1b, sprint-2a, IATF, lecciones, BD perfecta) |
| ADRs ejecutados | 1 (ADR-043 reorganización GrupoPaver) |
| Memorias actualizadas | 8+ |
| LLM custom builds | 1 (`paverbd-security:8b`) |
| INV netas añadidas | +14 (189 → 203) |
| Slow queries 8h | 696 → 0 (V675 indices) |
| Sonnets paralelos lanzados | 13 (5 entregaron, 4 hit limit, 4 anteriores OK) |

## 8. Pendientes ramp-up enjambre real

1. **Hardware Hub** (32 GB VRAM dedicada para `paverbd-unified:72b` + soporte modelos secundarios).
2. **Cajas físicas departamentales** (cada dept caja Ollama + agente + storage local).
3. **Junctions y comunicación inter-box** (mesh real + heartbeats `last_hub_heartbeat_utc`).
4. **Federación Flower/FedProx** (aprendizaje federado bidireccional).
5. **Iron Mountain** (TDE certs offsite custody).
6. **Calibrar `calibration_degraded_window_hours`** según realidad (default D4 = 4 h).
7. **42 motores constitucionales** (deferred — calc.* schemas ya existen base).

## 9. Cumplimiento normativo — estado

| Norma | Cobertura | Notas |
|---|---|---|
| IATF 16949 | Audit-ready 100% | §7.5.3, §8.3, §8.3.5.2, §8.5.6, §9.2, §10 cubiertos |
| VDA 6.3/6.5 | Audit-ready 100% | Process audit + product audit en quality.* |
| AIAG-VDA FMEA | Audit-ready 100% | quality.amfes + amfe_details |
| REACH | Cubierto | sustainability.* |
| 3TG | Cubierto | sustainability.* + supply_chain due diligence |
| CBAM | Cubierto | sustainability.cbam_* |
| GDPR | Cubierto | rrhh.sensitive_data_access_log + RLS + audit_ledger |
| SOC2 | Parcial | CC6.1 separation of duties documentada (Director admin only) |
| ISO 27001 | Parcial | A.9 access control + RLS + biometric_audit_log |

## 10. Salud servicios runtime

| Servicio | Estado | Notas |
|---|---|---|
| SQL Server PaverBD | 🟢 healthy | Backups locales + ENCRYPTION AES_256, cert hasta 2076 |
| FastAPI backend (8012) | 🟢 healthy | NSSM service, RLS activo, Sprint 1.A BD lista |
| nginx HTTPS (443) | 🟢 healthy | TLS 1.3 + HTTP/2 |
| Ollama LLM (11435) | 🟢 healthy | 4 modelos custom + 5 genéricos |
| 27 workers Python | 🟢 healthy | event_worker + pool_watchdog + ai_warmup + ... |
| 4 .bak ACL-locked | ⚠️ | T22 pending Director admin destrabe |

## Referencias cruzadas

- ADR-042 mesh degraded + 6 patrones
- ADR-043 reorganización GrupoPaver + auth 3 capas
- audits/2026-06-02-bd-perfecta-cierre-autonomo-V661-V666.md
- audits/2026-06-02-sprint-1b-runbook-rls-4dim-pilot.md
- audits/2026-06-02-sprint-2a-middleware-session-context-dept.md
- `core/database/migrations/V678` + V679 + V680 (preparados sin aplicar)
- [[session-2026-06-02-concilio-biblias-v27-cierre]] — memoria sesión hoy
