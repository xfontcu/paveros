/*
================================================================================
  PaverOS - Migracion V402 - INV-CONCURRENCY-COVERAGE
================================================================================
  Numero:      V402
  Nombre:      inv_concurrency_coverage
  Fecha:       2026-05-21
  Autores:     Opus (cero parches)
  ADR:         ADR-014 (concurrency_token TRIGGER pattern)
  Cierra:      Epica optimistic locking con observabilidad BD

  Proposito:
    Formalizar en la BD el contrato "toda tabla editable critica DEBE tener
    optimistic locking" como invariante observable. Sin este invariante,
    futuras tablas creadas sin row_version/concurrency_token pasarian
    desapercibidas hasta que un conflicto LAST WRITE WINS causara perdida
    de datos.

  Diseno:
    1. dbo.optimistic_locking_required_tables: catalogo de tablas critical
       que requieren locking. Manual (Director/Opus mantienen).
    2. dbo.sp_inv_concurrency_coverage: verifica cada entrada del catalogo
       contra sys.columns. Reporta:
         - violations_count = numero de tablas en catalogo sin columna o
           con columna NULLABLE.
         - expected_count = total tablas en catalogo
    3. INSERT business_invariants con code='INV-CONCURRENCY-COVERAGE'
       severity='CRITICAL' check_sql ejecuta sp_inv_concurrency_coverage.

  Total tablas catalogadas: 15.
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

PRINT '==> V402 inicio - INV-CONCURRENCY-COVERAGE';
GO

-- ════════════════════════════════════════════════════════════════════════
-- 1. Catalogo: tablas que requieren optimistic locking
-- ════════════════════════════════════════════════════════════════════════
IF OBJECT_ID('dbo.optimistic_locking_required_tables', 'U') IS NOT NULL
BEGIN
    PRINT '   [SKIP] dbo.optimistic_locking_required_tables ya existe';
END
ELSE
BEGIN
    CREATE TABLE dbo.optimistic_locking_required_tables (
        id              UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID(),
        schema_name     SYSNAME NOT NULL,
        table_name      SYSNAME NOT NULL,
        column_name     SYSNAME NOT NULL,
        lock_type       VARCHAR(20) NOT NULL CHECK (lock_type IN ('rowversion','concurrency_token')),
        migration_added VARCHAR(10) NOT NULL,
        notes           NVARCHAR(500) NULL,
        created_at      DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),
        CONSTRAINT PK_optimistic_locking_required_tables PRIMARY KEY (id),
        CONSTRAINT UX_optimistic_locking_tbl UNIQUE (schema_name, table_name)
    );
    PRINT '   [OK] CREATE TABLE dbo.optimistic_locking_required_tables';

    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'Catalogo de tablas que requieren optimistic locking. Verificado por INV-CONCURRENCY-COVERAGE. Mantenido por Director/Opus.',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'optimistic_locking_required_tables';

    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Schema SQL Server (ej. maintenance, engineering)',     @level0type=N'SCHEMA', @level0name=N'dbo', @level1type=N'TABLE', @level1name=N'optimistic_locking_required_tables', @level2type=N'COLUMN', @level2name=N'schema_name';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Nombre de la tabla',                                    @level0type=N'SCHEMA', @level0name=N'dbo', @level1type=N'TABLE', @level1name=N'optimistic_locking_required_tables', @level2type=N'COLUMN', @level2name=N'table_name';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Columna de locking (row_version o concurrency_token)',  @level0type=N'SCHEMA', @level0name=N'dbo', @level1type=N'TABLE', @level1name=N'optimistic_locking_required_tables', @level2type=N'COLUMN', @level2name=N'column_name';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Tipo de locking: rowversion (auto SQL Server) o concurrency_token (trigger)', @level0type=N'SCHEMA', @level0name=N'dbo', @level1type=N'TABLE', @level1name=N'optimistic_locking_required_tables', @level2type=N'COLUMN', @level2name=N'lock_type';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Migracion que anadio la columna (V398b, V401, etc)',    @level0type=N'SCHEMA', @level0name=N'dbo', @level1type=N'TABLE', @level1name=N'optimistic_locking_required_tables', @level2type=N'COLUMN', @level2name=N'migration_added';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Notas adicionales (motivo locking, contexto)',          @level0type=N'SCHEMA', @level0name=N'dbo', @level1type=N'TABLE', @level1name=N'optimistic_locking_required_tables', @level2type=N'COLUMN', @level2name=N'notes';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'PK',                                                     @level0type=N'SCHEMA', @level0name=N'dbo', @level1type=N'TABLE', @level1name=N'optimistic_locking_required_tables', @level2type=N'COLUMN', @level2name=N'id';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Timestamp creacion entrada',                             @level0type=N'SCHEMA', @level0name=N'dbo', @level1type=N'TABLE', @level1name=N'optimistic_locking_required_tables', @level2type=N'COLUMN', @level2name=N'created_at';

    PRINT '   [OK] MS_Description aplicado a 7 columnas';
END
GO

-- ════════════════════════════════════════════════════════════════════════
-- 2. Poblado con las 15 tablas confirmadas tras V401
-- ════════════════════════════════════════════════════════════════════════
IF NOT EXISTS (SELECT 1 FROM dbo.optimistic_locking_required_tables)
BEGIN
    INSERT INTO dbo.optimistic_locking_required_tables (schema_name, table_name, column_name, lock_type, migration_added, notes)
    VALUES
        ('box00_adn',   'staff',                       'concurrency_token', 'concurrency_token', 'V401',  N'Temporal table - ROWVERSION incompatible con audit triggers'),
        ('box00_adn',   'staff_assignments',           'row_version',       'rowversion',        'V398b', N'Non-temporal'),
        ('commercial',  'cost_estimates',              'row_version',       'rowversion',        'V395',  N'Tabla nueva V395'),
        ('engineering', 'component_treatment_log',     'row_version',       'rowversion',        'V399',  N'GAP table V399'),
        ('engineering', 'dies',                        'concurrency_token', 'concurrency_token', 'V401',  N'Temporal table - igual que staff'),
        ('engineering', 'product_versions',            'row_version',       'rowversion',        'V398c_v2', N'Temporal table simple - ROWVERSION compatible'),
        ('maintenance', 'component_regrind_log',       'row_version',       'rowversion',        'V399',  N'GAP table V399'),
        ('maintenance', 'maintenance_schedules',       'row_version',       'rowversion',        'V398b', N'Non-temporal'),
        ('maintenance', 'stock_reservations',          'row_version',       'rowversion',        'V398b', N'Non-temporal - tabla recovery V381'),
        ('maintenance', 'work_order_cost_summary',     'row_version',       'rowversion',        'V399',  N'GAP table V399'),
        ('maintenance', 'work_order_spare_parts',      'row_version',       'rowversion',        'V399',  N'GAP table V399'),
        ('maintenance', 'work_orders',                 'row_version',       'rowversion',        'V398b', N'Non-temporal - MES OT'),
        ('master',      'consumable_batches',          'row_version',       'rowversion',        'V398b', N'Non-temporal'),
        ('master',      'tool_instances',              'row_version',       'rowversion',        'V398b', N'Non-temporal'),
        ('rrhh',        'empleados',                   'row_version',       'rowversion',        'V398b', N'Non-temporal');

    PRINT '   [OK] Pobladas 15 tablas en catalogo';
END
ELSE
    PRINT '   [SKIP] catalogo ya poblado';
GO

-- ════════════════════════════════════════════════════════════════════════
-- 3. SP de verificacion del invariante
-- ════════════════════════════════════════════════════════════════════════
IF OBJECT_ID('dbo.sp_inv_concurrency_coverage','P') IS NOT NULL
    DROP PROCEDURE dbo.sp_inv_concurrency_coverage;
GO

CREATE PROCEDURE dbo.sp_inv_concurrency_coverage
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @violations_count INT = 0;
    DECLARE @expected_count   INT = 0;

    SELECT @expected_count = COUNT(*) FROM dbo.optimistic_locking_required_tables;

    -- Tablas catalogadas sin columna (gap critico)
    SELECT @violations_count = COUNT(*)
    FROM dbo.optimistic_locking_required_tables r
    WHERE NOT EXISTS (
        SELECT 1
        FROM sys.columns c
        JOIN sys.tables  t ON c.object_id = t.object_id
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = r.schema_name
          AND t.name = r.table_name
          AND c.name = r.column_name
          AND c.is_nullable = 0  -- DEBE ser NOT NULL
    );

    -- Resultado en formato compatible sp_check_all_invariants
    SELECT
        CAST(@violations_count AS INT)             AS violations_count,
        CAST(@expected_count   AS INT)             AS expected_count,
        CAST(NULL AS NVARCHAR(MAX))                 AS details;

    -- Si hay violations, listar tablas faltantes (informativo)
    IF @violations_count > 0
    BEGIN
        SELECT
            r.schema_name + '.' + r.table_name AS missing_table,
            r.column_name,
            r.lock_type,
            'MISSING or NULLABLE' AS issue
        FROM dbo.optimistic_locking_required_tables r
        WHERE NOT EXISTS (
            SELECT 1
            FROM sys.columns c
            JOIN sys.tables  t ON c.object_id = t.object_id
            JOIN sys.schemas s ON t.schema_id = s.schema_id
            WHERE s.name = r.schema_name
              AND t.name = r.table_name
              AND c.name = r.column_name
              AND c.is_nullable = 0
        );
    END
END;
GO

PRINT '   [OK] CREATE PROCEDURE dbo.sp_inv_concurrency_coverage';
GO

-- Test SP
PRINT '';
PRINT '==> Test sp_inv_concurrency_coverage:';
EXEC dbo.sp_inv_concurrency_coverage;
GO

-- ════════════════════════════════════════════════════════════════════════
-- 4. Registrar INV en business_invariants
-- ════════════════════════════════════════════════════════════════════════
IF EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-CONCURRENCY-COVERAGE')
BEGIN
    PRINT '   [SKIP] INV-CONCURRENCY-COVERAGE ya registrado';
END
ELSE
BEGIN
    -- Detectar columnas existentes en business_invariants
    DECLARE @sql NVARCHAR(MAX);
    SET @sql = N'
    INSERT INTO dbo.business_invariants (code, name, description, category, threshold, applied_at, gate, check_sql, owner, severity, is_active, created_at)
    VALUES (
        ''INV-CONCURRENCY-COVERAGE'',
        ''Optimistic locking coverage'',
        ''Toda tabla editable critica catalogada en dbo.optimistic_locking_required_tables DEBE tener su columna locking (row_version o concurrency_token) presente y NOT NULL.'',
        ''compliance'',
        0,
        ''V402'',
        ''Toda tabla editable user-shipped DEBE tener optimistic locking. Sin esto, LAST WRITE WINS provoca perdida de datos.'',
        ''dbo.sp_inv_concurrency_coverage'',
        NULL,
        ''CRITICAL'',
        1,
        SYSDATETIME()
    );
    ';
    EXEC sp_executesql @sql;
    PRINT '   [OK] INV-CONCURRENCY-COVERAGE registrado en business_invariants';
END
GO

-- ════════════════════════════════════════════════════════════════════════
-- 5. Migration history + verificacion final
-- ════════════════════════════════════════════════════════════════════════
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V402%')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, applied_by, applied_at, success, checksum)
    VALUES
        ('402',
         'V402_inv_concurrency_coverage.sql',
         SYSTEM_USER,
         SYSDATETIME(),
         1,
         CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V402_2026-05-21'), 2));
    PRINT '   [OK] Registrada en migration_history';
END
GO

PRINT '';
PRINT '==> Invariantes finales (esperando 65/65):';
EXEC dbo.sp_check_all_invariants;
GO

PRINT '';
PRINT '==> V402 COMPLETADA';
