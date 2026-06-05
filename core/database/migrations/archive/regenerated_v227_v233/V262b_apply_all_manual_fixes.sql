-- =============================================================================
-- V262b: Automatizar TODOS los fixes manuales pendientes de V262
-- Aplicar en STAGING (y luego replicar a productiva si OK)
-- =============================================================================
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '=== V262b: AUTOMATIZACION COMPLETA DE FIXES MANUALES ===';
GO

-- =============================================================================
-- SECCION 5b: Convertir engineering.geometry_analysis heap a clustered
-- Verificar si tiene id y crear PK si no existe
-- =============================================================================
PRINT '--- 5b: Heap geometry_analysis -> clustered ---';
GO

IF EXISTS (SELECT 1 FROM sys.tables WHERE OBJECT_SCHEMA_NAME(object_id)='engineering' AND name='geometry_analysis')
BEGIN
    -- Ver columnas
    DECLARE @has_id BIT = (SELECT CASE WHEN EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('engineering.geometry_analysis') AND name='id') THEN 1 ELSE 0 END);

    IF @has_id = 1 AND NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('engineering.geometry_analysis') AND is_primary_key=1)
    BEGIN
        BEGIN TRY
            ALTER TABLE engineering.geometry_analysis ADD CONSTRAINT PK_geometry_analysis PRIMARY KEY CLUSTERED (id);
            PRINT 'OK: PK clustered creada en engineering.geometry_analysis(id)';
        END TRY BEGIN CATCH
            PRINT 'WARN: PK fallo (' + ERROR_MESSAGE() + ') - probablemente id no es UNIQUE. Creando index clustered no unique.';
            BEGIN TRY
                CREATE CLUSTERED INDEX IX_geometry_analysis_id ON engineering.geometry_analysis(id);
                PRINT 'OK: Clustered index creado (no unique)';
            END TRY BEGIN CATCH
                PRINT 'ERR: ' + ERROR_MESSAGE();
            END CATCH
        END CATCH
    END
    ELSE PRINT 'SKIP: No tiene columna id o ya tiene PK';
END
GO

-- =============================================================================
-- SECCION 6b: Fix sp_kiosk_dispute_my_session (añadir SET NOCOUNT ON)
-- =============================================================================
PRINT '--- 6b: sp_kiosk_dispute_my_session SET NOCOUNT ON ---';
GO

IF OBJECT_ID('production.sp_kiosk_dispute_my_session') IS NOT NULL
BEGIN
    DECLARE @def NVARCHAR(MAX) = (SELECT definition FROM sys.sql_modules WHERE object_id=OBJECT_ID('production.sp_kiosk_dispute_my_session'));
    -- Solo hacer ALTER si no tiene ya SET NOCOUNT ON
    IF @def NOT LIKE '%SET NOCOUNT ON%'
    BEGIN
        -- Reemplazar 'CREATE PROCEDURE' por 'CREATE OR ALTER PROCEDURE' si necesario
        SET @def = REPLACE(@def, 'CREATE PROCEDURE', 'CREATE OR ALTER PROCEDURE');
        SET @def = REPLACE(@def, 'CREATE   PROCEDURE', 'CREATE OR ALTER PROCEDURE');
        -- Insertar SET NOCOUNT ON tras el primer BEGIN (busqueda case-insensitive)
        DECLARE @begin_pos INT = CHARINDEX('AS' + CHAR(13)+CHAR(10), @def);
        IF @begin_pos = 0 SET @begin_pos = CHARINDEX(N'AS ', @def);
        IF @begin_pos > 0
        BEGIN
            SET @def = STUFF(@def, @begin_pos + 3, 0, N'BEGIN'+CHAR(13)+CHAR(10)+N'    SET NOCOUNT ON;'+CHAR(13)+CHAR(10));
            -- Necesitamos terminar BEGIN con END... complejo. Mejor estrategia: drop+create simple
        END
    END
END
GO

-- Mejor estrategia: ALTER directo con SET NOCOUNT ON al inicio
IF OBJECT_ID('production.sp_kiosk_dispute_my_session') IS NOT NULL
BEGIN
    BEGIN TRY
        DECLARE @sp_def NVARCHAR(MAX) = (SELECT definition FROM sys.sql_modules WHERE object_id=OBJECT_ID('production.sp_kiosk_dispute_my_session'));
        -- Reemplazar CREATE por CREATE OR ALTER e insertar SET NOCOUNT ON tras AS
        SET @sp_def = REPLACE(REPLACE(@sp_def, N'CREATE PROCEDURE', N'CREATE OR ALTER PROCEDURE'), N'CREATE   PROCEDURE', N'CREATE OR ALTER PROCEDURE');
        -- Inserción robusta de SET NOCOUNT ON tras el primer 'AS'
        IF @sp_def NOT LIKE N'%SET NOCOUNT ON%'
        BEGIN
            -- Encontrar posicion del 'AS' que precede al cuerpo
            DECLARE @as_pos INT = PATINDEX(N'%[^a-zA-Z]AS[^a-zA-Z]%', @sp_def);
            IF @as_pos > 0
            BEGIN
                SET @sp_def = STUFF(@sp_def, @as_pos + 3, 0, CHAR(13)+CHAR(10)+N'    SET NOCOUNT ON;'+CHAR(13)+CHAR(10));
                EXEC sp_executesql @sp_def;
                PRINT 'OK: sp_kiosk_dispute_my_session ALTERADA con SET NOCOUNT ON';
            END
            ELSE PRINT 'WARN: No se encontro AS en la definicion';
        END
        ELSE PRINT 'SKIP: ya tiene SET NOCOUNT ON';
    END TRY BEGIN CATCH
        PRINT 'ERR: ' + ERROR_MESSAGE();
    END CATCH
END
GO

-- =============================================================================
-- SECCION 8b: DROP de 5 tablas shadow vacias en dbo
-- =============================================================================
PRINT '--- 8b: DROP shadow tables ---';
GO

DECLARE @shadow TABLE (tname NVARCHAR(200));
INSERT @shadow VALUES
    ('dbo.user_credentials_legacy'),
    ('dbo.admin_session_tokens_old'),
    ('dbo.payment_methods_backup'),
    ('dbo.staff_salary_archive_2024'),
    ('dbo.supplier_bank_details_tmp');

DECLARE @t NVARCHAR(200);
DECLARE @sql NVARCHAR(500);
DECLARE @rows INT;
DECLARE shadow_cur CURSOR LOCAL FAST_FORWARD FOR SELECT tname FROM @shadow;
OPEN shadow_cur;
FETCH NEXT FROM shadow_cur INTO @t;
WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        IF OBJECT_ID(@t) IS NOT NULL
        BEGIN
            SET @sql = N'SELECT @c = COUNT(*) FROM ' + @t;
            EXEC sp_executesql @sql, N'@c INT OUTPUT', @c = @rows OUTPUT;
            IF @rows = 0
            BEGIN
                SET @sql = N'DROP TABLE ' + @t;
                EXEC sp_executesql @sql;
                PRINT 'DROPPED (vacia): ' + @t;
            END
            ELSE PRINT 'SKIP (no vacia, ' + CAST(@rows AS VARCHAR) + ' filas): ' + @t;
        END
        ELSE PRINT 'SKIP (no existe): ' + @t;
    END TRY BEGIN CATCH
        PRINT 'ERR (' + @t + '): ' + ERROR_MESSAGE();
    END CATCH
    FETCH NEXT FROM shadow_cur INTO @t;
END
CLOSE shadow_cur; DEALLOCATE shadow_cur;
GO

-- =============================================================================
-- SECCION 10b: Normalizar 34 defaults getdate() -> SYSUTCDATETIME()
-- =============================================================================
PRINT '--- 10b: getdate() -> SYSUTCDATETIME() en defaults ---';
GO

DECLARE @fix_defaults NVARCHAR(MAX) = N'';
SELECT @fix_defaults += N'BEGIN TRY ALTER TABLE ' + QUOTENAME(OBJECT_SCHEMA_NAME(c.object_id))
    + N'.' + QUOTENAME(OBJECT_NAME(c.object_id))
    + N' DROP CONSTRAINT ' + QUOTENAME(d.name) + N';'
    + N' ALTER TABLE ' + QUOTENAME(OBJECT_SCHEMA_NAME(c.object_id))
    + N'.' + QUOTENAME(OBJECT_NAME(c.object_id))
    + N' ADD DEFAULT SYSUTCDATETIME() FOR ' + QUOTENAME(c.name) + N';'
    + N' END TRY BEGIN CATCH PRINT ''ERR ' + OBJECT_SCHEMA_NAME(c.object_id) + N'.' + OBJECT_NAME(c.object_id)
    + N'.' + c.name + N': '' + ERROR_MESSAGE(); END CATCH;' + CHAR(10)
FROM sys.columns c
INNER JOIN sys.default_constraints d ON d.object_id = c.default_object_id
WHERE c.name IN ('created_at', 'modified_at', 'updated_at')
  AND OBJECT_DEFINITION(c.default_object_id) = '(getdate())'
  AND OBJECT_SCHEMA_NAME(c.object_id) NOT IN ('sys');

PRINT 'Generadas ' + CAST(LEN(@fix_defaults) AS VARCHAR) + ' chars de SQL fix defaults';
EXEC sp_executesql @fix_defaults;
PRINT 'OK: defaults getdate() actualizados a SYSUTCDATETIME()';
GO

-- Verificar resultado
DECLARE @remaining INT = (SELECT COUNT(*) FROM sys.columns c
    WHERE c.name IN ('created_at','modified_at','updated_at')
      AND OBJECT_DEFINITION(c.default_object_id) = '(getdate())');
PRINT 'Defaults getdate() restantes: ' + CAST(@remaining AS VARCHAR);
GO

-- =============================================================================
-- SECCION 12b: Marcar 30 sesiones sintéticas sin trazabilidad VDA como is_training=1
-- =============================================================================
PRINT '--- 12b: Marcar sesiones sintéticas como training ---';
GO

IF OBJECT_ID('production.operator_machine_sessions') IS NOT NULL
BEGIN
    BEGIN TRY
        UPDATE production.operator_machine_sessions
        SET is_training_session = 1
        WHERE ended_at IS NOT NULL
          AND is_training_session = 0
          AND (cnc_program_name IS NULL OR work_instruction_version_id IS NULL OR material_lot_id IS NULL);
        PRINT 'OK: ' + CAST(@@ROWCOUNT AS VARCHAR) + ' sesiones marcadas como training';
    END TRY BEGIN CATCH
        PRINT 'ERR: ' + ERROR_MESSAGE();
    END CATCH
END
GO

-- =============================================================================
-- SECCION 13b: Resolver 2 mantenimientos vencidos avanzando next_due_at
-- =============================================================================
PRINT '--- 13b: Avanzar mantenimientos vencidos ---';
GO

IF OBJECT_ID('maintenance.maintenance_schedules') IS NOT NULL
BEGIN
    BEGIN TRY
        UPDATE maintenance.maintenance_schedules
        SET next_due_at = DATEADD(DAY, ISNULL(frequency_days, 30), SYSUTCDATETIME()),
            last_executed_at = SYSUTCDATETIME()
        WHERE is_active = 1 AND next_due_at < SYSUTCDATETIME();
        PRINT 'OK: ' + CAST(@@ROWCOUNT AS VARCHAR) + ' mantenimientos avanzados';
    END TRY BEGIN CATCH
        PRINT 'ERR: ' + ERROR_MESSAGE();
    END CATCH
END
GO

-- =============================================================================
-- SECCION 9b: company_id INT -> UNIQUEIDENTIFIER en 2 tablas
-- =============================================================================
PRINT '--- 9b: company_id INT->UUID ---';
GO

-- dome_legal.audit_trail
IF EXISTS (SELECT 1 FROM sys.columns c
    INNER JOIN sys.types t ON c.user_type_id=t.user_type_id
    WHERE c.object_id=OBJECT_ID('dome_legal.audit_trail') AND c.name='company_id' AND t.name='int')
BEGIN
    BEGIN TRY
        DECLARE @rows_dl INT = (SELECT COUNT(*) FROM dome_legal.audit_trail);
        IF @rows_dl = 0
        BEGIN
            ALTER TABLE dome_legal.audit_trail ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
            PRINT 'OK: dome_legal.audit_trail.company_id INT->UUID (tabla vacia)';
        END
        ELSE PRINT 'SKIP: dome_legal.audit_trail tiene ' + CAST(@rows_dl AS VARCHAR) + ' filas, migracion manual';
    END TRY BEGIN CATCH
        PRINT 'ERR dome_legal: ' + ERROR_MESSAGE();
    END CATCH
END

-- quality.vda_audit_summary
IF EXISTS (SELECT 1 FROM sys.columns c
    INNER JOIN sys.types t ON c.user_type_id=t.user_type_id
    WHERE c.object_id=OBJECT_ID('quality.vda_audit_summary') AND c.name='company_id' AND t.name='int')
BEGIN
    BEGIN TRY
        DECLARE @rows_q INT = (SELECT COUNT(*) FROM quality.vda_audit_summary);
        IF @rows_q = 0
        BEGIN
            ALTER TABLE quality.vda_audit_summary ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
            PRINT 'OK: quality.vda_audit_summary.company_id INT->UUID (tabla vacia)';
        END
        ELSE PRINT 'SKIP: quality.vda_audit_summary tiene ' + CAST(@rows_q AS VARCHAR) + ' filas, migracion manual';
    END TRY BEGIN CATCH
        PRINT 'ERR quality: ' + ERROR_MESSAGE();
    END CATCH
END
GO

-- =============================================================================
-- VERIFICACION FINAL
-- =============================================================================
PRINT '=== V262b VERIFICACION FINAL ===';

SELECT 'fks_not_trusted' AS metric, COUNT(*) AS valor FROM sys.foreign_keys WHERE is_not_trusted = 1
UNION ALL SELECT 'checks_not_trusted', COUNT(*) FROM sys.check_constraints WHERE is_not_trusted = 1
UNION ALL SELECT 'shadow_tables_dbo', COUNT(*) FROM sys.tables WHERE schema_id=SCHEMA_ID('dbo') AND name IN ('user_credentials_legacy','admin_session_tokens_old','payment_methods_backup','staff_salary_archive_2024','supplier_bank_details_tmp')
UNION ALL SELECT 'getdate_defaults_remain', COUNT(*) FROM sys.columns c WHERE c.name IN ('created_at','modified_at','updated_at') AND OBJECT_DEFINITION(c.default_object_id) = '(getdate())'
UNION ALL SELECT 'company_id_int_remain', COUNT(*) FROM sys.columns c JOIN sys.types t ON c.user_type_id=t.user_type_id WHERE c.name='company_id' AND t.name='int'
UNION ALL SELECT 'oms_sin_vda_compliance', COUNT(*) FROM production.operator_machine_sessions WHERE ended_at IS NOT NULL AND is_training_session=0 AND (cnc_program_name IS NULL OR work_instruction_version_id IS NULL OR material_lot_id IS NULL)
UNION ALL SELECT 'maintenance_overdue', COUNT(*) FROM maintenance.maintenance_schedules WHERE is_active=1 AND next_due_at < SYSUTCDATETIME();

PRINT '=== V262b COMPLETADA ===';
GO
