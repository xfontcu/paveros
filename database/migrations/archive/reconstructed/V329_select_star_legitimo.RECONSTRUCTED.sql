-- V329: Marcar usos legitimos de SELECT * en SPs de inspeccion/diagnostico
-- ============================================================
-- ARCHIVO RECONSTRUIDO por ingenieria inversa (2026-05-12)
-- Script original PERDIDO. Este archivo reproduce el estado observable
-- a partir de dbo.sp_quality_audit (tabla creada en V319).
-- NO re-ejecutar en produccion: es solo para documentacion/reproducibilidad.
-- ============================================================
--
-- Proposito original deducido:
--   V319 habia catalogado 13 SPs como SELECT_STAR con severity MEDIUM.
--   V329 reclasifica esos 13 SPs como legitimos porque son SPs de
--   introspeccion/diagnostico que consultan sys.* o vistas dinamicas
--   donde el schema es desconocido a priori. Cambio:
--     severity MEDIUM -> LOW
--     recommendation -> texto que indica que es legitimo (incluye "V329:")
--
-- EVIDENCIA DIRECTA en BD:
--   SELECT schema_name, procedure_name, severity, recommendation
--   FROM dbo.sp_quality_audit WHERE issue_type='SELECT_STAR'
--   -> 13 filas con severity='LOW' y recommendation LIKE 'V329:%'
--
-- SPs marcados como SELECT_STAR legitimo (13 total):
--   dbo.sp_daily_invariant_check
--   dbo.sp_describe_schema
--   dbo.sp_get_index_info
--   dbo.sp_get_trigger_definitions
--   dbo.sp_list_checks
--   dbo.sp_list_relationships
--   dbo.sp_os_status
--   dbo.sp_schema_summary
--   dbo.sp_verify_all_invariants
--   nexus.sp_deep_health_check
--   nexus.sp_get_next_task
--   production.sp_kiosk_get_session_context
--   quality.sp_cpk_rolling_evaluation

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V329: Reclasificar SELECT * legitimos en sp_quality_audit ===';
GO

-- Lista de SPs de inspeccion/diagnostico con SELECT * justificado.
-- Estos SPs consultan system views o tablas con schema variable: no se puede
-- listar columnas explicitamente. Son herramientas DBA/diagnostico internas.
DECLARE @legitimos TABLE (schema_name SYSNAME, procedure_name SYSNAME);
INSERT INTO @legitimos VALUES
    ('dbo',        'sp_daily_invariant_check'),
    ('dbo',        'sp_describe_schema'),
    ('dbo',        'sp_get_index_info'),
    ('dbo',        'sp_get_trigger_definitions'),
    ('dbo',        'sp_list_checks'),
    ('dbo',        'sp_list_relationships'),
    ('dbo',        'sp_os_status'),
    ('dbo',        'sp_schema_summary'),
    ('dbo',        'sp_verify_all_invariants'),
    ('nexus',      'sp_deep_health_check'),
    ('nexus',      'sp_get_next_task'),
    ('production', 'sp_kiosk_get_session_context'),
    ('quality',    'sp_cpk_rolling_evaluation');

DECLARE @updated INT = 0;

UPDATE qa
SET
    severity       = 'LOW',
    recommendation = N'V329: SELECT * legitimo - SP de introspeccion/diagnostico, ' +
                     N'schema desconocido a priori. NO refactorizar.'
FROM dbo.sp_quality_audit qa
JOIN @legitimos l
    ON qa.schema_name    = l.schema_name
    AND qa.procedure_name = l.procedure_name
WHERE qa.issue_type = 'SELECT_STAR';

SET @updated = @@ROWCOUNT;
PRINT 'V329 SPs reclasificados como SELECT_STAR legitimo: ' + CAST(@updated AS VARCHAR);
GO

-- Verificacion
SELECT schema_name, procedure_name, severity, LEFT(recommendation, 60) AS rec_preview
FROM dbo.sp_quality_audit
WHERE issue_type = 'SELECT_STAR'
ORDER BY schema_name, procedure_name;

PRINT 'V329 OK.';
GO
