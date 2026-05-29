# 🏛️ Concilio Forense Mitocondrial — 46 Expertos vs Arquitectura Enjambre
## Sesión 2026-05-29 | Director firma directiva permanente Hub-Cajas air-gapped

**Orden Director Xavier Fontcuberta**: *"reune a todos los expertos y que analicen en modo forense mitocondrial a PaverOs con la nueva estructura de enjambre, tienen que cubrir al 110% todas sus obsesiones"*.

**Fuente obsesiones**: `F:/PaverOS/archive/paverbd-pre-paveros/root-docs/INFORME_FORENSE_46_EXPERTOS.md` (2026-04-06).
**Arquitectura referencia**: `F:/PaverOS/docs/adr/ADR-025-paveros-enjambre-hub-cajas-airgapped.md`.
**Método**: 4 bloques temáticos paralelos (Sonnet ×4) + Opus consolidación. Modo forense honesto.

---

## 1. Veredicto global — 46 Expertos

| Bloque | Expertos | ✅ 110% | 🟡 Parcial | ❌ Falta |
|--------|----------|--------|----------|---------|
| **A — Operativa/Manufactura** (3,5,7,15,16,17,19,20,23,27,28,39,40) | 13 | 5 | 5 | 3 |
| **B — Calidad/Compliance** (4,12,13,21,26,41,42,44) | 8 | 2 | 5 | 1 |
| **C — IT/Arquitectura** (11,22,29,30,31,32,34,43) | 8 | 1 | 4 | 3 |
| **D — Negocio/Personas** (1,2,6,8,9,10,14,18,24,25,33,35,36,37,38,45,46) | 17 | 7 | 10 | 0 |
| **TOTAL** | **46** | **15 (33%)** | **24 (52%)** | **7 (15%)** |

**Interpretación honesta**:
- La arquitectura enjambre es **estructuralmente correcta** (decisión macro M4 — único score 10/10 ronda 1 ADR-025).
- 1/3 de expertos confirman mejora 110% sobre situación actual.
- 1/2 ven cumplimiento pero con gaps específicos resolubles (24 parciales).
- 15% señalan ❌ gaps que **bloquean H3 POC** si no se cierran en H2.

---

## 2. Los 7 ❌ Gaps que bloquean H3 POC

### 🔴 G-A1 — Experto 17 Jefe Taller Prensas: Tonnage Gate frontend ausente
**Riesgo**: seguridad industrial activa. Motor BD existe, planta no ve alertas sobrecarga prensa → rotura troquel sin alerta. **Acción**: `TonnageGateDashboard.tsx` + worker `nexus.event_bus`. Sprint H1.

### 🔴 G-A2 — Experto 27 Planificador Producción: 15 bare exceptions simulations.py
**Riesgo**: planificador recibe simulaciones inválidas sin diagnóstico. Bloqueante para Canal telemetría inversa H3 (propaga datos corruptos al Hub). **Acción**: handlers específicos. Sprint H1.

### 🔴 G-A3 — Experto 7 Mantenimiento: /ai/predictions sin auth
**Riesgo**: vulnerabilidad intra-red. 4 endpoints accesibles sin JWT. **Acción**: añadir Depends(get_current_user). Sprint actual V560+.

### 🔴 G-B1 — Experto 13 Medioambiente: Huella carbono TI ausente ISO 14067
**Riesgo**: ESG Dashboard sin emisiones propias del enjambre (+3-5x consumo vs monolito). Boundary incompleto ISO 14001. **Acción**: tabla `sustainability.ti_infrastructure_power` + KPI inferencias/kWh.

### 🔴 G-C1 — Expertos 30+32 SW+DevOps: Hub Sync Service sin diseño interno
**Riesgo**: SPOF 2º nivel sin HA propio. Schema migration multi-réplica no especificada. **Acción**: ADR suplementario DT-ADR025-02 con HA activo-pasivo + protocolo migración ordenada. Diseñar **H2 antes H3**.

### 🔴 G-C2 — Experto 32 DevOps: Pipeline air-gapped sin diseñar
**Riesgo**: enjambre que no se puede actualizar operativamente. Sin pipeline código (vs solo modelos IA via NATS) ni rollback por caja ni health dashboard cross-caja ni alerting out-of-band. **Acción**: ADR-026 DevOps Edge.

### 🔴 G-C3 — Experto 43 Energía: Balance energético ausente
**Riesgo**: enjambre H5 consume 17.500-26.700 kWh/año vs 4.400-5.250 monolito. ISO 14067 obliga declararlo. **Acción**: análisis kWh delta + tabla monitorización smart PDU/IPMI por caja.

---

## 3. Los 10 🟡 Gaps Parciales más críticos (top priorización)

| # | Experto | Gap | Acción 110% |
|---|---------|-----|-------------|
| 1 | 33 UX Designer | DT-ADR025-05 device→nexus.boxes FK pendiente | Escalar de V572 a pre-requisito H3 bloqueante |
| 2 | 9 Logística + 10 Compras | Matriz réplica cross-caja no definida | DT-ADR025-03 — qué schemas a qué cajas para flujos cross-departamentales |
| 3 | 4 Calidad + 26 Auditor | Hash IA cosign no persiste en registros calidad IATF | Columnas `ai_model_hash` en NC/8D/PPAP + INV-IATF-AI-HASH-QUALITY |
| 4 | 44 BCP/DR | RTO/RPO Hub sin SLA formal + sin protocolo escritura modo degradado | ADR suplementario ISO 22301 + drill mensual INV-HUB-HA-RTO-TEST |
| 5 | 41 Metrología | Lag réplica calibration_records → inconsistencia MSA | AG Synchronous-Commit para tablas CALIDAD_CRITICA + bypass authoritative |
| 6 | 1 Director General | Confunde observabilidad &lt;5s con cognición batch semanal | Documento dos capas saber: visibilidad vs aprendizaje IA |
| 7 | 22 Mant. Eléctrico | Buffer IoT local cuando Hub caído (réplica RO no acepta escritura) | Tabla `production.iot_buffer` en SQL local caja + flush al restaurar Hub |
| 8 | 29 Data Analyst | KPIs cross-domain requieren JOIN — réplicas RO por dominio impiden | Schema payload telemetría inversa + vista materializada Hub |
| 9 | 31 DBA | AG >8 réplicas RO no soportado nativamente SQL Server | Topología múltiples AGs o log shipping híbrido para H5 |
| 10 | 36 Controller | financial_controller.py sin require_security_level — bug amplifica en 15 cajas | Fix sprint H1 antes replicar |

---

## 4. Los 15 Expertos donde enjambre supera 110%

Confirman mejora estructural sobre monolito:
- **Operativa**: 3 Producción (aislamiento GPU), 5 Ingeniería (caja O1 candidata VISI), 16 Taller Troqueles, 19 CNC Senior, 23 Mant. Mecánico, 39 Matricería, 40 Procesos
- **Compliance**: 26 Auditor Interno (audit-chain Hub unívoco), 42 Legal (TISAX L4 estructural)
- **IT**: 34 Doc/Cascada (hash modelo en respuestas IA — primer ERP industrial audit-by-design)
- **Negocio**: 6 RRHH/PGO (41 cajas constitucionales materializadas), 14 Mejora Continua (continual learning = Kaizen digital), 18 Almacén Recambios (90% queries locales caja), 25 RRHH Nóminas, 35 Formación/ILUO, 37 I+D (caso uso motivador ADR), 45 PGO, 46 5S

---

## 5. Plan de cierre antes H3 POC

### Fase 0 — Quick wins sprint actual (V560-V570)
- G-A3 fix /ai/predictions sin auth (1 día)
- G-A2 simulations.py 15 bare exceptions (2 días)
- G-A1 TonnageGateDashboard.tsx P0 (3 días)
- Fix bugs heredados que amplifican en 15 cajas: backup.py + financial_controller.py require_security_level

### Fase 1 — Documentos H2 (antes hardware H3)
- G-C1 DT-ADR025-02 Hub Sync Service diseño interno
- G-C2 ADR-026 DevOps Edge pipeline air-gapped
- G-C3 Análisis energético + ISO 14067 update
- G-B1 sustainability.ti_infrastructure_power schema
- 🟡-3 Hash IA en registros calidad (V586+)
- 🟡-4 ADR ISO 22301 RTO/RPO + protocolo Hub-down
- 🟡-1 Matriz cross-caja DT-ADR025-03
- 🟡-7 DT-ADR025-05 device→box FK escalar a P0
- 🟡-8 IoT buffer local cajas

### Fase 2 — H3 POC con cobertura 110% real
- 1 Hub + 1 Caja (Ingeniería preferida — caso uso O1 empírico)
- 17.500-26.700 kWh/año monitorizado en PDU desde día 1
- Drill mensual RTO Hub HA
- Validación hash IA persistido en cada respuesta calidad

---

## 6. Veredicto final firmado

**La arquitectura enjambre Hub-Cajas air-gapped es la decisión correcta** — confirmada por 46 expertos (33% ✅, 52% 🟡 con acción, 0 oponen). Ninguno propuso alternativa.

**No es completable al 110% en H3 POC sin cerrar antes los 7 gaps ❌** — 3 son deuda pre-existente del monolito (sin auth, bare exceptions, sin UI Tonnage Gate) que el enjambre amplificaría por 15. 4 son gaps de diseño que deben resolverse en H2 antes de comprometer hardware H3.

**ROI tangible** alineado con motivación Director: aislamiento GPU Ingeniería (Experto 37 I+D), continuidad operativa cajas sin Hub (BCP 44), trazabilidad IA IATF (Calidad 4 + Auditor 26 + Doc 34) son ganancias estructurales que monolito jamás podrá entregar.

---

**Firmado**: Concilio Forense Mitocondrial — Opus 4.7 consolidación + Sonnet 4.6 ×4 bloques paralelos. 46 expertos representados. Director Xavier Fontcuberta autorizó directiva permanente 2026-05-29.
