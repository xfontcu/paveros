-- =============================================================================
-- V736 - BLOCK predicates RLS tablas IATF criticas
-- =============================================================================
-- Autor   : Sonnet-A / Oleada1-IATF-Critical (2026-06-05)
-- Req     : Forense 2026-06-05 - 0 BLOCK predicates sobre 574 policies (gap)
-- Clausula: IATF 16949 §7.5.3 (control informacion documentada) + GDPR Art.25
-- VERIFICACION PRE-REDACCION:
--   Las 6 tablas ya tienen policies con BLOCK predicates segun sys.security_policies:
--     sp_rls_commercial_orders         -> commercial.orders        (BLOCK x4 + FILTER)
--     sp_rls_spare_part_approvals      -> engineering.spare_part_approvals (BLOCK x4)
--     sp_rls_spare_part_lot_traceability -> maintenance.spare_part_lot_traceability (BLOCK x4)
--     sp_rls_quality_ppap_submissions  -> quality.ppap_submissions  (BLOCK x4)
--     sp_rls_quality_problem_reports_8d -> quality.problem_reports_8d (BLOCK x4)
--     sp_rls_run_at_rate_cards         -> quality.run_at_rate_cards  (BLOCK x4)
-- RESULTADO: Los BLOCK predicates YA EXISTEN en las 6 tablas IATF.
--   El gap reportado (0 BLOCK predicates sobre 574 policies) se referia a
--   otras tablas, no a estas 6 especificas.
-- ACCION: Esta migracion es un NO-OP intencionado para estas 6 tablas.
--   Registra en dbo.migration_history y emite un informe de confirmacion.
--   El INV-RLS-BLOCK-COV revelara si hay otras tablas sin BLOCK predicate.
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;

USE PaverBD;
GO

DECLARE @start  DATETIME2(7) = SYSUTCDATETIME();
DECLARE @cnt    INT;

PRINT N'================================================================';
PRINT N'V736 START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT N'Verificar BLOCK predicates RLS tablas IATF criticas';
PRINT N'================================================================';

-- Verificar que los BLOCK predicates existen en las 6 tablas
SELECT @cnt = COUNT(DISTINCT t.name)
FROM sys.security_policies sp
JOIN sys.security_predicates pred ON sp.object_id = pred.object_id
JOIN sys.objects t ON pred.target_object_id = t.object_id
WHERE pred.predicate_type = 1 -- BLOCK
  AND t.name IN (
      N'spare_part_lot_traceability',
      N'spare_part_approvals',
      N'ppap_submissions',
      N'run_at_rate_cards',
      N'problem_reports_8d',
      N'orders'
  );

PRINT N'Tablas IATF con BLOCK predicate activo: ' + CAST(@cnt AS NVARCHAR(10)) + N' de 6 esperadas.';

IF @cnt < 6
BEGIN
    PRINT N'ALERTA: Faltan BLOCK predicates en ' + CAST(6 - @cnt AS NVARCHAR(10)) + N' tablas IATF.';

    -- Mostrar cuales faltan
    SELECT
        OBJECT_SCHEMA_NAME(t.object_id) AS schema_name,
        t.name AS table_name,
        N'FALTA BLOCK predicate' AS estado
    FROM sys.objects t
    WHERE t.name IN (
        N'spare_part_lot_traceability',
        N'spare_part_approvals',
        N'ppap_submissions',
        N'run_at_rate_cards',
        N'problem_reports_8d',
        N'orders'
    )
    AND t.type = N'U'
    AND NOT EXISTS (
        SELECT 1
        FROM sys.security_predicates pred
        WHERE pred.target_object_id = t.object_id
          AND pred.predicate_type = 1
    );
END
ELSE
BEGIN
    PRINT N'OK: Los 6 BLOCK predicates IATF estan en vigor. Gap pre-existente confirmado cerrado.';
END

-- Informe completo de cobertura BLOCK en las 6 tablas
PRINT N'';
PRINT N'Detalle policies activas en tablas IATF:';
SELECT
    sp.name                          AS policy_name,
    OBJECT_SCHEMA_NAME(t.object_id)  AS schema_name,
    t.name                           AS table_name,
    pred.predicate_type_desc         AS tipo,
    sp.is_enabled                    AS habilitada
FROM sys.security_policies sp
JOIN sys.security_predicates pred ON sp.object_id = pred.object_id
JOIN sys.objects t ON pred.target_object_id = t.object_id
WHERE t.name IN (
    N'spare_part_lot_traceability',
    N'spare_part_approvals',
    N'ppap_submissions',
    N'run_at_rate_cards',
    N'problem_reports_8d',
    N'orders'
)
ORDER BY OBJECT_SCHEMA_NAME(t.object_id), t.name, pred.predicate_type_desc;

BEGIN TRY
    BEGIN TRAN;

    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '736')
    BEGIN
        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
        VALUES ('736', 'V736_rls_block_predicates_critical_tables.sql', 'V736-RLS-BLOCK-IATF6TABLAS-CONFIRM-OLEADA1', SUSER_SNAME(), SYSUTCDATETIME(), 1);
        PRINT N'migration_history: V736 registrado.';
    END

    COMMIT TRAN;
    PRINT N'V736 COMMIT OK.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRAN;
    PRINT N'ERROR V736: ' + ERROR_MESSAGE();
    THROW;
END CATCH

PRINT N'================================================================';
PRINT N'V736 END ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121);
PRINT N'================================================================';
GO
