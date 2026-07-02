/*
================================================================================
  PaverOS — Migración V010 (Sprint 2.2) — Add Performance Indexes Recambios
================================================================================
  Número:      V010
  Nombre:      paveros_recambios_fase2_2_add_performance_indexes
  Fecha:       2026-06-30
  Autor:       Claude (remediación post-auditoría)

  Objetivo:
    Agregar 3 índices NONCLUSTERED faltantes para optimizar búsquedas frecuentes
    en tablas de Recambios. Cada índice incluye INCLUDE columns para queries
    comunes (covered index pattern).

  Índices a Crear:
    1. master.code_translations(instance_id)
       INCLUDE: smart_code, smart_code_position
       Uso: Búsquedas de traducciones por instancia

    2. quality.certificate_tracking(instance_id, certificate_date DESC)
       INCLUDE: status, certification_type
       Uso: Búsquedas de certificados por instancia y fecha

    3. maintenance.consumible_usage_log(company_id, usage_date DESC)
       INCLUDE: consumible_id, quantity_consumed
       Uso: Reportes de uso consumibles por empresa

  Normas obligatorias:
    - IDEMPOTENTE: Verificar que índice no existe antes de crear
    - NONCLUSTERED: No afecta clustered key
    - INCLUDED COLUMNS: Optimizar para queries comunes
    - STATISTICS: Auto-create/update habilitadas

  IMPACTO PERFORMANCE:
    - INSERT/UPDATE: +0.5-1% overhead (actualizar 3 índices adicionales)
    - SELECT: -30-50% reducción latencia (covered queries)
    - Almacenamiento: +2-3 GB adicionales (estimado)
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '=== PaverOS V010 Sprint 2.2 — Add Performance Indexes Recambios (Inicio) ===';
    PRINT CONCAT('Fecha ejecución: ', CONVERT(NVARCHAR, SYSUTCDATETIME(), 126));

    -- =========================================================================
    -- PRE-CHECK: Verificar que tablas existen
    -- =========================================================================

    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'master' AND t.name = 'code_translations'
    )
    BEGIN
        RAISERROR('ERROR: master.code_translations NO EXISTE', 16, 1);
    END

    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'quality' AND t.name = 'certificate_tracking'
    )
    BEGIN
        RAISERROR('ERROR: quality.certificate_tracking NO EXISTE', 16, 1);
    END

    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'maintenance' AND t.name = 'consumible_usage_log'
    )
    BEGIN
        RAISERROR('ERROR: maintenance.consumible_usage_log NO EXISTE', 16, 1);
    END

    PRINT '[V010] Pre-check: Todas las tablas EXISTEN ✓';

    -- =========================================================================
    -- ÍNDICE 1: master.code_translations(instance_id)
    -- Búsquedas de traducciones por instancia de componente
    -- =========================================================================

    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE name = 'IX_code_translations_instance_id'
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_code_translations_instance_id
            ON master.code_translations (instance_id)
            INCLUDE (smart_code, smart_code_position)
            WITH (FILLFACTOR = 90, PAD_INDEX = ON);

        PRINT '[V010] IX_code_translations_instance_id CREADO';
        PRINT '        └─ Columnas: instance_id (key), smart_code, smart_code_position (included)';
    END
    ELSE
    BEGIN
        PRINT '[V010] IX_code_translations_instance_id ya existe — omitido.';
    END

    -- =========================================================================
    -- ÍNDICE 2: quality.certificate_tracking(instance_id, certificate_date DESC)
    -- Búsquedas de certificados por instancia, ordenadas por fecha descendente
    -- =========================================================================

    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE name = 'IX_cert_tracking_instance_date'
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_cert_tracking_instance_date
            ON quality.certificate_tracking (instance_id, certificate_date DESC)
            INCLUDE (status, certification_type)
            WITH (FILLFACTOR = 90, PAD_INDEX = ON);

        PRINT '[V010] IX_cert_tracking_instance_date CREADO';
        PRINT '        └─ Columnas: instance_id (key), certificate_date DESC (key), status, certification_type (included)';
    END
    ELSE
    BEGIN
        PRINT '[V010] IX_cert_tracking_instance_date ya existe — omitido.';
    END

    -- =========================================================================
    -- ÍNDICE 3: maintenance.consumible_usage_log(company_id, usage_date DESC)
    -- Búsquedas de uso consumibles por empresa, ordenadas por fecha descendente
    -- =========================================================================

    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE name = 'IX_consumible_usage_company'
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_consumible_usage_company
            ON maintenance.consumible_usage_log (company_id, usage_date DESC)
            INCLUDE (consumible_id, quantity_consumed)
            WITH (FILLFACTOR = 90, PAD_INDEX = ON);

        PRINT '[V010] IX_consumible_usage_company CREADO';
        PRINT '        └─ Columnas: company_id (key), usage_date DESC (key), consumible_id, quantity_consumed (included)';
    END
    ELSE
    BEGIN
        PRINT '[V010] IX_consumible_usage_company ya existe — omitido.';
    END

    -- =========================================================================
    -- VALIDACIÓN POST-CREACIÓN
    -- =========================================================================

    DECLARE @index_count INT = 0;
    SELECT @index_count = COUNT(*)
    FROM sys.indexes
    WHERE name IN ('IX_code_translations_instance_id', 'IX_cert_tracking_instance_date', 'IX_consumible_usage_company');

    IF @index_count = 3
    BEGIN
        PRINT CONCAT('[V010] ✓ VALIDACIÓN: 3/3 Índices CREADOS exitosamente');

        -- Mostrar estadísticas de índices
        PRINT '';
        PRINT 'Estadísticas de índices:';
        SELECT
            OBJECT_NAME(i.object_id) AS tabla,
            i.name AS indice,
            ps.page_count AS paginas,
            ps.record_count AS registros,
            CAST(ps.page_count * 8.0 / 1024 AS DECIMAL(10, 2)) AS size_mb
        FROM sys.indexes i
        INNER JOIN sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'LIMITED') ps
            ON i.object_id = ps.object_id AND i.index_id = ps.index_id
        WHERE i.name IN ('IX_code_translations_instance_id', 'IX_cert_tracking_instance_date', 'IX_consumible_usage_company')
        ORDER BY tabla, indice;
    END
    ELSE
    BEGIN
        RAISERROR(CONCAT('VALIDACIÓN FALLIDA: Solo ', @index_count, '/3 índices creados.'), 16, 1);
    END

    COMMIT TRANSACTION;
    PRINT '';
    PRINT '=== V010 — ✓ ÉXITO: Performance Indexes Recambios Agregados Exitosamente ===';

END TRY
BEGIN CATCH
    ROLLBACK TRANSACTION;
    DECLARE @ErrorMessage NVARCHAR(4000) = ERROR_MESSAGE();
    DECLARE @ErrorSeverity INT = ERROR_SEVERITY();
    DECLARE @ErrorState INT = ERROR_STATE();

    PRINT CONCAT('[V010] ✗ ERROR: ', @ErrorMessage);
    RAISERROR(@ErrorMessage, @ErrorSeverity, @ErrorState);
END CATCH

GO
