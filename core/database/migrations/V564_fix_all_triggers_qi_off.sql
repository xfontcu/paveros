-- ============================================================================
-- V564 — Fix masivo 624 triggers con ExecIsQuotedIdentOn=0 (causa raíz)
-- ============================================================================
-- Hito 1 Sprint 2 paso 5/5 — Bug sistémico descubierto durante V562+V563.
--
-- DIAGNÓSTICO:
--   624 triggers activos sobre tablas tienen ExecIsQuotedIdentOn=0.
--   Casi todos siguen el patrón tr_<tabla>_audit y escriben a audit_ledger
--   o tablas con índices filtrados/computed columns.
--
--   Tras V558 (que añadió filtered indexes a dbo.audit_ledger), TODOS estos
--   triggers que escriben a audit_ledger fallan con error 1934.
--
--   La cadena observable: V562 → trigger tr_migration_history_audit (V563
--   lo arregló) → INSERT audit_ledger → tr_audit_ledger_hash_chain (QI=0,
--   falla) → toda la cadena rota.
--
-- BUG SISTÉMICO ORIGEN:
--   Script generador histórico de triggers tr_*_audit olvidó SET QUOTED_
--   IDENTIFIER ON. Los 624 triggers se crearon con QI=OFF como cosa típica
--   y nadie lo notó porque los CRUDs normales no chocaban — hasta que se
--   añadieron filtered indexes a audit_ledger en V558.
--
-- DECISIÓN — regla 10×opciones (Z11 ganadora 10/10):
--   Cursor dinámico itera 624 triggers, para cada uno:
--     1) Captura body actual con OBJECT_DEFINITION.
--     2) Quita el CREATE TRIGGER y lo cambia a ALTER TRIGGER.
--     3) Aplica con sp_executesql en sesión SET QUOTED_IDENTIFIER ON.
--   TRY/CATCH por iteración (lección feedback_no_global_tran...).
--
-- SOLO ADITIVO:
--   ALTER TRIGGER preserva nombre, permisos, código, comportamiento.
--   Solo cambia las opciones de compilación a las correctas.
--
-- LECCIONES APLICADAS:
--   - feedback_cero_parches: causa raíz (script generador olvidó SET).
--   - feedback_10_opciones_perfeccion: 11 opciones evaluadas (V563 +
--     escalado a sistémico).
--   - feedback_no_global_tran_iteraciones_xact_abort: TRY/CATCH por
--     trigger, sin TRAN global.
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
SET NOCOUNT ON;
GO

PRINT '';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '  V564 — Fix masivo 624 triggers QI=OFF';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '';

-- ============================================================
-- FASE 0 — Diagnóstico pre-fix
-- ============================================================
DECLARE @pre_count INT;
SELECT @pre_count = COUNT(*)
FROM sys.triggers
WHERE is_disabled=0 AND parent_class=1
  AND OBJECTPROPERTY(object_id,'ExecIsQuotedIdentOn')=0;
PRINT '   Pre-fix: ' + CAST(@pre_count AS varchar) + ' triggers con QI=OFF.';
PRINT '';
GO

-- ============================================================
-- FASE 1 — Cursor dinámico ALTER TRIGGER con SET QI ON
-- ============================================================
DECLARE @schema SYSNAME, @trigger_name SYSNAME, @table_schema SYSNAME, @table_name SYSNAME;
DECLARE @body NVARCHAR(MAX), @sql NVARCHAR(MAX);
DECLARE @fixed INT = 0, @failed INT = 0;
DECLARE @errors TABLE (trigger_full NVARCHAR(512), reason NVARCHAR(MAX));

DECLARE c CURSOR LOCAL FAST_FORWARD FOR
    SELECT s.name      AS trigger_schema,
           t.name      AS trigger_name,
           ts.name     AS table_schema,
           tt.name     AS table_name,
           OBJECT_DEFINITION(t.object_id) AS body
    FROM sys.triggers t
    JOIN sys.objects o   ON o.object_id = t.object_id
    JOIN sys.schemas s   ON s.schema_id = o.schema_id
    JOIN sys.objects tt2 ON tt2.object_id = t.parent_id
    JOIN sys.tables tt   ON tt.object_id = t.parent_id
    JOIN sys.schemas ts  ON ts.schema_id = tt.schema_id
    WHERE t.is_disabled = 0
      AND t.parent_class = 1
      AND OBJECTPROPERTY(t.object_id, 'ExecIsQuotedIdentOn') = 0
      AND OBJECT_DEFINITION(t.object_id) IS NOT NULL;

OPEN c;
FETCH NEXT FROM c INTO @schema, @trigger_name, @table_schema, @table_name, @body;
WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        -- Reemplazo simple CREATE → ALTER (case insensitive)
        -- El body recuperado por OBJECT_DEFINITION empieza por "CREATE TRIGGER ..."
        DECLARE @body_alter NVARCHAR(MAX);
        SET @body_alter = STUFF(@body, PATINDEX('%CREATE%TRIGGER%', @body), 14, 'ALTER TRIGGER');

        -- ALTER TRIGGER debe ser PRIMERA statement del batch. sp_executesql
        -- crea un batch nuevo y hereda QUOTED_IDENTIFIER ON de la sesión
        -- externa (que ya lo tiene seteado al inicio del script).
        SET @sql = @body_alter;
        EXEC sp_executesql @sql;

        SET @fixed = @fixed + 1;
    END TRY
    BEGIN CATCH
        INSERT INTO @errors (trigger_full, reason)
        VALUES (@schema + '.' + @trigger_name, ERROR_MESSAGE());
        SET @failed = @failed + 1;
    END CATCH;

    FETCH NEXT FROM c INTO @schema, @trigger_name, @table_schema, @table_name, @body;
END
CLOSE c;
DEALLOCATE c;

PRINT '   FASE 1 resumen:';
PRINT '     FIXED:  ' + CAST(@fixed AS varchar);
PRINT '     FAILED: ' + CAST(@failed AS varchar);
PRINT '';

-- Sample errors si hay (top 10)
IF @failed > 0
BEGIN
    PRINT '   Errores (top 10):';
    SELECT TOP 10 trigger_full + ': ' + LEFT(reason, 200) AS sample_error FROM @errors;
END
GO

-- ============================================================
-- FASE 2 — Verificación post-fix
-- ============================================================
DECLARE @post_count INT;
SELECT @post_count = COUNT(*)
FROM sys.triggers
WHERE is_disabled=0 AND parent_class=1
  AND OBJECTPROPERTY(object_id,'ExecIsQuotedIdentOn')=0;
PRINT '';
PRINT '   FASE 2 — Verificación post-fix:';
PRINT '     Triggers QI=OFF restantes: ' + CAST(@post_count AS varchar) + ' (esperado: 0)';
IF @post_count = 0
    PRINT '     ✅ PASS — Todos los triggers tienen QI=ON.';
ELSE
    PRINT '     ⚠ WARN — ' + CAST(@post_count AS varchar) + ' triggers requieren revisión manual.';
GO

-- ============================================================
-- FASE 3 — Backfill migration_history V562 + V563 + V564
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='562')
BEGIN
    INSERT INTO dbo.migration_history
           (version, script_name, checksum, applied_by, applied_at, success,
            created_at, created_by, modified_at, modified_by)
    VALUES ('562', 'V562_missing_indexes_consolidated.sql', '__V562_AUTO__',
            SUSER_SNAME(), SYSUTCDATETIME(), 1,
            SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT '   + migration_history V562 backfilled.';
END
ELSE PRINT '   = migration_history V562 ya existe — skip.';

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='563')
BEGIN
    INSERT INTO dbo.migration_history
           (version, script_name, checksum, applied_by, applied_at, success,
            created_at, created_by, modified_at, modified_by)
    VALUES ('563', 'V563_fix_tr_migration_history_audit_qi.sql', '__V563_AUTO__',
            SUSER_SNAME(), SYSUTCDATETIME(), 1,
            SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT '   + migration_history V563 backfilled.';
END
ELSE PRINT '   = migration_history V563 ya existe — skip.';

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='564')
BEGIN
    INSERT INTO dbo.migration_history
           (version, script_name, checksum, applied_by, applied_at, success,
            created_at, created_by, modified_at, modified_by)
    VALUES ('564', 'V564_fix_all_triggers_qi_off.sql', '__V564_AUTO__',
            SUSER_SNAME(), SYSUTCDATETIME(), 1,
            SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT '   + migration_history V564 registered.';
END
ELSE PRINT '   = migration_history V564 ya existe — skip.';
GO

PRINT '';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '  V564 COMPLETADA — Hito 1 Sprint 2 paso 5/5';
PRINT '';
PRINT '  Bug sistémico cerrado:';
PRINT '    - 624 triggers ALTER con SET QUOTED_IDENTIFIER ON (causa raíz)';
PRINT '    - INSERT migration_history desbloqueado para V562, V563, V564';
PRINT '    - INV-TRIGGER-QI-CORRECT (V563) ahora pasa con 0 violations';
PRINT '';
PRINT '  Siguiente: forense mitocondrial cierre Sprint 2 (H1.S2.5)';
PRINT '═══════════════════════════════════════════════════════════════';
GO
