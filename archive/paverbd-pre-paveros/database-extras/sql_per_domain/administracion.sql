-- ============================================================================
-- ARCHIVO: administracion.sql
-- DOMINIO: Administracion — Contabilidad, Fiscalidad, Banca, RRHH, ILUO, GDPR
-- ERS: Nexus-Stamping Fractal 4.0 §3 — Archivo independiente por dominio
-- Generado: 2026-05-10
-- ============================================================================
-- ESQUEMAS CUBIERTOS: accounting, fiscal, banking, rrhh
-- OBJETOS NUEVOS V232 EN ESTE DOMINIO:
--   master.machine_iluo_requirements + triggers ILUO bloqueo en rrhh
--   (rrhh.tr_machine_iluo_requirements_audit, rrhh.trg_audit_rrhh_machine_iluo_requirements)
-- ============================================================================

USE PaverBD;
GO

-- ============================================================================
-- SECCIÓN 1: INVENTARIO — schema: accounting (2 tablas, 4 triggers)
-- ============================================================================

-- accounting.asiento
--   Columnas clave: id, fecha, concepto, debe_eur, haber_eur,
--                   cuenta_debe, cuenta_haber, company_id, created_at
--   Desc: Asientos contables PGC 2007 (partida doble)
--   Auditoría: tr_asiento_audit, trg_audit_accounting_asiento

-- accounting.plan_cuentas
--   Columnas clave: id, codigo_cuenta, descripcion, tipo_cuenta,
--                   nivel, parent_id, company_id, is_active
--   Desc: Plan de Cuentas PGC 2007 adaptado
--   Auditoría: tr_plan_cuentas_audit, trg_audit_accounting_plan_cuentas

-- MIGRACIONES ORIGEN: V050 — 050_pgc2007_accounting_schema.sql

-- ============================================================================
-- SECCIÓN 2: INVENTARIO — schema: fiscal (1 tabla, 2 triggers)
-- ============================================================================

-- fiscal.modelo_303
--   Columnas clave: id, periodo_fiscal, ejercicio, base_imponible,
--                   cuota_iva, total_a_ingresar, presentado_at, company_id
--   Desc: Declaraciones periódicas IVA (Modelo 303 AEAT)
--   Auditoría: tr_modelo_303_audit, trg_audit_fiscal_modelo_303

-- MIGRACIONES ORIGEN: V051 — 051_pgc2007_fiscal_schema.sql

-- ============================================================================
-- SECCIÓN 3: INVENTARIO — schema: banking (1 tabla, 2 triggers)
-- ============================================================================

-- banking.cuenta_bancaria
--   Columnas clave: id, banco, iban, swift, saldo_eur, divisa,
--                   titular, apoderado, company_id, created_at
--   Desc: Cuentas bancarias del grupo
--   Auditoría: tr_cuenta_bancaria_audit, trg_audit_banking_cuenta_bancaria

-- MIGRACIONES ORIGEN: V052 — 052_pgc2007_banking_schema.sql

-- ============================================================================
-- SECCIÓN 4: INVENTARIO DE TABLAS — schema: rrhh (29 tablas)
-- ============================================================================

-- rrhh.calendar_days
--   Columnas: id, date, is_working_day, holiday_name, shift_type, company_id
--   Auditoría: tr_calendar_days_audit, trg_audit_rrhh_calendar_days

-- rrhh.chr_events
--   Columnas: id, empleado_id, event_type, event_date, description, company_id
--   Desc: Eventos del CHR (Ciclo de Historia de RRHH)
--   Auditoría: tr_chr_events_audit, trg_audit_rrhh_chr_events

-- rrhh.chr_snapshots
--   Columnas: id, empleado_id, snapshot_date, salary_eur, position_id,
--             iluo_level, department_id, company_id
--   Desc: Instantáneas históricas de empleado (inmutables)
--   Triggers: tr_chr_snapshots_audit / trg_audit_rrhh_chr_snapshots
--             TR_chr_snapshots_immutable (AFTER UPDATE/DELETE bloquea)

-- rrhh.empleados
--   Columnas: id UNIQUEIDENTIFIER PK, numero_empleado (auto), full_name,
--             dni_cifrado, fecha_nacimiento, fecha_alta, fecha_baja,
--             department_id, puesto_id, salary_group_id, is_active,
--             gdpr_pseudonimizado, company_id
--   Triggers: tr_empleados_audit / trg_audit_rrhh_empleados
--             tr_empleados_auto_numero (genera número correlativo)

-- rrhh.employee_absences
--   Columnas: id, empleado_id, absence_type, start_date, end_date,
--             duration_days, approved_by, company_id
--   Auditoría: tr_employee_absences_audit, trg_audit_rrhh_employee_absences

-- rrhh.epi_assignments
--   Columnas: id, empleado_id, epi_type_id, assigned_at, expiry_at,
--             assigned_by, company_id
--   Desc: Asignación de EPIs (Equipos de Protección Individual)
--   Auditoría: tr_epi_assignments_audit, trg_audit_rrhh_epi_assignments

-- rrhh.epi_types
--   Columnas: id, code, name, category, lifespan_days, company_id
--   Auditoría: tr_epi_types_audit, trg_audit_rrhh_epi_types

-- rrhh.fatigue_records
--   Columnas: id, empleado_id, date, total_hours, overtime_hours,
--             fatigue_score, alert_level, company_id
--   Auditoría: tr_fatigue_records_audit, trg_audit_rrhh_fatigue_records

-- rrhh.gct_costes_directos
--   Columnas: id, empleado_id, periodo, salario_base, plus_asistencia,
--             horas_extra, total_coste_empresa_eur, company_id
--   Desc: Gestión de Costes de Trabajo — costes directos por empleado

-- rrhh.gct_gastos_indirectos
--   Columnas: id, periodo, concepto, importe_eur, asignacion_departamento, company_id

-- rrhh.gct_parametros
--   Columnas: id, parametro, valor, descripcion, vigente_desde, company_id

-- rrhh.gct_personal
--   Columnas: id, empleado_id, periodo, coste_hora_eur, horas_disponibles, company_id

-- rrhh.iluo_matrix
--   Columnas: id, machine_id, position_category, description, company_id
--   Desc: Matriz ILUO de requisitos por puesto/máquina

-- rrhh.iluo_qualifications
--   Columnas: id, empleado_id, machine_id, phase_type_id, current_level,
--             achieved_at, expires_at, certified_by, company_id
--   Triggers: tr_iluo_qualifications_audit / trg_audit_rrhh_iluo_qualifications
--             TR_iluo_qual_auto_badge (genera badge al alcanzar nivel U/O)

-- rrhh.knowledge_transfer_requirements
--   Columnas: id, from_empleado_id, to_empleado_id, topic, deadline, status, company_id
--   Auditoría: trg_audit_rrhh_knowledge_transfer_requirements

-- rrhh.knowledge_transfer_sessions
--   Columnas: id, requirement_id, session_date, duration_min, notes, company_id
--   Auditoría: trg_audit_rrhh_knowledge_transfer_sessions

-- rrhh.machine_iluo_requirements  [NOTA: tabla también en master — aquí en rrhh es vista/espejo]
--   Ver master.machine_iluo_requirements (creada V232)
--   Esta tabla en rrhh contiene requisitos históricos pre-V232

-- rrhh.onboarding_kits / rrhh.onboarding_tasks — kits y tareas de onboarding
-- rrhh.pgo_achievements       — logros del sistema PGO (People Growth Obsession)
-- rrhh.pgo_evaluations        — evaluaciones PGO periódicas
-- rrhh.pgo_improvement_proposals — propuestas de mejora de empleados
-- rrhh.pgo_knowledge_shares   — sesiones de compartición de conocimiento
-- rrhh.pgo_recognitions       — reconocimientos entre compañeros
-- rrhh.proposal_collaborators / rrhh.proposal_impact_assessments
-- rrhh.puestos                — catálogo de puestos de trabajo
-- rrhh.reputation_badges      — badges de reputación (gamificación)
-- rrhh.risk_assessments       — evaluaciones de riesgo laboral
-- rrhh.safety_training_attendees / rrhh.safety_trainings — formaciones PRL
-- rrhh.salary_groups          — grupos salariales
-- rrhh.skill_categories       — categorías de competencias
-- rrhh.staff_badges           — badges asignados al personal
-- rrhh.work_calendars         — calendarios laborales
-- rrhh.workplace_incidents    — accidentes/incidentes de trabajo

-- ============================================================================
-- SECCIÓN 5: INVENTARIO DE VISTAS — schema: rrhh (16 vistas)
-- ============================================================================

-- rrhh.v_cet_por_empleado         — Coste Empleado Total por empleado y período
-- rrhh.v_chr_by_department        — CHR agregado por departamento
-- rrhh.v_chr_dinamico             — CHR dinámico (posición, salario, ILUO actual)
-- rrhh.v_chr_por_grupo            — CHR por grupo salarial
-- rrhh.v_chr_real                 — CHR real (datos desanonimizados — requiere permiso GDPR)
-- rrhh.v_gct_precio_hora          — Precio hora estándar por empleado
-- rrhh.v_ifc_completo             — IFC (Informe de Formación Completo)
-- rrhh.v_iluo_compliance_by_machine — cumplimiento ILUO por máquina [relevante V232]
-- rrhh.v_operator_fatigue_realtime — fatiga de operarios en tiempo real
-- rrhh.v_pgo_companero            — panel PGO de reconocimientos entre compañeros
-- rrhh.v_pgo_ranking              — ranking PGO general
-- rrhh.v_public_suggestion_wall   — muro público de propuestas de mejora
-- rrhh.v_safety_dashboard         — dashboard de seguridad laboral
-- rrhh.v_staff_assignments_active — asignaciones activas de personal
-- rrhh.v_staff_iluo_phase_summary — resumen ILUO por fase [relevante V232]
-- rrhh.v_staff_salary_breakdown   — desglose salarial

-- ============================================================================
-- SECCIÓN 6: INVENTARIO DE SPs/Funciones — schema: rrhh (5)
-- ============================================================================

-- rrhh.fn_empleados_rls_block(@company_id)     — función predicate RLS (bloqueo)
-- rrhh.fn_empleados_rls_filter(@company_id)    — función predicate RLS (filtro)
-- rrhh.sp_generar_numero_empleado              — genera número correlativo empleado
-- rrhh.sp_generate_knowledge_transfer_plan(@empleado_id, @risk_level)
--   Genera plan de transferencia de conocimiento para empleados en riesgo de baja
-- rrhh.sp_update_encrypted_pii(@empleado_id, @campo, @valor_cifrado)
--   Actualiza campo PII cifrado (DNI, IBAN, etc.) con registro en audit.audit_ledger

-- ============================================================================
-- SECCIÓN 7: TRIGGERS — schema: rrhh (~90 triggers)
-- ============================================================================
-- Pares auditoría (2 por tabla × ~25 tablas = ~50 triggers):
--   Ejemplos: tr_empleados_audit / trg_audit_rrhh_empleados
--             tr_iluo_qualifications_audit / trg_audit_rrhh_iluo_qualifications
--             tr_machine_iluo_requirements_audit / trg_audit_rrhh_machine_iluo_requirements [V232]
--             tr_pgo_achievements_audit / trg_audit_rrhh_pgo_achievements

-- Triggers de negocio (~12):
--   TR_chr_snapshots_immutable      — bloquea UPDATE/DELETE en instantáneas CHR
--   TR_iluo_qual_auto_badge         — genera badge al certificar nivel ILUO U/O
--   TR_pgo_recognition_badge        — genera badge al recibir reconocimiento PGO
--   TR_staff_badges_no_delete       — badges son inmutables (no se borran)
--   TR_staff_badges_no_update       — badges no se modifican
--   tr_empleados_auto_numero        — número empleado auto-incremental por empresa
--   [V232 nuevo] tr_machine_iluo_requirements_audit — auditoría requisitos ILUO

-- ============================================================================
-- SECCIÓN 8: CONTEXTO GDPR (administracion)
-- ============================================================================
-- Pseudoanonimización:
--   box00_adn.gdpr_pseudo_salt   — sales por empleado (rotación periódica)
--   box00_adn.sp_gdpr_anonymize_staff — anonimiza al despido/RGPD request
-- RLS empleados:
--   rrhh.fn_empleados_rls_filter / rrhh.fn_empleados_rls_block
--   Política: rls_empleados_company (filtro por company_id en SESSION_CONTEXT)
-- Datos cifrados:
--   rrhh.empleados.dni_cifrado (AES-256, V221 migration_221_pci_dss_encryption.sql)
--   rrhh.sp_update_encrypted_pii  — único punto de entrada para actualizar PII

-- ============================================================================
-- SECCIÓN 9: MIGRACIONES ORIGEN
-- ============================================================================
-- V050  — 050_pgc2007_accounting_schema.sql
-- V051  — 051_pgc2007_fiscal_schema.sql
-- V052  — 052_pgc2007_banking_schema.sql
-- V118  — 118_department_relations_chr.sql         (CHR + departamentos)
-- V123  — 123_epi_management.sql                   (EPIs)
-- V133  — 133_longevity_hardening.sql              (hardening)
-- V134  — 134_concilio_v27_compliance.sql          (compliance GDPR)
-- V200  — 200_row_level_security.sql               (RLS empleados)
-- V213  — migration_213_gdpr_controls.sql          (controles GDPR)
-- V221  — migration_221_pci_dss_encryption.sql     (cifrado PII)
-- V232  — V232_iluo_blocking_trigger.sql [NUEVO]   (machine_iluo_requirements)
-- V257  — 257_gap15_financial_analytics.sql        (analytics financieros)
-- V258  — 258_gap16_hr_management.sql              (HR management avanzado)

-- ============================================================================
-- RESUMEN DEL DOMINIO administracion
-- ============================================================================
-- accounting: 2 tablas / 0 vistas / 0 SPs / 4 triggers
-- fiscal:     1 tabla  / 0 vistas / 0 SPs / 2 triggers
-- banking:    1 tabla  / 0 vistas / 0 SPs / 2 triggers
-- rrhh:      29 tablas / 16 vistas / 5 SPs+Fn / ~90 triggers
-- TOTAL:     33 tablas / 16 vistas / 5 objetos / ~98 triggers
-- ============================================================================
