-- V589 — Hash IA cosign en registros calidad (NM1-1 IATF §10.2 + ADR-025 D5)
-- Concilio Forense Mitocondrial 2026-05-29 Bloque B + Bloque NM1.
-- Toda decisión IA en flujo reactivo de calidad debe ser auditable IATF.
-- Añade columnas: ai_model_hash (cosign SHA-256) + ai_prediction_id (FK a ai.predictions).
-- Aplica a: die_quality_incidents (NC) + problem_reports_8d (8D) + ppap_submissions (PPAP)
--          + customer_claims (reclamaciones cliente).
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON; SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
GO

-- die_quality_incidents (NC)
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('quality.die_quality_incidents') AND name='ai_model_hash')
    ALTER TABLE quality.die_quality_incidents ADD ai_model_hash NVARCHAR(64) NULL;
GO
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('quality.die_quality_incidents') AND name='ai_prediction_id')
    ALTER TABLE quality.die_quality_incidents ADD ai_prediction_id UNIQUEIDENTIFIER NULL;
GO

-- problem_reports_8d (8D)
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('quality.problem_reports_8d') AND name='ai_model_hash')
    ALTER TABLE quality.problem_reports_8d ADD ai_model_hash NVARCHAR(64) NULL;
GO
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('quality.problem_reports_8d') AND name='ai_prediction_id')
    ALTER TABLE quality.problem_reports_8d ADD ai_prediction_id UNIQUEIDENTIFIER NULL;
GO

-- ppap_submissions
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('quality.ppap_submissions') AND name='ai_model_hash')
    ALTER TABLE quality.ppap_submissions ADD ai_model_hash NVARCHAR(64) NULL;
GO
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('quality.ppap_submissions') AND name='ai_prediction_id')
    ALTER TABLE quality.ppap_submissions ADD ai_prediction_id UNIQUEIDENTIFIER NULL;
GO

-- customer_claims
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('quality.customer_claims') AND name='ai_model_hash')
    ALTER TABLE quality.customer_claims ADD ai_model_hash NVARCHAR(64) NULL;
GO
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('quality.customer_claims') AND name='ai_prediction_id')
    ALTER TABLE quality.customer_claims ADD ai_prediction_id UNIQUEIDENTIFIER NULL;
GO

-- Migrar historial
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='589')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('589', 'V589_ai_cosign_hash_quality.sql', '__V589_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT 'V589 — ai_model_hash + ai_prediction_id añadidos a 4 tablas calidad.';
GO
