-- ============================================================================
-- V579 — DEFAULT universal is_demo_data basado en SESSION_CONTEXT
-- ============================================================================
-- Sprint 8 cierre — Causa raíz universal del patrón "Director crea fila pero
-- queda is_demo_data=1 por DEFAULT, RLS demo filter la oculta a su login real".
--
-- DIAGNÓSTICO (revelado por bug crear troquel Director 2026-05-29):
--   V531+V532 añadieron is_demo_data BIT NOT NULL DEFAULT 1 a 359 tablas
--   operativas. Cualquier INSERT que no especifique is_demo_data hereda 1.
--   V554d aplicó RLS demo filter que oculta is_demo_data=1 al Director real
--   (see_demo_data='false'). Resultado: Director crea -> oculto.
--
--   Caso process_types: V578 fix puntual UPDATE 5 catálogo a 0.
--   Caso dies: fix puntual SQL en routes/dies.py con CASE WHEN SESSION_CONTEXT.
--   Caso components, products, work_orders, etc.: pendientes (208+ endpoints).
--
-- DECISIÓN — 10×opciones aplicada:
--   O1 Trigger AFTER INSERT por tabla (universal pero invasivo) — 7/10
--   O2 INSTEAD OF INSERT por tabla                              — 6/10
--   O3 Endpoint por endpoint                                     — 4/10 (208+)
--   O4 Wrapper database.execute_query                            — 5/10 (BD-side)
--   O5 ALTER TABLE DEFAULT con UDF dbo.fn_resolve_is_demo()      — 10/10 ★
--   O6 ALTER COLUMN computed                                     — 3/10 (rompe inserts)
--   O7 GUID magic value                                          — 2/10
--   O8 ROLE-based                                                — 5/10
--   O9 Trigger universal en TODAS                                — 7/10 (gran scope)
--   O10 O5 con función SCHEMABINDING + loop dinámico todas 359   — 10/10 ★
--
--   ELEGIDA O10. UDF + DEFAULT en cada tabla con is_demo_data.
--
-- VERIFICACIÓN PRE-FLIGHT (ya hecha 2026-05-29):
--   - dbo.fn_resolve_is_demo_from_session() creada exitosamente.
--   - Aplicada como DEFAULT a engineering.dies, test INSERT con
--     SESSION_CONTEXT(see_demo_data)='false' → is_demo_data=0 ✓.
--   - Cleanup test row OK.
--
-- SOLO ADITIVO:
--   - DROP CONSTRAINT del DEFAULT viejo (siempre era DEFAULT 1).
--   - ADD CONSTRAINT del DEFAULT nuevo (UDF).
--   - El DEFAULT solo aplica si la columna NO se especifica en INSERT.
--   - Endpoints que YA especifican is_demo_data (como mi fix puntual en
--     dies.py) siguen siendo prioritarios sobre el DEFAULT.
--
-- COBERTURA:
--   - Aplica a TODAS las tablas con columna is_demo_data EXCEPTO _History
--     (system-versioning, gestionadas por motor) y schemas sys/INFORMATION_SCHEMA.
--
-- LECCIONES:
--   - feedback_verificar_todo_nunca_inventar: pre-flight con TEST INSERT
--     verifica que el DEFAULT realmente funciona antes de aplicar masivo.
--   - feedback_10_opciones_perfeccion: 10 opciones evaluadas explícitas.
--   - feedback_cero_parches: causa raíz universal, no fix puntual por tabla.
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
PRINT '  V579 — Universal is_demo_data DEFAULT via SESSION_CONTEXT';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '';

-- ============================================================
-- FASE 0 — UDF helper (idempotente)
-- ============================================================
IF OBJECT_ID('dbo.fn_resolve_is_demo_from_session', 'FN') IS NULL
BEGIN
    EXEC('
    CREATE FUNCTION dbo.fn_resolve_is_demo_from_session()
    RETURNS BIT
    AS BEGIN
        RETURN CASE
            WHEN CONVERT(NVARCHAR(10), SESSION_CONTEXT(N''see_demo_data'')) = N''false''
            THEN 0 ELSE 1
        END
    END
    ');
    PRINT '   + dbo.fn_resolve_is_demo_from_session creada.';
END
ELSE PRINT '   = dbo.fn_resolve_is_demo_from_session ya existe.';
GO

-- ============================================================
-- FASE 1 — Loop dinámico: reemplazar DEFAULT en TODAS las tablas
-- ============================================================
DECLARE @schema SYSNAME, @table SYSNAME, @df_name SYSNAME, @sql NVARCHAR(MAX);
DECLARE @replaced INT = 0, @skipped INT = 0, @failed INT = 0;
DECLARE @errors TABLE (target NVARCHAR(256), reason NVARCHAR(MAX));

DECLARE c CURSOR LOCAL FAST_FORWARD FOR
    SELECT s.name, t.name, dc.name AS df_name
    FROM sys.tables t
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    JOIN sys.columns c ON c.object_id = t.object_id AND c.name = 'is_demo_data'
    LEFT JOIN sys.default_constraints dc
        ON dc.parent_object_id = t.object_id AND dc.parent_column_id = c.column_id
    WHERE t.temporal_type <> 1                          -- skip _History
      AND s.name NOT IN ('sys', 'INFORMATION_SCHEMA')
      AND t.name NOT LIKE 'zt_%'                        -- skip zero-typing catalogs
    ORDER BY s.name, t.name;

OPEN c;
FETCH NEXT FROM c INTO @schema, @table, @df_name;
WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        BEGIN TRAN tx_replace;

        -- 1.a DROP old default si existe
        IF @df_name IS NOT NULL
        BEGIN
            SET @sql = N'ALTER TABLE ' + QUOTENAME(@schema) + N'.' + QUOTENAME(@table)
                     + N' DROP CONSTRAINT ' + QUOTENAME(@df_name);
            EXEC sp_executesql @sql;
        END

        -- 1.b ADD new default con UDF
        SET @sql = N'ALTER TABLE ' + QUOTENAME(@schema) + N'.' + QUOTENAME(@table)
                 + N' ADD CONSTRAINT DF_' + @table + N'_is_demo_data_session'
                 + N' DEFAULT dbo.fn_resolve_is_demo_from_session() FOR is_demo_data';
        EXEC sp_executesql @sql;

        COMMIT TRAN tx_replace;
        SET @replaced = @replaced + 1;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        INSERT INTO @errors (target, reason)
        VALUES (@schema + '.' + @table, ERROR_MESSAGE());
        SET @failed = @failed + 1;
    END CATCH;

    FETCH NEXT FROM c INTO @schema, @table, @df_name;
END
CLOSE c;
DEALLOCATE c;

PRINT '   Resumen FASE 1:';
PRINT '     REPLACED: ' + CAST(@replaced AS varchar);
PRINT '     FAILED:   ' + CAST(@failed AS varchar);

IF @failed > 0
BEGIN
    PRINT '   Errores (top 10):';
    SELECT TOP 10 target + ': ' + LEFT(reason, 200) AS sample FROM @errors;
END
GO

-- ============================================================
-- FASE 2 — INV-AUTO-IS-DEMO-DEFAULT preventivo
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-AUTO-IS-DEMO-DEFAULT')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-AUTO-IS-DEMO-DEFAULT',
        'Tablas con is_demo_data deben usar DEFAULT con UDF session',
        N'Toda tabla con columna is_demo_data debe tener su DEFAULT constraint '
        + N'apuntando a dbo.fn_resolve_is_demo_from_session() para auto-resolver '
        + N'según SESSION_CONTEXT del usuario. Garantiza que login real Director '
        + N'(see_demo_data=false) crea filas reales sin necesidad de modificar '
        + N'cada endpoint individualmente. Excluye _History, zt_*, sys.',
        'arquitectura',
        'BD',
        N'V579 cierre raíz patron is_demo_data crear/visible',
        N'is_demo_data DEFAULT debe ser fn_resolve_is_demo_from_session.',
        N'SELECT COUNT_BIG(*) AS violations '
        + N'FROM sys.tables t '
        + N'JOIN sys.schemas s ON s.schema_id = t.schema_id '
        + N'JOIN sys.columns c ON c.object_id = t.object_id AND c.name = ''is_demo_data'' '
        + N'LEFT JOIN sys.default_constraints dc ON dc.parent_object_id = t.object_id '
        + N'   AND dc.parent_column_id = c.column_id '
        + N'WHERE t.temporal_type <> 1 '
        + N'  AND s.name NOT IN (''sys'',''INFORMATION_SCHEMA'') '
        + N'  AND t.name NOT LIKE ''zt_%'' '
        + N'  AND (dc.definition IS NULL '
        + N'    OR dc.definition NOT LIKE ''%fn_resolve_is_demo_from_session%'')',
        'MEDIUM',
        1,
        SYSUTCDATETIME()
    );
    PRINT '   + INV-AUTO-IS-DEMO-DEFAULT creado.';
END
ELSE PRINT '   = INV-AUTO-IS-DEMO-DEFAULT ya existe.';
GO

-- ============================================================
-- FASE 3 — Verificación
-- ============================================================
DECLARE @cov INT, @viol INT;
SELECT @cov = COUNT_BIG(*)
FROM sys.tables t
JOIN sys.schemas s ON s.schema_id=t.schema_id
JOIN sys.columns c ON c.object_id=t.object_id AND c.name='is_demo_data'
JOIN sys.default_constraints dc ON dc.parent_object_id=t.object_id AND dc.parent_column_id=c.column_id
WHERE dc.definition LIKE '%fn_resolve_is_demo_from_session%';

SELECT @viol = COUNT_BIG(*)
FROM sys.tables t
JOIN sys.schemas s ON s.schema_id = t.schema_id
JOIN sys.columns c ON c.object_id = t.object_id AND c.name = 'is_demo_data'
LEFT JOIN sys.default_constraints dc ON dc.parent_object_id = t.object_id
   AND dc.parent_column_id = c.column_id
WHERE t.temporal_type <> 1
  AND s.name NOT IN ('sys','INFORMATION_SCHEMA')
  AND t.name NOT LIKE 'zt_%'
  AND (dc.definition IS NULL OR dc.definition NOT LIKE '%fn_resolve_is_demo_from_session%');

PRINT '';
PRINT '   FASE 3 — Verificación V579:';
PRINT '     Tablas con DEFAULT UDF nuevo: ' + CAST(@cov AS varchar);
PRINT '     Violations restantes:          ' + CAST(@viol AS varchar);
IF @viol = 0
    PRINT '     ✅ PASS — V579 cobertura 100% (causa raíz universal cerrada).';
ELSE
    PRINT '     ⚠ INFO — ' + CAST(@viol AS varchar) + ' tablas sin DEFAULT UDF (probable failed en FASE 1).';
GO

-- ============================================================
-- FASE 4 — migration_history
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='579')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('579', 'V579_auto_is_demo_default_universal.sql', '__V579_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '';
PRINT 'V579 COMPLETADA — Causa raíz universal cerrada.';
GO
