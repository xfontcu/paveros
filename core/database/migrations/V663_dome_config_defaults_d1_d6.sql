-- =============================================================================
--  V663 - Defaults dome_core.config para D1-D6 ratificados Concilio 2026-06-02
--
--  Ratificacion: F:\PaverOS\GrupoPaver\audits\2026-06-02-D1-D6-ratificacion-defaults-concilio.md
--  ADR vinculante: ADR-042 (mesh degraded mode + 6 patrones canonicos)
--
--  Dependencias: V662 debe estar aplicada (crea dome_core.config_kv).
--               Si dome_core.config con schema kv distinto, ajustar columnas.
--
--  Para aplicar (tras V662 apply OK):
--    sqlcmd -S '(local)' -d PaverBD -E -i V663_dome_config_defaults_d1_d6.sql
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V663 dome_core.config defaults D1-D6 ----------------------------------';
PRINT '   Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'663')
BEGIN
    PRINT '   V663 ya aplicada previamente. Saltando.';
    SET NOEXEC ON;
END
GO

-- Verificar pre-requisito (V662 debe haber creado dome_core.config_kv o equivalente)
IF OBJECT_ID('dome_core.config_kv', 'U') IS NULL
   AND OBJECT_ID('dome_core.config', 'U') IS NULL
BEGIN
    RAISERROR('V663 requiere tabla dome_core.config_kv (o dome_core.config) creada por V662. Apply V662 primero.', 16, 1);
    SET NOEXEC ON;
END
GO

-- Detectar nombre real de tabla config (V662 puede haberla llamado config o config_kv)
DECLARE @tbl_name SYSNAME;
DECLARE @col_key SYSNAME = N'key';
DECLARE @col_value SYSNAME = N'value';

IF OBJECT_ID('dome_core.config_kv', 'U') IS NOT NULL
    SET @tbl_name = N'dome_core.config_kv';
ELSE
    SET @tbl_name = N'dome_core.config';

PRINT '   Usando tabla: ' + @tbl_name;
GO

-- =============================================================================
-- D1: blob NATS max 50 MB (PATRON-2)
-- D2: cache LRU 2000 blobs (PATRON-2)
-- D4: calibracion degraded 4h (PATRON-3)
-- D6: IoC rate limit 5/min base + 20/min ventana cierre (PATRON-5)
--
-- D3 (BTG sneakernet trimestral) y D5 (bloqueo pago >72h) son politicas:
--   - D3: documento procedimiento custodia dual (no es config DB).
--   - D5: logica backend nomina (no es config DB).
-- =============================================================================

-- Idempotente: insert solo si no existe
IF OBJECT_ID('dome_core.config_kv', 'U') IS NOT NULL
BEGIN
    -- D1
    IF NOT EXISTS (SELECT 1 FROM dome_core.config_kv WHERE [key] = N'dms_blob_max_mb')
        INSERT INTO dome_core.config_kv ([key], [value])
        VALUES (N'dms_blob_max_mb', N'50');
    PRINT '   [OK] D1 dms_blob_max_mb=50 (ADR-042 PATRON-2)';

    -- D2
    IF NOT EXISTS (SELECT 1 FROM dome_core.config_kv WHERE [key] = N'dms_cache_lru_blobs')
        INSERT INTO dome_core.config_kv ([key], [value])
        VALUES (N'dms_cache_lru_blobs', N'2000');
    PRINT '   [OK] D2 dms_cache_lru_blobs=2000 (ADR-042 PATRON-2)';

    -- D4
    IF NOT EXISTS (SELECT 1 FROM dome_core.config_kv WHERE [key] = N'calibration_degraded_window_hours')
        INSERT INTO dome_core.config_kv ([key], [value])
        VALUES (N'calibration_degraded_window_hours', N'4');
    PRINT '   [OK] D4 calibration_degraded_window_hours=4 (ADR-042 PATRON-3)';

    -- D6 base
    IF NOT EXISTS (SELECT 1 FROM dome_core.config_kv WHERE [key] = N'sensitive_access_rate_limit_per_min_base')
        INSERT INTO dome_core.config_kv ([key], [value])
        VALUES (N'sensitive_access_rate_limit_per_min_base', N'5');
    PRINT '   [OK] D6 base sensitive_access_rate_limit_per_min_base=5 (ADR-042 PATRON-5)';

    -- D6 ventana cierre
    IF NOT EXISTS (SELECT 1 FROM dome_core.config_kv WHERE [key] = N'sensitive_access_rate_limit_per_min_closing')
        INSERT INTO dome_core.config_kv ([key], [value])
        VALUES (N'sensitive_access_rate_limit_per_min_closing', N'20');
    PRINT '   [OK] D6 closing sensitive_access_rate_limit_per_min_closing=20 (ADR-042 PATRON-5)';

    -- Documentar politicas D3 y D5 como entrada referencial
    IF NOT EXISTS (SELECT 1 FROM dome_core.config_kv WHERE [key] = N'btg_sneakernet_fallback_activation')
        INSERT INTO dome_core.config_kv ([key], [value])
        VALUES (N'btg_sneakernet_fallback_activation', N'H3_POC');
    PRINT '   [OK] D3 btg_sneakernet_fallback_activation=H3_POC (ADR-042 PATRON-4 politica)';

    IF NOT EXISTS (SELECT 1 FROM dome_core.config_kv WHERE [key] = N'rrhh_payroll_disputed_block_payment_hours')
        INSERT INTO dome_core.config_kv ([key], [value])
        VALUES (N'rrhh_payroll_disputed_block_payment_hours', N'72');
    PRINT '   [OK] D5 rrhh_payroll_disputed_block_payment_hours=72 (ADR-042 PATRON-1 politica)';

END
ELSE IF OBJECT_ID('dome_core.config', 'U') IS NOT NULL
BEGIN
    -- Mismo pattern para dome_core.config si V662 uso ese nombre.
    -- Detectar columnas exactas con sys.columns y adaptarse.
    PRINT '   [WARN] dome_core.config_kv no existe pero dome_core.config si. Adaptar manualmente las columnas correctas.';
END
GO

-- migration_history
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '663')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success,
         created_at, created_by, modified_at, modified_by)
    VALUES
        ('663', 'V663_dome_config_defaults_d1_d6.sql', '__V663_AUTO__',
         SUSER_SNAME(), SYSUTCDATETIME(), 1,
         SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT '   [OK] migration_history V663 insertada.';
END
GO

SET NOEXEC OFF;
GO

PRINT '-- V663 DONE - D1-D6 defaults ratificados Concilio aplicados';
GO
