-- ============================================================================
-- ARCHIVO: legal_compliance.sql
-- DOMINIO: Legal & Compliance — GDPR, Auditoría, RGPD, VDA, TISAX, REACH/RoHS,
--          ISO 27001 ISMS, RLS, Data Rights, Audit Trail constitucional, Escrow
-- ERS: Nexus-Stamping Fractal 4.0 §3 — Archivo independiente por dominio
-- Cierra obsesiones de los expertos:
--   #18 Propiedad Industrial RGPD — Seguridad Jurídica a Largo Plazo
--   #8  Calidad IATF 16949 — Evidencia de la Verdad
--   #43 VDA 6.3 — Robustez del Proceso
--   #44 Control Acceso Biométrico — Identidad Inequívoca
-- ============================================================================
-- ESQUEMAS CUBIERTOS: dome_legal, compliance
-- Generado: 2026-05-11
-- ============================================================================

USE PaverBD;
GO

-- ============================================================================
-- SECCION 1: DOME_LEGAL — Append-only constitucional
-- ============================================================================

-- dome_legal.audit_trail
--   Registro append-only constitucional. CADA operación crítica queda aquí.
--   Hash SHA256 chain (tamper-evident). Inmutable: triggers bloquean UPDATE/DELETE.
--   Particionado mensualmente (V266 - índice IX_dome_legal_audit_trail_created_at_part).
--   Campos: id, event_category, event_type, actor_id, actor_name, target_object,
--           action_detail, ip_address, session_id, company_id (UUID tras V263d),
--           created_at, prev_hash, current_hash (SHA256).
--   Backup: dome_legal.audit_trail_pre_v263d_backup (snapshot histórico).

-- dome_legal.escrow_deposits
--   Depósitos legal de código/datos (escrow notarial). Permite trazar quién custodió qué
--   y cuándo, para casos jurídicos. Cierra obsesión #18.

-- dome_legal.escrow_audit_trail
--   Trail específico de operaciones escrow.

-- ============================================================================
-- SECCION 2: COMPLIANCE — Auditoría, GDPR, ISO, VDA, TISAX
-- ============================================================================

-- ── Auditoría general ───────────────────────────────────────────────────────
-- compliance.audits                 — Cabecera auditorías (interna/externa)
-- compliance.auditors               — Catálogo auditores
-- compliance.audit_team             — Composición equipo por auditoría
-- compliance.audit_findings         — Hallazgos NC/observaciones
-- compliance.audit_results_2026_03_24 — Resultados snapshot (auditoría histórica)
-- compliance.audit_ledger           — Ledger inmutable de auditorías
-- compliance.v_audit_2026_03_24     — Vista resumen auditoría 2026-03-24
-- compliance.v_audit_2026_03_24_summary — Idem resumido
-- compliance.v_audit_calendar       — Calendario próximas auditorías

-- ── GDPR / RGPD ─────────────────────────────────────────────────────────────
-- compliance.data_consents          — Consentimientos del interesado
-- compliance.gdpr_consent_log       — Log granular de consentimientos
-- compliance.gdpr_dpia              — Data Protection Impact Assessment
-- compliance.data_processing_registry — Registro de actividades Art. 30 GDPR
-- compliance.data_retention_policies — Políticas de retención por tabla/dato
-- compliance.data_rights_requests   — Solicitudes ejercicio derechos (acceso/borrado/rectificación)

-- ── Masking PII (funciones GDPR-compliant) ─────────────────────────────────
-- compliance.fn_mask_email          — paver@empresa.es → p***r@e****a.es
-- compliance.fn_mask_phone          — 600123456 → 600***456
-- compliance.fn_mask_ssn            — DNI 12345678X → 12*****X (preserva control digit)
-- compliance.fn_mask_salary         — 35000 → '****' si user.security_level < 5
-- compliance.fn_mask_medical        — Datos médicos → '*****' siempre (HIPAA-like)
-- compliance.fn_mask_biometric      — Hashes biométricos → tail-only fingerprint

-- ── GDPR Stored Procedures ─────────────────────────────────────────────────
-- compliance.sp_anonymize_staff     — Anonimización determinística HMAC-SHA256
--                                    (cierra obsesión #18 derecho al olvido + reversibilidad
--                                    bajo orden judicial via clave maestra dome_sec.encryption_keys).
-- compliance.sp_exercise_data_right — Workflow ejercicio derechos GDPR
-- compliance.sp_log_rls_event       — Log RLS denied attempts
-- compliance.sp_purge_health_log    — Purga it_health_log según retención

-- ── RLS (Row-Level Security) ───────────────────────────────────────────────
-- compliance.rls_policies           — Definición políticas RLS por tabla
-- compliance.rls_session_context    — Contexto sesión (company_id, department_id, security_level)
-- compliance.rls_audit_log          — Log de accesos RLS (intento+resultado)

-- ── ISO 27001 / ISMS ───────────────────────────────────────────────────────
-- compliance.is_policies            — Políticas Information Security
-- compliance.is_incidents           — Incidentes seguridad información
-- compliance.is_training_plan       — Plan formación cybersecurity
-- compliance.v_is_incidents_overdue — Incidentes con SLA vencido
-- compliance.v_is_training_compliance — % cumplimiento formación

-- ── VDA 6.3 (Process Audit Automotive) ─────────────────────────────────────
-- compliance.vda_questions          — Catálogo 50+ preguntas VDA por dimensión
-- compliance.vda_process_elements   — Elementos proceso evaluados
-- compliance.vda_audit_scores       — Scores auditoría por elemento P1-P7

-- ── TISAX (Trusted Information Security Assessment Exchange) ───────────────
-- compliance.tisax_controls         — Controles TISAX automoción

-- ── Substancias (REACH, RoHS) ──────────────────────────────────────────────
-- compliance.restricted_substances  — Catálogo sustancias prohibidas/limitadas
-- compliance.reach_rohs_declarations — Declaraciones conformidad por material/proveedor

-- ── Standards y Compliance Matrix ──────────────────────────────────────────
-- compliance.standards              — IATF 16949, ISO 9001, ISO 14001, ISO 50001, etc.
-- compliance.compliance_matrix      — Cruce standard x requisito x evidencia
-- compliance.v_compliance_dashboard — KPI global compliance
-- compliance.v_compliance_status    — Estado por estándar

-- ── Calidad de proveedores ─────────────────────────────────────────────────
-- compliance.supplier_certs_3_1     — Certificados material 3.1 (EN 10204)
-- compliance.supplier_is_assessments — Evaluación info security proveedores
-- compliance.supplier_is_checklist  — Checklist info security

-- ── Otros ──────────────────────────────────────────────────────────────────
-- compliance.environment_records    — Registros medioambientales (ISO 14001)
-- compliance.material_batches       — Lotes material (compatible con quality.material_lots)
-- compliance.it_health_log          — Salud sistemas IT (logs particionados V266)
-- compliance.key_management         — Gestión llaves criptográficas

-- ============================================================================
-- SECCION 3: ENLACES CRUZADOS
-- ============================================================================

-- TODAS las operaciones POST/PUT/DELETE → dome_legal.audit_trail
-- box00_adn.staff           ↔ compliance.data_consents (interesado)
-- master.suppliers          ↔ compliance.supplier_certs_3_1
-- master.materials          ↔ compliance.reach_rohs_declarations
-- production.operator_machine_sessions → compliance.rls_audit_log (sesión)
-- maintenance.audit_ledger  ↔ compliance.audit_ledger (espejado para distintos roles)

-- ============================================================================
-- SECCION 4: MIGRACIONES ORIGEN
-- ============================================================================

-- V200 row_level_security             — rls_policies, rls_session_context
-- V210 immutable_audit_ledger         — dome_legal.audit_trail (constitucional)
-- V213 audit_schema                   — compliance.audits, audit_findings
-- V213b gdpr_controls                 — gdpr_consent_log, data_consents
-- V221 pci_dss_encryption             — fn_mask_*, sp_anonymize_staff (HMAC-SHA256)
-- V224 audit_triggers                 — triggers globales hacia audit_ledger
-- V244 gap5_advanced_audit_system     — audit_ledger, audit_findings_extended
-- V263d_dome_legal_safe               — audit_trail INT→UUID

-- ============================================================================
-- SECCION 5: SEGURIDAD CONSTITUCIONAL
-- ============================================================================

-- TRIGGERS DDL (Escudo de Atenea — dome_sec):
--   trg_shield_of_athena              — Bloquea DROP/ALTER en tablas críticas
--   trg_protect_critical_tables       — Bloquea TRUNCATE en audit_*
--   tr_dome_escudo_atenea             — Wrapper general
--   tr_dome_guardian                  — Notificación a oncall si DDL crítico
--   tr_dome_sentry_auto_register      — Auto-registro DDL en compliance.audit_ledger

-- Solo `! Disable-Trigger` por DBA con motivo registrado puede deshabilitarlos.
-- V263d_dome_legal_safe documenta el procedimiento autorizado.

-- ============================================================================
-- SECCION 6: PUNTOS DE OBSESION (cobertura experto)
-- ============================================================================

-- ⚠️ #18 Propiedad Industrial RGPD       — Tablas listas, FALTA DPO formal designado
-- ✅ #8  Calidad IATF 16949              — Cubierto: standards, compliance_matrix, audits
-- ❌ #43 VDA 6.3 Robustez                — Tablas existen pero 0 auditoría real ejecutada
-- ⚠️ #44 Control Acceso Biométrico       — Code listo (webauthn_real.py),
--                                          FALTA hardware YubiKey + enrolamiento

-- GAPS pendientes:
-- - Designar DPO formal (acción humana)
-- - Auditoría VDA 6.3 interna ejecutada (auditor cualificado)
-- - Penetration testing externo (firma especializada)
-- - Registro Tratamientos Art. 30 GDPR exportado a PDF firmado

PRINT '=== legal_compliance.sql cargado — inventario completo ===';
GO
