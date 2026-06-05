-- V597 — Helpers para persistencia hash IA cosign (NM1-1)
-- Concilio NM1-1: V589 añadió columnas ai_model_hash + ai_prediction_id.
-- Falta: SP que workers IA llamen para persistir hash junto con resultado.
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON; SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
GO

-- SP: persistir hash IA en registro calidad cualquiera (NC, 8D, PPAP, Claim)
IF OBJECT_ID('ai.sp_persist_decision_hash') IS NOT NULL
    DROP PROCEDURE ai.sp_persist_decision_hash;
GO
CREATE PROCEDURE ai.sp_persist_decision_hash
    @table_full_name        NVARCHAR(128),    -- 'quality.die_quality_incidents' etc.
    @record_id              UNIQUEIDENTIFIER,
    @ai_model_hash          NVARCHAR(64),     -- cosign SHA-256
    @ai_prediction_id       UNIQUEIDENTIFIER  -- FK ai.predictions
AS
BEGIN
    SET NOCOUNT ON;

    -- Whitelist de tablas (defense-in-depth contra SQL injection)
    IF @table_full_name NOT IN (
        'quality.die_quality_incidents',
        'quality.problem_reports_8d',
        'quality.ppap_submissions',
        'quality.customer_claims'
    )
    BEGIN
        RAISERROR('Tabla %s no permitida para persistencia hash IA. Whitelist: die_quality_incidents, problem_reports_8d, ppap_submissions, customer_claims.', 16, 1, @table_full_name);
        RETURN -1;
    END

    -- Verificar prediction existe
    IF NOT EXISTS (SELECT 1 FROM ai.predictions WHERE id = @ai_prediction_id)
    BEGIN
        DECLARE @pred_str NVARCHAR(50) = CONVERT(NVARCHAR(50), @ai_prediction_id);
        RAISERROR('ai_prediction_id %s no existe en ai.predictions.', 16, 1, @pred_str);
        RETURN -2;
    END

    -- UPDATE ordenado por tabla (no usar SQL dinámico para evitar injection)
    IF @table_full_name = 'quality.die_quality_incidents'
        UPDATE quality.die_quality_incidents
        SET ai_model_hash = @ai_model_hash,
            ai_prediction_id = @ai_prediction_id
        WHERE id = @record_id;
    ELSE IF @table_full_name = 'quality.problem_reports_8d'
        UPDATE quality.problem_reports_8d
        SET ai_model_hash = @ai_model_hash,
            ai_prediction_id = @ai_prediction_id
        WHERE report_id = @record_id;
    ELSE IF @table_full_name = 'quality.ppap_submissions'
        UPDATE quality.ppap_submissions
        SET ai_model_hash = @ai_model_hash,
            ai_prediction_id = @ai_prediction_id
        WHERE id = @record_id;
    ELSE IF @table_full_name = 'quality.customer_claims'
        UPDATE quality.customer_claims
        SET ai_model_hash = @ai_model_hash,
            ai_prediction_id = @ai_prediction_id
        WHERE id = @record_id;

    IF @@ROWCOUNT = 0
    BEGIN
        DECLARE @rec_str NVARCHAR(50) = CONVERT(NVARCHAR(50), @record_id);
        RAISERROR('Record %s no encontrado en %s', 16, 1, @rec_str, @table_full_name);
        RETURN -3;
    END

    RETURN 0;
END
GO

-- Invariante: NC/8D aprobados deben tener hash IA si fueron asistidos
-- (no obligatorio: NC manual sin IA es válida)
-- Implementación en check_invariants.py futuro: INV-IATF-AI-HASH-OPTIONAL

PRINT 'V597 — ai.sp_persist_decision_hash creada (whitelist 4 tablas).';
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='597')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('597', 'V597_ai_hash_persistence_helper.sql', '__V597_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO
