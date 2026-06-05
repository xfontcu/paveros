-- =============================================================================
--  V689 - Data quality fix: telemetry.iot_filtered_events heap -> clustered
--
--  v2 (2026-06-03 post-failed-v1): tabla tiene PK non-clustered ya.
--  Solucion: DROP PK existente + ADD PK CLUSTERED en misma columna.
--  Verificado: 0 FKs dependientes + 0 rows (tabla vacia) = riesgo bajo.
--
--  NO APLICAR sin Director presente. DRY-RUN por default.
--
--  Author: Opus Concilio 5 expertos firmas (Rol 1/3/19/35/38)
--  Date: 2026-06-03 v2
--  Status: PROPOSED v2
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V689 fix heap telemetry.iot_filtered_events v2 -----------------------';
PRINT '   Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;
DECLARE @pk_name NVARCHAR(120) = NULL;
DECLARE @pk_clustered BIT = 0;
DECLARE @row_count BIGINT = 0;
DECLARE @fk_refs INT = 0;

PRINT '   Modo: ' + @dry;
PRINT '';

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '689' AND success = 1)
BEGIN
    PRINT '   [SKIP] V689 ya aplicada (idempotente).';
END
ELSE IF OBJECT_ID('telemetry.iot_filtered_events') IS NULL
BEGIN
    PRINT '   [ERROR] Falta telemetry.iot_filtered_events.';
    RAISERROR('V689_REQUIRES_IOT_FILTERED_EVENTS', 16, 1);
END
ELSE
BEGIN
    SELECT @pk_name = i.name, @pk_clustered = CASE WHEN i.type = 1 THEN 1 ELSE 0 END
    FROM sys.indexes i WHERE i.object_id = OBJECT_ID('telemetry.iot_filtered_events') AND i.is_primary_key = 1;

    SELECT @row_count = SUM(rows) FROM sys.partitions WHERE object_id = OBJECT_ID('telemetry.iot_filtered_events') AND index_id IN (0, 1);
    SELECT @fk_refs = COUNT(*) FROM sys.foreign_keys WHERE referenced_object_id = OBJECT_ID('telemetry.iot_filtered_events');

    PRINT '   [INFO] PK existente: ' + ISNULL(@pk_name, 'NONE');
    PRINT '   [INFO] PK clustered: ' + CAST(@pk_clustered AS NVARCHAR);
    PRINT '   [INFO] Row count: ' + ISNULL(CAST(@row_count AS NVARCHAR), '0');
    PRINT '   [INFO] FKs dependientes: ' + CAST(@fk_refs AS NVARCHAR);

    IF @pk_clustered = 1
    BEGIN
        PRINT '   [SKIP] PK ya es CLUSTERED. NOOP marker.';
        IF @apply = 1
            INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
            VALUES ('689', 'V689_fix_heap_iot_filtered_events.sql', '__V689_NOOP_ALREADY_CLUSTERED__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    END
    ELSE IF @pk_name IS NULL
    BEGIN
        PRINT '   [ERROR] Sin PK existente. Caso no soportado por V689 v2 (requiere design choice).';
        RAISERROR('V689_NO_PK_REQUIRES_MANUAL_DESIGN', 16, 1);
    END
    ELSE IF @fk_refs > 0
    BEGIN
        PRINT '   [ERROR] ' + CAST(@fk_refs AS NVARCHAR) + ' FKs dependen de la PK. DROP/ADD bloqueado. Manual.';
        RAISERROR('V689_BLOCKED_BY_FK_DEPENDENCIES', 16, 1);
    END
    ELSE IF @apply = 0
    BEGIN
        PRINT '   [DRY-RUN] Si @apply=1:';
        PRINT '      1) ALTER TABLE DROP CONSTRAINT ' + @pk_name + ' (PK non-clustered)';
        PRINT '      2) ALTER TABLE ADD CONSTRAINT ' + @pk_name + ' PRIMARY KEY CLUSTERED (id)';
        PRINT '      3) INV registrada';
    END
    ELSE
    BEGIN
        PRINT '';
        PRINT '   [APPLY] Rebuilding PK non-clustered -> CLUSTERED en columna id...';

        BEGIN TRY
            BEGIN TRANSACTION v689;

            -- Capturar el nombre de las columnas PK (defensive)
            DECLARE @pk_cols NVARCHAR(MAX) = NULL;
            SELECT @pk_cols = STRING_AGG(QUOTENAME(c.name), N',')
            FROM sys.index_columns ic
            JOIN sys.columns c ON c.object_id = ic.object_id AND c.column_id = ic.column_id
            JOIN sys.indexes i ON i.object_id = ic.object_id AND i.index_id = ic.index_id
            WHERE i.object_id = OBJECT_ID('telemetry.iot_filtered_events') AND i.is_primary_key = 1;

            PRINT '   [INFO] PK columnas: ' + @pk_cols;

            -- DROP PK existente
            DECLARE @drop_sql NVARCHAR(MAX) = N'ALTER TABLE telemetry.iot_filtered_events DROP CONSTRAINT ' + QUOTENAME(@pk_name) + N';';
            EXEC sp_executesql @drop_sql;
            PRINT '   [OK] PK ' + @pk_name + ' dropped';

            -- ADD PK CLUSTERED
            DECLARE @add_sql NVARCHAR(MAX) = N'ALTER TABLE telemetry.iot_filtered_events ADD CONSTRAINT ' + QUOTENAME(@pk_name) + N' PRIMARY KEY CLUSTERED (' + @pk_cols + N');';
            EXEC sp_executesql @add_sql;
            PRINT '   [OK] PK ' + @pk_name + ' added CLUSTERED';

            -- INV
            IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-NO-HEAP-TABLES-USER')
                EXEC dbo.sp_upsert_invariant
                    @code = 'INV-NO-HEAP-TABLES-USER',
                    @name = N'Sin heaps en tablas user (todas con clustered index)',
                    @description = N'Tablas user (excluyendo _History temporal) deben tener clustered index.',
                    @category = 'arquitectura',
                    @ers_section = N'feedback_no_heap_obligatorio',
                    @biblia_reference = N'Normas/01-Filesystem-y-Datos',
                    @enforcement_mechanism = N'check_query',
                    @verification_query = N'SELECT COUNT_BIG(*) AS violations FROM sys.tables t WHERE t.name NOT LIKE N''%_History'' AND NOT EXISTS (SELECT 1 FROM sys.indexes i WHERE i.object_id = t.object_id AND i.index_id = 1)',
                    @violation_severity = 'medium';
            PRINT '   [OK] INV-NO-HEAP-TABLES-USER registrada';

            INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
            VALUES ('689', 'V689_fix_heap_iot_filtered_events.sql', '__V689_v2_AUTO__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
            PRINT '   [OK] migration_history V689 insertada';

            COMMIT TRANSACTION v689;

            PRINT '';
            PRINT '   ============================================================';
            PRINT '   V689 APPLY OK v2 - heap fix iot_filtered_events';
            PRINT '   ============================================================';
        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v689;
            PRINT '   V689 APPLY FAILED - rollback ejecutado';
            PRINT '   Error: ' + ERROR_MESSAGE();
            PRINT '   Linea: ' + CAST(ERROR_LINE() AS NVARCHAR);
            THROW;
        END CATCH
    END
END
GO

-- =============================================================================
-- ROLLBACK manual:
--  ALTER TABLE telemetry.iot_filtered_events DROP CONSTRAINT PK_iot_filtered_events;
--  ALTER TABLE telemetry.iot_filtered_events ADD CONSTRAINT PK_iot_filtered_events PRIMARY KEY NONCLUSTERED (id);
--  DELETE FROM dbo.migration_history WHERE version = '689';
--  UPDATE dbo.business_invariants SET is_active = 0 WHERE code = 'INV-NO-HEAP-TABLES-USER';
-- =============================================================================
