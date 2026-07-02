/*
================================================================================
  PaverOS — B2: Crear 3 Índices de Rendimiento (spare_part_inventory area)
================================================================================
  Script:     B2_create_performance_indexes_V010_FINAL.sql
  Fecha:      2026-06-30
  Autor:      Claude (Opus arquitectura + Sonnet implementación)
  Referencia: ADR-004 Sprint 2.2 (V010 revision final)

  OBJETIVO:
    Crear 3 índices NONCLUSTERED para optimizar queries frecuentes en módulo
    Recambios. Cada índice tiene INCLUDE columns para covered index pattern.

  ÍNDICES A CREAR:
    1. IX_code_translations_instance_id
       Tabla: master.code_translations
       Key:   (instance_id)
       Inc:   smart_code, smart_code_position
       Uso:   Lookup traduccion por instancia (O(1) vs O(n) scan)

    2. IX_cert_tracking_instance_date
       Tabla: quality.certificate_tracking
       Key:   (instance_id, certificate_date DESC)
       Inc:   status, certification_type
       Uso:   Historial certificados por instancia, ultimo primero

    3. IX_consumible_usage_company
       Tabla: maintenance.consumible_usage_log
       Key:   (company_id, usage_date DESC)
       Inc:   consumible_id, quantity_consumed
       Uso:   Reportes uso consumibles por empresa (RLS alineado)

  PLAN EJECUCION (SSMS):
    Activar "Include Actual Execution Plan" (Ctrl+M) antes de ejecutar
    las queries de medicion en PASO 1 (antes) y PASO 3 (despues).
    Comparar: Clustered Index Scan → Index Seek (mejora objetivo).

  NORMAS PaverOS:
    - IDEMPOTENTE: IF NOT EXISTS antes de cada CREATE INDEX
    - FILLFACTOR 90: deja 10% espacio para inserts sin rebuild inmediato
    - PAD_INDEX ON: aplica fillfactor tambien a paginas intermedias
    - STATISTICS_NORECOMPUTE OFF: estadisticas auto-actualizadas
    - SET XACT_ABORT ON: rollback en error

  ROLLBACK: DROP INDEX instrucciones al final del archivo.
================================================================================
*/

USE PaverBD_STAGING;
GO

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

PRINT '================================================================================';
PRINT '  PaverOS B2 — Crear Performance Indexes (Recambios)';
PRINT CONCAT('  Inicio: ', CONVERT(NVARCHAR, SYSUTCDATETIME(), 126));
PRINT '================================================================================';
PRINT '';

-- =============================================================================
-- PASO 0: PRE-CHECK — Verificar que las tablas existen
-- =============================================================================

PRINT '--- PASO 0: Pre-check de tablas ---';
PRINT '';

DECLARE @tablas_ok BIT = 1;

IF NOT EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id = s.schema_id WHERE s.name = 'master' AND t.name = 'code_translations')
BEGIN
    PRINT '   [ERROR] master.code_translations NO EXISTE';
    SET @tablas_ok = 0;
END
ELSE
    PRINT '   [OK] master.code_translations existe';

IF NOT EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id = s.schema_id WHERE s.name = 'quality' AND t.name = 'certificate_tracking')
BEGIN
    PRINT '   [AVISO] quality.certificate_tracking NO EXISTE — indice 2 sera SKIPPED';
END
ELSE
    PRINT '   [OK] quality.certificate_tracking existe';

IF NOT EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id = s.schema_id WHERE s.name = 'maintenance' AND t.name = 'consumible_usage_log')
BEGIN
    PRINT '   [AVISO] maintenance.consumible_usage_log NO EXISTE — indice 3 sera SKIPPED';
END
ELSE
    PRINT '   [OK] maintenance.consumible_usage_log existe';

-- Verificar columnas requeridas existen (evitar error en CREATE INDEX)
PRINT '';
PRINT '   Verificando columnas requeridas:';

-- code_translations: instance_id, smart_code, smart_code_position
SELECT
    c.name              AS columna,
    tp.name             AS tipo,
    c.is_nullable       AS nullable,
    'master.code_translations' AS tabla
FROM sys.columns c
JOIN sys.types tp ON c.user_type_id = tp.user_type_id
JOIN sys.tables t ON c.object_id = t.object_id
JOIN sys.schemas s ON t.schema_id = s.schema_id
WHERE s.name = 'master' AND t.name = 'code_translations'
  AND c.name IN ('instance_id', 'smart_code', 'smart_code_position')
ORDER BY c.name;

-- certificate_tracking: instance_id, certificate_date, status, certification_type
IF EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id = s.schema_id WHERE s.name = 'quality' AND t.name = 'certificate_tracking')
BEGIN
    SELECT
        c.name          AS columna,
        tp.name         AS tipo,
        c.is_nullable   AS nullable,
        'quality.certificate_tracking' AS tabla
    FROM sys.columns c
    JOIN sys.types tp ON c.user_type_id = tp.user_type_id
    JOIN sys.tables t ON c.object_id = t.object_id
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'quality' AND t.name = 'certificate_tracking'
      AND c.name IN ('instance_id', 'certificate_date', 'status', 'certification_type')
    ORDER BY c.name;
END

-- consumible_usage_log: company_id, usage_date, consumible_id, quantity_consumed
IF EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id = s.schema_id WHERE s.name = 'maintenance' AND t.name = 'consumible_usage_log')
BEGIN
    SELECT
        c.name          AS columna,
        tp.name         AS tipo,
        c.is_nullable   AS nullable,
        'maintenance.consumible_usage_log' AS tabla
    FROM sys.columns c
    JOIN sys.types tp ON c.user_type_id = tp.user_type_id
    JOIN sys.tables t ON c.object_id = t.object_id
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'maintenance' AND t.name = 'consumible_usage_log'
      AND c.name IN ('company_id', 'usage_date', 'consumible_id', 'quantity_consumed')
    ORDER BY c.name;
END

-- Indices ya existentes (evitar duplicados)
PRINT '';
PRINT '   Indices B2 ya existentes (debe ser vacio si es primera ejecucion):';
SELECT i.name AS indice_existente, OBJECT_NAME(i.object_id) AS tabla
FROM sys.indexes i
WHERE i.name IN (
    'IX_code_translations_instance_id',
    'IX_cert_tracking_instance_date',
    'IX_consumible_usage_company'
);

PRINT '';
PRINT '--- Fin PASO 0 ---';
PRINT '';
GO

-- =============================================================================
-- PASO 1: MEDICIÓN ANTES (Execution Plan baseline)
-- Activar "Include Actual Execution Plan" en SSMS (Ctrl+M) antes de ejecutar
-- Estas queries generan el plan ANTES de los indices — anotar los costs
-- =============================================================================

PRINT '--- PASO 1: Queries de medicion ANTES de crear indices ---';
PRINT '    (Activar Execution Plan en SSMS con Ctrl+M para ver operadores)';
PRINT '';

-- Query 1a: Lookup code_translations por instance_id (sin indice → Clustered Index Scan)
PRINT 'Query 1a — code_translations por instance_id (busqueda tipica):';
SET STATISTICS IO ON;
SET STATISTICS TIME ON;

-- Usar un GUID de prueba — el plan se genera igual aunque no haya datos
SELECT
    ct.translation_id,
    ct.smart_code,
    ct.smart_code_position,
    ct.mdct_code
FROM master.code_translations ct
WHERE ct.instance_id = '00000000-0000-0000-0000-000000000001'
OPTION (RECOMPILE);  -- Fuerza plan fresco para medir correctamente

SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;
PRINT '    → Sin indice: esperar "Clustered Index Scan" en plan de ejecucion';
PRINT '';

-- Query 1b: certificate_tracking por instance_id ordenado por fecha
IF EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id = s.schema_id WHERE s.name = 'quality' AND t.name = 'certificate_tracking')
BEGIN
    PRINT 'Query 1b — certificate_tracking por instancia + fecha:';
    SET STATISTICS IO ON;
    SET STATISTICS TIME ON;

    SELECT TOP 5
        instance_id,
        certificate_date,
        status,
        certification_type
    FROM quality.certificate_tracking
    WHERE instance_id = '00000000-0000-0000-0000-000000000001'
    ORDER BY certificate_date DESC
    OPTION (RECOMPILE);

    SET STATISTICS IO OFF;
    SET STATISTICS TIME OFF;
    PRINT '    → Sin indice: esperar "Clustered Index Scan" o "Sort" en plan';
    PRINT '';
END

-- Query 1c: consumible_usage_log por company_id (RLS tipico)
IF EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id = s.schema_id WHERE s.name = 'maintenance' AND t.name = 'consumible_usage_log')
BEGIN
    PRINT 'Query 1c — consumible_usage_log por company_id:';
    SET STATISTICS IO ON;
    SET STATISTICS TIME ON;

    SELECT TOP 20
        company_id,
        consumible_id,
        quantity_consumed,
        usage_date
    FROM maintenance.consumible_usage_log
    WHERE company_id = '00000000-0000-0000-0000-000000000001'
    ORDER BY usage_date DESC
    OPTION (RECOMPILE);

    SET STATISTICS IO OFF;
    SET STATISTICS TIME OFF;
    PRINT '    → Sin indice: esperar "Clustered Index Scan" en plan';
    PRINT '';
END

PRINT '--- Fin PASO 1. Anotar logical reads y operadores del plan ---';
PRINT '';
GO

-- =============================================================================
-- PASO 2: CREAR ÍNDICES
-- Idempotente: cada CREATE INDEX verificado con IF NOT EXISTS
-- =============================================================================

PRINT '--- PASO 2: Crear indices ---';
PRINT '';

-- ÍNDICE 1: master.code_translations(instance_id)
-- Clave: instance_id (columna FK a component_instances)
-- Include: smart_code, smart_code_position (covered index para lookup tipico)
PRINT 'Indice 1 — IX_code_translations_instance_id...';
IF EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id = s.schema_id
           WHERE s.name = 'master' AND t.name = 'code_translations')
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes i
        JOIN sys.tables t ON i.object_id = t.object_id
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'master' AND t.name = 'code_translations'
          AND i.name = 'IX_code_translations_instance_id'
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_code_translations_instance_id
            ON master.code_translations (instance_id ASC)
            INCLUDE (smart_code, smart_code_position)
            WITH (
                FILLFACTOR        = 90,
                PAD_INDEX         = ON,
                SORT_IN_TEMPDB    = ON,
                STATISTICS_NORECOMPUTE = OFF,
                ONLINE            = OFF   -- ONLINE=ON requiere Enterprise Edition
            );

        PRINT '   [OK] IX_code_translations_instance_id CREADO';
        PRINT '        Key:     (instance_id ASC)';
        PRINT '        Include: smart_code, smart_code_position';
        PRINT '        Fill:    90%, PAD ON';
    END
    ELSE
        PRINT '   [SKIP] IX_code_translations_instance_id ya existe';
END
ELSE
    PRINT '   [SKIP] master.code_translations no existe';

PRINT '';

-- ÍNDICE 2: quality.certificate_tracking(instance_id, certificate_date DESC)
-- Clave compuesta: instance_id + certificate_date DESC (ultimos certificados primero)
-- Include: status, certification_type (covered para listados de calidad)
PRINT 'Indice 2 — IX_cert_tracking_instance_date...';
IF EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id = s.schema_id
           WHERE s.name = 'quality' AND t.name = 'certificate_tracking')
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes i
        JOIN sys.tables t ON i.object_id = t.object_id
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'quality' AND t.name = 'certificate_tracking'
          AND i.name = 'IX_cert_tracking_instance_date'
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_cert_tracking_instance_date
            ON quality.certificate_tracking (instance_id ASC, certificate_date DESC)
            INCLUDE (status, certification_type)
            WITH (
                FILLFACTOR        = 90,
                PAD_INDEX         = ON,
                SORT_IN_TEMPDB    = ON,
                STATISTICS_NORECOMPUTE = OFF,
                ONLINE            = OFF
            );

        PRINT '   [OK] IX_cert_tracking_instance_date CREADO';
        PRINT '        Key:     (instance_id ASC, certificate_date DESC)';
        PRINT '        Include: status, certification_type';
        PRINT '        Fill:    90%, PAD ON';
    END
    ELSE
        PRINT '   [SKIP] IX_cert_tracking_instance_date ya existe';
END
ELSE
    PRINT '   [SKIP] quality.certificate_tracking no existe — ver V003';

PRINT '';

-- ÍNDICE 3: maintenance.consumible_usage_log(company_id, usage_date DESC)
-- Clave: company_id (alineado RLS) + usage_date DESC (eventos recientes primero)
-- Include: consumible_id, quantity_consumed (covered para reportes de consumo)
PRINT 'Indice 3 — IX_consumible_usage_company...';
IF EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id = s.schema_id
           WHERE s.name = 'maintenance' AND t.name = 'consumible_usage_log')
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes i
        JOIN sys.tables t ON i.object_id = t.object_id
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'maintenance' AND t.name = 'consumible_usage_log'
          AND i.name = 'IX_consumible_usage_company'
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_consumible_usage_company
            ON maintenance.consumible_usage_log (company_id ASC, usage_date DESC)
            INCLUDE (consumible_id, quantity_consumed)
            WITH (
                FILLFACTOR        = 90,
                PAD_INDEX         = ON,
                SORT_IN_TEMPDB    = ON,
                STATISTICS_NORECOMPUTE = OFF,
                ONLINE            = OFF
            );

        PRINT '   [OK] IX_consumible_usage_company CREADO';
        PRINT '        Key:     (company_id ASC, usage_date DESC)';
        PRINT '        Include: consumible_id, quantity_consumed';
        PRINT '        Fill:    90%, PAD ON';
        PRINT '        Nota:    company_id alineado con RLS (user_company_id_guid)';
    END
    ELSE
        PRINT '   [SKIP] IX_consumible_usage_company ya existe';
END
ELSE
    PRINT '   [SKIP] maintenance.consumible_usage_log no existe — ver V006';

PRINT '';
PRINT '--- Fin PASO 2 ---';
PRINT '';
GO

-- =============================================================================
-- PASO 3: MEDICIÓN DESPUÉS (comparar con PASO 1)
-- Activar "Include Actual Execution Plan" en SSMS antes de ejecutar
-- Verificar: Clustered Index Scan → Index Seek (mejora esperada)
-- =============================================================================

PRINT '--- PASO 3: Queries de medicion DESPUES de crear indices ---';
PRINT '    (Activar Execution Plan en SSMS con Ctrl+M para comparar con PASO 1)';
PRINT '';

-- Query 3a: mismo lookup de PASO 1 — debe usar el nuevo indice
PRINT 'Query 3a — code_translations por instance_id (con indice):';
SET STATISTICS IO ON;
SET STATISTICS TIME ON;

SELECT
    ct.translation_id,
    ct.smart_code,
    ct.smart_code_position,
    ct.mdct_code
FROM master.code_translations ct
WHERE ct.instance_id = '00000000-0000-0000-0000-000000000001'
OPTION (RECOMPILE);

SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;
PRINT '    → Con indice: esperar "Index Seek" en IX_code_translations_instance_id';
PRINT '';

-- Query 3b: certificate_tracking con indice
IF EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id = s.schema_id WHERE s.name = 'quality' AND t.name = 'certificate_tracking')
BEGIN
    PRINT 'Query 3b — certificate_tracking con indice:';
    SET STATISTICS IO ON;
    SET STATISTICS TIME ON;

    SELECT TOP 5
        instance_id,
        certificate_date,
        status,
        certification_type
    FROM quality.certificate_tracking
    WHERE instance_id = '00000000-0000-0000-0000-000000000001'
    ORDER BY certificate_date DESC
    OPTION (RECOMPILE);

    SET STATISTICS IO OFF;
    SET STATISTICS TIME OFF;
    PRINT '    → Con indice: esperar "Index Seek" + sin Sort (orden ya en indice)';
    PRINT '';
END

-- Query 3c: consumible_usage_log con indice
IF EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id = s.schema_id WHERE s.name = 'maintenance' AND t.name = 'consumible_usage_log')
BEGIN
    PRINT 'Query 3c — consumible_usage_log con indice:';
    SET STATISTICS IO ON;
    SET STATISTICS TIME ON;

    SELECT TOP 20
        company_id,
        consumible_id,
        quantity_consumed,
        usage_date
    FROM maintenance.consumible_usage_log
    WHERE company_id = '00000000-0000-0000-0000-000000000001'
    ORDER BY usage_date DESC
    OPTION (RECOMPILE);

    SET STATISTICS IO OFF;
    SET STATISTICS TIME OFF;
    PRINT '    → Con indice: esperar "Index Seek" en IX_consumible_usage_company';
    PRINT '';
END

PRINT '--- Fin PASO 3. Comparar Logical Reads y operadores con PASO 1 ---';
PRINT '';
GO

-- =============================================================================
-- PASO 4: VERIFICACIÓN FINAL — Estado de los 3 índices
-- =============================================================================

PRINT '--- PASO 4: Verificacion final ---';
PRINT '';

-- Verificacion 1: Indices creados con sus columnas
PRINT 'Verificacion 1 — Detalle de indices B2:';
SELECT
    SCHEMA_NAME(t.schema_id) + '.' + t.name    AS tabla,
    i.name                                      AS indice,
    i.type_desc                                 AS tipo,
    i.fill_factor                               AS fillfactor,
    i.is_disabled                               AS deshabilitado,
    -- Columnas clave (key columns)
    (
        SELECT STRING_AGG(
            CASE WHEN ic2.is_descending_key = 1
                 THEN c2.name + ' DESC'
                 ELSE c2.name + ' ASC'
            END, ', ')
        WITHIN GROUP (ORDER BY ic2.key_ordinal)
        FROM sys.index_columns ic2
        JOIN sys.columns c2 ON ic2.object_id = c2.object_id AND ic2.column_id = c2.column_id
        WHERE ic2.object_id = i.object_id AND ic2.index_id = i.index_id
          AND ic2.is_included_column = 0
    ) AS key_columns,
    -- Columnas incluidas (include columns)
    (
        SELECT STRING_AGG(c3.name, ', ')
        FROM sys.index_columns ic3
        JOIN sys.columns c3 ON ic3.object_id = c3.object_id AND ic3.column_id = c3.column_id
        WHERE ic3.object_id = i.object_id AND ic3.index_id = i.index_id
          AND ic3.is_included_column = 1
    ) AS included_columns
FROM sys.indexes i
JOIN sys.tables t ON i.object_id = t.object_id
WHERE i.name IN (
    'IX_code_translations_instance_id',
    'IX_cert_tracking_instance_date',
    'IX_consumible_usage_company'
)
ORDER BY tabla, indice;

-- Verificacion 2: Conteo (debe ser entre 1 y 3 segun tablas existentes)
PRINT '';
PRINT 'Verificacion 2 — Conteo de indices B2:';
SELECT
    COUNT(*) AS indices_creados,
    CASE COUNT(*)
        WHEN 3 THEN 'PERFECTO: 3/3 indices creados'
        WHEN 2 THEN 'PARCIAL: 2/3 (1 tabla no existia aun)'
        WHEN 1 THEN 'MINIMO: 1/3 (verificar errores o tablas faltantes)'
        WHEN 0 THEN 'ERROR: 0 indices — revisar PASO 2'
        ELSE    'INESPERADO'
    END AS estado
FROM sys.indexes
WHERE name IN (
    'IX_code_translations_instance_id',
    'IX_cert_tracking_instance_date',
    'IX_consumible_usage_company'
);

-- Verificacion 3: Tamaño en disco
PRINT '';
PRINT 'Verificacion 3 — Tamanio en disco de indices B2:';
SELECT
    OBJECT_SCHEMA_NAME(i.object_id) + '.' + OBJECT_NAME(i.object_id) AS tabla,
    i.name                                                              AS indice,
    ps.page_count                                                       AS paginas,
    ps.record_count                                                     AS registros,
    CAST(ps.page_count * 8.0 / 1024 AS DECIMAL(10,3))                 AS size_mb,
    CAST(ps.avg_fragmentation_in_percent AS DECIMAL(5,2))              AS fragmentacion_pct
FROM sys.indexes i
JOIN sys.dm_db_index_physical_stats(
    DB_ID(), NULL, NULL, NULL, 'LIMITED'
) ps ON i.object_id = ps.object_id AND i.index_id = ps.index_id
WHERE i.name IN (
    'IX_code_translations_instance_id',
    'IX_cert_tracking_instance_date',
    'IX_consumible_usage_company'
)
ORDER BY tabla, indice;

-- Verificacion 4: Usage stats (al principio seran 0 — normales despues de crear)
PRINT '';
PRINT 'Verificacion 4 — Usage stats (referencia inicial):';
SELECT
    OBJECT_SCHEMA_NAME(i.object_id) + '.' + OBJECT_NAME(i.object_id) AS tabla,
    i.name                                                              AS indice,
    ISNULL(us.user_seeks, 0)   AS seeks,
    ISNULL(us.user_scans, 0)   AS scans,
    ISNULL(us.user_lookups, 0) AS lookups,
    ISNULL(us.user_updates, 0) AS updates
FROM sys.indexes i
LEFT JOIN sys.dm_db_index_usage_stats us
    ON i.object_id = us.object_id AND i.index_id = us.index_id
    AND us.database_id = DB_ID()
WHERE i.name IN (
    'IX_code_translations_instance_id',
    'IX_cert_tracking_instance_date',
    'IX_consumible_usage_company'
)
ORDER BY tabla, indice;

PRINT '';
PRINT '================================================================================';
PRINT '  B2 COMPLETADO';
PRINT CONCAT('  Fin: ', CONVERT(NVARCHAR, SYSUTCDATETIME(), 126));
PRINT '================================================================================';
PRINT '';
PRINT '  NOTAS PARA SSMS:';
PRINT '  1. Comparar Logical Reads PASO 1 vs PASO 3 (reduccion esperada: 30-80%)';
PRINT '  2. Comparar operadores plan: Clustered Index Scan → Index Seek';
PRINT '  3. Si las tablas certificate_tracking o consumible_usage_log no existian,';
PRINT '     los indices 2 y 3 se crearan automaticamente cuando V003/V006 se ejecuten';
PRINT '     (este script es idempotente — re-ejecutable)';
PRINT '  4. Monitorear fragmentacion en 30 dias — rebuild si > 30%';
GO

-- =============================================================================
-- ROLLBACK SCRIPT
-- Ejecutar si se necesita revertir B2
-- =============================================================================

/*
--- ROLLBACK B2: Eliminar indices creados ---
--- Ejecutar en SSMS si hay que revertir ---

USE PaverBD_STAGING;
GO

-- Drop indice 1
IF EXISTS (SELECT 1 FROM sys.indexes i JOIN sys.tables t ON i.object_id = t.object_id
           JOIN sys.schemas s ON t.schema_id = s.schema_id
           WHERE s.name = 'master' AND t.name = 'code_translations'
             AND i.name = 'IX_code_translations_instance_id')
BEGIN
    DROP INDEX IX_code_translations_instance_id ON master.code_translations;
    PRINT '[ROLLBACK B2] IX_code_translations_instance_id eliminado';
END

-- Drop indice 2
IF EXISTS (SELECT 1 FROM sys.indexes i JOIN sys.tables t ON i.object_id = t.object_id
           JOIN sys.schemas s ON t.schema_id = s.schema_id
           WHERE s.name = 'quality' AND t.name = 'certificate_tracking'
             AND i.name = 'IX_cert_tracking_instance_date')
BEGIN
    DROP INDEX IX_cert_tracking_instance_date ON quality.certificate_tracking;
    PRINT '[ROLLBACK B2] IX_cert_tracking_instance_date eliminado';
END

-- Drop indice 3
IF EXISTS (SELECT 1 FROM sys.indexes i JOIN sys.tables t ON i.object_id = t.object_id
           JOIN sys.schemas s ON t.schema_id = s.schema_id
           WHERE s.name = 'maintenance' AND t.name = 'consumible_usage_log'
             AND i.name = 'IX_consumible_usage_company')
BEGIN
    DROP INDEX IX_consumible_usage_company ON maintenance.consumible_usage_log;
    PRINT '[ROLLBACK B2] IX_consumible_usage_company eliminado';
END

PRINT '[ROLLBACK B2] Completado — indices en estado pre-B2';
GO
*/
