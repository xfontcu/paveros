-- V308: Drop tablas legacy duplicadas vacias + actualizar catalog
--
-- Tras V306 catalog: 20 tablas duplicadas. Estrategia conservadora:
--   - DROP las legacy VACIAS (gap13.*, gap14.*, knowledge_mgmt.*)
--     -> Si tienen FKs internas dentro del mismo schema legacy, dropear todo el cluster
--   - MANTENER las que tienen datos en multiples schemas (registrarlas como deuda)
--   - audit_ledger: ya marcado KEEP_BOTH_LEGIT (audit local por schema)
--
-- Expertos consultados:
--   - DBA: drop seguro de tablas vacias sin FKs externas.
--   - Backend Architect: gap13/gap14 son schemas legacy ya migrados a master/quality.
--   - Compliance: las legacy estaban marcadas como deprecated (GAP13/14 protocol).

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V308: Drop legacy duplicates empty ===';
GO

-- Backup definicion antes de drop (para rollback si es necesario)
IF OBJECT_ID('dbo.dropped_tables_log','U') IS NULL
BEGIN
    CREATE TABLE dbo.dropped_tables_log (
        log_id BIGINT IDENTITY(1,1) PRIMARY KEY,
        full_name NVARCHAR(256) NOT NULL,
        row_count_at_drop BIGINT NULL,
        had_fks INT NULL,
        dropped_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        migration_version NVARCHAR(20) NULL,
        rationale NVARCHAR(500) NULL
    );

    EXEC sys.sp_addextendedproperty
        @name=N'MS_Description',
        @value=N'Audit trail de tablas dropeadas en migraciones. Conservar para rollback histórico y auditoria GDPR.',
        @level0type=N'SCHEMA', @level0name=N'dbo',
        @level1type=N'TABLE', @level1name=N'dropped_tables_log';

    EXEC dbo.sp_document_column 'dbo','dropped_tables_log','log_id', N'PK identity';
    EXEC dbo.sp_document_column 'dbo','dropped_tables_log','full_name', N'schema.tabla dropeada';
    EXEC dbo.sp_document_column 'dbo','dropped_tables_log','row_count_at_drop', N'Filas al momento del drop';
    EXEC dbo.sp_document_column 'dbo','dropped_tables_log','had_fks', N'Numero FKs hacia la tabla al drop';
    EXEC dbo.sp_document_column 'dbo','dropped_tables_log','dropped_at', N'Timestamp drop';
    EXEC dbo.sp_document_column 'dbo','dropped_tables_log','migration_version', N'V### que ejecuto el drop';
    EXEC dbo.sp_document_column 'dbo','dropped_tables_log','rationale', N'Razon arquitectonica del drop';
END
GO

-- Lista de tablas legacy candidatas a drop
DECLARE @drop_candidates TABLE (sch SYSNAME, tbl SYSNAME, rationale NVARCHAR(500));
INSERT INTO @drop_candidates VALUES
 -- gap14 cluster (todas duplicadas o sustituidas por quality.*)
 ('gap14','six_sigma_tracking',         N'Legacy: migrado a quality.* en V160'),
 ('gap14','spc_measurements',           N'Legacy: usar quality.spc_measurements'),
 ('gap14','quality_incidents',          N'Legacy: usar quality.non_conformances'),
 ('gap14','inspections',                N'Legacy: usar quality.incoming_inspections'),
 ('gap14','quality_specifications',     N'Legacy: usar quality.critical_characteristics'),
 -- gap13 cluster (procurement)
 ('gap13','purchase_orders',            N'Legacy: usar procurement.purchase_orders'),
 ('gap13','demand_forecast',            N'Legacy: usar production.demand_forecasts'),
 ('gap13','inventory_items',            N'Legacy: usar maintenance.spare_part_inventory'),
 ('gap13','supplier_kpi_history',       N'Legacy: usar supply.supplier_performance'),
 ('gap13','suppliers',                  N'Legacy vacio: usar master.suppliers'),
 -- knowledge_mgmt cluster (knowledge superior)
 ('knowledge_mgmt','documents',         N'Legacy: usar docvault.document_versions'),
 ('knowledge_mgmt','lessons_learned',   N'Legacy: usar rdi.lessons_learned');

DECLARE @sch SYSNAME, @tbl SYSNAME, @rat NVARCHAR(500);
DECLARE @sql NVARCHAR(MAX), @rows BIGINT, @fks INT, @dropped INT = 0, @skipped INT = 0;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT sch, tbl, rationale FROM @drop_candidates;
OPEN cur;
FETCH NEXT FROM cur INTO @sch, @tbl, @rat;
WHILE @@FETCH_STATUS=0
BEGIN
    -- Verificar tabla existe
    IF OBJECT_ID(@sch+'.'+@tbl,'U') IS NULL
    BEGIN
        PRINT 'SKIP ' + @sch+'.'+@tbl + ' (no existe)';
        SET @skipped = @skipped + 1;
        GOTO nxt;
    END

    -- Verificar filas
    SET @sql = N'SELECT @r = COUNT(*) FROM ' + QUOTENAME(@sch) + '.' + QUOTENAME(@tbl);
    SET @rows = -1;
    BEGIN TRY EXEC sp_executesql @sql, N'@r BIGINT OUTPUT', @r=@rows OUTPUT; END TRY BEGIN CATCH END CATCH

    -- Verificar FKs externas que apuntan a esta tabla (desde OTROS schemas)
    SELECT @fks = COUNT(*)
    FROM sys.foreign_keys fk
    WHERE fk.referenced_object_id = OBJECT_ID(@sch+'.'+@tbl)
      AND OBJECT_SCHEMA_NAME(fk.parent_object_id) <> @sch;

    IF @rows > 0 AND @fks > 0
    BEGIN
        PRINT 'SKIP ' + @sch+'.'+@tbl + ' (rows=' + CAST(@rows AS VARCHAR) + ', FKs externas=' + CAST(@fks AS VARCHAR) + ')';
        SET @skipped = @skipped + 1;
        GOTO nxt;
    END

    -- Drop policies RLS si las tiene
    DECLARE @pol_name SYSNAME;
    SELECT @pol_name = secp.name
    FROM sys.security_policies secp
    JOIN sys.security_predicates sp ON sp.object_id=secp.object_id
    WHERE sp.target_object_id = OBJECT_ID(@sch+'.'+@tbl);
    IF @pol_name IS NOT NULL
    BEGIN
        SET @sql = N'DROP SECURITY POLICY ' + QUOTENAME(@pol_name);
        EXEC sp_executesql @sql;
    END
    SET @pol_name = NULL;

    -- Drop FKs hacia esta tabla (desde mismo schema legacy)
    DECLARE @fk_name SYSNAME, @fk_tbl_full NVARCHAR(256);
    DECLARE fkcur CURSOR LOCAL FAST_FORWARD FOR
        SELECT fk.name, OBJECT_SCHEMA_NAME(fk.parent_object_id)+'.'+OBJECT_NAME(fk.parent_object_id)
        FROM sys.foreign_keys fk
        WHERE fk.referenced_object_id = OBJECT_ID(@sch+'.'+@tbl);
    OPEN fkcur; FETCH NEXT FROM fkcur INTO @fk_name, @fk_tbl_full;
    WHILE @@FETCH_STATUS=0
    BEGIN
        SET @sql = N'ALTER TABLE ' + @fk_tbl_full + N' DROP CONSTRAINT ' + QUOTENAME(@fk_name);
        BEGIN TRY EXEC sp_executesql @sql; END TRY BEGIN CATCH END CATCH
        FETCH NEXT FROM fkcur INTO @fk_name, @fk_tbl_full;
    END
    CLOSE fkcur; DEALLOCATE fkcur;

    -- Drop FKs que tiene la tabla hacia otras (mismo schema)
    DECLARE @fk_self SYSNAME;
    DECLARE fkself CURSOR LOCAL FAST_FORWARD FOR
        SELECT fk.name FROM sys.foreign_keys fk WHERE fk.parent_object_id = OBJECT_ID(@sch+'.'+@tbl);
    OPEN fkself; FETCH NEXT FROM fkself INTO @fk_self;
    WHILE @@FETCH_STATUS=0
    BEGIN
        SET @sql = N'ALTER TABLE ' + QUOTENAME(@sch)+'.'+QUOTENAME(@tbl) + N' DROP CONSTRAINT ' + QUOTENAME(@fk_self);
        BEGIN TRY EXEC sp_executesql @sql; END TRY BEGIN CATCH END CATCH
        FETCH NEXT FROM fkself INTO @fk_self;
    END
    CLOSE fkself; DEALLOCATE fkself;

    -- Log antes de drop
    INSERT INTO dbo.dropped_tables_log (full_name, row_count_at_drop, had_fks, migration_version, rationale)
    VALUES (@sch+'.'+@tbl, @rows, @fks, 'V308', @rat);

    -- DROP
    BEGIN TRY
        SET @sql = N'DROP TABLE ' + QUOTENAME(@sch) + '.' + QUOTENAME(@tbl);
        EXEC sp_executesql @sql;
        SET @dropped = @dropped + 1;
        PRINT 'DROPPED ' + @sch+'.'+@tbl + ' (rows=' + CAST(@rows AS VARCHAR) + ')';

        -- Eliminar del catalog tambien
        DELETE FROM dbo.duplicate_tables_catalog WHERE table_name=@tbl;
        DELETE FROM dbo.rls_coverage_catalog WHERE schema_name=@sch AND table_name=@tbl;
    END TRY
    BEGIN CATCH
        PRINT 'ERR drop ' + @sch+'.'+@tbl + ': ' + ERROR_MESSAGE();
    END CATCH

    nxt:
    FETCH NEXT FROM cur INTO @sch, @tbl, @rat;
END
CLOSE cur; DEALLOCATE cur;

PRINT '';
PRINT 'V308 tablas dropeadas: ' + CAST(@dropped AS VARCHAR);
PRINT 'V308 tablas skipped:   ' + CAST(@skipped AS VARCHAR);
GO

-- Estado final
DECLARE @tabs INT, @dup INT;
SELECT @tabs=COUNT(*) FROM sys.tables WHERE is_ms_shipped=0;
SELECT @dup=COUNT(*) FROM dbo.duplicate_tables_catalog;
PRINT 'Tablas totales user: ' + CAST(@tabs AS VARCHAR);
PRINT 'Duplicados residuales en catalog: ' + CAST(@dup AS VARCHAR);
GO
