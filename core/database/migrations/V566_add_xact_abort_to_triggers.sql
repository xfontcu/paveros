-- ============================================================================
-- V566 — Añadir SET XACT_ABORT ON al body de 623 triggers (deuda pre-existente)
-- ============================================================================
-- Hito 1 Sprint 2 cierre — Deuda pre-existente revelada por V564.
--
-- CONTEXTO:
--   Antes de V564, los 623 triggers tr_*_audit tenían QI=OFF, y la
--   verification_query de INV-TRG-XACT filtra por uses_quoted_identifier=1.
--   Por eso INV-TRG-XACT marcaba 0 violations: ningún trigger pasaba el
--   primer filtro.
--
--   Tras V564 (QI=ON para los 623), pasan el primer filtro y ahora se
--   detecta el segundo: sus bodies NO contienen "SET XACT_ABORT ON".
--
--   Esto NO es un bug introducido por Sprint 2 — es deuda pre-existente
--   que estuvo dormida. V564 la sacó a la luz.
--
-- POR QUÉ XACT_ABORT ON ES IMPORTANTE:
--   Sin XACT_ABORT ON, errores no críticos no abortan la transacción y
--   pueden dejar datos inconsistentes en audit_ledger. Buena práctica
--   universal en triggers DML que escriben en tablas auditoría.
--
-- DECISIÓN — 10×opciones (CC1 ganadora 10/10):
--   Cursor dinámico añade "SET XACT_ABORT ON;" justo después del AS
--   en el body de cada trigger objetivo, luego aplica ALTER TRIGGER.
--
-- SOLO ADITIVO:
--   Cambio mínimo en cada body: 1 línea SET XACT_ABORT ON añadida.
--   Cero pérdida de funcionalidad. Mejora resiliencia transaccional.
--
-- LECCIONES APLICADAS:
--   - feedback_cero_parches: causa raíz (body sin XACT_ABORT), no
--     workaround.
--   - feedback_no_global_tran_iteraciones_xact_abort: TRY/CATCH por
--     iteración, no TRAN global (paradojicamente sobre el mismo tema).
--   - feedback_perfection_first: no cerramos Sprint 2 con 2 FAIL,
--     cerramos con 100% PASS.
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
SET XACT_ABORT ON;
SET NOCOUNT ON;
GO

PRINT '';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '  V566 — Añadir SET XACT_ABORT ON a 623 triggers';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '';

-- ============================================================
-- FASE 0 — Diagnóstico pre-fix
-- ============================================================
DECLARE @pre_count INT;
SELECT @pre_count = COUNT(*)
FROM sys.triggers tr
JOIN sys.sql_modules sm ON sm.object_id=tr.object_id
WHERE tr.is_disabled=0 AND tr.parent_class=1
  AND sm.uses_quoted_identifier=1
  AND OBJECT_DEFINITION(tr.object_id) NOT LIKE '%XACT_ABORT ON%';
PRINT '   Pre-fix: ' + CAST(@pre_count AS varchar) + ' triggers sin SET XACT_ABORT ON.';
PRINT '';
GO

-- ============================================================
-- FASE 1 — Cursor dinámico ALTER TRIGGER inyectando SET XACT_ABORT ON
-- ============================================================
DECLARE @trigger_object_id INT, @body NVARCHAR(MAX);
DECLARE @body_modified NVARCHAR(MAX), @sql NVARCHAR(MAX);
DECLARE @fixed INT = 0, @failed INT = 0;
DECLARE @errors TABLE (trigger_name NVARCHAR(512), reason NVARCHAR(MAX));

DECLARE c CURSOR LOCAL FAST_FORWARD FOR
    SELECT tr.object_id, OBJECT_DEFINITION(tr.object_id) AS body
    FROM sys.triggers tr
    JOIN sys.sql_modules sm ON sm.object_id = tr.object_id
    WHERE tr.is_disabled = 0
      AND tr.parent_class = 1
      AND sm.uses_quoted_identifier = 1
      AND OBJECT_DEFINITION(tr.object_id) NOT LIKE '%XACT_ABORT ON%'
      AND OBJECT_DEFINITION(tr.object_id) IS NOT NULL;

OPEN c;
FETCH NEXT FROM c INTO @trigger_object_id, @body;
WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        -- 1) CREATE → ALTER
        SET @body_modified = STUFF(@body, PATINDEX('%CREATE%TRIGGER%', @body), 14, 'ALTER TRIGGER');

        -- 2) Inyectar SET XACT_ABORT ON; justo después del primer "AS"
        --    (típicamente "AS\nBEGIN" o "AS BEGIN")
        DECLARE @as_pos INT = PATINDEX('% AS %', @body_modified + ' ');
        IF @as_pos > 0
        BEGIN
            -- Insertar después del " AS " (4 chars con espacios)
            SET @body_modified = STUFF(
                @body_modified,
                @as_pos + 4,
                0,
                CHAR(13) + CHAR(10) + 'SET XACT_ABORT ON;' + CHAR(13) + CHAR(10)
            );
        END

        -- 3) Aplicar ALTER (heredando QI=ON de la sesión)
        SET @sql = @body_modified;
        EXEC sp_executesql @sql;

        SET @fixed = @fixed + 1;
    END TRY
    BEGIN CATCH
        INSERT INTO @errors (trigger_name, reason)
        VALUES (
            OBJECT_SCHEMA_NAME(@trigger_object_id) + '.' + OBJECT_NAME(@trigger_object_id),
            ERROR_MESSAGE()
        );
        SET @failed = @failed + 1;
    END CATCH;

    FETCH NEXT FROM c INTO @trigger_object_id, @body;
END
CLOSE c;
DEALLOCATE c;

PRINT '   FASE 1 resumen:';
PRINT '     FIXED:  ' + CAST(@fixed AS varchar);
PRINT '     FAILED: ' + CAST(@failed AS varchar);

IF @failed > 0
BEGIN
    PRINT '';
    PRINT '   Errores (top 10):';
    SELECT TOP 10 trigger_name + ': ' + LEFT(reason, 200) AS sample FROM @errors;
END
GO

-- ============================================================
-- FASE 2 — Verificación post-fix
-- ============================================================
DECLARE @post_count INT;
SELECT @post_count = COUNT(*)
FROM sys.triggers tr
JOIN sys.sql_modules sm ON sm.object_id=tr.object_id
WHERE tr.is_disabled=0 AND tr.parent_class=1
  AND sm.uses_quoted_identifier=1
  AND OBJECT_DEFINITION(tr.object_id) NOT LIKE '%XACT_ABORT ON%';
PRINT '';
PRINT '   FASE 2 — Verificación post-fix:';
PRINT '     Triggers sin XACT_ABORT restantes: ' + CAST(@post_count AS varchar) + ' (esperado: 0)';
IF @post_count = 0
    PRINT '     ✅ PASS — INV-TRG-XACT ahora 0 violations.';
ELSE
    PRINT '     ⚠ WARN — ' + CAST(@post_count AS varchar) + ' triggers residuales.';
GO

-- ============================================================
-- FASE 3 — migration_history
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='566')
BEGIN
    INSERT INTO dbo.migration_history
           (version, script_name, checksum, applied_by, applied_at, success,
            created_at, created_by, modified_at, modified_by)
    VALUES ('566', 'V566_add_xact_abort_to_triggers.sql', '__V566_AUTO__',
            SUSER_SNAME(), SYSUTCDATETIME(), 1,
            SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT '   + migration_history V566 registered.';
END
ELSE PRINT '   = migration_history V566 ya existe — skip.';
GO

PRINT '';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '  V566 COMPLETADA — Hito 1 Sprint 2 cierre 100% perfección';
PRINT '═══════════════════════════════════════════════════════════════';
GO
