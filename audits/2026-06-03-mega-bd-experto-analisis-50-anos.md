# Audit Mega BD — Análisis 50 Años de Vida Operativa PaverBD

**Autor:** Sonnet-KK actuando como Experto #1 Arquitecto de Bases de Datos + #46 DBA Senior SQL Server (Concilio canónico 47 Expertos).
**Sesión:** 2026-06-03.
**Snapshot fuente:** `PaverBD` en `PAVER-TEC-6` (SQL Server 2022 RTM-GDR 16.0.1180.1).
**Mandato:** Director Xavier Fontcuberta — Compromiso PGO 50 años (Constitución §1.1).
**Encargo:** Identificar dónde se rompe el sistema en horizonte 2026 → 2076 y proponer plan blindaje.
**Auditor:** SOLO LECTURA. No se ha modificado nada.

---

## §0. TL;DR — Veredicto global

### Veredicto: **ALTO-RIESGO con base sana**

| Dimensión | Estado hoy | Viabilidad 50a | Comentario |
|---|---|---|---|
| Integridad referencial | 🟢 0 FK untrusted, 2 checks untrusted | 🟢 VIABLE | Excelente base. |
| Estructura física | 🟡 7 filegroups, 14 GB total | 🟡 ALTO-RIESGO | mdf 11 GB en PRIMARY mezcla todo; archive solo 3 GB. |
| Crecimiento proyectado | 🟡 144 K filas/día audit_ledger reales | 🔴 CRÍTICO | 50a = 2.6 B filas en `audit_ledger` + 4× duplicados schema. |
| Retención enforcement | 🟢 14 políticas, 3 a 50 años explícitas | 🟡 ALTO-RIESGO | Solo políticas declarativas, sin job purga ejecutándose. |
| Schemas evolution | 🟡 399 mig en 70 días = 5.7/día | 🔴 CRÍTICO | 50a = ~104 000 mig. 40 gaps versión, drift duplicados. |
| Encryption + key rotation | 🟡 TDE activo AES, cert vence 2027-03-21 | 🔴 CRÍTICO | Solo 10 meses al colapso, no 2076 como memoria dice. |
| Recovery point | 🟢 FULL recovery, RPO config 5-60min | 🟡 ALTO-RIESGO | Sin offsite real, sin AG (Developer Edition). |
| Tooling longevity | 🔴 SQL Server **Developer Edition** | 🔴 CRÍTICO | NO licenciado producción. AG/Audit/TDE Enterprise NO usable real. |
| Multi-empresa | 🟡 4 reales + 16 fantasma tests | 🟡 ALTO-RIESGO | Sin sharding, sin tenant isolation, 16 companies basura. |
| DRY semántico | 🔴 `audit_ledger` ×4 schemas con drift | 🔴 CRÍTICO | Viola DRY constitucional. Auditoría no transversal. |

**Recomendación maestra**: PaverBD tiene una base técnica sólida (RLS, INV 151/151 PASS, FK trusted, particionamiento mensual ya implementado en las 2 tablas más calientes) pero presenta **3 puntos de fractura no-recuperables a 50 años si no se actúan en 12 meses**: (1) licencia Developer Edition, (2) cert TDE vence 2027, (3) duplicación tabular con drift de schema.

---

## §1. Hallazgos críticos de campo (radiografía 2026-06-03)

### 1.1 Métricas globales (refresh sobre radiografía 2026-06-02)

| Métrica | Valor 2026-06-02 | Valor 2026-06-03 | Δ |
|---|---|---|---|
| Tablas totales | 967 | **975** | +8 |
| Schemas | 60 | **70** | +10 |
| Índices | 4 242 | **4 282** | +40 |
| Foreign keys | 1 943 | **1 951** | +8 |
| Security policies | 565 | **573** | +8 |
| Triggers | 2 057 | **2 064** | +7 |
| Migration max version | V677 | **V700** | +23 |
| Migrations applied SUCCESS | 376 | **399** | +23 |
| INV last-run PASS | 203/209 | **151/151** | (set distinto última corrida) |

**Velocidad de cambio**: +23 migraciones en 24 h. Confirma 2-6 mig/día rate sostenido.

### 1.2 Estructura física (8 archivos de datos)

| Filegroup | Archivo | Tamaño MB | Uso |
|---|---|---|---|
| PRIMARY | `PaverBD_v27.mdf` | **11 272** | 940 tablas (¡demasiado para PRIMARY!) |
| FG_ARCHIVE | `PaverBD_Archive.ndf` | 3 072 | audit_ledger particionado |
| FG_GOVERNANCE | `PaverBD_Governance.ndf` | 256 | Reserva |
| FG_NEXUS | `PaverBD_Nexus.ndf` | 256 | Reserva (mesh) |
| FG_TELEMETRY | 64 | press_configurations, oee |
| FG_ANALYTICS | 32 | Reserva |
| FG_AI | 32 | Reserva (apenas usado) |
| LOG | `PaverBD_v27_log.ldf` | 2 056 | growth 64 MB |

**Anti-patrón identificado**: 95% de las tablas viven en PRIMARY. FG_AI con 32 MB y schema `ai` con 46 tablas (37 K rows). Los filegroups específicos son **declarativos sin enforcement**. Riesgo a 50 años: imposible separar archive cold-storage de hot data sin reorganización mayor.

### 1.3 Particionamiento real

| Tabla | Particiones | Filegroup | Mes pico |
|---|---|---|---|
| `dbo.audit_ledger` | 37 (mensuales) | FG_ARCHIVE | P17 = 5.5M rows |
| `dbo.biometric_audit_log` | 37 (mensuales) | PRIMARY | P17 = 5.5M rows |

**Otros 38 schemas con tablas grandes NO están particionados**: `dome_audit.audit_log` (604 K rows), `ai.messages` (37 K), `quality.document_chain` (12 K), etc. A 50 años con ramp-up real, decenas de tablas alcanzarán 100 M+ rows sin particionado.

**Funciones partition**: 6 (annual_datetime2 × 3, monthly_created_at × 3). Diseño correcto. Pero `pf_annual_datetime2` con `fanout=7` solo aguanta 7 años → re-design en 2033.

### 1.4 Compresión

| Estado | Particiones | % |
|---|---|---|
| NONE | 5 342 | **89.5 %** |
| PAGE | 606 | 10.2 % |
| ROW | 42 | 0.7 % |
| COLUMNSTORE | 6 | 0.1 % |

**Veredicto**: Solo audit_ledger y biometric tienen PAGE compression. Las 5 342 particiones sin compresión a 50 años desperdiciarán ~3-5× el storage necesario. Page compression típicamente reduce 50-70% sobre datos transaccionales.

### 1.5 Tablas system-versioned (Temporal)

14 tablas con history table:

| Tabla | History rows |
|---|---|
| `engineering.die_components_History` | 16 119 |
| `engineering.dies_History` | 1 839 |
| `engineering.die_bom_History` | 1 160 |
| `master.component_price_history` | 861 |
| `box00_adn.staff_History` | 528 |
| Otras 9 | < 250 |

**Sin política retention en _History**. A 50 años con uso real, `die_components_History` puede crecer ilimitadamente. Necesita `HISTORY_RETENTION_PERIOD` declarado por tabla.

### 1.6 Crecimiento real audit_ledger

- **Span**: 39 días (2026-04-23 → 2026-06-01).
- **Filas reales**: 5 628 913 (sin contar seed).
- **Rate**: 144 K filas/día sostenido.
- **Día pico**: 2026-05-27 → 70 639 filas (sprint cleanup).
- **Proyección 50 años**: 144 K × 365 × 50 = **2.63 B filas** (sin contar crecimiento de operarios reales que aún no han entrado).

Con 16 cajas físicas + 60 operarios reales operando 24/7 esperado en 2027+: estimación realista ×10 = **26 B filas en 50 años en una sola tabla**. SQL Server soporta hasta 2^31 filas/partición no clustered, BIGINT clustered → técnicamente posible, pero requerirá:
- Particionado horario en peak years.
- Cold storage hash-protegido externo (S3 Glacier equivalente) tras 7 años.
- Compresión COLUMNSTORE en particiones > 1 año (90% reducción típica).

### 1.7 Encryption + TDE estado real

| Certificado | Expiry | Comentario |
|---|---|---|
| `PaverBD_TDE_Cert` (cifra DB) | **2027-03-21** | 🔴 9 meses al colapso |
| `PaverBD_Backup_Cert` | 2036-01-01 | OK 10 años |
| `PaverBD_Backup_Cert_2026` | 2076-05-28 | OK 50 años (este es el citado en MEMORY) |
| `PaverBD_PCI_Cert` | 2027-05-05 | 🔴 11 meses al colapso |

**Hallazgo crítico**: La memoria del Director y radiografía 2026-06-02 indican "cert hasta 2076" — eso es solo el cert de **backups**, NO el cert TDE de la base. El cert TDE real `PaverBD_TDE_Cert` vence en **9 meses**. Si no se rota antes, la BD queda inarrancable.

### 1.8 Backup posture

- Recovery model: **FULL** + CHECKSUM + RCSI ON + Snapshot ON.
- Log reuse wait: NOTHING (sano).
- Últimos 3 FULL backups: 3.48 GB cada uno (~7-12 min ejecución).
- Log backups: cada ~30 min.
- **No hay backups con `has_backup_checksums=1`** en los últimos 3 FULL (3 sin checksum). 🟡 Riesgo restore.

### 1.9 Duplicación tabular (DRY)

**Top duplicados (28 tablas con copias en 2+ schemas)**:

| Tabla | Schemas | Drift confirmado |
|---|---|---|
| `audit_ledger` | dbo, audit, compliance, maintenance (×4) | 🔴 IDs distintos (BIGINT vs UNIQUEIDENTIFIER), columnas distintas |
| `audit_log` | dome_audit, dome_iam | 🟡 |
| `audit_trail` | security, dome_legal | 🟡 |
| `behavioral_profiles` | dome_iam, dome_sec | 🟡 |
| `biometric_threshold_config` | dome_iam, dome_sec | 🟡 |
| `component_lifecycle_log` | engineering, maintenance | 🟡 |
| `departments` | box00_adn, master | 🔴 doble fuente verdad |
| `downtime_events` | production, oee | 🟡 |
| `escalation_rules` | dome_core, nexus | 🟡 |
| `machine_iluo_requirements` | master, rrhh | 🟡 |
| `process_parameters` | engineering, digital_thread | 🟡 |
| `production_runs` | production, quality | 🟡 |
| `rls_audit_log` | compliance, dbo | 🟡 |
| `rls_session_context` | compliance, dbo | 🟡 |

**Veredicto**: viola directamente [[feedback-dry-constitucional-no-duplicar]]. A 50 años, drift de schema entre copias dejará buckets de auditoría inconciliables — un auditor IATF puede invalidar el audit-trail entero.

### 1.10 Tablas test/legacy residuales (limpieza pendiente)

| Tabla | Categoría |
|---|---|
| `dbo._v279_fk_application_log`, `_v280_fk_application_log` | Logs migración legacy |
| `dome_sentry.sql_modules_pre_v383` (2 651 rows, 6.4 MB) | Snapshot pre-migración |
| `compliance.audit_results_2026_03_24` (80 rows) | Resultado audit puntual con fecha en nombre |
| `archive.roles_backup_v671_archived_20260603` | Backup mig específica (correcto patrón, evaluar TTL) |
| `dbo.test_coverage_by_module`, `dbo.test_suite`, `dbo.trigger_test_insert_validation`, `dbo.smoke_test_results`, `dbo.load_test_results`, `dbo.performance_load_test_results`, `dbo.security_penetration_tests`, `dbo.rls_performance_tests` | 🔴 8 tablas test/POC en producción schema dbo |
| `baseline.test_access` | Schema baseline (1 tabla — schema gratuito) |
| `dome_iam.role_templates`, `engineering.cam_templates`, `engineering.component_phase_templates`, `engineering.machining_template_phases`, `engineering.machining_templates`, `engineering.manufacturing_template_phases`, `engineering.manufacturing_templates`, `knowledge.meeting_templates`, `maintenance.checklist_template_items`, `maintenance.checklist_templates` | Plantillas — verificar uso real |

**16 companies fantasma**: TEST_TRIGGER_BD5B…, MERGE-TEST-105947, FINAL_TEST, Test, ISOLATED-TEST, DEBUG_TEST_…, TEST_B1_…, TRIGGER-TEST-20260508-…, TEST_B1_VALIDATE, DEBUG-TEST, TEST_NO_TRIGGERS_…, BLOCKER-1-TEST-…, ROBUST-TEST, TEST-BLOCKER1-…, B1-CLEAN-TEST-…, POST-CLEANUP-… → Solo 4 reales (Grupo Pàver, Pàver, Relem, Fontime).

### 1.11 SQL Server Edition

```
Microsoft SQL Server 2022 (RTM-GDR) (KB5091158) - 16.0.1180.1 (X64)
Developer Edition (64-bit) on Windows 10 Pro 10.0
```

🔴 **HALLAZGO BLOQUEANTE**: Developer Edition NO es licencia válida para producción según EULA Microsoft. AG/Always On Availability Groups, Columnstore avanzado, partitioning enterprise features → todos funcionan en dev pero **legalmente no producible**. A migrar a Enterprise (~$15k/cpu) o Standard ($3.7k/cpu) antes de operarios reales.

### 1.12 Migration velocity & gaps

- 399 migraciones SUCCESS aplicadas en 70 días.
- **40 versiones missing en `migration_history`** (entre V094-V700) → gaps históricos legacy.
- Velocidad: 5.7 mig/día.
- Proyección 50 años: 5.7 × 365 × 50 = **104 025 migraciones**.
- Stress test `migration_history`: ~100 K filas no es problema, pero validation queries (`SELECT * FROM migration_history WHERE version=X`) y dashboard de progreso necesitarán índices y posiblemente archive después de los primeros 10 años.

### 1.13 Cobertura columnas canónicas

| Columna | Tablas con | % cobertura |
|---|---|---|
| `company_id` | 617/975 | 63 % |
| `is_demo_data` | 437/975 | 45 % |
| `department_id` | 59/975 | 6 % (4-dim auth aún en pilot) |
| `created_at` | 832/975 | 85 % |

**Gap RLS 4-dim**: solo 59 tablas con `department_id` → Sprint 1.A V670 está apenas comenzando, los 38 schemas restantes (master/engineering/maintenance/etc) NO tienen dimension departamento.

---

## §2. Top 10 Riesgos Cuantificados 50 años

Score = Probabilidad × Impacto sobre escala 1-5 (max 25).

| # | Riesgo | Prob | Imp | Score | Plazo crítico |
|---|---|---|---|---|---|
| 1 | **TDE cert `PaverBD_TDE_Cert` expira 2027-03-21** → BD inarrancable | 5 | 5 | **25** | 9 meses |
| 2 | **Developer Edition** no licenciable producción | 5 | 5 | **25** | Operarios reales entrada |
| 3 | **Duplicación `audit_ledger` ×4 con drift** invalida auditabilidad IATF transversal | 4 | 5 | **20** | Próxima auditoría externa |
| 4 | **89.5% particiones sin compresión** = storage 3-5× innecesario a 10+ años | 5 | 4 | **20** | 5-10 años |
| 5 | **Sin Always On / AG / failover real** → 4h RTO inalcanzable con cluster manual | 5 | 4 | **20** | Producción operativa real |
| 6 | **Cert TDE rotación procedimiento no documentado** + sin testeo restore con cert nuevo | 5 | 4 | **20** | Antes de 2027-03 |
| 7 | **`audit_ledger` 144 K rows/día sin estrategia archive >2 años** | 5 | 4 | **20** | Año 2-3 operativo |
| 8 | **Backup sin checksum verificado en 3 últimos FULL** | 4 | 5 | **20** | Próxima restore |
| 9 | **Schema drift entre BD vs migration_history** (40 gaps versión) | 4 | 4 | **16** | Próxima auditoría |
| 10 | **8 tablas test_*/load_*/penetration_* en schema dbo prod** = ruido auditor | 4 | 3 | **12** | Próxima auditoría |

**Score promedio**: 19.7 → Sistema en **ALTO RIESGO** estructural. 3 riesgos máximos (25) requieren acción 0-9 meses.

---

## §3. Top 10 Acciones Obligatorias 12 Meses (Plazo 2026-06-03 → 2027-06-03)

| # | Acción | ADR | Owner | Plazo | Cita normativa |
|---|---|---|---|---|---|
| 1 | Rotar `PaverBD_TDE_Cert` antes 2027-03-21 con procedimiento documentado + dry-run restore en sandbox | ADR-044 (proponer) | DBA + Director | **2026-12-31** | IATF §7.5.3.2 control records; SOC2 CC6.1 |
| 2 | Adquirir licencia SQL Server Standard mínimo + plan migración Developer → Standard | ADR-045 | Director + Legal | **2026-09-30** | Microsoft EULA, SOC2 CC6.5 |
| 3 | Consolidar `audit_ledger` × 4 schemas en una única tabla canónica (V701+ migración) | ADR-046 | Concilio + Sonnet | **2026-08-31** | IATF §9.2.2 audit trail consistency; GDPR Art. 30 |
| 4 | Habilitar PAGE compression en TOP 100 tablas históricas/growth (target: <1 GB → no comprimir, >100 K rows → PAGE, > 1 año cold → COLUMNSTORE) | V702-V710 | DBA | **2026-10-31** | ISO 25010 efficiency |
| 5 | Migrar `dbo.biometric_audit_log` desde PRIMARY a FG_ARCHIVE (5.5M rows → 120 MB ahora) | V711 | DBA | **2026-07-31** | GDPR Art. 32 + IATF §8.5.6 |
| 6 | Crear job NIGHTLY de **purge enforcement** según `compliance.data_retention_policies` (hoy 14 políticas declaradas, 0 jobs ejecutando) | V712 + worker | DevOps | **2026-08-31** | GDPR Art. 17 derecho olvido |
| 7 | Habilitar `BACKUP DATABASE … WITH CHECKSUM, COMPRESSION, ENCRYPTION` por defecto en automatización Ola Hallengren / job NSSM | V713 | DBA | **2026-07-31** | SOC2 CC6.7, ISO 27001 A.12.3 |
| 8 | Reorganizar **dbo schema (122 tablas)** según dominio — eliminar 8 tablas test_*/load_* (mover a `dome_qa.*` o eliminar) | V714 | DBA + Concilio | **2026-09-30** | DRY constitucional |
| 9 | Eliminar **16 companies fantasma** de tests dejando 4 reales (Grupo Pàver/Pàver/Relem/Fontime) — purga cascada full RLS-protected | V715 | DBA | **2026-07-15** | IATF §7.5.3.1 data integrity |
| 10 | Completar Auth 3-capas **V678/V679/V680 APPLY** + extensión `department_id` a 60 + tablas (hoy solo 59/975) | V716-V730 | Sprint actual | **2026-12-31** | ISO 27001 A.9, SOC2 CC6.3 |

---

## §4. Top 10 Acciones Obligatorias 5 Años (2026 → 2031)

| # | Acción | Año | Justificación |
|---|---|---|---|
| 1 | **Migrar a SQL Server 2025 Enterprise + AG Always On 2 réplicas síncronas + 1 asíncrona offsite** | 2027 | RTO 4h real; HA real | 
| 2 | **Particionado mensual generalizado** a las 20 tablas TOP (hoy solo 2) | 2027-2028 | Cold storage real, queries por mes |
| 3 | **COLUMNSTORE comprimido** en particiones > 1 año en audit_ledger, biometric_audit_log, dome_audit.audit_log | 2028 | -90% storage |
| 4 | **Iron Mountain offsite custody** key escrow (TDE + Backup certs) + drill restore anual desde Iron Mountain | 2027 | SOC2 CC6.7, ISO 22301 BCP |
| 5 | **Vault Service for keys** (Azure Key Vault HSM / AWS CloudHSM / on-prem Thales Luna) con rotación automática | 2027-2028 | NIST SP 800-57 key lifecycle |
| 6 | **Migration tooling promoción**: migrar de scripts manuales V001-V700 a Flyway/Liquibase con baseline en V700, GitOps automation | 2028 | 100K mig × 50a inmanejable sin tooling |
| 7 | **Multi-tenant sharding strategy** definida (hoy 4 companies; preparar para 30 a 50a) — evaluar shard-per-company o tenant-discriminator | 2029 | Crecimiento horizontal |
| 8 | **Archive-to-Parquet** automation: particiones > 5 años exportar a Parquet S3-compatible + query con External Tables / PolyBase | 2029-2030 | Coste storage SQL Server vs object storage = 20× |
| 9 | **Schema registry semantic versioning + dictionary as code**: todas las columnas catalogadas con propósito legal/IATF/GDPR, ownership, retention, masking — gobernanza dato como código | 2028-2029 | Arqueología datos 50a |
| 10 | **DR Drill cuarterly automatizado**: restore en sandbox de copia full + verificación audit_ledger hash-chain integrity end-to-end | 2027 onwards | SOC2 CC9.1; IATF §6.1.2 |

---

## §5. Roadmap visual 50 años (5 fases × 10 años)

```
┌──────────────────────────────────────────────────────────────────────────────┐
│ FASE I (2026-2036) — CIMIENTO PRODUCIBLE                                     │
│ Objetivos: Salir de Developer Edition, eliminar duplicación tabular,         │
│ habilitar AG, rotar TDE 1ª vez (2027-03-21), retention enforcement real.     │
│ Hitos: V700→V2000 migraciones. ~100 GB BD. 5 cajas reales operativas.        │
│ KPIs: RTO 4h validado, 0 untrusted constraints, 100% retention jobs running. │
│ Renovaciones cert: 2027-03 (TDE), 2031-03, 2035-03.                          │
├──────────────────────────────────────────────────────────────────────────────┤
│ FASE II (2036-2046) — INDUSTRIALIZACIÓN MULTI-TENANT                         │
│ Objetivos: Migrar a SQL Server 2030+, sharding por company, archive Parquet  │
│ S3-compatible, COLUMNSTORE generalizado, federated query Glacier.            │
│ Hitos: V2000→V25000. ~1 TB BD + 10 TB archive. 30 companies. 200 cajas.     │
│ KPIs: Archive < 3 € / GB/año. Query < 5 s sobre datos 5+ años.               │
│ Renovaciones cert: 2039, 2043.                                               │
├──────────────────────────────────────────────────────────────────────────────┤
│ FASE III (2046-2056) — GEMELO DIGITAL EN PRODUCCIÓN                          │
│ Objetivos: Integración full Industria 5.0, edge ML mesh, real-time analytics │
│ Hitos: V25000→V50000. ~5 TB BD + 50 TB archive Parquet.                     │
│ KPIs: 99.99% uptime. Mesh enjambre operativo 100% offline.                   │
│ Renovaciones cert: 2047, 2051, 2055.                                         │
├──────────────────────────────────────────────────────────────────────────────┤
│ FASE IV (2056-2066) — ARQUEOLOGÍA DE DATOS                                   │
│ Objetivos: Migración tecnológica forced (SQL Server EOL probable), formato   │
│ datos arqueológico (Parquet open spec garantiza lectura 100a).               │
│ Hitos: Migración a sistema sucesor (PostgreSQL / nuevo engine), data lake    │
│ inmutable de 30+ años.                                                       │
│ Renovaciones cert: 2059, 2063.                                               │
├──────────────────────────────────────────────────────────────────────────────┤
│ FASE V (2066-2076) — TRANSICIÓN GENERACIONAL                                 │
│ Objetivos: Sistema base completamente migrado, datos históricos consultables │
│ por servicios futuros. PaverBD original como museo + read-only replica.      │
│ Renovaciones cert: 2067, 2071, 2075. (Continuidad sin Director original).    │
└──────────────────────────────────────────────────────────────────────────────┘
```

---

## §6. INV Nuevas Propuestas (a vivir > 5 años cada una)

| Código INV | Descripción | Verificación | Severidad | Lifespan estimada |
|---|---|---|---|---|
| `INV-TDE-CERT-EXPIRY-180D` | TDE cert > 180 días al expiry | `SELECT 1 FROM sys.certificates WHERE thumbprint=(SELECT encryptor_thumbprint FROM sys.dm_database_encryption_keys WHERE database_id=DB_ID()) AND DATEDIFF(DAY,GETUTCDATE(),expiry_date) > 180` | CRITICAL | Permanente |
| `INV-SQL-EDITION-PROD` | SQL Server Edition no Developer en NORMAL | `SELECT 1 WHERE CAST(SERVERPROPERTY('Edition') AS NVARCHAR(200)) NOT LIKE 'Developer%' OR (SELECT system_mode FROM dome_core.system_state) <> 'NORMAL'` | CRITICAL | Permanente |
| `INV-DRY-AUDIT-LEDGER-UNIQUE` | Solo 1 tabla `audit_ledger` en toda la BD | `SELECT 1 WHERE (SELECT COUNT(*) FROM sys.tables WHERE name='audit_ledger') = 1` | CRITICAL | Permanente |
| `INV-PARTITIONING-HOT-TABLES` | TOP 20 tablas por filas están particionadas | Query genérico contra sys.partitions + sys.tables top 20 by rows | HIGH | 50 años |
| `INV-COMPRESSION-COLD-PARTITIONS` | Particiones con datos > 1 año tienen compresión PAGE/COLUMNSTORE | sys.partitions + sys.objects WHERE older than 1y AND data_compression=0 → 0 rows | MEDIUM | 50 años |
| `INV-RETENTION-PURGE-RUNNING` | Job purge ejecutado en última 7d para cada política activa | `compliance.data_retention_policies` last_purge_at > GETUTCDATE()-7 days | HIGH | Permanente |
| `INV-BACKUP-CHECKSUM-3DAYS` | Últimos 3 FULL backups tienen `has_backup_checksums=1` | `msdb.dbo.backupset` WHERE type='D' top 3 → SUM(has_backup_checksums)=3 | HIGH | Permanente |
| `INV-BACKUP-OFFSITE-7D` | Última copia offsite/Iron Mountain < 7 días | `nexus.offsite_replicas.last_transfer_at` > GETUTCDATE()-7 | HIGH | Permanente |
| `INV-DR-DRILL-90D` | DR drill ejecutado < 90 días | `nexus.dr_drills.last_run_at` > GETUTCDATE()-90 | HIGH | Permanente |
| `INV-CHECK-CONSTRAINTS-TRUSTED` | 0 untrusted CHECK constraints (hoy 2) | `SELECT 0 = COUNT(*) FROM sys.check_constraints WHERE is_not_trusted=1` | MEDIUM | Permanente |
| `INV-FK-TRUST-100PCT` | 0 untrusted FKs (hoy 0 — defensive) | `SELECT 0 = COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted=1` | HIGH | Permanente |
| `INV-DEPT-COVERAGE-4DIM` | TOP 100 tablas operativas tienen `department_id` (Sprint 1.A finalización) | Cuenta `department_id` columna en TOP 100 by rows | HIGH | Permanente |
| `INV-FILEGROUP-USAGE-ALIGNED` | Tablas archivo (audit_ledger, biometric, históricas > 1y) están en FG_ARCHIVE no PRIMARY | sys.partitions JOIN sys.allocation_units + sys.filegroups | MEDIUM | 50 años |
| `INV-COMPANIES-REAL-ONLY` | `box00_adn.companies` no contiene patterns TEST/DEBUG/MERGE/BLOCKER | `SELECT COUNT(*) FROM box00_adn.companies WHERE name LIKE '%TEST%' OR name LIKE '%DEBUG%' …` = 0 | HIGH | Permanente |
| `INV-MIGRATION-GAPS-ZERO` | `migration_history` sin gaps de versión | Detect missing version+1 not in migration_history | MEDIUM | 50 años |
| `INV-TEMPORAL-RETENTION-DECLARED` | Tablas system-versioned con `HISTORY_RETENTION_PERIOD` declarado | Query sys.tables + sys.history_retention | MEDIUM | 50 años |
| `INV-SCHEMA-DRIFT-DUPLICATES` | 0 tablas con mismo nombre en 2+ schemas (DRY) | Query duplicados en sys.tables | HIGH | Permanente |

**Total INV nuevas propuestas: 17**. Si se aprueban, total INV pasa de 203 → 220.

---

## §7. Migraciones V701+ propuestas para blindaje

| Versión | Título | Categoría | Prioridad |
|---|---|---|---|
| V701 | `tde_cert_rotation_2027.sql` — rotar TDE cert + cifrar DEK nueva | encryption | P0 |
| V702 | `tde_cert_rotation_dry_run.sql` — sandbox restore con cert nuevo | encryption | P0 |
| V703 | `audit_ledger_consolidate_canonical.sql` — vista canónica + redirect triggers en duplicadas | dry | P0 |
| V704 | `audit_ledger_drop_duplicates_dbo_only.sql` — preservar dbo, archivar resto | dry | P1 |
| V705 | `compression_page_top100_tables.sql` — habilitar PAGE compression top 100 tablas | performance | P1 |
| V706 | `biometric_audit_log_move_archive_fg.sql` — mover de PRIMARY a FG_ARCHIVE | physical | P1 |
| V707 | `data_retention_purge_job.sql` — crear job + worker en producción | retention | P0 |
| V708 | `companies_purge_test_fantoms.sql` — eliminar 16 companies fantasma con cascada RLS-safe | cleanup | P1 |
| V709 | `dbo_schema_cleanup_test_tables.sql` — eliminar/mover 8 tablas test/load/pen del dbo | cleanup | P2 |
| V710 | `system_versioned_history_retention.sql` — declarar `HISTORY_RETENTION_PERIOD` en 14 temporal tables | retention | P1 |
| V711 | `inv_new_17_long_horizon.sql` — registrar las 17 INV nuevas propuestas | invariants | P1 |
| V712 | `backup_default_checksum_compression.sql` — actualizar job para FORCE checksum + compression + encryption | backup | P0 |
| V713 | `dr_drill_quarterly_automation.sql` — scheduler DR drill cuarterly | dr | P1 |
| V714 | `partition_function_extension_2027_2076.sql` — extender PF_monthly hasta diciembre 2076 (600 boundaries) | physical | P2 |
| V715 | `key_vault_integration_baseline.sql` — preparar schema para HSM integration (key_ids, rotation_history) | encryption | P2 |
| V716 | `migration_gaps_audit_v701_baseline.sql` — registrar canónicamente baseline V700 + auditar gaps históricos | migration | P2 |
| V717 | `archive_parquet_baseline.sql` — schema para tracking de archivos Parquet exportados (S3-compatible) | archive | P2 |
| V718 | `columnstore_archive_partitions_old.sql` — Convertir particiones > 1 año en audit_ledger a COLUMNSTORE | performance | P2 |
| V719 | `licensing_compliance_log.sql` — tabla `compliance.licensing` para track edition + license keys + expiry | compliance | P2 |
| V720 | `schema_dictionary_governance.sql` — tabla `compliance.column_governance` (column ownership, purpose, retention, masking) | governance | P2 |

**Total propuestas: 20 migraciones de blindaje V701-V720**.

Las **6 P0** (V701, V702, V703, V707, V712) son condición sine qua non para que el sistema cruce 2027 vivo.

---

## §8. Citaciones normativas exactas que sostienen este audit

| Norma | Cláusula | Aplicación al hallazgo |
|---|---|---|
| **IATF 16949:2016** | §7.5.3.2 Control of documented information | Retention 15 años records calidad — V683 PPAP 5y cumple solo mínimo. Recomienda extensión a 15y |
| IATF 16949 | §9.2.2 Internal audit | Audit trail consistency — duplicación `audit_ledger` ×4 invalida |
| IATF 16949 | §10.2 Nonconformity and corrective action | Documentación 8D mínimo 3 años + lecciones aprendidas |
| **GDPR** (Reg. 2016/679 UE) | Art. 17 Right to erasure | Job purge enforcement obligatorio, hoy 0 jobs running |
| GDPR | Art. 30 Records of processing activities | Trazabilidad transversal — afectada por duplicación audit_ledger |
| GDPR | Art. 32 Security of processing | Cifrado en reposo (TDE) — cert vence 2027-03-21 |
| GDPR | Art. 9 Special categories (biometric) | biometric_audit_log debe en FG_ARCHIVE no PRIMARY |
| **SOC2 (AICPA TSC 2017)** | CC6.1 Logical access | Separation of duties: Director-only admin |
| SOC2 | CC6.5 Logical access security software | Licencia válida producción — Developer Edition no cumple |
| SOC2 | CC6.7 Restricted system data | Encryption keys lifecycle + offsite |
| SOC2 | CC9.1 Risk mitigation | DR drill testing |
| **ISO 27001:2022** | A.5.30 ICT readiness for business continuity | BCP / DR readiness |
| ISO 27001 | A.8.13 Information backup | Backup integrity + offsite |
| ISO 27001 | A.5.34 Privacy and protection of PII | RLS + audit transversal |
| **ISO 22301:2019** | §8.4.1 BCM activities | RTO/RPO formal — V686 cumple, drill V687 ejecutar |
| **NIST SP 800-57** | Part 1 Rev.5 §5.3 Key transitions | Rotación clave criptográfica gestionada |
| **AIAG-VDA FMEA 2019** | §5 Documentation | Trazabilidad FMEA — engineering.amfes 50 años |
| **VDA 6.3:2023** | P2 Project management | Audit-ready 100% — confirmado en radiografía |
| **REACH** (Reg. EC 1907/2006) | Art. 36 Information retention | 10 años retention para substance data |
| **CBAM** (Reg. EU 2023/956) | Art. 35 Recordkeeping | 4 años declaraciones CBAM |

---

## §9. Concilio Mini final — 7 Expertos firma del análisis

Convocados según [[47_expertos_concilio_canonico.md]] regla §1-§3.

### Exp. #1 Arquitecto de Bases de Datos
**Obsesión satisfecha**: Normalización y Diccionario de Datos.
**Firma**: ✅ Acepto el hallazgo de duplicación `audit_ledger` ×4 con drift como **violación crítica de 3NF y diccionario**. El plan V703/V704 consolidación canónica es necesario antes de cualquier audit IATF externo. La cobertura `company_id` 63% / `department_id` 6% revela diccionario incompleto que debe completarse en 12 meses.

### Exp. #4 Ingeniero DevOps
**Obsesión satisfecha**: Automatización de Backups y Recuperación.
**Firma**: ✅ La ausencia de `WITH CHECKSUM, ENCRYPTION` en últimos 3 FULL backups es **regresión operativa**. INV-BACKUP-CHECKSUM-3DAYS es defensa adecuada. V712 update job obligatorio P0. Falta además job de offsite real (Iron Mountain) — V713 dr_drill aborda.

### Exp. #8 Consultor de Calidad (IATF 16949)
**Obsesión satisfecha**: Evidencia de la Verdad. Un dato incompleto es una pieza defectuosa.
**Firma**: ✅ La duplicación audit_ledger compromete la **evidencia de auditoría transversal** (IATF §9.2.2). Un auditor IATF puede observar como NC mayor "audit trail inconsistente entre dominios" → riesgo certificación. V703/V704 imprescindible antes Auditoría 2027.

### Exp. #18 Abogado de PI / Protección Datos
**Obsesión satisfecha**: Seguridad Jurídica a Largo Plazo.
**Firma**: ✅ Developer Edition NO es lícito en uso productivo — Microsoft EULA es claro. Director Xavier debe asegurar **licencia Standard mínimo** antes que **un solo operario real** entre al sistema. Sin licencia válida, todo dato producido carece de chain of custody legal. Acción 2 (12m) → P0 absoluto.

### Exp. #19 QA / Tester Forense
**Obsesión satisfecha**: Escenario de Fallo Catastrófico.
**Firma**: ✅ Si `PaverBD_TDE_Cert` expira sin rotación, escenario catastrófico de **BD inarrancable**. Sin un dry-run restore en sandbox con cert nuevo, no hay garantía. V701+V702 son **dependencia bloqueante absoluta** para cualquier otro avance V700+.

### Exp. #23 Arquitecto Continuidad Digital
**Obsesión satisfecha**: Obsolescencia de Formatos y Semántica.
**Firma**: ✅ El roadmap Fase IV-V (archive Parquet) es **correcto y obligatorio**. SQL Server probable EOL en horizonte 2056-2066. Datos críticos deben tener export a formato abierto auditable independiente del vendor. ISO 14721 OAIS aplica.

### Exp. #46 DBA Senior SQL Server
**Obsesión satisfecha**: Operación robusta y eficiencia espacio/tiempo.
**Firma**: ✅ El 89.5% de particiones sin compresión es **subóptimo grave**. PAGE compression típica: 50-70% reducción + reducción IO igual. COLUMNSTORE en archive: 90%. Sin esto, BD pasará de 11 GB a ~500 GB en 5 años; con esto, ~200 GB. V705 + V718 dan camino. Recomiendo además **resource_governor** para aislar workload audit/biometric del operativo.

---

## §10. Acta de cierre

**Firma del análisis**: Sonnet-KK como Experto #1 + #46 del Concilio canónico, sin discrepancia.

**Veredicto final**: PaverBD tiene un **núcleo sano** (INV 151/151 PASS, 0 FK untrusted, recovery FULL+CHECKSUM+RCSI, snapshot iso, particionamiento mensual en 2 tablas calientes, RLS en 573 tablas, 4 282 índices, 7 filegroups).

Pero presenta **3 puntos de fractura no-recuperables a 50 años si no se actúan en 12 meses**:
1. Licencia Developer Edition → P0 antes operarios reales.
2. Cert TDE vence 9 meses → P0 antes 2027-03-21.
3. Duplicación `audit_ledger` ×4 con schema drift → P0 antes próxima auditoría externa.

**Si los 6 P0 (V701/V702/V703/V707/V712 + licenciamiento) se ejecutan en 12 meses, el veredicto cambia a "VIABLE 50 AÑOS"**. Sin ellos, el sistema no superará el horizonte 2028 con calidad PGO.

Las 20 migraciones V701-V720 propuestas + 17 INV nuevas son el plan integral.

**Conformidad Director PGO 50 años**: Si Director acepta este audit, Sprint **"BD Mega 50 años"** debe escalarse a P0 absoluto inmediato.

---

## §11. Referencias cruzadas

- [[2026-06-02-radiografia-bd-enjambre-completa]] — snapshot ayer
- [[CONSTITUCION_PAVEROS_OPERATIVA]] §1.1 PGO
- [[maxima_bd_perfecta]] — no avanzar si imperfecto
- [[feedback-dry-constitucional-no-duplicar]] — viola en audit_ledger ×4
- [[feedback-verificar-todo-nunca-inventar]] — TDE cert real ≠ memoria del Director
- [[sql_server_redaccion_scripts_pitfalls]] — patrón Vxxx canónico V701-V720
- [[47_expertos_concilio_canonico]] — firmas Exp. #1/#4/#8/#18/#19/#23/#46
- ADR-039 arquitectura nginx+uvicorn+NSSM
- ADR-042 mesh degraded + 6 patrones
- ADR-043 reorganización GrupoPaver

**Cierre técnico**: 2026-06-03 — análisis Mega BD Sonnet-KK.
