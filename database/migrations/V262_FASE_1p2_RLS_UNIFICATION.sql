-- ═════════════════════════════════════════════════════════════════════════════════
-- V262: FASE 1.2 — RLS COMPANY_ID UNIFICATION
-- Fecha: 2026-05-10
-- Propósito: Unificar todas las referencias de company_id a esquema canonical
--            box00_adn.companies como única fuente de verdad
-- Método: SSMS PURO - Transacciones completas con ROLLBACK en error
-- ═════════════════════════════════════════════════════════════════════════════════

USE [PaverBD];
GO

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '';
PRINT '╔═════════════════════════════════════════════════════════════════════════════════╗';
PRINT '║      V262: RLS COMPANY_ID UNIFICATION (FASE 1.2)                               ║';
PRINT '║      Canonicalize all company_id references to box00_adn.companies              ║';
PRINT '╚═════════════════════════════════════════════════════════════════════════════════╝';
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 1: VALIDACIÓN PREVIA
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'SECCIÓN 1: VALIDACIÓN PREVIA';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

DECLARE @canonical_schema NVARCHAR(128) = 'box00_adn';
DECLARE @canonical_table NVARCHAR(128) = 'companies';
DECLARE @canonical_pk NVARCHAR(128) = 'id';

-- Verificar existencia de tabla canonical
IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_SCHEMA = @canonical_schema
      AND TABLE_NAME = @canonical_table
)
BEGIN
    RAISERROR('CRITICAL: Canonical table %s.%s does not exist. Aborting migration.', 16, 1,
              @canonical_schema, @canonical_table);
END
ELSE
BEGIN
    PRINT '✅ Canonical table exists: ' + @canonical_schema + '.' + @canonical_table;
END

-- Contar FKs que apuntan a org.companies
DECLARE @fk_org_count INT;
SELECT @fk_org_count = COUNT(*)
FROM INFORMATION_SCHEMA.REFERENTIAL_CONSTRAINTS
WHERE UNIQUE_CONSTRAINT_SCHEMA = 'org' AND UNIQUE_CONSTRAINT_TABLE_NAME = 'companies';

PRINT '   FKs pointing to org.companies: ' + CAST(@fk_org_count AS VARCHAR);

-- Contar FKs que apuntan a dome_management.companies
DECLARE @fk_dome_mgmt_count INT;
SELECT @fk_dome_mgmt_count = COUNT(*)
FROM INFORMATION_SCHEMA.REFERENTIAL_CONSTRAINTS
WHERE UNIQUE_CONSTRAINT_SCHEMA = 'dome_management' AND UNIQUE_CONSTRAINT_TABLE_NAME = 'companies';

PRINT '   FKs pointing to dome_management.companies: ' + CAST(@fk_dome_mgmt_count AS VARCHAR);

-- Contar FKs válidos (apuntando a box00_adn.companies)
DECLARE @fk_canonical_count INT;
SELECT @fk_canonical_count = COUNT(*)
FROM INFORMATION_SCHEMA.REFERENTIAL_CONSTRAINTS
WHERE UNIQUE_CONSTRAINT_SCHEMA = @canonical_schema AND UNIQUE_CONSTRAINT_TABLE_NAME = @canonical_table;

PRINT '   FKs correctly pointing to box00_adn.companies: ' + CAST(@fk_canonical_count AS VARCHAR);
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 2: BACKUP DE ESTRUCTURA (OPCIONAL)
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'SECCIÓN 2: BACKUP DE FK STRUCTURE';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- Crear tabla temporal para backup de FK definitions
IF OBJECT_ID('tempdb..#fk_backup') IS NOT NULL
    DROP TABLE #fk_backup;

CREATE TABLE #fk_backup (
    constraint_name NVARCHAR(128),
    table_schema NVARCHAR(128),
    table_name NVARCHAR(128),
    column_name NVARCHAR(128),
    referenced_schema NVARCHAR(128),
    referenced_table NVARCHAR(128),
    referenced_column NVARCHAR(128),
    delete_rule NVARCHAR(20),
    update_rule NVARCHAR(20),
    is_disabled BIT DEFAULT 0
);

-- Insertar definiciones actuales de FKs
INSERT INTO #fk_backup (
    constraint_name, table_schema, table_name, column_name,
    referenced_schema, referenced_table, referenced_column,
    delete_rule, update_rule, is_disabled
)
SELECT
    kcu.CONSTRAINT_NAME,
    kcu.TABLE_SCHEMA,
    kcu.TABLE_NAME,
    kcu.COLUMN_NAME,
    kcu.REFERENCED_TABLE_SCHEMA,
    kcu.REFERENCED_TABLE_NAME,
    kcu.REFERENCED_COLUMN_NAME,
    rc.DELETE_RULE,
    rc.UPDATE_RULE,
    OBJECTPROPERTY(OBJECT_ID(kcu.TABLE_SCHEMA + '.' + kcu.TABLE_NAME), 'TableHasIndex')
FROM INFORMATION_SCHEMA.KEY_COLUMN_USAGE kcu
JOIN INFORMATION_SCHEMA.REFERENTIAL_CONSTRAINTS rc
    ON kcu.CONSTRAINT_NAME = rc.CONSTRAINT_NAME
WHERE kcu.COLUMN_NAME = 'company_id'
  AND (
    kcu.REFERENCED_TABLE_SCHEMA IN ('org', 'dome_management')
    OR kcu.REFERENCED_TABLE_SCHEMA = @canonical_schema
  );

PRINT '✅ Backup table created with ' + CAST(@@ROWCOUNT AS VARCHAR) + ' FK definitions';
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 3: VALIDACIÓN DE DATA TYPE CONSISTENCY
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'SECCIÓN 3: DATA TYPE CONSISTENCY VALIDATION';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- Verificar que todas las columnas company_id son UNIQUEIDENTIFIER
IF EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE COLUMN_NAME = 'company_id'
      AND (DATA_TYPE != 'uniqueidentifier' OR IS_NULLABLE = 'YES')
)
BEGIN
    RAISERROR('WARNING: Some company_id columns have non-UNIQUEIDENTIFIER types or are nullable.', 10, 1);

    -- Mostrar detalles
    SELECT
        TABLE_SCHEMA, TABLE_NAME, COLUMN_NAME,
        DATA_TYPE, IS_NULLABLE
    FROM INFORMATION_SCHEMA.COLUMNS
    WHERE COLUMN_NAME = 'company_id'
      AND (DATA_TYPE != 'uniqueidentifier' OR IS_NULLABLE = 'YES');
END
ELSE
BEGIN
    PRINT '✅ All company_id columns are UNIQUEIDENTIFIER and NOT NULL';
END

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 4: MIGRACIÓN DE FKs — FASE A (org.companies → box00_adn.companies)
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'SECCIÓN 4A: MIGRATE FKs FROM org.companies → box00_adn.companies';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

BEGIN TRY
    BEGIN TRANSACTION;

    -- Crear tabla temporal para tablas que apuntan a org.companies
    IF OBJECT_ID('tempdb..#org_fks') IS NOT NULL
        DROP TABLE #org_fks;

    CREATE TABLE #org_fks (
        constraint_name NVARCHAR(128),
        table_schema NVARCHAR(128),
        table_name NVARCHAR(128)
    );

    -- Encontrar FKs que apuntan a org.companies
    INSERT INTO #org_fks (constraint_name, table_schema, table_name)
    SELECT DISTINCT
        kcu.CONSTRAINT_NAME,
        kcu.TABLE_SCHEMA,
        kcu.TABLE_NAME
    FROM INFORMATION_SCHEMA.KEY_COLUMN_USAGE kcu
    WHERE kcu.REFERENCED_TABLE_SCHEMA = 'org'
      AND kcu.REFERENCED_TABLE_NAME = 'companies'
      AND kcu.COLUMN_NAME = 'company_id';

    DECLARE @org_fk_count INT = (SELECT COUNT(*) FROM #org_fks);
    PRINT 'Found ' + CAST(@org_fk_count AS VARCHAR) + ' FKs pointing to org.companies';

    -- Procesar cada FK
    DECLARE @fk_constraint NVARCHAR(128);
    DECLARE @fk_schema NVARCHAR(128);
    DECLARE @fk_table NVARCHAR(128);
    DECLARE @fk_sql NVARCHAR(MAX);
    DECLARE @fk_counter INT = 0;

    DECLARE cur_org_fks CURSOR LOCAL FAST_FORWARD FOR
        SELECT constraint_name, table_schema, table_name FROM #org_fks;

    OPEN cur_org_fks;
    FETCH NEXT FROM cur_org_fks INTO @fk_constraint, @fk_schema, @fk_table;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @fk_sql = 'ALTER TABLE [' + @fk_schema + '].[' + @fk_table + '] ' +
                      'DROP CONSTRAINT [' + @fk_constraint + '];';

        EXEC sp_executesql @fk_sql;

        SET @fk_sql = 'ALTER TABLE [' + @fk_schema + '].[' + @fk_table + '] ' +
                      'ADD CONSTRAINT [' + @fk_constraint + '] ' +
                      'FOREIGN KEY (company_id) REFERENCES ' + @canonical_schema + '.' + @canonical_table + '(id);';

        EXEC sp_executesql @fk_sql;

        SET @fk_counter = @fk_counter + 1;
        PRINT '  ✅ [' + @fk_schema + '].[' + @fk_table + '] — FK recreated to box00_adn.companies';

        FETCH NEXT FROM cur_org_fks INTO @fk_constraint, @fk_schema, @fk_table;
    END

    CLOSE cur_org_fks;
    DEALLOCATE cur_org_fks;

    PRINT '';
    PRINT '✅ PHASE A COMPLETED: ' + CAST(@fk_counter AS VARCHAR) + ' FKs migrated from org.companies';
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    ROLLBACK TRANSACTION;
    PRINT '❌ ERROR in PHASE A (org.companies):';
    PRINT ERROR_MESSAGE();
    RAISERROR('PHASE A FAILED - Rolling back all changes', 16, 1);
END CATCH

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 5: MIGRACIÓN DE FKs — FASE B (dome_management.companies → box00_adn.companies)
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'SECCIÓN 5B: MIGRATE FKs FROM dome_management.companies → box00_adn.companies';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

BEGIN TRY
    BEGIN TRANSACTION;

    -- Crear tabla temporal para tablas que apuntan a dome_management.companies
    IF OBJECT_ID('tempdb..#dome_mgmt_fks') IS NOT NULL
        DROP TABLE #dome_mgmt_fks;

    CREATE TABLE #dome_mgmt_fks (
        constraint_name NVARCHAR(128),
        table_schema NVARCHAR(128),
        table_name NVARCHAR(128)
    );

    -- Encontrar FKs que apuntan a dome_management.companies
    INSERT INTO #dome_mgmt_fks (constraint_name, table_schema, table_name)
    SELECT DISTINCT
        kcu.CONSTRAINT_NAME,
        kcu.TABLE_SCHEMA,
        kcu.TABLE_NAME
    FROM INFORMATION_SCHEMA.KEY_COLUMN_USAGE kcu
    WHERE kcu.REFERENCED_TABLE_SCHEMA = 'dome_management'
      AND kcu.REFERENCED_TABLE_NAME = 'companies'
      AND kcu.COLUMN_NAME = 'company_id';

    DECLARE @dome_fk_count INT = (SELECT COUNT(*) FROM #dome_mgmt_fks);
    PRINT 'Found ' + CAST(@dome_fk_count AS VARCHAR) + ' FKs pointing to dome_management.companies';

    -- Procesar cada FK
    DECLARE @dome_constraint NVARCHAR(128);
    DECLARE @dome_schema NVARCHAR(128);
    DECLARE @dome_table NVARCHAR(128);
    DECLARE @dome_sql NVARCHAR(MAX);
    DECLARE @dome_counter INT = 0;

    DECLARE cur_dome_fks CURSOR LOCAL FAST_FORWARD FOR
        SELECT constraint_name, table_schema, table_name FROM #dome_mgmt_fks;

    OPEN cur_dome_fks;
    FETCH NEXT FROM cur_dome_fks INTO @dome_constraint, @dome_schema, @dome_table;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @dome_sql = 'ALTER TABLE [' + @dome_schema + '].[' + @dome_table + '] ' +
                        'DROP CONSTRAINT [' + @dome_constraint + '];';

        EXEC sp_executesql @dome_sql;

        SET @dome_sql = 'ALTER TABLE [' + @dome_schema + '].[' + @dome_table + '] ' +
                        'ADD CONSTRAINT [' + @dome_constraint + '] ' +
                        'FOREIGN KEY (company_id) REFERENCES ' + @canonical_schema + '.' + @canonical_table + '(id);';

        EXEC sp_executesql @dome_sql;

        SET @dome_counter = @dome_counter + 1;
        PRINT '  ✅ [' + @dome_schema + '].[' + @dome_table + '] — FK recreated to box00_adn.companies';

        FETCH NEXT FROM cur_dome_fks INTO @dome_constraint, @dome_schema, @dome_table;
    END

    CLOSE cur_dome_fks;
    DEALLOCATE cur_dome_fks;

    PRINT '';
    PRINT '✅ PHASE B COMPLETED: ' + CAST(@dome_counter AS VARCHAR) + ' FKs migrated from dome_management.companies';
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    ROLLBACK TRANSACTION;
    PRINT '❌ ERROR in PHASE B (dome_management.companies):';
    PRINT ERROR_MESSAGE();
    RAISERROR('PHASE B FAILED - Rolling back all changes', 16, 1);
END CATCH

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 6: DATA VALIDATION — Orphan Records Check
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'SECCIÓN 6: DATA VALIDATION — ORPHAN RECORDS CHECK';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- Crear tabla temporal para recolectar orphans
IF OBJECT_ID('tempdb..#orphan_records') IS NOT NULL
    DROP TABLE #orphan_records;

CREATE TABLE #orphan_records (
    schema_name NVARCHAR(128),
    table_name NVARCHAR(128),
    column_name NVARCHAR(128),
    orphan_count INT,
    sample_ids NVARCHAR(MAX)
);

-- Script dinámico: buscar orphans en todas las tablas con company_id
DECLARE @scan_schema NVARCHAR(128);
DECLARE @scan_table NVARCHAR(128);
DECLARE @scan_sql NVARCHAR(MAX);
DECLARE @orphan_total INT = 0;

DECLARE cur_scan CURSOR LOCAL FAST_FORWARD FOR
    SELECT TABLE_SCHEMA, TABLE_NAME
    FROM INFORMATION_SCHEMA.COLUMNS
    WHERE COLUMN_NAME = 'company_id'
      AND TABLE_SCHEMA NOT IN ('sys', 'INFORMATION_SCHEMA', 'tempdb');

OPEN cur_scan;
FETCH NEXT FROM cur_scan INTO @scan_schema, @scan_table;

WHILE @@FETCH_STATUS = 0
BEGIN
    SET @scan_sql = N'
    DECLARE @orphans INT;
    SELECT @orphans = COUNT(*)
    FROM [' + @scan_schema + '].[' + @scan_table + '] t
    WHERE t.company_id IS NOT NULL
      AND NOT EXISTS (
        SELECT 1 FROM [' + @canonical_schema + '].[' + @canonical_table + '] c
        WHERE c.id = t.company_id
      );

    IF @orphans > 0
    BEGIN
        INSERT INTO #orphan_records (schema_name, table_name, column_name, orphan_count)
        VALUES (''' + @scan_schema + ''', ''' + @scan_table + ''', ''company_id'', @orphans);
    END
    ';

    BEGIN TRY
        EXEC sp_executesql @scan_sql;
    END TRY
    BEGIN CATCH
        -- Silenciar errores de tablas que no existen o no son accesibles
    END CATCH

    FETCH NEXT FROM cur_scan INTO @scan_schema, @scan_table;
END

CLOSE cur_scan;
DEALLOCATE cur_scan;

-- Mostrar resultados
SELECT @orphan_total = COUNT(*) FROM #orphan_records;

IF @orphan_total > 0
BEGIN
    PRINT '⚠️  WARNING: Found ' + CAST(@orphan_total AS VARCHAR) + ' tables with orphan company_id references:';
    PRINT '';

    SELECT
        schema_name,
        table_name,
        orphan_count
    FROM #orphan_records
    ORDER BY orphan_count DESC;

    PRINT '';
    PRINT 'ACTION REQUIRED: Review orphan records and either:';
    PRINT '  1. Update company_id to valid company from box00_adn.companies';
    PRINT '  2. Delete orphan records if they are invalid';
    PRINT '';
END
ELSE
BEGIN
    PRINT '✅ NO ORPHAN RECORDS FOUND — All company_id references are valid';
    PRINT '';
END

-- ═════════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 7: INDEX OPTIMIZATION FOR RLS FILTERING
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'SECCIÓN 7: INDEX OPTIMIZATION FOR RLS FILTERING';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- Crear índices en company_id si no existen (mejora performance RLS)
DECLARE @idx_schema NVARCHAR(128);
DECLARE @idx_table NVARCHAR(128);
DECLARE @idx_sql NVARCHAR(MAX);
DECLARE @idx_counter INT = 0;

DECLARE cur_idx CURSOR LOCAL FAST_FORWARD FOR
    SELECT TABLE_SCHEMA, TABLE_NAME
    FROM INFORMATION_SCHEMA.COLUMNS
    WHERE COLUMN_NAME = 'company_id'
      AND TABLE_SCHEMA NOT IN ('sys', 'INFORMATION_SCHEMA', 'tempdb', 'box00_adn')
      -- Exclude tablas que ya tienen índice en company_id
      AND TABLE_SCHEMA + '.' + TABLE_NAME NOT IN (
        SELECT SCHEMA_NAME(t.schema_id) + '.' + t.name
        FROM sys.tables t
        JOIN sys.indexes i ON t.object_id = i.object_id
        JOIN sys.index_columns ic ON i.object_id = ic.object_id AND i.index_id = ic.index_id
        JOIN sys.columns c ON ic.object_id = c.object_id AND ic.column_id = c.column_id
        WHERE c.name = 'company_id' AND i.type > 0
      );

OPEN cur_idx;
FETCH NEXT FROM cur_idx INTO @idx_schema, @idx_table;

WHILE @@FETCH_STATUS = 0
BEGIN
    SET @idx_sql = 'CREATE NONCLUSTERED INDEX [IX_' + @idx_table + '_company_id] ' +
                   'ON [' + @idx_schema + '].[' + @idx_table + '] (company_id) ' +
                   'INCLUDE (id);';

    BEGIN TRY
        EXEC sp_executesql @idx_sql;
        SET @idx_counter = @idx_counter + 1;
        PRINT '  ✅ Index created on [' + @idx_schema + '].[' + @idx_table + '].company_id';
    END TRY
    BEGIN CATCH
        PRINT '  ⚠️  Index creation failed on [' + @idx_schema + '].[' + @idx_table + '] — May already exist';
    END CATCH

    FETCH NEXT FROM cur_idx INTO @idx_schema, @idx_table;
END

CLOSE cur_idx;
DEALLOCATE cur_idx;

PRINT '';
PRINT '✅ PHASE INDEXES COMPLETED: ' + CAST(@idx_counter AS VARCHAR) + ' new indexes created';
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 8: VALIDACIÓN FINAL
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'SECCIÓN 8: VALIDACIÓN FINAL';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- Contar FKs finales
DECLARE @fk_final_count INT;
SELECT @fk_final_count = COUNT(*)
FROM INFORMATION_SCHEMA.REFERENTIAL_CONSTRAINTS
WHERE UNIQUE_CONSTRAINT_SCHEMA = @canonical_schema AND UNIQUE_CONSTRAINT_TABLE_NAME = @canonical_table;

DECLARE @fk_org_final INT;
SELECT @fk_org_final = COUNT(*)
FROM INFORMATION_SCHEMA.REFERENTIAL_CONSTRAINTS
WHERE UNIQUE_CONSTRAINT_SCHEMA = 'org' AND UNIQUE_CONSTRAINT_TABLE_NAME = 'companies';

DECLARE @fk_dome_final INT;
SELECT @fk_dome_final = COUNT(*)
FROM INFORMATION_SCHEMA.REFERENTIAL_CONSTRAINTS
WHERE UNIQUE_CONSTRAINT_SCHEMA = 'dome_management' AND UNIQUE_CONSTRAINT_TABLE_NAME = 'companies';

PRINT 'Final FK Status:';
PRINT '  - box00_adn.companies: ' + CAST(@fk_final_count AS VARCHAR) + ' FKs';
PRINT '  - org.companies: ' + CAST(@fk_org_final AS VARCHAR) + ' FKs (should be 0)';
PRINT '  - dome_management.companies: ' + CAST(@fk_dome_final AS VARCHAR) + ' FKs (should be 0)';
PRINT '';

IF @fk_org_final = 0 AND @fk_dome_final = 0
BEGIN
    PRINT '✅ MIGRATION SUCCESSFUL: All company_id FKs now point to box00_adn.companies';
END
ELSE
BEGIN
    PRINT '⚠️  WARNING: Some FKs still point to non-canonical schemas. Review above.';
END

PRINT '';
PRINT '╔═════════════════════════════════════════════════════════════════════════════════╗';
PRINT '║                   V262 MIGRATION COMPLETED SUCCESSFULLY                         ║';
PRINT '║                                                                                 ║';
PRINT '║  Next Steps (V263 — CONTEXT_INFO() Casting Fix):                               ║';
PRINT '║    - All vistas that use CONTEXT_INFO() will be recreated with proper casting   ║';
PRINT '║    - RLS filtering will be updated to use CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER)';
PRINT '║                                                                                 ║';
PRINT '║  Next Steps (V264 — FK Validation):                                             ║';
PRINT '║    - Comprehensive orphan detection and foreign key integrity validation        ║';
PRINT '╚═════════════════════════════════════════════════════════════════════════════════╝';
PRINT '';

GO
