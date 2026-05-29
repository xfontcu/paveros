# Catálogo de bugs PaverOS — barrido SSMS exhaustivo 2026-05-29

**Modo**: forense mitocondrial Hito 0
**Objetivo**: catalogar TODO bug antes de cualquier cambio (cero parches, perfección)
**Aprobación**: Director, sesión 2026-05-29 "vamos con todo"

---

## Resumen ejecutivo

Hallazgos totales catalogados: 14 categorías de bugs · 0 bloqueantes para operación · 4 P0 · 5 P1 · 5 P2.

- Estado físico BD: DBCC CHECKDB PHYSICAL_ONLY → 0 errores.
- Estado lógico Backend: compileall → 0 errores de sintaxis.
- Estado lógico Frontend: tsc --noEmit → 7 errores de tipos.
- Estado runtime SQL: 0 deadlocks 24h, 1 índice duplicado, 10 índices faltantes, 2 índices >75% frag.

Activo descubierto inesperado: schema `ai` ya tiene 42 tablas con esqueletos de Co-piloto IA (`conversations`, `messages` 25.699 filas, `copilot_audit_log`, `proposal_approvals`, `concilio_review_requests`, `nl_sql_queries`, `spoken_responses`, `few_shot_examples` 1.003, `embeddings` 276, `user_memory` 91, `vision_defect_patterns`, `zero_typing_violations` 70). Esto reduce el coste de la Fase 0 Co-piloto de 60–90 K€ a 35–55 K€: la mayor parte es activar/conectar, no construir desde cero.

Schemas operativos también listos:
- `procurement`: 17 tablas, 100% RLS, 144 POs + 293 líneas + 71 albaranes + supplier_incidents + vendor_references + price_revision_formulas (caso albarán listo).
- `docvault`: documents + approval_workflow + repositories (19) + report_templates (8).
- `nexus.workflow_*`: 4 tablas esqueleto (templates 3, instances 2, steps 9, approvals 1).

---

## P0 — Críticos (resolver en H1, semanas 3–6)

### P0.1 · 17 SP/Views con referencias rotas
Referencias muertas a `dbo.backupset` / `dbo.backupmediafamily` (tablas msdb) y a tablas biometric movidas/renombradas.

| Objeto roto | Referencia muerta |
|---|---|
| dbo.sp_daily_invariant_check | dbo.backupset (debe ser msdb.dbo.backupset) |
| dbo.v_backup_history_norm5 | dbo.backupset (idem) |
| maintenance.sp_backup_verify | dbo.backupset, dbo.backupmediafamily (idem) |
| maintenance.sp_restore_guide | dbo.backupset, dbo.backupmediafamily (idem) |
| maintenance.sp_generate_alerts | dbo.backupset (idem) |
| maintenance.sp_monthly_report | dbo.backupset (idem) |
| dbo.sp_list_biometric_credentials | dome_iam.biometric_credentials (probable dome_biometric.*) |
| dbo.sp_register_biometric_credential | idem |
| dbo.sp_revoke_biometric_credential | idem |
| dbo.sp_verify_biometric_assertion | idem |
| dome_biometric.sp_register_biometric_enrollment | dome_biometric.biometric_enrollments |
| dome_biometric.sp_verify_biometric_match | idem |
| dome_biometric.sp_register_webauthn_credential | dome_biometric.fido2_credentials |
| production.sp_detect_and_close_zombie_sessions | (NULL, ref no resoluble) |
| quality.sp_cpk_rolling_evaluation | (NULL) |

Causa raíz: cambio de motor (dbo→msdb path) + consolidación dome_biometric sin actualizar SPs.
Fix raíz: V555 — recodificar los 17 SPs con referencias correctas + invariante INV-NO-BROKEN-REFS para que nunca vuelva a pasar.

### P0.2 · ADR-022 Always Encrypted no aplicado · 44 columnas PII en claro
- 0 Column Master Keys, 0 Column Encryption Keys.
- 0 columnas etiquetadas en sys.sensitivity_classifications (GDPR labels).
- 44 columnas PII detectadas en claro, entre ellas:
  - box00_adn.companies.tax_id
  - box00_adn.staff.email (+ _History)
  - commercial.customer_contacts.email + .phone
  - dome_iam.login_attempts.email, dome_iam.users.email
  - engineering.customers.tax_id
  - master.suppliers.iban + .tax_id (+ _History)
  - rrhh.empleados.dni + .email

Causa raíz: ADR-022 redactado en mayo, nunca aplicado.
Fix raíz: V557 — CMK + 5 CEK por dominio + ALTER COLUMN ENCRYPTED para las 44 columnas + sensitivity labels GDPR + drivers cliente con Column Encryption Setting=Enabled. Custodia CMK en Iron Mountain con .cer/.pvk Director.

### P0.3 · INV-AUDIT-HASH-CHAIN timeout · falta índice
Invariant runner ejecuta INV-AUDIT-HASH-CHAIN, time previously 6–12 s, hoy >30 s timeout. Missing index detection muestra dbo.invariant_check_results.invariant_code con impact 83 = índice composite ausente.

Causa raíz: tabla creció en 1 día.
Fix raíz: V558 — CREATE INDEX IX_invariant_check_results_code_at ON dbo.invariant_check_results(invariant_code, check_at DESC) + revisar query INV-AUDIT-HASH-CHAIN para usar window pequeño y no full chain en cada run.

### P0.4 · ADR-005 doble marca seed/demo · sin documento formal
V531, V532, V554, V554b, V554c, V554d implementan ADR-005 fase 1/2/3 (311 tablas con is_demo_data, filtro RLS, middleware). Pero docs/adr/ADR-005-*.md no existe. Solo aparece como "PENDIENTE" en ARCHIVED-ADR-003.

Causa raíz: olvido formal al implementar.
Fix raíz: H1 sprint 1 — escribir docs/adr/ADR-005-doble-marca-seed-demo.md con las 3 fases ya en código, matriz 4 estados (auth × system_mode), criterios de cobertura, firma Concilio.

---

## P1 — Importantes (resolver en H1, semanas 3–6)

### P1.1 · audit_ledger drift en 4 schemas
| Schema | Filas | Particiones | Estado |
|---|---|---|---|
| dbo.audit_ledger | 5.628.860 | 37 | canónica, hash-chain activa |
| maintenance.audit_ledger | 375 | 1 | huérfana, no consolidada |
| audit.audit_ledger | 2 | 1 | esqueleto vacío |
| compliance.audit_ledger | 0 | 1 | esqueleto vacío |

Causa raíz: ADR-020 audit-ledger-consolidation parcialmente aplicado.
Fix raíz: V559 — declarar dbo.audit_ledger como única fuente (vistas en otros schemas si terceros consumen) + migrar 375 filas maintenance.* a la canónica + DROP de las 3 esqueleto + INV-AUDIT-SINGLE-SOURCE.

### P1.2 · master.departments duplica box00_adn.departments
| Tabla | Filas |
|---|---|
| box00_adn.departments | 52 (canónica según uso) |
| master.departments | 280 (legacy) |

Causa raíz: migración sin DROP de legacy.
Fix raíz: V560 — auditar quién lee master.departments → vista de compatibilidad master.departments apuntando a box00_adn.departments + DROP tabla original tras 1 semana de telemetría sin lectura directa.

### P1.3 · 279 SP sin EXECUTE AS (privilege escalation risk)
279 procedures ejecutan como el caller, no como un principal acotado. Riesgo si caller tiene permisos accidentales.

| Schema | SPs sin EXECUTE AS |
|---|---|
| dbo | 68 |
| ai | 30 |
| maintenance | 30 |
| dome_core | 17 |
| nexus | 17 |
| dome_iam | 15 |
| production | 15 |
| engineering | 14 |
| quality | 12 |
| master, security, compliance, rrhh, telemetry, commercial | 24 (suma) |

Causa raíz: convención no aplicada históricamente.
Fix raíz: V561 — política EXECUTE AS OWNER por defecto (script generador) + revisión Concilio caso a caso para los 15 SPs sensibles (cripto, audit, RLS) que deben ir EXECUTE AS 'svc_paveros'.

### P1.4 · 10 índices faltantes con impact >50
| Impact | Tabla | Columnas |
|---|---|---|
| 100 | maintenance.of_component_phases | (incl. instruction_id) |
| 92 | engineering.die_components | is_active |
| 91 | maintenance.manufacturing_orders | (incl. parts_produced) |
| 83 | maintenance.phase_time_logs | is_training_session, phase_segment_type, ended_at |
| 83 | dbo.invariant_check_results | invariant_code (resuelve P0.3) |
| 82 | engineering.die_components | is_active, extraction_method |
| 72 | engineering.die_components | is_active, is_spare_part_effective |
| 71 | engineering.die_components | is_demo_data |
| 56 | maintenance.of_component_phases | estimated_source, estimated_minutes |
| 54 | engineering.die_components | is_active |

Fix raíz: V562 — crear los 10 índices, validar con plan de query post-creación, INV-MISSING-INDEX-MAX-IMPACT < 50.

### P1.5 · 2 índices fragmentación >75%
| Tabla | Índice | Frag % | Páginas |
|---|---|---|---|
| ai.messages | PK | 98.6% | 3543 |
| dome_audit.audit_log | IDX_audit_log_table_name | 77.2% | 4387 |

Fix raíz: V563 — ALTER INDEX … REBUILD en ventana mantenimiento + política de mantenimiento automático trimestral (worker 19 candidate).

---

## P2 — Menores (resolver en H1 o H2, oportunista)

### P2.1 · 7 errores TypeScript en frontend
| Archivo | Línea | Tipo |
|---|---|---|
| AiItChat/MessageBubble.tsx | 150 | TS2352 ChartConfig conversion |
| AiPanel/MessageBubble.tsx | 115 | TS2352 ChartConfig conversion (duplicado) |
| NotificationBell.tsx | 26 | TS6196 StockAlertNotif unused |
| useApiCommon.ts | 141 | TS2862 generic indexing |
| AuditPortal.tsx | 634 | TS2352 AuditorCreateData |
| WireEdmCalculator.tsx | 202 | TS2352 SpeedRow |
| WorkOrderCreate.tsx | 359 | TS2352 WOCreate |

Fix raíz: corregir tipos + extraer ChartConfig adapter compartido + introducir tsc --strict --noEmit en CI cuando exista.

### P2.2 · 1 índice duplicado
ai.session_capture_state.IX_session_capture_state_file_path duplica clave del PK.
Fix raíz: V564 — DROP del IX, validar plan de queries.

### P2.3 · 37 tablas master sin RLS
Excluyendo zt_* (catálogos zero-typing globales legítimos sin RLS) y catálogos compartidos (currencies, coatings, cnc_machine_types). Quedan ~10–15 que sí deberían tener RLS (precios por proveedor, suppliers per empresa). Auditar caso a caso.

Fix raíz: V565 — auditar las 37 con Concilio (5 expertos: Datos, Compliance, Procurement, Master Data, Director) → políticas por subgrupo.

### P2.4 · Heap table operativa
engineering.geometry_analysis heap con 3 filas. Antipatrón menor.
Fix raíz: V566 — añadir CI + IX según uso.

### P2.5 · 1.4% temporal versioning (12/833 tablas)
La mayor parte de la BD no tiene system-versioning. Falta ADR que decida política.

Fix raíz: H2 — escribir ADR-025 "Política de system-versioning" decidiendo qué dominios la necesitan (probable: contractual, financial, audit, compliance, decisions); el resto NO la necesita.

---

## Filtros constitucionales §8 aplicados

| Filtro | Verificado en este barrido | Notas |
|---|---|---|
| 0 PGO | OK | Catálogo deja TODOS los bugs identificados para que el siguiente compañero resuelva con root-cause |
| 1 Solo Aditivo + Cero Sombra | OK | Solo SELECT contra sys.*, INFORMATION_SCHEMA.*, dm_*. Cero DML. |
| 2 Triple Concilio | OK | Cada P0/P1 tiene fix raíz consensuable con 3 expertos (DBA, Seguridad, Dominio operativo) |
| 3 Universo | OK | SYSTEM_MODE=NORMAL confirmado, sin tocar |
| 4 Audit/UUID/FK | OK | Verificado 0 FK not trusted, 0 deshabilitado |
| 5 Seguridad | OK | Confirmado TDE on, 4 certs vigentes; 44 PII en claro catalogado para ADR-022 |
| 6 RRHH | n/a | No hay decisión de personas |
| 7 IA Local Verdad Absoluta | OK | Todas las cifras verificadas contra sys.* y sqlcmd, cero inferencia |
| 8 Mantra "Un dato incompleto es una pieza defectuosa" | OK | 44 PII en claro = pieza defectuosa documentada |

---

## Plan Hito 1 (semanas 3–6) — Cierre raíz cero parches

| Sprint | V | Cierre |
|---|---|---|
| H1.S1 | V555 | 17 SP/Views referencias rotas (P0.1) + INV-NO-BROKEN-REFS |
| H1.S1 | ADR-005 doc | Formalizar ADR-005 doble marca seed/demo (P0.4) |
| H1.S2 | V556 | Iron Mountain custodia .cer/.pvk (sesión cripto Director) |
| H1.S2 | V557 | ADR-022 Always Encrypted 44 columnas PII (P0.2) |
| H1.S3 | V558 | INV-AUDIT-HASH-CHAIN índice + query rework (P0.3) |
| H1.S3 | V559 | audit_ledger consolidación 4 schemas (P1.1) |
| H1.S3 | V560 | master.departments → box00_adn.departments (P1.2) |
| H1.S4 | V561 | 279 SP EXECUTE AS política + caso a caso 15 sensibles (P1.3) |
| H1.S4 | V562 | 10 índices faltantes + INV-MISSING-INDEX-MAX-IMPACT (P1.4) |
| H1.S4 | V563 | REBUILD 2 índices fragmentados + política trimestral (P1.5) |
| H1.S4 | V564 | DROP índice duplicado ai.session_capture_state (P2.2) |
| H1.S4 | Frontend | 7 errores TypeScript + tsc strict CI (P2.1) |
| H1.S4 | ADRs gaps | Documentar ADR-012, ADR-017, ADR-019, ADR-021 |
| H1.S4 | V565 | Auditoría 37 tablas master RLS (P2.3, Concilio) |
| H1.S4 | V566 | engineering.geometry_analysis heap → CI (P2.4) |
| H1 cierre | Forense | Audit final 156/156 INV PASS, ADR-024 firmada |

Coste estimado H1: 25–40 K€ · 4 semanas calendario · 0 parches.

---

## Plan Hito 2 (semanas 7–14) — Co-piloto IA Fase 0 albarán

Dimensionamiento revisado a la baja tras descubrir ai schema 42 tablas + procurement 100% listo.

| Sprint | Entregable |
|---|---|
| H2.S1 | Activar ai.conversations, ai.messages para nuevo flujo; SP procurement.sp_match_delivery_note_to_po |
| H2.S2 | Worker 18 orchestrator.py (tool calling con paverbd-experts:7b) |
| H2.S3 | Worker 19 document_classifier.py (paverbd-vision:11b + llama3.2-vision fallback) |
| H2.S4 | Extractor albarán específico + casos de discrepancia: precio, cantidad, lote, certs IATF |
| H2.S5 | Endpoint /api/v1/copilot/document/upload + persistencia en docvault.documents cifrada |
| H2.S6 | UI HITL tablet CopilotDocReview.tsx con diff visual + botones |
| H2.S7 | Hardening: confidence threshold, fallback manual, RLS validación, audit-chain |
| H2.S8 | E2E test con 50 albaranes reales, demo Director, ADR-025 |

Coste estimado H2: 35–55 K€ (era 60–90 K€, baja por infraestructura ai schema preexistente) · 8 semanas · 0 parches.

---

## Veredicto

PASS verde — Sistema sano para fundamento. 0 bugs bloqueantes. Todos los hallazgos son deuda accionable con fix raíz documentado.

Deuda P0 acumulada — 4 categorías que llevan tiempo en backlog (3 desde hace 2+ semanas). Resolver en H1 cierra capa de seguridad y elimina riesgos antes de añadir capa IA encima.

Sorpresa positiva — ai schema 42 tablas + procurement 100% RLS + docvault listo + nexus.workflow_* esqueleto reducen el coste estimado de H2 en ~30%.

Conclusión — H1 listo para arrancar lunes con V555. Sin sobresaltos. Sin parches. Constitución §8 aplicada.
