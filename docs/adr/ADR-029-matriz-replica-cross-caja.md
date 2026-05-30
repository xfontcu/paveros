# ADR-029 — Matriz Réplica Cross-Caja (flujos inter-departamentales)

- **Status:** `accepted`
- **Fecha decisión:** 2026-05-30
- **Autor(es):** Opus 4.7 (Concilio Forense Mitocondrial Bloque D Experto 9 Logística + 10 Compras + DBA)
- **Drop / sunset date:** N/A — directiva permanente
- **Bibliografía**: ADR-025 enjambre · ADR-005 RLS doble marca · `2026-05-29-concilio-46-expertos-enjambre.md` GAP-D-2

---

## Contexto

ADR-025 estableció: cada caja departamental tiene réplica RO filtrada por **dominio departamental** (engineering en caja Ingeniería, production en caja Producción, etc.).

Concilio Forense Bloque D 2026-05-29 Experto 9 Logística + Experto 10 Compras detectaron gap CRÍTICO: los flujos de negocio más importantes son **cross-departamentales**:

1. **Trazabilidad lote** (Producción → Calidad → Expedición): caja Logística necesita ver estado inspección Calidad
2. **Scorecard proveedor** (Compras → Calidad): caja Compras necesita NC + 8D para evaluar Kraljic
3. **Facturación inter-company** (Páver → Relem → Fontime): caja Administración escribe a Hub no réplica RO
4. **OT manufacturing** (Maintenance → Production): caja Producción necesita work_orders con drawing aprobado
5. **PPAP** (Engineering → Quality → Commercial): cliente OEM exige cadena completa

Sin matriz formal, H3 POC tendrá que resolver ad-hoc → riesgo divergencias y re-trabajo en H4.

---

## Decisión — Matriz Réplica por Caja Departamental

### Esquema por caja (15 cajas H5)

| Caja Departamental | Schemas DOMINIO PROPIO | Schemas REPLICADOS CROSS-CAJA (RO) | Justificación cross |
|---|---|---|---|
| **Hub HA primario** | TODOS (master de verdad) | — | Single source of truth |
| **Caja Dirección** | dome_core · ai (decision_audit) | TODOS (read-only) | Director omnisciencia (D1) |
| **Caja Ingeniería** | engineering · cad_files | quality.die_quality_incidents · quality.feasibility_studies · master.machines · spare_parts.* | VISI requiere calidad + máquinas |
| **Caja Producción** | production · telemetry · oee | engineering.dies · engineering.die_components · maintenance.work_orders · maintenance.maintenance_schedules · quality.control_plans · ai.predictions | Operario kiosco ve OT+plan+componentes |
| **Caja Calidad** | quality · spc · ppap | engineering.dies · engineering.die_components · engineering.product_versions · production.production_runs · master.machines · supply.supplier_materials | Inspector necesita die+producto+lote |
| **Caja Mantenimiento** | maintenance · gmao | engineering.dies · engineering.die_components · spare_parts.* · master.machines · telemetry.oee_shifts · ai.predictions | Predictivo + work orders |
| **Caja Recambios/Almacén** | spare_parts · master.locations | engineering.die_components · maintenance.work_orders · procurement.purchase_orders · quality.incoming_inspections · supply.suppliers | Smart-code MDCT + reorder + inspección recepción |
| **Caja Logística/Expedición** | logistics · shipping | engineering.products · quality.lot_certificates · quality.incoming_inspections · production.production_runs · commercial.orders | Trazabilidad lote E2E |
| **Caja Compras** | procurement · supply | quality.nonconformity_reports · quality.eight_d_reports · supply.supplier_materials · engineering.spare_parts · costing.* | Scorecard Kraljic + PPM defecto |
| **Caja Comercial** | commercial · quotations | engineering.products · engineering.product_versions · costing.cost_estimates · production.oee_per_die · quality.ppap_submissions | Oferta + DNA match + PPAP cliente |
| **Caja RRHH** | rrhh · safety · iluo | box00_adn.staff · box00_adn.companies · master.departments · accounting.payroll_summary | Convenio + bienestar + EPI |
| **Caja Administración** | accounting · financial | commercial.orders · commercial.invoices · supply.purchase_orders · accounting.inter_company | Facturación inter-company (escritura via Hub) |
| **Caja Compliance/Auditoría** | compliance · audit · gdpr | TODOS los anteriores (RO) | Auditor IATF acceso unificado |
| **Caja IT/DevOps** | dome_core.deployments · ai.models · telemetry.ti | nexus.* · ai.* (con cache) | Monitoring infra |
| **Caja I+D** | innovation · rdi | engineering.* · ai.knowledge_base | Investigación |

### Reglas de réplica

1. **Sentido**: Hub → cajas SIEMPRE (master-slave, NUNCA federación P2P entre cajas).
2. **Filtro RLS company_id**: cada réplica filtra por `company_id` del JWT que originó la consulta.
3. **Filtro is_demo_data**: réplicas heredan ADR-005 doble marca seed/demo.
4. **Latencia objetivo**:
   - SINCRÓNICO (AG síncrono): `quality.calibration_records`, `quality.control_plans`, `quality.dimensional_measurements` (precisión metrología — Experto 41)
   - ASÍNCRONO (lag ≤ 1 s): resto schemas (lecturas no críticas)
5. **Eventos de escritura cross-caja**: NUNCA escribir directamente desde caja a tabla replicada. Siempre vía endpoint Hub que valida + audita + replica de vuelta.

---

## Patrón implementación

### Always On Availability Group config

```sql
-- Hub primary
CREATE AVAILABILITY GROUP AG_PaverOS_Quality_Critical
WITH (
    AUTOMATED_BACKUP_PREFERENCE = SECONDARY,
    AVAILABILITY_MODE = SYNCHRONOUS_COMMIT,  -- crítico metrología
    FAILOVER_MODE = AUTOMATIC
)
FOR DATABASE PaverBD
REPLICA ON
    'HUB-PRIMARY' WITH (...),
    'HUB-SECONDARY' WITH (AVAILABILITY_MODE = SYNCHRONOUS_COMMIT, ...),
    'CAJA-CALIDAD' WITH (AVAILABILITY_MODE = ASYNCHRONOUS_COMMIT, ...);

CREATE AVAILABILITY GROUP AG_PaverOS_Standard
WITH (AVAILABILITY_MODE = ASYNCHRONOUS_COMMIT, FAILOVER_MODE = MANUAL)
FOR DATABASE PaverBD
REPLICA ON
    'HUB-PRIMARY' WITH (...),
    -- ... resto cajas en modo async
```

### Tablas replicación dirigida

```sql
-- Migración V593 propuesta: tabla mapeo schema → caja
CREATE TABLE dome_core.replication_map (
    id              UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    caja_id         UNIQUEIDENTIFIER NOT NULL,  -- FK nexus.boxes
    schema_name     NVARCHAR(50) NOT NULL,
    table_name      NVARCHAR(128) NULL,         -- NULL = todo el schema
    replication_mode NVARCHAR(20) NOT NULL CHECK (replication_mode IN ('synchronous', 'asynchronous', 'log_shipping')),
    is_writable     BIT NOT NULL DEFAULT 0,     -- siempre 0 excepto Hub
    priority        INT NOT NULL DEFAULT 100,   -- orden de propagación
    created_at      DATETIME2 DEFAULT SYSUTCDATETIME(),
    notes           NVARCHAR(500) NULL
);
```

---

## Consecuencias

### Positivas
1. **Trazabilidad cross-caja garantizada**: Logística ve calidad del lote sin viajar a Hub.
2. **Scorecard Kraljic correcto**: Compras tiene NC + 8D actualizados.
3. **Metrología sin lag**: AG síncrono para tablas críticas (Experto 41 satisfecho).
4. **Continuidad operativa cajas**: si Hub cae, cada caja sigue lectura con datos cross-caja.
5. **Auditor IATF feliz**: caja Compliance ve todo (RO).
6. **PGO**: matriz documentada → siguiente Dev sabe qué replica dónde.

### Negativas / Trade-offs

| Trade-off | Mitigación |
|---|---|
| Storage multiplicado: ~3 GB BD × 15 cajas × promedio 30% replicado = ~13 GB | Aceptable: HDDs industriales 4 TB. Costo marginal |
| Complejidad mantenimiento 5+ AGs | Documentación + drill mensual ADR-027 |
| Latencia AG síncrono metrología | Mitigación: solo 3 tablas síncronas, resto async <1s |
| Caja Auditor "ve todo" → privilegio Auditor L5+ | Audit trail interno caja Auditor (quién consultó qué) |

---

## Plan implementación

### Fase H3 POC (1 Hub + 1 Caja Ingeniería)
1. ✅ ADR-029 (este archivo)
2. Migración V593: `dome_core.replication_map` tabla
3. Poblar replication_map con matriz de arriba
4. Config 2 AGs en POC: AG_Critical (sync) + AG_Standard (async)
5. Validar latencia real medida

### Fase H4 (escalado 5 cajas)
6. Replicar mapa a 5 cajas departamentales
7. Drill cross-caja: simular fallo caja Calidad → caja Compras puede usar datos cached + alarma
8. Smoke E2E trazabilidad lote cross-caja

### Fase H5 (15 cajas completo)
9. Optimización: si AG escala > 8 réplicas síncronas, dividir en sub-AGs por empresa
10. Invariante INV-CROSS-CAJA-LATENCY: lag medio por tabla síncrona ≤ 500ms

---

## Firma

**Director Xavier Fontcuberta** firma matriz cross-caja 2026-05-30.

**Concilio**: Experto 9 Logística · 10 Compras · 31 DBA · 41 Metrología · 26 Auditor.

**ADRs relacionados**: ADR-025 enjambre · ADR-027 RTO/RPO · ADR-005 doble marca.
