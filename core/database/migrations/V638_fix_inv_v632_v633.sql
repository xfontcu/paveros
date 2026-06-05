-- V638 — Fix 2 invariantes V632+V633 que fallaron al apply (probable category drift)
-- INV-COMP-PPAP-APPROVED-IF-SAFELAUNCH (V632) y INV-COMP-KPC-NEEDS-CP-CHAR (V633)
-- Categories válidas: arquitectura, audit, calidad, compliance, engineering,
-- financiero, gdpr, iluo, iot, mantenimiento, operations, recambios, security,
-- seguridad, tiempo, triple_check
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO
PRINT '======== V638 START ========';
GO

-- V632 — PPAP debe estar aprobado si safe_launch_status='released'
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-COMP-PPAP-APPROVED-IF-SAFELAUNCH')
INSERT INTO dbo.business_invariants
    (id, code, name, description, category, ers_section, biblia_reference,
     enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
VALUES (
    NEWID(), 'INV-COMP-PPAP-APPROVED-IF-SAFELAUNCH',
    'PPAP aprobado si safe_launch released (IATF 8.3.4.4)',
    N'Si safe_launch_status=released entonces ppap_component_status debe ser approved o interim.',
    'compliance', 'BD', N'V632 Director 2026-05-31',
    N'No componentes released sin PPAP aprobado.',
    N'SELECT COUNT(*) AS violations FROM engineering.die_components '
    + N'WHERE is_active = 1 AND safe_launch_status = ''released'' '
    + N'AND ppap_component_status NOT IN (''approved'', ''interim'')',
    'CRITICAL', 1, SYSUTCDATETIME()
);
GO

-- V633 — KPC necesita link a control_plan_characteristic
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-COMP-KPC-NEEDS-CP-CHAR')
INSERT INTO dbo.business_invariants
    (id, code, name, description, category, ers_section, biblia_reference,
     enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
VALUES (
    NEWID(), 'INV-COMP-KPC-NEEDS-CP-CHAR',
    'KPC obliga link a control_plan_characteristic (IATF 8.3.3.3)',
    N'Componente con characteristic_class=KPC debe estar vinculado a un control_plan_characteristic activo.',
    'calidad', 'BD', N'V633 Director 2026-05-31',
    N'KPC vinculado a CP characteristic.',
    N'SELECT COUNT(*) AS violations FROM engineering.die_components '
    + N'WHERE is_active = 1 AND characteristic_class = ''KPC'' '
    + N'AND control_plan_characteristic_id IS NULL',
    'HIGH', 1, SYSUTCDATETIME()
);
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='638')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('638', 'V638_fix_inv_v632_v633.sql', '__V638_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '======== V638 DONE ========';
GO
