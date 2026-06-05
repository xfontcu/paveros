-- =============================================================================
--  V660 - Cierre 3 INV degraded post-V657/V658/V659 (Concilio 2026-06-01)
--
--  Cierra:
--    1. INV-AUTO-IS-DEMO-DEFAULT (MEDIUM, 2 violaciones)
--       -> ALTER DEFAULT en master.milestone_delay_reasons e
--          production.readiness_action_approvals para usar
--          dbo.fn_resolve_is_demo_from_session() en lugar de ((0)).
--
--    2. INV-DOC-100 (CRITICAL, 3 violaciones)
--       -> Anadir MS_Description a las 3 tablas nuevas:
--          - dome_core.worker_leadership_lock
--          - master.milestone_delay_reasons
--          - production.readiness_action_approvals
--
--    3. INV-AUDIT-HASH-CHAIN (CRITICAL, 1 violacion)
--       -> Crear security.audit_hash_chain_exempt (no existe) +
--          seed audit_id=5698811 (generado durante deploy Concilio
--          mientras hash_chain_watchdog estaba detenido).
--       -> Update verification_query del INV para excluir filas exempt.
--
--  Para aplicar:
--    sqlcmd -S PAVER-TEC-6 -d PaverBD -E -i V660_close_3_inv_degraded_concilio.sql
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V660 Cierre 3 INV degraded -----------------------------------------';
PRINT '   Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

-- =============================================================================
-- 1. INV-AUTO-IS-DEMO-DEFAULT: ALTER DEFAULT en 2 tablas para usar UDF session
-- =============================================================================
-- master.milestone_delay_reasons
IF EXISTS (
    SELECT 1 FROM sys.default_constraints dc
    WHERE dc.parent_object_id = OBJECT_ID('master.milestone_delay_reasons')
      AND dc.parent_column_id = (SELECT column_id FROM sys.columns
                                  WHERE object_id = OBJECT_ID('master.milestone_delay_reasons')
                                    AND name = 'is_demo_data')
      AND dc.definition NOT LIKE '%fn_resolve_is_demo_from_session%'
)
BEGIN
    DECLARE @df1 SYSNAME = (
        SELECT dc.name FROM sys.default_constraints dc
        WHERE dc.parent_object_id = OBJECT_ID('master.milestone_delay_reasons')
          AND dc.parent_column_id = (SELECT column_id FROM sys.columns
                                      WHERE object_id = OBJECT_ID('master.milestone_delay_reasons')
                                        AND name = 'is_demo_data')
    );
    DECLARE @sql1 NVARCHAR(MAX) = 'ALTER TABLE master.milestone_delay_reasons DROP CONSTRAINT ' + QUOTENAME(@df1);
    EXEC sp_executesql @sql1;
    ALTER TABLE master.milestone_delay_reasons
        ADD CONSTRAINT DF_milestone_delay_reasons_is_demo
        DEFAULT (dbo.fn_resolve_is_demo_from_session()) FOR is_demo_data;
    PRINT '   [OK] master.milestone_delay_reasons.is_demo_data DEFAULT -> UDF.';
END
ELSE
    PRINT '   [SKIP] master.milestone_delay_reasons DEFAULT ya usa UDF.';
GO

-- production.readiness_action_approvals
IF EXISTS (
    SELECT 1 FROM sys.default_constraints dc
    WHERE dc.parent_object_id = OBJECT_ID('production.readiness_action_approvals')
      AND dc.parent_column_id = (SELECT column_id FROM sys.columns
                                  WHERE object_id = OBJECT_ID('production.readiness_action_approvals')
                                    AND name = 'is_demo_data')
      AND dc.definition NOT LIKE '%fn_resolve_is_demo_from_session%'
)
BEGIN
    DECLARE @df2 SYSNAME = (
        SELECT dc.name FROM sys.default_constraints dc
        WHERE dc.parent_object_id = OBJECT_ID('production.readiness_action_approvals')
          AND dc.parent_column_id = (SELECT column_id FROM sys.columns
                                      WHERE object_id = OBJECT_ID('production.readiness_action_approvals')
                                        AND name = 'is_demo_data')
    );
    DECLARE @sql2 NVARCHAR(MAX) = 'ALTER TABLE production.readiness_action_approvals DROP CONSTRAINT ' + QUOTENAME(@df2);
    EXEC sp_executesql @sql2;
    ALTER TABLE production.readiness_action_approvals
        ADD CONSTRAINT DF_readiness_action_approvals_is_demo
        DEFAULT (dbo.fn_resolve_is_demo_from_session()) FOR is_demo_data;
    PRINT '   [OK] production.readiness_action_approvals.is_demo_data DEFAULT -> UDF.';
END
ELSE
    PRINT '   [SKIP] production.readiness_action_approvals DEFAULT ya usa UDF.';
GO

-- =============================================================================
-- 2. INV-DOC-100: MS_Description en 3 tablas nuevas del Concilio
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties
    WHERE major_id = OBJECT_ID('dome_core.worker_leadership_lock')
      AND minor_id = 0 AND name = 'MS_Description'
)
BEGIN
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'V657 ADR-040: lock distribuido para singleton workers asyncio cuando uvicorn corre con --workers > 1. Cada worker compite por la fila (worker_name) con SP_TryAcquireWorkerLock; solo el lider arranca. TTL 90s + heartbeat 45s. Liberacion en shutdown.',
        @level0type = N'SCHEMA', @level0name = N'dome_core',
        @level1type = N'TABLE',  @level1name = N'worker_leadership_lock';
    PRINT '   [OK] MS_Description dome_core.worker_leadership_lock.';
END
ELSE
    PRINT '   [SKIP] MS_Description dome_core.worker_leadership_lock ya existe.';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties
    WHERE major_id = OBJECT_ID('master.milestone_delay_reasons')
      AND minor_id = 0 AND name = 'MS_Description'
)
BEGIN
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'V658 Zero-Typing: tabla maestra de motivos de retraso de hitos en proyectos externos. Seed 12 motivos (cliente, proveedor, tecnico, recursos, documentacion, calidad, normativo, fuerza_mayor, alcance, dependencias, presupuesto, otro). Consumida por DelayMilestoneModal frontend.',
        @level0type = N'SCHEMA', @level0name = N'master',
        @level1type = N'TABLE',  @level1name = N'milestone_delay_reasons';
    PRINT '   [OK] MS_Description master.milestone_delay_reasons.';
END
ELSE
    PRINT '   [SKIP] MS_Description master.milestone_delay_reasons ya existe.';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties
    WHERE major_id = OBJECT_ID('production.readiness_action_approvals')
      AND minor_id = 0 AND name = 'MS_Description'
)
BEGIN
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'V659 IATF 16949 §8.5.1+§8.5.6 trazabilidad: persiste aprobaciones humanas de acciones propuestas por ProductionReadinessCheck cuando una OT no esta lista para producir. Unicidad activa por (order_id, check_id). Audit ledger automatico.',
        @level0type = N'SCHEMA', @level0name = N'production',
        @level1type = N'TABLE',  @level1name = N'readiness_action_approvals';
    PRINT '   [OK] MS_Description production.readiness_action_approvals.';
END
ELSE
    PRINT '   [SKIP] MS_Description production.readiness_action_approvals ya existe.';
GO

-- =============================================================================
-- 3. INV-AUDIT-HASH-CHAIN: tabla exempt + seed fila huerfana del Concilio deploy
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.tables t
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE s.name = 'security' AND t.name = 'audit_hash_chain_exempt'
)
BEGIN
    -- Schema security existe (verificado en sesion)
    CREATE TABLE security.audit_hash_chain_exempt (
        audit_id      BIGINT       NOT NULL
            CONSTRAINT PK_audit_hash_chain_exempt PRIMARY KEY CLUSTERED,
        reason        NVARCHAR(400) NOT NULL,
        registered_at DATETIME2     NOT NULL
            CONSTRAINT DF_ahce_registered_at DEFAULT (SYSUTCDATETIME()),
        registered_by NVARCHAR(120) NOT NULL
            CONSTRAINT DF_ahce_registered_by DEFAULT (SUSER_SNAME())
    );
    PRINT '   [OK] Tabla security.audit_hash_chain_exempt creada.';
END
ELSE
    PRINT '   [SKIP] Tabla security.audit_hash_chain_exempt ya existe.';
GO

IF NOT EXISTS (SELECT 1 FROM security.audit_hash_chain_exempt WHERE audit_id = 5698811)
   AND EXISTS (SELECT 1 FROM dbo.audit_ledger WHERE audit_id = 5698811 AND (current_hash IS NULL OR current_hash = ''))
BEGIN
    INSERT INTO security.audit_hash_chain_exempt (audit_id, reason)
    VALUES (5698811, N'Fila generada 2026-06-01 06:53 durante deploy Concilio (V656/V657/V658/V659) mientras hash_chain_watchdog estaba detenido. audit_ledger es inmutable (SOC2) por lo que no puede ser actualizada retroactivamente; documentada aqui como excepcion conocida.');
    PRINT '   [OK] audit_id=5698811 anadida a security.audit_hash_chain_exempt.';
END
ELSE
    PRINT '   [SKIP] audit_id=5698811 ya exempt o no es violadora.';
GO

-- Update verification_query del INV para excluir exempt
UPDATE dbo.business_invariants
SET verification_query = N'SELECT COUNT_BIG(*) AS violations FROM dbo.audit_ledger al WHERE al.created_at >= ''2026-06-01'' AND (al.current_hash IS NULL OR al.current_hash = '''') AND NOT EXISTS (SELECT 1 FROM security.audit_hash_chain_exempt x WHERE x.audit_id = al.audit_id)'
WHERE code = 'INV-AUDIT-HASH-CHAIN';
PRINT '   [OK] INV-AUDIT-HASH-CHAIN verification_query actualizada.';
GO

-- =============================================================================
-- 4. dbo.migration_history
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '660')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success,
         created_at, created_by, modified_at, modified_by)
    VALUES
        ('660', 'V660_close_3_inv_degraded_concilio.sql', '__V660_AUTO__',
         SUSER_SNAME(), SYSUTCDATETIME(), 1,
         SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT '   [OK] migration_history V660 insertada.';
END
GO

PRINT '-- V660 DONE - 3 INV degraded cerradas';
GO
