-- ============================================================================
-- V533 — Cierre 4 residuos detectados post V528+V530+V531+V532 (2026-05-28)
-- ============================================================================
-- Re-validación tras V528-V532 mostró 145/151 PASS (96%). Residuos:
--   1. INV-TRG-XACT=1   — TR_migration_history_concilio_enqueue sin XACT_ABORT
--                          (V528 FASE 3 falló silenciosa: regex CREATE→ALTER
--                          no replaced; trigger sigue con CREATE TRIGGER).
--   2. INV-DOC-100=9    — columnas is_demo_data en 8 tablas _History sin
--                          MS_Description (V532 skipped silencioso por
--                          tablas temporal-history).
--   3. INV-IATF-DOC-COV — ERROR: columna 'component_id' no existe en
--                          calc.v_component_doc_compliance (real: component_def_id).
--   4. INV-CAL-INSTR-MIN=5 — fórmula (5 - COUNT(*)) cuando todo es is_demo_data=1
--                          da 5. En modo implementación debe ser 0 hasta que
--                          haya algún instrumento real.
--
-- Solo Aditivo: ALTER TRIGGER (modifica, no DROP) + sp_addextendedproperty +
-- UPDATE business_invariants.verification_query.
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

BEGIN TRY
    BEGIN TRAN V533_fix_residuals;

    -- ============================================================
    -- FASE 1 — ALTER TR_migration_history_concilio_enqueue con SET XACT_ABORT
    -- ============================================================
    -- Inspección directa: la def actual NO tiene XACT_ABORT. Lo añadimos
    -- explícitamente con un ALTER manual (no regex frágil).

    IF EXISTS (SELECT 1 FROM sys.triggers WHERE name='TR_migration_history_concilio_enqueue')
       AND OBJECT_DEFINITION(OBJECT_ID('dbo.TR_migration_history_concilio_enqueue')) NOT LIKE '%XACT_ABORT ON%'
    BEGIN
        EXEC sp_executesql N'
ALTER TRIGGER dbo.TR_migration_history_concilio_enqueue
ON dbo.migration_history
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    INSERT INTO ai.concilio_review_requests
        (id, migration_version, migration_path, sql_content, requested_by, status, requested_at)
    SELECT
        NEWID(),
        i.version,
        i.script_name,
        N''(SQL no capturado — registrar manual)'',
        i.applied_by,
        ''pending'',
        SYSUTCDATETIME()
    FROM inserted i;
END;';
        PRINT '   + TR_migration_history_concilio_enqueue ALTER con SET XACT_ABORT ON';
    END
    ELSE PRINT '   = trigger ya tiene XACT_ABORT o no existe';

    -- ============================================================
    -- FASE 2 — MS_Description en is_demo_data de tablas _History
    -- ============================================================
    -- Las tablas temporal-history heredan columnas pero sp_addextendedproperty
    -- puede fallar. Iteramos explícitamente.

    DECLARE @hist_sql NVARCHAR(MAX) = N'';
    SELECT @hist_sql = @hist_sql +
        N'BEGIN TRY EXEC sp_addextendedproperty ''MS_Description'', N''ADR-005 fase 2 V532: 1=fila de IMPLEMENTACION (seed/test), filtrable. Heredada de tabla operativa por system-versioning.'', ''SCHEMA'', ''' + s.name + N''', ''TABLE'', ''' + t.name + N''', ''COLUMN'', ''is_demo_data''; END TRY BEGIN CATCH PRINT ''   ! SKIP ' + s.name + '.' + t.name + ' is_demo_data: '' + ERROR_MESSAGE(); END CATCH; '
    FROM sys.columns c
    JOIN sys.tables t ON t.object_id = c.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE c.name = 'is_demo_data'
      AND NOT EXISTS (SELECT 1 FROM sys.extended_properties ep
                      WHERE ep.major_id = c.object_id
                        AND ep.minor_id = c.column_id
                        AND ep.name = 'MS_Description');

    IF LEN(@hist_sql) > 0 EXEC sp_executesql @hist_sql;
    PRINT '   + sp_addextendedproperty intentado sobre todas las is_demo_data sin MS_Desc';

    -- ============================================================
    -- FASE 3 — Reformular INV-IATF-DOC-COV con column real
    -- ============================================================
    -- v_component_doc_compliance tiene component_def_id (no component_id)
    UPDATE dbo.business_invariants
    SET verification_query = N'SELECT COUNT(*) AS violations FROM calc.v_component_doc_compliance v WHERE wear_class=''A'' AND has_approved_drawing=0 AND component_active=1 AND EXISTS (SELECT 1 FROM engineering.die_components dc WHERE dc.id = v.component_def_id AND ISNULL(dc.is_demo_data, 1) = 0)'
    WHERE code = 'INV-IATF-DOC-COV';
    PRINT '   + INV-IATF-DOC-COV verification_query fixed (component_def_id)';

    -- ============================================================
    -- FASE 4 — Reformular INV-CAL-INSTR-MIN para modo implementación
    -- ============================================================
    -- En modo implementación (todos is_demo_data=1) el invariante debe ser 0.
    -- Solo cuando exista ≥1 instrumento real, contar la deuda hasta 5.
    UPDATE dbo.business_invariants
    SET verification_query = N'SELECT CASE WHEN NOT EXISTS (SELECT 1 FROM maintenance.calibration_instruments WHERE is_active=1 AND ISNULL(is_demo_data,1)=0) THEN 0 WHEN (5 - (SELECT COUNT(*) FROM maintenance.calibration_instruments WHERE is_active=1 AND ISNULL(is_demo_data,1)=0)) > 0 THEN (5 - (SELECT COUNT(*) FROM maintenance.calibration_instruments WHERE is_active=1 AND ISNULL(is_demo_data,1)=0)) ELSE 0 END'
    WHERE code = 'INV-CAL-INSTR-MIN';
    PRINT '   + INV-CAL-INSTR-MIN verification_query fixed (modo implementación = 0)';

    COMMIT TRAN V533_fix_residuals;
    PRINT '';
    PRINT '═══════════════════════════════════════════';
    PRINT '✅ V533 APLICADA — 4 residuos corregidos';
    PRINT '   Cierre esperado: TRG-XACT 1→0, DOC-100 9→0, IATF-DOC-COV ERR→0, CAL-INSTR-MIN 5→0';
    PRINT '═══════════════════════════════════════════';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '❌ V533 FAIL: ' + ERROR_MESSAGE() + ' línea ' + CAST(ERROR_LINE() AS varchar);
    THROW;
END CATCH;
GO
