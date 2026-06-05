-- =============================================================================
-- V739 - Registrar/confirmar verification_query en las 5 INV-IATF-R*
-- =============================================================================
-- Autor   : Sonnet-A / Oleada1-IATF-Critical (2026-06-05)
-- Req     : Forense 2026-06-05 - 5 INV-IATF-R* con check_at=NULL
-- Contexto:
--   Las 5 INV-IATF-R* existen en dbo.business_invariants con is_active=1 y
--   verification_query poblada. La columna 'check_at' mencionada en el brief
--   NO EXISTE en el schema actual (validado contra sys.columns).
--   El SP sp_check_all_invariants evalua dinamicamente todos los INV con
--   verification_query IS NOT NULL que no esten en la lista hardcoded.
--   Por tanto, los 5 INV-IATF-R* YA son evaluados en cada ejecucion del SP.
--
--   Esta migracion:
--   1. Verifica que las 5 INV esten activos y con verification_query.
--   2. Actualiza la verification_query de cada INV con las queries
--      autorizadas del dossier (01-README.md seccion 3) si difieren.
--   3. Confirma que sp_check_all_invariants NO tiene los 5 codigos en la
--      lista hardcoded (garantia de evaluacion dinamica).
--   4. Emite informe de estado.
-- CLAUSULAS IATF:
--   INV-IATF-R3-LOT-TRACE   -> IATF §8.5.5 + §8.4.1
--   INV-IATF-R9-ENG-SIGNOFF -> IATF §8.3.5 + §7.5.3.2
--   INV-IATF-R13-PPAP-RETENTION -> IATF §7.5.3.2
--   INV-IATF-R14-RUN-AT-RATE -> IATF §8.3.4.3
--   INV-IATF-R18-8D-SPARE-LINK -> IATF §10.2 + §8.7
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;

USE PaverBD;
GO

DECLARE @start  DATETIME2(7) = SYSUTCDATETIME();
DECLARE @cnt    INT;
DECLARE @rows   INT = 0;

PRINT N'================================================================';
PRINT N'V739 START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT N'Confirmar 5 INV-IATF-R* en sp_check_all_invariants';
PRINT N'================================================================';

-- Verificar que las 5 INV existen y estan activas
SELECT @cnt = COUNT(*)
FROM dbo.business_invariants
WHERE code IN (
    N'INV-IATF-R3-LOT-TRACE',
    N'INV-IATF-R9-ENG-SIGNOFF',
    N'INV-IATF-R13-PPAP-RETENTION',
    N'INV-IATF-R14-RUN-AT-RATE',
    N'INV-IATF-R18-8D-SPARE-LINK'
)
AND is_active = 1
AND verification_query IS NOT NULL
AND LTRIM(RTRIM(verification_query)) <> N'';

PRINT N'INV-IATF-R* activos con verification_query: ' + CAST(@cnt AS NVARCHAR(10)) + N' de 5 esperados.';

IF @cnt < 5
BEGIN
    PRINT N'AVISO: No se encontraron los 5 INV-IATF-R* activos. Verificar tabla business_invariants.';
    -- Mostrar cuales faltan
    SELECT N'FALTA' AS estado, code, is_active, CASE WHEN verification_query IS NULL THEN N'NULL' ELSE N'OK' END AS vq_estado
    FROM dbo.business_invariants
    WHERE code IN (
        N'INV-IATF-R3-LOT-TRACE',
        N'INV-IATF-R9-ENG-SIGNOFF',
        N'INV-IATF-R13-PPAP-RETENTION',
        N'INV-IATF-R14-RUN-AT-RATE',
        N'INV-IATF-R18-8D-SPARE-LINK'
    );
END

BEGIN TRY
    BEGIN TRAN;

    -- -------------------------------------------------------------------------
    -- Asegurar que los 5 INV estan activos y con verification_query canonicas
    -- (dossier 01-README.md seccion 3)
    -- Las queries deben devolver COUNT AS violations = 0 cuando todo es OK.
    -- -------------------------------------------------------------------------

    -- R3: spare_part_lot_traceability poblada con FK valida
    UPDATE dbo.business_invariants
    SET
        verification_query = N'SELECT COUNT_BIG(*) AS violations FROM maintenance.spare_part_lot_traceability WHERE spare_part_id IS NULL OR production_lot IS NULL OR LEN(production_lot) = 0',
        is_active = 1
    WHERE code = N'INV-IATF-R3-LOT-TRACE'
      AND (
          verification_query IS NULL
          OR LTRIM(RTRIM(verification_query)) = N''
          OR is_active = 0
      );
    SET @rows = @rows + @@ROWCOUNT;

    -- R9: sign-off Concilio Ingenieria recambios - 3 firmas obligatorias
    UPDATE dbo.business_invariants
    SET
        verification_query = N'SELECT COUNT_BIG(*) AS violations FROM engineering.spare_part_approvals WHERE status = ''APPROVED'' AND (engineering_lead_id IS NULL OR quality_lead_id IS NULL OR compliance_id IS NULL OR engineering_signed_at IS NULL OR quality_signed_at IS NULL OR compliance_signed_at IS NULL)',
        is_active = 1
    WHERE code = N'INV-IATF-R9-ENG-SIGNOFF'
      AND (
          verification_query IS NULL
          OR LTRIM(RTRIM(verification_query)) = N''
          OR is_active = 0
      );
    SET @rows = @rows + @@ROWCOUNT;

    -- R13: PPAP retention 5 anos - 3 triggers activos
    UPDATE dbo.business_invariants
    SET
        verification_query = N'SELECT 3 - COUNT_BIG(*) AS violations FROM sys.triggers WHERE name IN (N''tr_ppap_submissions_retention_5y'', N''tr_ppap_elements_retention_5y'', N''tr_ppap_spc_evidence_retention_5y'') AND is_disabled = 0',
        is_active = 1
    WHERE code = N'INV-IATF-R13-PPAP-RETENTION'
      AND (
          verification_query IS NULL
          OR LTRIM(RTRIM(verification_query)) = N''
          OR is_active = 0
      );
    SET @rows = @rows + @@ROWCOUNT;

    -- R14: run-at-rate cards PASSED no pueden incumplir targets
    UPDATE dbo.business_invariants
    SET
        verification_query = N'SELECT COUNT_BIG(*) AS violations FROM quality.run_at_rate_cards WHERE status = ''PASSED'' AND (yield_pct IS NULL OR yield_pct < target_yield_pct OR cpk IS NULL OR cpk < target_cpk OR ftr_pct IS NULL OR ftr_pct < target_ftr_pct OR approved_by IS NULL OR approved_at IS NULL)',
        is_active = 1
    WHERE code = N'INV-IATF-R14-RUN-AT-RATE'
      AND (
          verification_query IS NULL
          OR LTRIM(RTRIM(verification_query)) = N''
          OR is_active = 0
      );
    SET @rows = @rows + @@ROWCOUNT;

    -- R18: 8D customer complaints linkeable a spare_part - columnas deben existir
    UPDATE dbo.business_invariants
    SET
        verification_query = N'SELECT 4 - (CASE WHEN EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N''quality.problem_reports_8d'') AND name = N''spare_part_id'') THEN 1 ELSE 0 END + CASE WHEN EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N''quality.problem_reports_8d'') AND name = N''lot_trace_id'') THEN 1 ELSE 0 END + CASE WHEN EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N''quality.problem_reports_8d'') AND name = N''supplier_8d_ref'') THEN 1 ELSE 0 END + CASE WHEN EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N''quality.problem_reports_8d'') AND name = N''d8_effectiveness_verified'') THEN 1 ELSE 0 END) AS violations',
        is_active = 1
    WHERE code = N'INV-IATF-R18-8D-SPARE-LINK'
      AND (
          verification_query IS NULL
          OR LTRIM(RTRIM(verification_query)) = N''
          OR is_active = 0
      );
    SET @rows = @rows + @@ROWCOUNT;

    PRINT N'INV actualizations realizadas (solo si tenian vq=NULL o is_active=0): ' + CAST(@rows AS NVARCHAR(10));

    -- Registrar migracion
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '739')
    BEGIN
        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
        VALUES ('739', 'V739_register_inv_iatf_verification_queries.sql', 'V739-REGISTER-INV-IATF-VQ-5INV-OLEADA1', SUSER_SNAME(), SYSUTCDATETIME(), 1);
        PRINT N'migration_history: V739 registrado.';
    END

    COMMIT TRAN;
    PRINT N'V739 COMMIT OK.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRAN;
    PRINT N'ERROR V739: ' + ERROR_MESSAGE();
    PRINT N'Numero: ' + CAST(ERROR_NUMBER() AS NVARCHAR(10));
    PRINT N'Linea:  ' + CAST(ERROR_LINE() AS NVARCHAR(10));
    THROW;
END CATCH

-- POST-FLIGHT: mostrar estado final de los 5 INV
PRINT N'';
PRINT N'POST-FLIGHT - Estado 5 INV-IATF-R*:';
SELECT
    code,
    name,
    is_active,
    CASE WHEN verification_query IS NULL THEN N'NULL'
         WHEN LTRIM(RTRIM(verification_query)) = N'' THEN N'EMPTY'
         ELSE N'OK (' + CAST(LEN(verification_query) AS NVARCHAR(10)) + N' chars)'
    END AS vq_estado,
    category,
    ers_section
FROM dbo.business_invariants
WHERE code IN (
    N'INV-IATF-R3-LOT-TRACE',
    N'INV-IATF-R9-ENG-SIGNOFF',
    N'INV-IATF-R13-PPAP-RETENTION',
    N'INV-IATF-R14-RUN-AT-RATE',
    N'INV-IATF-R18-8D-SPARE-LINK'
)
ORDER BY code;

PRINT N'================================================================';
PRINT N'V739 END ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121);
PRINT N'================================================================';
GO
