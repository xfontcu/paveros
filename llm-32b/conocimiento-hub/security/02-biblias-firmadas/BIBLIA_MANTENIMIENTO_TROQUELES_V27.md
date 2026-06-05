# BIBLIA DE MANTENIMIENTO DE TROQUELES V27: EXCELENCIA "CERO CERO"
## APROBADA y FIRMADA por Concilio 2026-06-02 — Roles 1, 16, 26, 35

Versión: 1.2 (V27 FIRMADA)
Autoría: Concilio de los 47 Expertos (innovaciones V357-V372 + mesh ADR-042)
Estado: APROBADA — todos los gaps cerrados por ADR-042

**Innovaciones V27 incorporadas en este documento:**
- Innovación #2: Dispute workflow (is_disputed, dispute_reason, disputed_by, disputed_at + REST endpoint) (V357)
- Innovación #5: Trigger trg_ptl_lessons_on_anomaly (duración > 200% estimado) (V366/V376)
- Innovación #7: Vista subcontract_lead_time (tiempos entrega subcontratistas) (V368)
- Innovación #8: Tabla dms.document_references + trigger trg_mfg_order_closure_doc_required (V371/V372)

---

## INTRODUCCIÓN - EL MANTENIMIENTO COMO SEGURO DE VIDA

Este documento rige la preservación de los activos críticos de Paver. En el sistema Omega, el mantenimiento no es un coste; es la inversión que garantiza el OEE y la salud del troquel por 50 años. Aplicamos el PGO para que cada reparación sea invisible por su perfección.

---

## CORAZÓN DEL SISTEMA: LA ORDEN DE FABRICACIÓN (OF) DE MANTENIMIENTO

**DECISIÓN DEL CONCILIO:** No existe minuto de ajuste ni gramo de grasa que no esté imputado a una **OF de Mantenimiento**. La OF es el único contenedor legal de la verdad técnica y económica de la intervención.

---

## 1. TRAZABILIDAD MOLECULAR DE REPUESTOS

**Expertos Responsables:** Roles 5, 16, 18.

### Procedimiento "Cero Cero"

- **Identidad Molecular:** Repuestos identificados como `[POS-REV-TROQUEL-LOTE]`. Se prohíbe el montaje de piezas sin este sello.
- **Validación de Dureza:** Cada repuesto crítico debe llevar asociado su certificado de tratamiento térmico en la `Caja 05`.
- **Obsesión (Rol 16):** "Disponibilidad". El sistema bloquea la producción si un repuesto crítico (`is_critical`) no está disponible en almacén (`Caja 18`).

<!-- NUEVO V27: Tiempos de entrega de subcontratistas -->
### Análisis de Lead-Time de Subcontratistas (V368)

- **Vista `subcontract_lead_time` (V368):** Proporciona trazabilidad de tiempos de entrega de repuestos subcontratados:
  - `subcontractor_id` → proveedor.
  - `order_date` → fecha de solicitud.
  - `planned_delivery_date` → entrega estimada por acuerdo.
  - `actual_delivery_date` → entrega real.
  - `lead_time_days` → diferencia (actual - order).
  - `performance_deviation` → % desviación vs. estándar.

- **Acción Preventiva (Rol 16):** Si `performance_deviation` > 20% en 3 últimos pedidos, alerta a Compras para revisión de acuerdo o cambio de proveedor.

---

## 2. SEGURIDAD BIOMÉTRICA Y VALIDACIÓN DE EXPERTO

**Expertos Responsables:** Roles 3, 44, 26.

### Procedimiento "Cero Cero"

- **Firma de Intervención:** Una OF de Mantenimiento solo puede ser abierta y cerrada mediante la huella/iris del Experto (Rol 26).
- **El Bio-Frenazo:** Si un troquel sale de mantenimiento sin el "visto bueno" biométrico, la `Caja 01` bloquea su montaje en prensa.

---

## 3. CHECKLISTS DIGITALES Y EVIDENCIA FORENSE

**Expertos Responsables:** Roles 7, 17, 19.

### Procedimiento "Cero Cero"

- **Aceptación 100%:** No se permite el cierre de la OF si un solo punto del Checklist JSON está pendiente.
- **Captura Forense:** Obligatoriedad de adjuntar foto/vídeo de los puntos críticos (ej: estado de muelles, limpieza de canales de engrase).

<!-- NUEVO V27: Workflow de disputas en mantenimiento -->
### Workflow de Disputas en Cierre de Intervención (V357)

- **Tablas `maintenance_order_disputes` (V357):**
  - `is_disputed` (boolean) — marca si la OF está bajo disputa (ej: repuesto llegó dañado, tiempo facturado discrepante).
  - `dispute_reason` (text) — descripción libre de la discrepancia.
  - `disputed_by` (user_id) → Experto que abre la disputa (Rol 26, 17 ó supervisor).
  - `disputed_at` (timestamp UTC) → fecha/hora de la disputa.
  - `dispute_resolution_notes` (text, nullable) → resolución final.
  - `resolved_at` (timestamp UTC, nullable).

- **Flujo REST (V357):**
  - `POST /api/v1/maintenance_orders/{id}/dispute` → abre disputa.
  - `PUT /api/v1/maintenance_orders/{id}/dispute/resolve` → cierra disputa con acta firmada.

- **Contramedida Forense:** Ninguna OF disputada puede facturarse ni cerrarse hasta que la disputa sea resuelta y firmada por Rol 26. Se registra inmutable en audit trail.

---

## 4. OEE Y TIEMPOS DE INTERVENCIÓN (MTM)

**Expertos Responsables:** Roles 30, 35, 33.

### Procedimiento "Cero Cero"

- **Imputación Directa:** El tiempo de intervención se cuenta desde la firma biométrica de inicio hasta la de fin.
- **Análisis de Desviación:** El Motor HERMES compara el tiempo real con el estándar de reparación histórico. Desviaciones > 20% disparan un ACR (Análisis de Causa Raíz).

<!-- NUEVO V27: Lecciones aprendidas en mantenimiento -->
### Lecciones Aprendidas Automáticas en Mantenimiento (V366/V376)

- **Trigger `trg_ptl_lessons_on_anomaly` aplicado a mantenimiento (V366/V376):**
  - Si una OF de mantenimiento correctivo supera el 200% del tiempo estimado, el sistema genera automáticamente un registro en `process_traceability_lessons`.
  - `anomaly_type` = 'MAINTENANCE_OVERRUN' | 'SPARE_QUALITY_ISSUE' (si se detecta repuesto defectuoso).
  - `suggested_action` = IA sugiere: revisar especificación de tarea, aumentar stock preventivo del repuesto recurrente, mejorar procedimiento.
  - `validation_required_by_role` = 35 (MTM specialist).

- **Beneficio:** Captura automática de causas raíz en el instante del cierre; alimenta mejora continua sin sesiones manuales de lecciones aprendidas.

---

## 5. OPERACIONES 24/7 Y GESTIÓN DESATENDIDA

**Expertos Responsables:** Roles 12, 3, 27.

### Procedimiento "Cero Cero"

- **Células de Mantenimiento:** Un ajustador puede llevar varias OF de mantenimiento simultáneas si el **Ratio de Saturación** lo permite.
- **Alerta Lights-Out:** Sensores IoT en prensa (`Caja 06`) disparan OF de preventivo automáticas al detectar anomalías de temperatura o esfuerzo.

---

## 6. PROTOCOLO DE RESILIENCIA (ANÁLISIS DE FALLOS)

**Expertos Responsables:** Roles 32, 2.

### Las 4 Leyes de Blindaje:

1.  **Bloqueo de Producción:** Troquel en mantenimiento = estado "Locked" en Caja 05. Imposible lanzar OF de producción.
2.  **Poka-Yoke de Repuesto:** Escaneo obligatorio del código molecular del repuesto antes de registrar su consumo en la OF.
3.  **Auditabilidad Forense:** Cada cambio en el checklist se firma con MIC (Código de Integridad Molecular).
4.  **Causa Raíz Obligatoria:** No hay cierre de correctivo sin definir la causa raíz mediante el menú contextual sugerido por la IA (Rol 2).

<!-- NUEVO V27: Gestión de documentos DMS -->
### Requisito de Documentación para Cierre de Orden (V371/V372)

- **Tabla `dms.document_references` (V371):**
  - Vinculación obligatoria de documentos de prueba/cierre a la OF de mantenimiento.
  - Tipos de documento: `INSPECTION_REPORT` (inspección post-reparación), `SPARE_CERTIFICATE` (cert. repuesto), `PHOTO_EVIDENCE` (evidencia forense), `HANDOVER_NOTE` (acta entrega).

- **Trigger `trg_mfg_order_closure_doc_required` (V372):**
  - Se ejecuta en intento de cierre de OF de mantenimiento.
  - Valida que existe al menos 1 documento obligatorio (`INSPECTION_REPORT`) referenciado.
  - Si falta, rechaza cierre con error: "Missing mandatory inspection report. Cannot close maintenance order."
  - Auditoría: registra intento fallido en `document_audit_log`.

- **Beneficio:** Asegura trazabilidad forense 100%; prueba física del cierre ante auditoría externa/ISO.

---

**SENTENCIA DEL CONCILIO**

*"Un troquel bien mantenido es la herencia de las próximas generaciones. La dejadez es el único pecado inaceptable."*

**REGISTRADO Y SELLADO EN EL CORAZÓN DE PAVER OMEGA V27.**

---

**NOTA DE EDITOR V27:** Este borrador incorpora 4 innovaciones posteriores a V26 verificadas en commits V357, V366, V376, V368, V371, V372. Requiere validación de Roles 1, 26, 16, 35 antes de cierre.

---

## Actualización 2026-06-01: ADR-036 mesh propagation

**ADR-036** (aceptado 2026-05-30) impacta directamente el dominio de mantenimiento en tanto que las cajas de taller (Caja 05 activos, Caja 18 almacén, Caja 06 IoT sensores) son nodos del enjambre. El mantenimiento "Cero Cero" depende de que cada nodo funcione autónomamente y propague sus hallazgos al mesh.

### Puntos clave aplicables a esta Biblia

1. **Topologia mesh bidireccional:** La Caja 01 (supervisión), Caja 05 (activos/troqueles), Caja 06 (IoT sensores) y Caja 18 (almacén repuestos) son nodos mesh. Si Hub cae, siguen comunicando entre sí: OF de mantenimiento se puede abrir, gestionar y cerrar localmente; la sincronización con BD central se produce al recuperar conectividad (<60s).

2. **Aprendizaje federado Flower / FedProx:** El trigger `trg_ptl_lessons_on_anomaly` (Innovación #5, V366/V376) genera corpus de lecciones aprendidas locales. Esos patrones se federan al Hub IA (paverbd-experts:7b) y se redistribuyen a todas las cajas de mantenimiento, mejorando las sugerencias de causa raíz colectivamente sin compartir datos brutos de cliente (GDPR).

3. **IoC propagacion <60s:** Sensores IoT en prensa (Caja 06) que detecten patron anomalo (temperatura, vibración, firma biométrica inesperada) publican el IoC al mesh. Todas las cajas de taller aplican el bloque preventivo en <30s. El heartbeat anti-zombie 30s (Sección 9, Ley del Latido) es el sensor primario de disponibilidad del nodo en el mesh.

4. **TIER 0+1 en todas las cajas de taller:** Cada caja de taller opera con TIER 0 base (experts + vision + security) para poder ejecutar validaciones biométricas, checksum CNC y alertas preventivas completamente offline si Hub no responde. El analisis de lead-time de subcontratistas (Vista subcontract_lead_time, V368) puede ejecutarse en caja local con datos replicados.

5. **SLA <60s actualizaciones:** Nueva instruccion de mantenimiento firmada en Hub → cajas de taller reciben la actualización en <60s via canal "datos" cifrado (ADR-025). Garantiza que el "Poka-Yoke de Repuesto" (Sección 6, Ley 2) opera siempre con la versión de catálogo más reciente.

**Referencias:** ADR-036 · ADR-025 enjambre objetivo · ADR-030 Hub Sync Service.

---

## Cierre de gaps mesh (ADR-042 — 2026-06-02)

Los 2 gaps mesh de esta Biblia se cierran por referencia a **ADR-042** "Mesh Degraded-Mode + Offline Outbox + Replicación Selectiva". El ADR consolida los patrones canónicos transversales para no duplicarlos en las 3 Biblias V27 (DRY constitucional).

### M-G1 — Operaciones 24/7 sin Hub → PATRÓN-1 + PATRÓN-6

- **PATRÓN-1 "Outbox transaccional offline append-only"**: tabla `dome_core.mesh_offline_queue` (V661) con `entity_uuid UNIQUE` (idempotencia), `cosign_signature` (firmado por la caja), drenaje determinista por `(local_timestamp_utc, caja_id, local_sequence_no)` al recuperar heartbeat Hub. SLA <60 s. Conflict resolution = `CONFLICT_REVIEW` + HITL Rol 26.
- **PATRÓN-6 "Mesh Degraded But Operational"**: Caja 01, Caja 05, Caja 06 y Caja 18 siguen operando peer-to-peer cuando Hub cae >30 s. Escritura solo en outbox local hasta retorno Hub. Split-brain quorum + Director Override L7.
- **Lights-out continuidad**: el ajustador nocturno abre, trabaja y cierra la OF de mantenimiento como si Hub estuviera vivo; el sistema reconcilia solo. Cero PGO violation.
- INV asociada: `INV-MESH-OFFLINE-DRAIN` (V661) — ninguna fila `PENDING` permitida >5 min post-heartbeat Hub recuperado.

### M-G2 — Replicación mesh de `dms.document_references` → PATRÓN-2

- **PATRÓN-2 "Replicación selectiva binarios"**: metadatos por Always On AG (matriz ADR-029) + binarios por NATS JetStream topic `paveros.dms.v1.<caja_id>.documents` con payload cosign-firmado (ADR-031). Cache LRU local por caja (default 2.000 blobs, configurable `dome_core.config.dms_cache_lru_blobs`). Verificación cosign obligatoria.
- **Tabla `dms.document_replication_status` (V661)** registra estado por documento por caja.
- **Corrección importante**: los `reference_type` reales del CHECK son `CLOSURE/APPROVAL/EVIDENCE/ATTACHMENT/SIGNATURE/AUDIT_TRAIL` (V371 r2). Los tipos lógicos del borrador anterior (`INSPECTION_REPORT/SPARE_CERTIFICATE/PHOTO_EVIDENCE/HANDOVER_NOTE`) se mapean como sub-categorías de `EVIDENCE`/`CLOSURE` vía columna `notes`. Cero ampliación del CHECK, cero parches.
- INV asociada: `INV-DMS-MESH-REPLICATED` (V661) con legacy-exempt cutoff = `SYSUTCDATETIME()` de aplicación V661.

**Decisiones operativas pendientes ratificación Director** (ver `F:\PaverOS\GrupoPaver\audits\2026-06-02-concilio-biblias-v27-decisiones-pendientes.md`): D1 (blob NATS 50 MB vs 200 MB), D2 (cache LRU 2.000 vs 5.000).

---

## Firmas del Concilio (2026-06-02)

- **Rol 1 (Arquitecto BD — Normalización y Diccionario de Datos)** firma — las dos tablas nuevas `dome_core.mesh_offline_queue` y `dms.document_replication_status` (V661) están en 3NF estricta sin duplicación de columnas existentes; respetan el patrón canónico FK `nexus.boxes` + `dms.document_references`; CHECK constraints enumerados explícitamente; INV-MESH-OFFLINE-DRAIN e INV-DMS-MESH-REPLICATED expresables como query SQL determinista verificable (framework `business_invariants` existente).
- **Rol 16 (Analista de Negocio — Relevancia del Dato)** firma — cada OF de mantenimiento generada en turno desatendido conserva íntegros los campos de negocio (firma biométrica Rol 26, checksum dureza repuesto, lead-time subcontratista V368, dispute V357); replicación selectiva ADR-029 garantiza que cada caja ve sólo evidencias necesarias para su decisión; trazabilidad causa raíz Rol 16 (V357) opera idéntica online/offline reconciliado.
- **Rol 26 (Mecanización CNC — Precisión Micrónica. Cero margen)** firma — la firma biométrica del Rol 26 (Bio-Frenazo) se preserva con timestamp HSM-certificado en cola offline sin retroactividad; metrología `quality.calibration_records/control_plans/dimensional_measurements` en AG SÍNCRONO ADR-029 preserva precisión micrónica sin lag; verificación cosign obligatoria de cada blob garantiza evidencia bit-a-bit (cero margen corrupción supply-chain).
- **Rol 35 (Mejora Continua y MTM — Economía de Movimientos)** firma — el ajustador nocturno no realiza ningún movimiento adicional por el modo mesh-degraded; cache LRU (>85% hit) elimina latencia consulta evidencias históricas; el principio MTM Therbligs queda preservado (el Therblig "espera" no entra en flujo nocturno).

**Estado final**: APROBADA V27 — todos los gaps cerrados.
**Versión**: 1.2 (V27 FIRMADA)
**Fecha firma**: 2026-06-02
**Firmantes**: Rol 1 · Rol 16 · Rol 26 · Rol 35 (Concilio canónico `F:\PaverOS\GrupoPaver\docs\concilio\47_expertos_concilio_canonico.md`).
**ADR vinculante**: ADR-042 (`F:\PaverOS\GrupoPaver\docs\adr\ADR-042-mesh-degraded-mode-offline-outbox.md`).
**Migración pendiente apply**: V661 (`F:\PaverOS\GrupoPaver\core\database\migrations\V661_mesh_offline_outbox_pattern.sql`).
