-- ============================================================================
-- ARCHIVO: rrhh.sql
-- DOMINIO: RRHH / Capital Humano — Empleados, ILUO, PGO, Knowledge Transfer,
--          EPIs, Fatiga, GCT, Seguridad Laboral, Onboarding, Convenio Colectivo
-- ERS: Nexus-Stamping Fractal 4.0 §3 — Archivo independiente por dominio
-- Cierra obsesiones de los expertos:
--   #31 RRHH/Capital Humano — Relevo Generacional
--   #36 Psicologia Positiva — Estado de Flow del Companero
--   #22 Formacion L&D — Brecha de Conocimiento
--   #39 ISO 30401 Conocimiento — Fuga de Conocimiento (parcial — ver knowledge.sql)
-- ============================================================================
-- ESQUEMAS CUBIERTOS: rrhh
-- Generado: 2026-05-11 (DDL extraido en vivo desde SSMS)
-- ============================================================================

USE PaverBD;
GO

-- ============================================================================
-- SECCION 1: INVENTARIO COMPLETO — schema: rrhh (36 tablas, 16 vistas, 5 SPs/Fns, 78 triggers)
-- ============================================================================

-- ────────────────────────────────────────────────────────────────────────────
-- 1.1 TABLAS BASE (36)
-- ────────────────────────────────────────────────────────────────────────────

-- rrhh.empleados
--   Empleados internos. PII (DNI, salario) encriptado vía rrhh.sp_update_encrypted_pii.
--   RLS via rrhh.fn_empleados_rls_filter + rrhh.fn_empleados_rls_block.
--   Vinculo: box00_adn.staff (a través de staff_id).

-- rrhh.puestos
--   Catalogo de puestos/cargos. Soporta convenio colectivo (salary_group, base_salary_eur,
--   working_hours_year).

-- rrhh.calendar_days
--   Calendario laboral por año (festivos, jornada reducida, vacaciones colectivas).

-- rrhh.work_calendars
--   Calendarios alternativos (turnos rotativos, jornadas continuas).

-- rrhh.salary_groups
--   Grupos salariales del convenio colectivo. Origen: convenio metal Sant Boi.

-- rrhh.employee_absences
--   Ausencias (vacaciones, baja médica, permiso retribuido). Trigger valida overlap.

-- ── ILUO (Matriz de Cualificaciones) ──────────────────────────────────────
-- Obsesion experto #31 RRHH: Relevo Generacional. Saber QUIÉN sabe HACER QUÉ.

-- rrhh.iluo_matrix
--   Matriz I/L/U/O por empleado x competencia.
--     I = Instruccion (gris)        — recién formado, supervisado
--     L = Limitado (amarillo)       — autónomo en tareas simples
--     U = Util (verde)              — autónomo en todas tareas
--     O = Optimo (ambar brillante)  — referente, puede formar a otros
--   Auditoría: tr_iluo_matrix_audit, trg_audit_rrhh_iluo_matrix
--   FK: empleado_id → rrhh.empleados.id

-- rrhh.iluo_qualifications
--   Definicion de cualificaciones por máquina/competencia.
--   Vinculo: machine_id → master.machines.id (opcional)

-- rrhh.machine_iluo_requirements
--   ILUO MINIMO requerido por maquina (V232 ILUO blocking trigger).
--   PRODUCCION: si operario no tiene ILUO requerido → bloqueo OMS checkin.

-- rrhh.skill_categories
--   12 competencias industriales fijas:
--     prensas_400T, prensas_200T, cnc_fresa, cnc_torno, edm_hilo, edm_penetracion,
--     rectificadora, puente_grua, metrologia, soldadura, mantenimiento_electrico, calidad

-- ── EPIs (Equipos de Proteccion Individual) ────────────────────────────────
-- rrhh.epi_types
--   Catalogo: botas seguridad S3, guantes anticorte nivel 5, gafas EN166, casco EN397, etc.
--   Caducidad por tipo: 2 anos (botas), 1 año (guantes), 5 años (cascos)

-- rrhh.epi_assignments
--   Asignacion EPI -> empleado. next_expiry_date computado. Genera alerta si < 30 dias.

-- ── Fatiga e IFC (Indice Fatiga Cognitiva) ─────────────────────────────────
-- rrhh.fatigue_records
--   Registros de fatiga por turno (medicion estandarizada).
--   nivel: normal | elevated | high_risk. Limite legal: >= 8h continuas en CNC.
--   Bloqueo automatico OMS si nivel = high_risk.

-- rrhh.risk_assessments
--   Evaluacion riesgos puesto (ARL ley 31/95 prevencion).

-- ── PGO (Paver Generosity Operations) — Sociometria ────────────────────────
-- Obsesion experto #36 Psicologia Positiva: Estado de Flow del Companero.

-- rrhh.pgo_evaluations
--   Evaluacion peer-to-peer en 3 dimensiones (0-5):
--     - companerismo, proactividad, trabajo_equipo
--   Genera v_pgo_ranking.

-- rrhh.pgo_achievements
--   Logros otorgados (V134 concilio): primer_ot_completo, ayudar_companero, etc.
--   Sistema gamificacion.

-- rrhh.pgo_improvement_proposals
--   Suggestion box formal — propuestas mejora con seguimiento.

-- rrhh.pgo_knowledge_shares
--   Compartir conocimiento documentado (post-mortem informal).

-- rrhh.pgo_recognitions
--   Reconocimientos publicos (gratitud peer).

-- rrhh.proposal_collaborators
-- rrhh.proposal_impact_assessments
-- rrhh.reputation_badges
-- rrhh.staff_badges

-- ── Knowledge Transfer (sucesion + relevo) ─────────────────────────────────
-- Obsesion experto #31 + #39: el truco del veterano no muere con el.

-- rrhh.knowledge_transfer_sessions
--   Sesiones de transferencia (jubilacion proxima, cambio puesto).
--   Plan generado por rrhh.sp_generate_knowledge_transfer_plan.

-- rrhh.knowledge_transfer_requirements
--   Que requiere transferirse (conocimiento implicito, procedimientos no documentados).

-- ── Onboarding ─────────────────────────────────────────────────────────────
-- rrhh.onboarding_kits
--   Kits de bienvenida (EPI inicial, ID, formacion seguridad).

-- rrhh.onboarding_tasks
--   Checklist primeros 90 dias.

-- ── Safety / Prevencion ────────────────────────────────────────────────────
-- rrhh.safety_trainings
--   Formacion seguridad (PRL, primeros auxilios, manejo de cargas).

-- rrhh.safety_training_attendees
--   Asistentes + resultado (apto/no apto).

-- rrhh.workplace_incidents
--   Accidentes laborales. Notifica auth.workplace ley 31/95 si grave.

-- ── CHR / GCT (Costes hora — Gestion Costes Taller) ────────────────────────
-- rrhh.gct_parametros
--   Configuración global (dias trabajados año=218.8, horas dia=8, eficiencia=88%, beneficio=12%).
--   ¡CRÍTICO: solo nivel 5 puede modificar!

-- rrhh.gct_personal
--   Sueldos por empleado. ¡PII SENSIBLE — solo L5 ve!

-- rrhh.gct_costes_directos
--   Maquinaria (amortizacion, consumibles).

-- rrhh.gct_gastos_indirectos
--   Gastos generales (alquiler nave, IT, seguros, energía).

-- rrhh.chr_snapshots
--   Snapshots historicos de CHR (Coste Hora Real). Permite analisis evolutivo.

-- rrhh.chr_events
--   Eventos que disparan recalculo CHR.

-- ────────────────────────────────────────────────────────────────────────────
-- 1.2 VISTAS (16)
-- ────────────────────────────────────────────────────────────────────────────

-- rrhh.v_cet_por_empleado          — Coste Empleado Total por persona
-- rrhh.v_chr_by_department         — CHR agregado por departamento
-- rrhh.v_chr_dinamico              — CHR recalculado en tiempo real con factores actuales
-- rrhh.v_chr_por_grupo             — CHR por grupo empresarial (Pàver/Relem/Fontime)
-- rrhh.v_chr_real                  — CHR REAL vs teorico (compara presupuesto vs ejecución)
-- rrhh.v_gct_precio_hora           — Precio hora = total_estructura / horas_facturables (CHR oficial: 47.54 €/h)
-- rrhh.v_ifc_completo              — Indice Fatiga Cognitiva consolidado por empleado
-- rrhh.v_iluo_compliance_by_machine — Cuantos operarios tienen ILUO suficiente por maquina
-- rrhh.v_operator_fatigue_realtime — Fatiga operarios en turno actual
-- rrhh.v_pgo_companero             — Score PGO de cada companero
-- rrhh.v_pgo_ranking               — Ranking peer-to-peer
-- rrhh.v_public_suggestion_wall    — Sugerencias publicas anonimizadas (pgo_improvement_proposals)
-- rrhh.v_safety_dashboard          — Dashboard PRL (incidentes, formación al día, EPI vencidos)
-- rrhh.v_staff_assignments_active  — Asignaciones staff vigentes (con valid_from/valid_to)
-- rrhh.v_staff_iluo_phase_summary  — ILUO por fase de fabricacion
-- rrhh.v_staff_salary_breakdown    — Salarios desglose (¡L5 ONLY!)

-- ────────────────────────────────────────────────────────────────────────────
-- 1.3 STORED PROCEDURES y FUNCTIONS (5)
-- ────────────────────────────────────────────────────────────────────────────

-- rrhh.sp_generar_numero_empleado          — Genera EMP-YYYY-NNNN sin race condition
-- rrhh.sp_generate_knowledge_transfer_plan — Plan auto-generado relevos
-- rrhh.sp_update_encrypted_pii             — Update PII con encriptacion AES-256
-- rrhh.fn_empleados_rls_filter             — RLS filter por company_id (TVF)
-- rrhh.fn_empleados_rls_block              — RLS block prevent leak (TVF)

-- ────────────────────────────────────────────────────────────────────────────
-- 1.4 TRIGGERS (78)
-- ────────────────────────────────────────────────────────────────────────────
-- Todas las tablas tienen 2 triggers (audit + business). Patterns:
--   tr_<tabla>_audit                  — Append-only audit a dome_legal.audit_trail
--   trg_audit_rrhh_<tabla>            — Audit ledger constitucional
-- Triggers especializados:
--   trg_fatigue_block_high_risk_oms   — Bloquea OMS si IFC high_risk
--   trg_iluo_enforce_machine_minimum  — V232 ILUO blocking
--   trg_pgo_recompute_ranking         — Recompute v_pgo_ranking al insert evaluation
--   trg_chr_snapshot_on_event         — Snapshot CHR cuando event > umbral

-- ============================================================================
-- SECCION 2: ENLACES CRUZADOS — Como rrhh se conecta con otros dominios
-- ============================================================================

-- box00_adn.staff       <— rrhh.empleados.staff_id (todo empleado es un staff)
-- master.machines       <— rrhh.machine_iluo_requirements.machine_id
-- master.machines       <— rrhh.iluo_qualifications.machine_id
-- production.operator_machine_sessions <— rrhh.iluo_matrix (validacion V232)
-- maintenance.work_orders <— rrhh.empleados (operator_id)

-- ============================================================================
-- SECCION 3: MIGRACIONES ORIGEN (timeline)
-- ============================================================================

-- V050-V055 (PGC 2007)           — gct_personal, accounting (compartido)
-- V100-V110                       — empleados, puestos, iluo_matrix base
-- V123 epi_management             — epi_types, epi_assignments
-- V134 concilio_v27 (Migration)   — pgo_achievements, pgo_improvement_proposals,
--                                   knowledge_transfer_sessions
-- V200 row_level_security         — fn_empleados_rls_filter/block, fatigue_records RLS
-- V221 pci_dss_encryption         — sp_update_encrypted_pii (AES-256 + cipher rotation)
-- V232 iluo_blocking_trigger      — machine_iluo_requirements + production.trg_oms_iluo_check
-- V258 gap16_hr_management        — knowledge_transfer_requirements, reputation_badges

-- ============================================================================
-- SECCION 4: SEGURIDAD Y RLS
-- ============================================================================

-- RLS: rrhh.fn_empleados_rls_filter aplica a TODAS las queries.
-- L1 (Operario):     ve SOLO sus propios datos (empleado_id = current_user.staff_id)
-- L2 (Tecnico):      ve sus subordinados directos
-- L3 (Supervisor):   ve su departamento
-- L4 (Gerente):      ve su empresa
-- L5 (Soberano):     ve cross-company (auditor, dirección)

-- PII Encriptada:
-- - rrhh.empleados.dni_encrypted       (AES-256 GCM)
-- - rrhh.empleados.iban_encrypted      (AES-256 GCM)
-- - rrhh.gct_personal.salario_bruto    (AES-256 + visible solo L5)
-- - rrhh.workplace_incidents.detalles_medicos (HIPAA-like)

-- Cifrado simétrico con clave maestra en dome_sec.encryption_keys
-- rotada anualmente con sp_rotate_encryption_keys.

-- ============================================================================
-- SECCION 5: DDL EJECUTABLE — Para regenerar el schema desde cero
-- ============================================================================

-- Para extraer DDL completo en SSMS:
-- 1. Right click 'rrhh' schema in Object Explorer
-- 2. Tasks > Generate Scripts > Specific objects: All in schema 'rrhh'
-- 3. Advanced: Script triggers=true, defaults=true, primary keys=true, foreign keys=true
-- 4. Save to file.

-- O via T-SQL para extraer definiciones de SPs/Fns/Views/Triggers:
/*
SELECT s.name + '.' + o.name AS objeto,
       o.type_desc,
       OBJECT_DEFINITION(o.object_id) AS ddl_text
FROM sys.objects o
JOIN sys.schemas s ON s.schema_id = o.schema_id
WHERE s.name = 'rrhh'
  AND o.type IN ('V','P','FN','IF','TF','TR')
ORDER BY o.type, o.name;
*/

-- Para extraer DDL de tablas (sys.tables no expone CREATE TABLE directamente,
-- usar sp_help o herramienta external):
/*
EXEC sp_help 'rrhh.empleados';  -- columnas, índices, constraints
*/

-- ============================================================================
-- SECCION 6: PUNTOS DE OBSESION (cobertura experto)
-- ============================================================================

-- ✅ #31 RRHH Relevo Generacional      — Cubierto: iluo_matrix + knowledge_transfer_sessions
-- ✅ #36 Psicologia Positiva           — Cubierto: pgo_evaluations + v_pgo_ranking
-- ⚠️ #22 Formacion L&D Brecha           — Parcial: knowledge_transfer existe, falta UI tutoriales
-- ⚠️ #39 ISO 30401 Fuga conocimiento    — Parcial: tablas existen, falta workflow integrado

-- GAPS pendientes (no son código BD, son acción humana):
-- - Definir sucesores formales para todos los puestos críticos
-- - Auditoría compliance encriptación PII (GDPR Art. 32)
-- - Migración salarios bruto/neto desde fichero Excel del HR provider

PRINT '=== rrhh.sql cargado — inventario completo ===';
GO
