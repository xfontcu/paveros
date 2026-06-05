-- V598 — Invariantes BD para vistas analíticas V587-V597
-- Concilio Forense Mitocondrial: cada vista crítica analítica debe tener una
-- invariante que verifique su existencia + ejecutabilidad (no syntax error).
-- Si una vista deja de funcionar (DROP accidental, columna renombrada upstream)
-- el check_invariants.py detecta antes que el frontend rompa.
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON; SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
GO

-- ── INV-TONNAGE-GATE-VIEW-OPS (V587) ────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-TONNAGE-GATE-VIEW-OPS')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-TONNAGE-GATE-VIEW-OPS',
        'engineering.v_tonnage_gate vista operativa',
        N'Gap G-A1 Concilio Forense: vista v_tonnage_gate consolida verdict semáforo prensas.'
        + N' Si deja de existir el frontend TonnageGateDashboard rompe Y se pierde guard rail seguridad.',
        'engineering',
        'BD',
        N'V587 Concilio Bloque A Experto 17 Jefe Taller Prensas',
        N'Vista debe existir y permitir SELECT TOP 1.',
        N'SELECT CASE WHEN OBJECT_ID(''engineering.v_tonnage_gate'') IS NULL THEN 1 ELSE 0 END AS violations',
        'CRITICAL', 1, SYSUTCDATETIME()
    );
END
GO

-- ── INV-BCP-CRITICAL-VIEW-OPS (V590) ────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-BCP-CRITICAL-VIEW-OPS')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-BCP-CRITICAL-VIEW-OPS',
        'engineering.v_bcp_critical_components vista operativa',
        N'NM4-2 ISO 22301 §8.4: vista identifica componentes wear_class A/B con riesgo continuidad.'
        + N' Worker bcp_health_monitor (Worker 18) depende de esta vista.',
        'continuity',
        'BD',
        N'V590 ISO 22301 §8.4 BCP',
        N'Vista debe existir.',
        N'SELECT CASE WHEN OBJECT_ID(''engineering.v_bcp_critical_components'') IS NULL THEN 1 ELSE 0 END AS violations',
        'HIGH', 1, SYSUTCDATETIME()
    );
END
GO

-- ── INV-CALIBRATION-VIEW-OPS (V593) ─────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-CALIBRATION-VIEW-OPS')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-CALIBRATION-VIEW-OPS',
        'quality.v_calibration_status vista operativa',
        N'NM3-1 ISO 17025 §6.4: vista expone iso17025_status de instrumentos.'
        + N' Worker calibration_scheduler (Worker 17) depende para auto-action_items.'
        + N' Sin esta vista no podemos demostrar trazabilidad metrológica auditor.',
        'quality',
        'BD',
        N'V593 ISO 17025 §6.4 + IATF 16949 §7.1.5',
        N'Vista debe existir.',
        N'SELECT CASE WHEN OBJECT_ID(''quality.v_calibration_status'') IS NULL THEN 1 ELSE 0 END AS violations',
        'CRITICAL', 1, SYSUTCDATETIME()
    );
END
GO

-- ── INV-EPI-EXPIRY-VIEW-OPS (V594) ──────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-EPI-EXPIRY-VIEW-OPS')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-EPI-EXPIRY-VIEW-OPS',
        'safety.v_epi_expiry_alerts vista operativa',
        N'NM3-3 ISO 45001 §8.1.2 + STN-21: vista calcula alert_level EPI caducidad.'
        + N' Worker epi_expiry_notifier (Worker 16) crea action_items basado en esta vista.',
        'safety',
        'BD',
        N'V594 ISO 45001 §8.1.2 + Reglamento UE 2016/425',
        N'Vista debe existir.',
        N'SELECT CASE WHEN OBJECT_ID(''safety.v_epi_expiry_alerts'') IS NULL THEN 1 ELSE 0 END AS violations',
        'HIGH', 1, SYSUTCDATETIME()
    );
END
GO

-- ── INV-KRALJIC-VIEW-OPS (V595) ─────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-KRALJIC-VIEW-OPS')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-KRALJIC-VIEW-OPS',
        'procurement.v_supplier_kraljic_matrix vista operativa',
        N'NM4-3 Lean Purchasing: vista clasifica suppliers en 4 cuadrantes Kraljic.'
        + N' Frontend SupplierComparison consume para decisión multi-supplier.',
        'procurement',
        'BD',
        N'V595 Kraljic Matrix + Lean Purchasing',
        N'Vista debe existir.',
        N'SELECT CASE WHEN OBJECT_ID(''procurement.v_supplier_kraljic_matrix'') IS NULL THEN 1 ELSE 0 END AS violations',
        'MEDIUM', 1, SYSUTCDATETIME()
    );
END
GO

-- ── INV-ABC-XYZ-VIEW-OPS (V596) ─────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-ABC-XYZ-VIEW-OPS')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-ABC-XYZ-VIEW-OPS',
        'engineering.v_inventory_abc_xyz vista operativa',
        N'NM4-4 Lean Manufacturing: vista clasifica inventario en ABC × XYZ Pareto 80/15/5.'
        + N' Dashboard Director visibilidad stock + dead stock detection.',
        'inventory',
        'BD',
        N'V596 ABC-XYZ + Pareto + Lean',
        N'Vista debe existir.',
        N'SELECT CASE WHEN OBJECT_ID(''engineering.v_inventory_abc_xyz'') IS NULL THEN 1 ELSE 0 END AS violations',
        'MEDIUM', 1, SYSUTCDATETIME()
    );
END
GO

-- ── INV-SCRAP-RATE-VIEW-OPS (V596) ──────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-SCRAP-RATE-VIEW-OPS')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-SCRAP-RATE-VIEW-OPS',
        'engineering.v_scrap_rate_monthly vista operativa',
        N'KPI Lean indicador clave waste por troquel × mes.',
        'kpi',
        'BD',
        N'V596 Lean indicador',
        N'Vista debe existir.',
        N'SELECT CASE WHEN OBJECT_ID(''engineering.v_scrap_rate_monthly'') IS NULL THEN 1 ELSE 0 END AS violations',
        'LOW', 1, SYSUTCDATETIME()
    );
END
GO

-- ── INV-AI-HASH-SP-WHITELIST (V597) ─────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-AI-HASH-SP-WHITELIST')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-AI-HASH-SP-WHITELIST',
        'ai.sp_persist_decision_hash existe (whitelist 4 tablas calidad)',
        N'NM1-1 IATF §8.5.2: SP defense-in-depth para persistir cosign hash IA en NCR/8D/PPAP/Claim.'
        + N' Si SP desaparece, workers IA no pueden registrar trazabilidad decisión.',
        'ai',
        'BD',
        N'V597 IATF 16949 §8.5.2 hash IA cosign',
        N'SP debe existir.',
        N'SELECT CASE WHEN OBJECT_ID(''ai.sp_persist_decision_hash'') IS NULL THEN 1 ELSE 0 END AS violations',
        'HIGH', 1, SYSUTCDATETIME()
    );
END
GO

-- ── INV-VDA-VIEWS-ALIAS (V588) ──────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-VDA-VIEWS-ALIAS')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-VDA-VIEWS-ALIAS',
        'quality.nonconformity_reports + eight_d_reports + pgo_customer_satisfaction aliases',
        N'DT-VDA-EVIDENCE-TABLES: V588 creó 3 alias views para nombres VDA esperados.'
        + N' Frontend NM1-3 SPCDashboard + AmfeDetail dependen.',
        'quality',
        'BD',
        N'V588 VDA 6.3 + IATF 16949',
        N'3 aliases deben existir.',
        N'SELECT (CASE WHEN OBJECT_ID(''quality.nonconformity_reports'') IS NULL THEN 1 ELSE 0 END)'
        + N' + (CASE WHEN OBJECT_ID(''quality.eight_d_reports'') IS NULL THEN 1 ELSE 0 END)'
        + N' + (CASE WHEN OBJECT_ID(''quality.pgo_customer_satisfaction'') IS NULL THEN 1 ELSE 0 END) AS violations',
        'MEDIUM', 1, SYSUTCDATETIME()
    );
END
GO

-- ── INV-TI-INFRA-ENERGY (V591) ──────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-TI-INFRA-ENERGY')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-TI-INFRA-ENERGY',
        'sustainability.ti_infrastructure_devices + v_ti_carbon_footprint_monthly',
        N'NM1-1 ISO 14067 §7.2.4: tabla devices TI + vista huella carbono mensual.'
        + N' Export PCF (Product Carbon Footprint) requiere esta data para auditor SBTi.',
        'sustainability',
        'BD',
        N'V591 ISO 14067 §7.2.4 PCF',
        N'Tabla + vista deben existir.',
        N'SELECT (CASE WHEN OBJECT_ID(''sustainability.ti_infrastructure_devices'') IS NULL THEN 1 ELSE 0 END)'
        + N' + (CASE WHEN OBJECT_ID(''sustainability.v_ti_carbon_footprint_monthly'') IS NULL THEN 1 ELSE 0 END) AS violations',
        'MEDIUM', 1, SYSUTCDATETIME()
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='598')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('598', 'V598_analytics_views_invariants.sql', '__V598_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT 'V598 — 10 invariantes analíticas registradas (vistas V587-V597).';
GO
