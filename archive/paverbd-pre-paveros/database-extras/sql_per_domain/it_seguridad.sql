-- ============================================================================
-- ARCHIVO: it_seguridad.sql
-- DOMINIO: IT / Seguridad — IAM, MFA, Biometría, RBAC, Anomaly detection,
--          Honeypots, Aegis Threat Intelligence, DDL Audit, RAG permissions,
--          API tokens, Sesiones, IT tickets, Integraciones M365/Email
-- ERS: Nexus-Stamping Fractal 4.0 §3 — Archivo independiente por dominio
-- Cierra obsesiones de los expertos:
--   #3  Ciberseguridad Industrial — Gestion de Identidades y Accesos
--   #44 Control Acceso Biométrico — Identidad Inequívoca
--   #19 QA Tester Forense — Escenario de Fallo Catastrófico
--   #4  Ingeniero DevOps — Automatización Backups y Recuperación
-- ============================================================================
-- ESQUEMAS CUBIERTOS: dome_iam, dome_sec, auth, it, integration, integration_api
-- Generado: 2026-05-11
-- ============================================================================

USE PaverBD;
GO

-- ============================================================================
-- SECCION 1: DOME_IAM — Identity & Access Management
-- ============================================================================

-- ── Identidades base ────────────────────────────────────────────────────────
-- dome_iam.users                — Usuarios autenticables (linked a box00_adn.staff)
-- dome_iam.roles                — 25 roles (ROL01-ROL25) con security_level
-- dome_iam.roles_History        — Tabla temporal del versionado de roles (System-Versioned)
-- dome_iam.permissions          — 17 permisos granulares (gmao.read, stock.write, dome.admin...)
-- dome_iam.role_permissions     — Mapping rol → permisos
-- dome_iam.role_templates       — Plantillas para crear roles custom
-- dome_iam.user_roles           — Asignación users → roles
-- dome_iam.user_departments     — Departamentos accesibles por usuario

-- ── Roles & Permisos por empresa ────────────────────────────────────────────
-- dome_iam.company_roles        — Roles específicos por company (multi-tenant)
-- dome_iam.company_permissions  — Permisos por company

-- ── Tokens & Sesiones ──────────────────────────────────────────────────────
-- dome_iam.api_tokens           — Tokens API REST (revocables)
-- dome_iam.login_attempts       — Audit de login (success/fail con IP)
-- dome_iam.mfa_enrollments      — Inscripciones MFA por usuario
-- dome_iam.mfa_challenge_log    — Log challenges MFA (anti-replay)

-- ── Biometría (FIDO2/WebAuthn) ─────────────────────────────────────────────
-- dome_iam.biometric_credentials — Credenciales WebAuthn (public_key, sign_count, aaguid)
-- dome_iam.biometric_threshold_config — Umbrales FAR/FRR por algoritmo
-- dome_iam.behavioral_profiles  — Perfiles comportamiento usuario (keystroke dynamics)
-- dome_iam.threshold_history    — Histórico ajustes thresholds (audit)

-- ── Anomaly Detection ──────────────────────────────────────────────────────
-- dome_iam.device_fingerprints  — Fingerprint navegador + OS + IP por usuario
-- dome_iam.session_anomaly_log  — Logs anomalías (login horario inusual, GeoIP cambio)

-- ── RAG (RBAC para AI) ─────────────────────────────────────────────────────
-- dome_iam.rag_permission_topics — Topics permitidos por usuario en RAG
-- dome_iam.rag_user_permissions  — Permisos granulares RAG

-- ── Cache & Metadata ───────────────────────────────────────────────────────
-- dome_iam.cache_strategy_metadata — Estrategia cache por endpoint (TTL, invalidation)
-- dome_iam.audit_log            — Audit operaciones IAM
-- dome_iam.v_audit_tamper_attempts — Intentos de manipular audit log

-- ── Stored Procedures IAM ──────────────────────────────────────────────────
-- dome_iam.fn_validate_token              — Valida JWT, retorna claims
-- dome_iam.sp_auth_check_permission       — Check granular permission (cached)
-- dome_iam.sp_auth_get_user_permissions   — Lista permisos efectivos
-- dome_iam.sp_auth_get_user_permissions_cached — Versión cacheada (5s TTL)
-- dome_iam.sp_auth_get_user_roles         — Roles asignados (con valid_from/to)
-- dome_iam.sp_auth_list_permissions       — Lista catálogo
-- dome_iam.sp_auth_list_roles             — Lista catálogo
-- dome_iam.sp_cache_invalidate_user_permissions — Invalida cache al cambiar rol
-- dome_iam.sp_create_company_role         — CRUD roles per-company
-- dome_iam.sp_delete_company_role
-- dome_iam.sp_update_company_role
-- dome_iam.sp_get_company_permissions
-- dome_iam.sp_get_company_roles
-- dome_iam.sp_get_company_users
-- dome_iam.sp_detect_session_anomaly      — ML-based anomaly scoring
-- dome_iam.sp_purge_expired_profiles      — Limpieza behavioral_profiles antiguos
-- dome_iam.sp_rotate_token                — Rotación periódica tokens API

-- ============================================================================
-- SECCION 2: DOME_SEC — Defensa de Perímetro
-- ============================================================================

-- ── Aegis Threat Intelligence ──────────────────────────────────────────────
-- dome_sec.aegis_alerts         — Alertas seguridad en tiempo real
-- dome_sec.aegis_threat_patterns — Patrones amenaza detectados ML
-- dome_sec.threat_patterns      — Catálogo patrones manuales

-- ── DDL Audit & Maintenance Windows ────────────────────────────────────────
-- dome_sec.ddl_audit_log        — Cada CREATE/ALTER/DROP queda aquí
-- dome_sec.ddl_maintenance_windows — Ventanas autorizadas DDL (sino → bloqueo)

-- ── Permission Changes ─────────────────────────────────────────────────────
-- dome_sec.permission_changes   — Audit de cambios rol/permiso (legal trail)

-- ── Honeypots & Vulnerability ──────────────────────────────────────────────
-- dome_sec.honeypot_events      — Vista: intentos acceso a tablas trampa
-- dome_sec.vulnerability_scans  — Resultados pen-tests / scans

-- ── Rate Limiting ──────────────────────────────────────────────────────────
-- dome_sec.rate_limit_tracking  — Tracking IP × endpoint (complementa Redis si activo)

-- ── Geofencing ─────────────────────────────────────────────────────────────
-- dome_sec.geofencing_rules     — Reglas país/IP rango por usuario

-- ── Datos sensibles encriptados ────────────────────────────────────────────
-- dome_sec.admin_credentials    — Credenciales admin (encrypted AES-256)
-- dome_sec.customer_credit_cards — Tarjetas crédito (PCI-DSS, encrypted)
-- dome_sec.v_customer_credit_cards_decrypted — Vista descifrada (acceso L5 only)
-- dome_sec.financial_transfers  — Transferencias financieras (encrypted)
-- dome_sec.salary_export        — Export salarios (encrypted)

-- ── API Signing ────────────────────────────────────────────────────────────
-- dome_sec.api_request_signatures — Firmas HMAC requests sensibles
-- dome_sec.sp_verify_api_signature — Verifica firma (anti-tampering)

-- ── Postura de Seguridad ───────────────────────────────────────────────────
-- dome_sec.security_baselines   — Baselines CIS / NIST
-- dome_sec.v_security_posture   — Score actual vs baselines

-- ── Sesiones & Anomalías (espejo dome_iam) ─────────────────────────────────
-- dome_sec.behavioral_profiles, biometric_threshold_config, session_anomaly_log
-- dome_sec.v_active_sessions    — Sesiones activas en tiempo real
-- dome_sec.v_activity_feed      — Feed de actividad para SOC
-- dome_sec.v_activity_hourly    — Resumen actividad por hora

-- ── Helpers ────────────────────────────────────────────────────────────────
-- dome_sec.fn_calculate_anomaly_score — Score 0-100 anomalía sesión
-- dome_sec.fn_company_filter    — RLS company TVF (utilizable en views)
-- dome_sec.data_access_log      — Log accesos datos sensibles (GDPR Art. 30)

-- ============================================================================
-- SECCION 3: AUTH — WebAuthn Challenges (V268)
-- ============================================================================

-- auth.webauthn_challenges      — Challenges WebAuthn pendientes (multi-nodo via BD)
-- auth.sp_cleanup_expired_challenges — Worker llama cada 5min para limpiar

-- ============================================================================
-- SECCION 4: IT — Service Desk & Health
-- ============================================================================

-- it.tickets (compartido vía sinónimos)  — Tickets IT (incidencias, requests, changes)
-- it.v_it_health (cuando exista)         — Vista salud IT

-- ============================================================================
-- SECCION 5: INTEGRATION — Conectores M365, Email, AI
-- ============================================================================

-- integration.connectors          — Configuración conectores (M365, IMAP, Ollama, SCADA)
-- integration.api_exposure_config — APIs read-only expuestas a M365 Copilot
-- integration.ai_interactions     — Historial consultas IA
-- integration.ai_escalation_config — Reglas escalation IA
-- integration.ai_escalation_log   — Log escalations
-- integration.chronos_capacity    — Planning capacidad
-- integration.chronos_schedule    — Schedule de jobs

-- integration_api.* (2 tablas + 2 SPs) — Layer API gateway para integraciones externas

-- ============================================================================
-- SECCION 6: MIGRACIONES ORIGEN
-- ============================================================================

-- V125 it_ticketing                 — it.tickets, sinónimos
-- V135 security_attack_hardening    — dome_sec.aegis_*, honeypots
-- V203 login_procedures_rls_context — sp_auth_*, RLS contexts
-- V210 immutable_audit_ledger       — dome_iam.audit_log
-- V220 rbac_sp_transaction_fix      — sp_create/update/delete_company_role transaccional
-- V222 blockchain_reconstruction    — sha256 chain en audit_ledger
-- V224 audit_triggers               — triggers globales hacia audit_log
-- V241 (Sprint 4)                   — biometric_credentials, sign_count anti-clonación
-- V260 gap18_integration_apis       — integration.api_exposure_config
-- V268 webauthn_challenges          — auth.webauthn_challenges

-- ============================================================================
-- SECCION 7: PUNTOS DE OBSESION (cobertura experto)
-- ============================================================================

-- ✅ #3  Ciberseguridad IAM            — RBAC granular + RLS + MFA implementados
-- ⚠️ #44 Control Acceso Biométrico     — Código listo, FALTA hardware YubiKey/huella
-- ⚠️ #19 QA Tester Forense             — Chaos engineering tests existen,
--                                        FALTA ejecutar pen-test externo
-- ❌ #4  DevOps RTO <5min              — Backup OK, FALTA Always On AG (RTO actual ~1h)

-- GAPS pendientes:
-- - Always On Availability Group (réplica caliente)
-- - 60 YubiKey 5 NFC compras + enrol (acción humana + presupuesto)
-- - Pen-test externo anual (firma especializada)
-- - SOC 24/7 (decisión organizativa)
-- - Vault/HashiCorp para gestión secretos en lugar de .env

PRINT '=== it_seguridad.sql cargado — inventario completo ===';
GO
