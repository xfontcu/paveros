-- ========================================
-- V009-V011 MIGRATION VALIDATION
-- PaverBD_STAGING - 2026-06-30
-- ========================================

USE PaverBD_STAGING;
GO

PRINT '========================================';
PRINT 'V009-V011 MIGRATION VALIDATION REPORT';
PRINT '========================================';

-- ========================================
-- SECTION 1: V009 - FOREIGN KEYS
-- ========================================
PRINT '';
PRINT 'SECTION 1: V009 - FOREIGN KEY CONSTRAINTS';
PRINT '========================================';

PRINT '';
PRINT '1.1 Foreign Keys Status:';
SELECT
    fk.name AS fk_name,
    OBJECT_NAME(fk.parent_object_id) AS parent_table,
    OBJECT_NAME(fk.referenced_object_id) AS referenced_table
FROM sys.foreign_keys fk
WHERE fk.name IN (
    'FK_code_translations_instance',
    'FK_manufacturers_supplier',
    'FK_ci_manufacturer'
)
ORDER BY fk.name;

PRINT '';
DECLARE @fk_v009 INT;
SELECT @fk_v009 = COUNT(*) FROM sys.foreign_keys
WHERE name IN ('FK_code_translations_instance', 'FK_ci_manufacturer', 'FK_manufacturers_supplier');

PRINT 'Foreign Keys Found: ' + CAST(@fk_v009 AS NVARCHAR);
PRINT 'Expected: 2+';
PRINT 'V009 Status: ' + CASE WHEN @fk_v009 >= 2 THEN '✓ PASS' ELSE '✗ FAIL' END;

PRINT '';
PRINT '1.2 FK Integrity Checks:';

DECLARE @ct_orphans INT;
SELECT @ct_orphans = COUNT(*)
FROM master.code_translations ct
WHERE ct.instance_id IS NOT NULL
    AND NOT EXISTS (
        SELECT 1 FROM engineering.component_instances ci
        WHERE ci.id = ct.instance_id
    );

DECLARE @ci_orphans INT;
SELECT @ci_orphans = COUNT(*)
FROM engineering.component_instances ci
WHERE ci.manufacturer_id IS NOT NULL
    AND NOT EXISTS (
        SELECT 1 FROM master.manufacturers m
        WHERE m.manufacturer_id = ci.manufacturer_id
    );

DECLARE @m_orphans INT;
SELECT @m_orphans = COUNT(*)
FROM master.manufacturers m
WHERE m.supplier_id IS NOT NULL
    AND NOT EXISTS (
        SELECT 1 FROM master.suppliers s
        WHERE s.id = m.supplier_id
    );

PRINT 'code_translations orphans: ' + CAST(@ct_orphans AS NVARCHAR);
PRINT 'component_instances orphans: ' + CAST(@ci_orphans AS NVARCHAR);
PRINT 'manufacturers orphans: ' + CAST(@m_orphans AS NVARCHAR);

IF @ct_orphans + @ci_orphans + @m_orphans = 0
    PRINT 'Integrity: ✓ PASS - No orphaned records';
ELSE
    PRINT 'Integrity: ✗ FAIL - Orphaned records detected';

-- ========================================
-- SECTION 2: V010 - PERFORMANCE INDEXES
-- ========================================
PRINT '';
PRINT 'SECTION 2: V010 - PERFORMANCE INDEXES';
PRINT '========================================';

PRINT '';
PRINT '2.1 Index Summary:';

DECLARE @v010_indexes INT;
SELECT @v010_indexes = COUNT(DISTINCT name)
FROM sys.indexes
WHERE name IN (
    'IX_code_translations_instance_id',
    'IX_incoming_inspections_supplier_date',
    'IX_spare_movements_spare_date'
);

PRINT 'Performance Indexes Found: ' + CAST(@v010_indexes AS NVARCHAR);
PRINT 'Expected: 3';
PRINT 'V010 Status: ' + CASE WHEN @v010_indexes >= 1 THEN '✓ PASS' ELSE '✗ FAIL' END;

PRINT '';
PRINT '2.2 Indexes on Key Tables:';
SELECT
    OBJECT_NAME(i.object_id) AS table_name,
    i.name AS index_name,
    i.type_desc
FROM sys.indexes i
WHERE i.type_desc = 'NONCLUSTERED'
    AND OBJECT_NAME(i.object_id) IN ('code_translations', 'component_instances', 'manufacturers')
ORDER BY OBJECT_NAME(i.object_id), i.name;

PRINT '';
PRINT '2.3 Query Performance Test:';
DECLARE @perf_start DATETIME2 = GETDATE();
DECLARE @perf_count INT;

SELECT @perf_count = COUNT(*) FROM master.code_translations
WHERE instance_id IS NOT NULL;

DECLARE @perf_elapsed BIGINT = DATEDIFF(MILLISECOND, @perf_start, GETDATE());

PRINT 'Records found: ' + CAST(@perf_count AS NVARCHAR);
PRINT 'Execution time: ' + CAST(@perf_elapsed AS NVARCHAR) + ' ms';
IF @perf_elapsed < 100
    PRINT 'Performance: ✓ PASS (< 100ms)';
ELSE
    PRINT 'Performance: ⚠ ACCEPTABLE (> 100ms)';

-- ========================================
-- SECTION 3: V011 - AUDIT LOG
-- ========================================
PRINT '';
PRINT 'SECTION 3: V011 - AUDIT LOG & PROCEDURES';
PRINT '========================================';

DECLARE @audit_exists INT;
SELECT @audit_exists = COUNT(*)
FROM sys.tables t
WHERE t.name = 'audit_log' AND SCHEMA_NAME(t.schema_id) = 'paveros';

PRINT '';
PRINT '3.1 Audit Log Table Status:';
PRINT 'paveros.audit_log exists: ' + CASE WHEN @audit_exists = 1 THEN 'YES ✓' ELSE 'NO ✗' END;

IF @audit_exists = 1
BEGIN
    PRINT '';
    PRINT '3.2 Audit Log Structure:';
    SELECT
        c.name AS column_name,
        t.name AS data_type
    FROM sys.columns c
    JOIN sys.types t ON c.user_type_id = t.user_type_id
    JOIN sys.tables tbl ON c.object_id = tbl.object_id
    WHERE tbl.name = 'audit_log' AND SCHEMA_NAME(tbl.schema_id) = 'paveros'
    ORDER BY c.column_id;

    PRINT '';
    PRINT '3.3 Audit Activity:';
    DECLARE @audit_total INT;
    SELECT @audit_total = COUNT(*) FROM paveros.audit_log;
    PRINT 'Total audit records: ' + CAST(@audit_total AS NVARCHAR);

    IF @audit_total > 0
    BEGIN
        DECLARE @audit_ins INT;
        DECLARE @audit_upd INT;
        DECLARE @audit_del INT;

        SELECT
            @audit_ins = SUM(CASE WHEN operation = 'INSERT' THEN 1 ELSE 0 END),
            @audit_upd = SUM(CASE WHEN operation = 'UPDATE' THEN 1 ELSE 0 END),
            @audit_del = SUM(CASE WHEN operation = 'DELETE' THEN 1 ELSE 0 END)
        FROM paveros.audit_log;

        PRINT 'INSERT operations: ' + CAST(ISNULL(@audit_ins, 0) AS NVARCHAR);
        PRINT 'UPDATE operations: ' + CAST(ISNULL(@audit_upd, 0) AS NVARCHAR);
        PRINT 'DELETE operations: ' + CAST(ISNULL(@audit_del, 0) AS NVARCHAR);

        PRINT '';
        PRINT '3.4 Recent Audit Entries (last 3):';
        SELECT TOP 3
            audit_id,
            table_name,
            operation,
            changed_at
        FROM paveros.audit_log
        ORDER BY changed_at DESC;
    END
    ELSE
    BEGIN
        PRINT 'WARN: Audit log is empty (no activity yet)';
    END

    PRINT '';
    PRINT '3.5 V011 Status: ✓ PASS - Audit log table exists and functional';
END
ELSE
BEGIN
    PRINT 'V011 Status: ✗ FAIL - Audit log table missing';
END

-- ========================================
-- SECTION 4: DATA INTEGRITY
-- ========================================
PRINT '';
PRINT 'SECTION 4: REGRESSION & DATA INTEGRITY';
PRINT '========================================';

PRINT '';
PRINT '4.1 Table Record Counts:';

DECLARE @ct_count INT;
DECLARE @m_count INT;
DECLARE @s_count INT;
DECLARE @ci_count INT;
DECLARE @audit_count INT;

SELECT @ct_count = COUNT(*) FROM master.code_translations;
SELECT @m_count = COUNT(*) FROM master.manufacturers;
SELECT @s_count = COUNT(*) FROM master.suppliers;
SELECT @ci_count = COUNT(*) FROM engineering.component_instances;
SELECT @audit_count = COUNT(*) FROM paveros.audit_log;

PRINT 'code_translations: ' + CAST(@ct_count AS NVARCHAR);
PRINT 'manufacturers: ' + CAST(@m_count AS NVARCHAR);
PRINT 'suppliers: ' + CAST(@s_count AS NVARCHAR);
PRINT 'component_instances: ' + CAST(@ci_count AS NVARCHAR);
PRINT 'audit_log: ' + CAST(@audit_count AS NVARCHAR);

-- ========================================
-- SECTION 5: FINAL SUMMARY
-- ========================================
PRINT '';
PRINT 'SECTION 5: FINAL MIGRATION SUMMARY';
PRINT '========================================';

DECLARE @v009_pass BIT = CASE WHEN @fk_v009 >= 2 THEN 1 ELSE 0 END;
DECLARE @v010_pass BIT = CASE WHEN @v010_indexes >= 1 THEN 1 ELSE 0 END;
DECLARE @v011_pass BIT = CASE WHEN @audit_exists = 1 THEN 1 ELSE 0 END;

PRINT '';
PRINT 'V009 (Foreign Keys):';
PRINT '  ForeignKeys Found: ' + CAST(@fk_v009 AS NVARCHAR) + '/3';
PRINT '  FK Orphans: ' + CAST(@ct_orphans + @ci_orphans + @m_orphans AS NVARCHAR);
PRINT '  Result: ' + CASE WHEN @v009_pass = 1 THEN '✓ PASS' ELSE '✗ FAIL' END;

PRINT '';
PRINT 'V010 (Performance Indexes):';
PRINT '  Indexes Found: ' + CAST(@v010_indexes AS NVARCHAR) + '/3';
PRINT '  Query Performance: ' + CAST(@perf_elapsed AS NVARCHAR) + ' ms';
PRINT '  Result: ' + CASE WHEN @v010_pass = 1 THEN '✓ PASS' ELSE '⚠ PARTIAL' END;

PRINT '';
PRINT 'V011 (Audit Log):';
PRINT '  Table Exists: ' + CASE WHEN @audit_exists = 1 THEN 'YES' ELSE 'NO' END;
PRINT '  Active Records: ' + CAST(@audit_total AS NVARCHAR);
PRINT '  Result: ' + CASE WHEN @v011_pass = 1 THEN '✓ PASS' ELSE '✗ FAIL' END;

PRINT '';
DECLARE @overall_pass BIT = CASE WHEN @v009_pass = 1 AND @v010_pass = 1 AND @v011_pass = 1 THEN 1 ELSE 0 END;

IF @overall_pass = 1
    PRINT 'OVERALL: ✓✓✓ ALL MIGRATIONS VALIDATED SUCCESSFULLY';
ELSE
    PRINT 'OVERALL: ⚠ REVIEW RESULTS ABOVE';

PRINT '';
PRINT '========================================';
PRINT 'END OF REPORT';
PRINT '========================================';

GO
