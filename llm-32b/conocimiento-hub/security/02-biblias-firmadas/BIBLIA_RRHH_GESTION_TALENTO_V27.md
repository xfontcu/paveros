# BIBLIA DE RRHH Y GESTIÓN DE TALENTO V27: EL ACTIVO HUMANO
## APROBADA y FIRMADA por Concilio 2026-06-02 — Roles 1, 4, 22, 45

Versión: 1.2 (V27 FIRMADA)
Autoría: Concilio de los 47 Expertos (innovación V357 + mesh ADR-042)
Estado: APROBADA — todos los gaps cerrados por ADR-042

**Innovaciones V27 incorporadas en este documento:**
- Innovación #2: Dispute workflow (is_disputed, dispute_reason, disputed_by, disputed_at + endpoint REST) aplicado a evaluaciones PGO y disputas salariales (V357)

---

## 1. FILOSOFÍA: EL HUMANO EN EL CENTRO (PGO)

En Paver Omega, el empleado no es un recurso, es un **Colaborador Soberano**. El sistema RRHH (Caja 38) está diseñado para proteger su salud, potenciar su talento (ILUO) y premiar su generosidad operativa (PGO).

---

## 2. EL ADN DEL COLABORADOR (IDENTIDAD 360º)

**Expertos Responsables:** Roles 22, 1, 3.

### Estructura de Datos:

- **Datos Nucleares:** Nombre, DNI, SS, IBAN, Dirección.
- **Datos Médicos y Seguridad:** Grupo sanguíneo, alergias críticas, limitaciones ergonómicas, tallas de EPIs.
- **Datos Biométricos:** Hash de huella/iris para acceso a activos críticos.

---

## 3. GESTIÓN DEL TALENTO: MATRIZ ILUO

**Expertos Responsables:** Roles 16, 17, 35.

El sistema rastrea el nivel de competencia por cada proceso:

- **I:** Iniciado (En formación).
- **L:** Localizado (Capaz de operar).
- **U:** Universitario (Capaz de formar a otros).
- **O:** Omnisciente (Capaz de mejorar el proceso).

> [!IMPORTANT]
> El sistema bloquea el inicio de una OF si el operario asignado no tiene el nivel ILUO requerido para ese activo específico.

---

## 4. EVALUACIÓN PGO (MONEDA DE REPUTACIÓN)

**Expertos Responsables:** Roles 2, 45.

Cada acción de ayuda al compañero (PGO) genera una evaluación positiva.

- **Badges de Reputación:** "Compañero Excelente", "Mentor de Hierro", "Cero Defectos".
- **Validación:** Las evaluaciones deben ser validadas por el sistema para evitar "inflación de reputación".

<!-- NUEVO V27: Dispute workflow en evaluaciones PGO -->
### Workflow de Disputas en Evaluaciones PGO (V357)

- **Tabla `pgo_evaluation_disputes` (V357):**
  - `evaluation_id` (FK a pgo_evaluations) → evaluación bajo disputa.
  - `is_disputed` (boolean) — marca si existe discrepancia.
  - `dispute_reason` (text) — motivo de la objeción (ej: "Evaluador confunde tareas", "Acción no tuvo impacto alegado").
  - `disputed_by` (user_id) → Colaborador que disputa su propia evaluación.
  - `disputed_at` (timestamp UTC) → cuándo se abre la disputa.
  - `dispute_resolution_notes` (text, nullable) → fallo final de la disputa.
  - `resolved_at` (timestamp UTC, nullable).
  - `resolution_status` → PENDING | APPROVED | REJECTED | MODIFIED.

- **Flujo REST (V357):**
  - `POST /api/v1/pgo_evaluations/{id}/dispute` → Colaborador abre disputa de su evaluación.
  - `PUT /api/v1/pgo_evaluations/{id}/dispute/resolve` → Rol 45 (RRHH Head) resuelve disputa.
  - `GET /api/v1/pgo_evaluations/{id}/dispute/history` → auditoría completa de la disputa.

- **Contramedida:** Las evaluaciones disputadas NO generan badges hasta que la disputa sea resuelta. Si se aprueba objeción, se modifica retroactivamente la evaluación y se audita el cambio.

- **Obsesión (Rol 45):** "Justicia Reputacional". El sistema evita que un Colaborador pierda oportunidades por evaluación injusta; garantiza transparencia en la moneda PGO.

---

## 5. SALUD Y RENDIMIENTO: FATIGA COGNITIVA

**Expertos Responsables:** Roles 22, 30.

El sistema monitoriza el riesgo de error humano:

- **Algoritmo IFC:** Calcula el Índice de Fatiga Cognitiva basado en horas extra, nocturnidad y tasa de errores delta.
- **Acción Preventiva:** Si el IFC supera el umbral de riesgo, el sistema sugiere al supervisor una rotación de puesto inmediata.

---

## 6. COSTES SALARIALES REALES (CHR)

**Expertos Responsables:** Roles 4, 18.

- **Cálculo Dinámico:** El CHR (Coste Hora Real) incluye salario, SS, formación, EPIs y absentismo.
- **Imputación por Segundo:** Cada segundo de presencia biométrica en la máquina imputa el coste exacto a la OF activa.

<!-- NUEVO V27: Dispute workflow en liquidaciones salariales -->
### Workflow de Disputas en Liquidaciones de Nómina (V357)

- **Tabla `payroll_disputes` (V357):**
  - `payroll_id` (FK a payroll_periods) → nómina bajo discrepancia.
  - `is_disputed` (boolean) — marca si Colaborador objeta la liquidación.
  - `dispute_reason` (text) — detalle: "Horas OT no registradas", "Descuento injustificado", "Cálculo CHR incorrecto".
  - `disputed_by` (user_id) → siempre es el propio Colaborador o su delegado sindical.
  - `disputed_at` (timestamp UTC).
  - `dispute_resolution_notes` (text, nullable) — veredicto de RRHH+Contabilidad.
  - `resolved_at` (timestamp UTC, nullable).
  - `financial_adjustment_amount` (decimal, nullable) → diferencia a abonar/descontar tras resolución.

- **Flujo REST (V357):**
  - `POST /api/v1/payroll/{id}/dispute` → Abre disputa de nómina.
  - `PUT /api/v1/payroll/{id}/dispute/resolve` → Resuelve con acta firmada por Rol 4 (Finanzas) + Rol 22 (RRHH).
  - `GET /api/v1/payroll/{id}/dispute/audit` → log inmutable de la disputa.

- **Contramedida Legal:** Nómina disputada se bloquea hasta resolución (no se paga ni descuenta). Si se valida objeción, se emite nota de crédito separada y se notifica al Colaborador en 24h.

- **Obsesión (Rol 4):** "Integridad Fiscal". Garantiza que ningún pago es injusto; evita conflictos laborales.

---

## 7. PROTECCIÓN DE DATOS (LOPD/RGPD FORENSE)

**Expertos Responsables:** Roles 18, 2.

- **Registro de Acceso:** Cada vez que un supervisor consulta datos sensibles (médicos o salariales), se genera un log inmutable con el motivo del acceso.
- **Consentimiento Digital:** Gestión de consentimientos revocables integrados en el portal del empleado.

---

**SENTENCIA DEL CONCILIO**

*"La tecnología es el motor, pero el humano es el alma de Paver. Ignorar su bienestar es el camino al fallo sistémico."*

**REGISTRADO Y SELLADO EN EL CORAZÓN DE PAVER OMEGA V27.**

---

**NOTA DE EDITOR V27:** Este borrador incorpora 1 innovación posterior a V26 verificada en commit V357 (workflow de disputas en evaluaciones PGO y nóminas). Requiere validación de Roles 1, 45 (RRHH), 4 (Finanzas), 22 antes de cierre.

---

## Actualización 2026-06-01: ADR-036 mesh propagation

**ADR-036** (aceptado 2026-05-30) impacta el dominio RRHH de forma indirecta pero relevante: los datos biométricos (Sección 2), el algoritmo IFC de fatiga cognitiva (Sección 5) y los logs de presencia (Sección 6) corren sobre cajas de taller que son nodos del enjambre mesh.

### Puntos clave aplicables a esta Biblia

1. **Topologia mesh bidireccional:** El portal del empleado (Caja 38 RRHH) y las terminales biométricas de taller son nodos mesh. Si Hub cae, la caja local sigue validando el "Token de Vida" biométrico (Secciones 2 y 3) para apertura de OF, sin necesitar conectividad Hub. La sincronización de logs de presencia y CHR al Hub se produce en <60s al recuperar conectividad.

2. **Aprendizaje federado Flower / FedProx:** El algoritmo IFC de fatiga cognitiva (Sección 5) puede mejorarse federadamente: cada caja de taller aporta patrones de fatiga locales (horas extra, tasa errores, turnicidad) sin compartir datos personales brutos. Los weights del modelo IFC se agregan en Hub y se redistribuyen a todas las cajas, mejorando la detección colectiva de riesgo. Alineado con ADR-005 RLS multi-empresa y GDPR (INV-018 pseudonimizacion).

3. **IoC propagacion <60s:** Los datos biométricos (hash huella/iris, sign_count WebAuthn) son sensores de seguridad en el mesh. Si una caja detecta un intento de clonación biométrica (INV-017 sign_count rollback), el IoC se propaga a todas las cajas del enjambre en <30s: ningún terminal acepta esa credencial comprometida hasta que el Director revoque la cuarentena.

4. **TIER 0+1 en cajas con terminales RRHH:** Las cajas con lector biométrico operan con TIER 0 base (security + translator) para validar credenciales y ejecutar el "Bio-Frenazo" completamente offline. La consulta de nivel ILUO del operario (Sección 3) se ejecuta en caja local con replica de la tabla `staff_iluo_qualifications` replicada en <60s desde Hub.

5. **SLA <60s actualizaciones:** Baja de un empleado procesada en Hub (sp_offboard_employee, INV-056) → revocación de credenciales biométricas propagada a todas las cajas en <60s. Garantiza que ningún terminal acepta biometría de un empleado dado de baja, sin requerir intervención manual en cada caja.

**Referencias:** ADR-036 · ADR-025 enjambre objetivo · ADR-031 cert distribution (revocación biométrica) · ADR-033 OWASP (proteccion datos RRHH en mesh).

---

## Cierre de gaps mesh (ADR-042 — 2026-06-02)

Los 2 gaps mesh de esta Biblia se cierran por referencia a **ADR-042** "Mesh Degraded-Mode + Offline Outbox + Replicación Selectiva". El ADR consolida los patrones canónicos transversales para no duplicarlos en las 3 Biblias V27 (DRY constitucional).

### R-G1 — Disputa nómina abierta desde caja sin Hub → PATRÓN-1

- **PATRÓN-1 "Outbox transaccional offline"**: tabla `rrhh.payroll_disputes_outbox` (V661) instancia específica del patrón outbox por dominio (no polimórfica — RLS per-schema + legibilidad).
- **Flujo offline**: Colaborador firma biométricamente apertura → INSERT en outbox con `dispute_uuid UNIQUE` + `cosign_signature` + `sync_status='PENDING'` → caja muestra recibo provisional → nómina queda bloqueada localmente derivado del outbox → al recuperar Hub, Hub Sync Service drena cola NATS `paveros.rrhh.disputes.v1.<caja_id>` con cosign verify + UPSERT idempotente por `dispute_uuid`.
- **SLA <60 s** desde reconexión (ADR-036). **Escalado Director obligatorio a 72 h** sin sync; el bloqueo de pago se mantiene hasta resolución manual.
- **Conflict resolution = `CONFLICT_REVIEW` + HITL Rol 4 (Finanzas) + Rol 22 (RRHH)** (no last-write-wins).
- **GDPR/LOPD**: outbox local cifrado TDE (ADR-031); `dispute_reason` con seudonimización mínima de identificadores cruzados (INV-018 preserva `id`).
- INV asociada: `INV-RRHH-PAYROLL-OUTBOX-DRAIN` (V661) — ninguna fila `PENDING` >72 h sin escalado registrado en `dome_core.director_escalations`.

### R-G2 — Log acceso LOPD/RGPD ubicación mesh → PATRÓN-5

- **PATRÓN-5 "Log canónico Hub + outbox cifrado caja + RO Compliance + INV pre-acceso"**: tabla maestra **única en Hub** `rrhh.sensitive_data_access_log` (V661, canónico legal AEPD/DPO/ENS) + espejo cifrado `rrhh.sensitive_data_access_log_outbox` en caja consultante.
- **Réplica RO en caja Compliance/Auditoría** según matriz ADR-029 → el Auditor IATF/TISAX/AEPD trabaja sin cargar al Hub.
- **Trigger pre-acceso obligatorio** (V662, post-ratificación Director): toda SELECT sobre columnas con `data_sensitivity IN ('MEDICO','SALARIAL','BIOMETRICO','EVAL_PGO')` requiere INSERT previo en outbox local. Sin INSERT → consulta rechazada con HTTP 451 (Poka-Yoke).
- **Purga outbox local 24 h post-`SYNCED`** (mínimo strict need GDPR).
- **IoC propagation umbral configurable** `dome_core.config.sensitive_access_rate_limit_per_min`: 5 accesos/60 s base + 20 accesos/60 s ventana cierre nómina mensual (regla horaria adaptativa).
- **RLS obligatorio** `fn_rls_company_and_demo` sobre maestra + outbox.
- **INV-018** preserva `staff.id` aunque haya derecho de olvido → trazabilidad financiera/legal del acceso permanece.
- INV asociada: `INV-RRHH-SENSITIVE-ACCESS-LOG-PRESENT` (V661) — severity=critical, category=gdpr.

**Decisiones operativas pendientes ratificación Director** (ver `F:\PaverOS\GrupoPaver\audits\2026-06-02-concilio-biblias-v27-decisiones-pendientes.md`): D5 (bloqueo pago si disputa >72 h sin sync — SÍ recomendado), D6 (umbral IoC 5/60 s base + 20/60 s ventana cierre).

---

## Firmas del Concilio (2026-06-02)

- **Rol 1 (Arquitecto BD — Normalización y Diccionario de Datos)** firma — las dos tablas nuevas (`rrhh.payroll_disputes_outbox` y `rrhh.sensitive_data_access_log` + outbox) reutilizan el diccionario canónico V27 (`company_id`, `is_demo_data`, UUID idempotente, timestamps UTC, `cosign_signature`) sin duplicar columnas existentes y respetando ADR-005 RLS y 3NF; las migraciones V661/V662 son aditivas, alineadas con ADR-029 matriz réplica y con INV-018 (preserva `staff.id`).
- **Rol 4 (Ingeniero DevOps — Automatización Backups y Recuperación)** firma — ambas tablas heredan TDE (V529, ADR-031); el outbox local se incluye en el job de backup AES-256 de cada caja; al sincronizar al Hub, la tabla maestra entra en Always On AG ADR-029 con RTO/RPO ADR-027. Drift bloqueable por hooks de CI; cero parches en producción.
- **Rol 22 (Facilitador Formación L&D — Brecha de Conocimiento)** firma — (i) el flujo offline de disputas es Zero-Typing (Colaborador firma biométricamente, no escribe); (ii) la IA local del nodo guía paso a paso al Colaborador y al supervisor con HITL; (iii) el log de acceso sensible permite al DPO instruir formaciones LOPD basadas en patrones reales (no anécdotas).
- **Rol 45 (Arquitecto Automatización VISI y Scripting Python — Traducción sin Errores)** firma — el outbox transaccional con `dispute_uuid`/`access_uuid` UNIQUE garantiza idempotencia exact-once en la reconciliación Hub Sync (ADR-030); `cosign_signature` impide tampering en el canal NATS (ADR-031); el script Python `sp_*_sync_to_hub` es determinista y testeable; ninguna disputa ni acceso sensible se pierde, se duplica ni se altera entre la caja y el Hub.

**Estado final**: APROBADA V27 — todos los gaps cerrados.
**Versión**: 1.2 (V27 FIRMADA)
**Fecha firma**: 2026-06-02
**Firmantes**: Rol 1 · Rol 4 · Rol 22 · Rol 45 (Concilio canónico `F:\PaverOS\GrupoPaver\docs\concilio\47_expertos_concilio_canonico.md`).
**ADR vinculante**: ADR-042 (`F:\PaverOS\GrupoPaver\docs\adr\ADR-042-mesh-degraded-mode-offline-outbox.md`).
**Migraciones pendientes apply**: V661 (`F:\PaverOS\GrupoPaver\core\database\migrations\V661_mesh_offline_outbox_pattern.sql`) + V662 propuesta (trigger pre-acceso pendiente ratificación Director).
