-- V293: RLS HIGH priority + comenzar limpieza deuda tipo INT->UUID
--
-- Continuacion V292: aplicar RLS a las 32 tablas HIGH priority.
-- Y comenzar a limpiar las 24 columnas TYPE_MISMATCH_DEBT.
--
-- Estrategia conservadora para deuda tipo:
--   - Solo aplicar fix donde la tabla esta VACIA (sin datos plain perdidos)
--   - Si tiene datos: dejar como deuda registrada, no ALTER
--   - Verificar que el frontend siga funcionando (gate tests)

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V293: RLS HIGH + type debt cleanup ===';
GO

-- 1. Aplicar RLS a HIGH priority
DECLARE @sch SYSNAME, @tbl SYSNAME, @sql NVARCHAR(MAX), @pol SYSNAME;
DECLARE @applied INT = 0, @errs INT = 0;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT schema_name, table_name FROM dbo.rls_coverage_catalog
    WHERE priority='HIGH' AND rls_policy_active=0;

OPEN cur;
FETCH NEXT FROM cur INTO @sch, @tbl;
WHILE @@FETCH_STATUS=0
BEGIN
    SET @pol = 'sp_rls_' + @sch + '_' + @tbl;
    IF LEN(@pol) > 128 SET @pol = LEFT(@pol, 128);

    IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name=@pol)
    BEGIN
        SET @sql = N'CREATE SECURITY POLICY ' + QUOTENAME(@pol) +
                   N' ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ' +
                   N'ON ' + QUOTENAME(@sch) + '.' + QUOTENAME(@tbl) +
                   N' WITH (STATE = ON, SCHEMABINDING = ON)';
        BEGIN TRY
            EXEC sp_executesql @sql;
            UPDATE dbo.rls_coverage_catalog
            SET rls_policy_active=1, policy_name=@pol, applied_at=SYSUTCDATETIME()
            WHERE schema_name=@sch AND table_name=@tbl;
            SET @applied = @applied + 1;
        END TRY
        BEGIN CATCH
            PRINT 'ERR ' + @sch + '.' + @tbl + ': ' + ERROR_MESSAGE();
            SET @errs = @errs + 1;
        END CATCH
    END

    FETCH NEXT FROM cur INTO @sch, @tbl;
END
CLOSE cur; DEALLOCATE cur;

PRINT 'RLS HIGH applied: ' + CAST(@applied AS VARCHAR);
PRINT 'RLS HIGH errors:  ' + CAST(@errs AS VARCHAR);
GO

-- 2. Type debt cleanup: identificar tablas vacias y fixearlas
PRINT '--- Type debt cleanup (tablas vacias INT->UUID) ---';

DECLARE @sch2 SYSNAME, @tbl2 SYSNAME, @col2 SYSNAME, @target VARCHAR(256);
DECLARE @rows BIGINT, @sql2 NVARCHAR(MAX), @fk_name SYSNAME;
DECLARE @fixed INT = 0;

DECLARE cur2 CURSOR LOCAL FAST_FORWARD FOR
    SELECT schema_name, table_name, column_name, target_canonical
    FROM dbo.fk_exclusions_catalog
    WHERE exclusion_type='TYPE_MISMATCH_DEBT' AND target_canonical IS NOT NULL;

OPEN cur2;
FETCH NEXT FROM cur2 INTO @sch2, @tbl2, @col2, @target;
WHILE @@FETCH_STATUS=0
BEGIN
    -- Contar filas
    SET @sql2 = N'SELECT @c = COUNT(*) FROM ' + QUOTENAME(@sch2) + '.' + QUOTENAME(@tbl2);
    SET @rows = NULL;
    BEGIN TRY EXEC sp_executesql @sql2, N'@c BIGINT OUTPUT', @c=@rows OUTPUT; END TRY BEGIN CATCH END CATCH

    IF @rows = 0
    BEGIN
        -- Tabla vacia, podemos hacer ALTER TYPE
        PRINT 'EMPTY TABLE: ' + @sch2 + '.' + @tbl2 + '.' + @col2 + ' -> ALTER INT to UUID';
        BEGIN TRY
            -- Drop default constraint si lo hay
            DECLARE @df_name SYSNAME;
            SELECT @df_name = dc.name
              FROM sys.default_constraints dc
              JOIN sys.columns c ON c.default_object_id = dc.object_id
             WHERE c.object_id = OBJECT_ID(@sch2+'.'+@tbl2) AND c.name = @col2;
            IF @df_name IS NOT NULL
            BEGIN
                SET @sql2 = N'ALTER TABLE ' + QUOTENAME(@sch2) + '.' + QUOTENAME(@tbl2) + N' DROP CONSTRAINT ' + QUOTENAME(@df_name);
                EXEC sp_executesql @sql2;
            END

            -- ALTER COLUMN INT -> UNIQUEIDENTIFIER
            -- Necesito saber si es NULL o NOT NULL
            DECLARE @nullable BIT;
            SELECT @nullable = is_nullable FROM sys.columns
            WHERE object_id=OBJECT_ID(@sch2+'.'+@tbl2) AND name=@col2;

            SET @sql2 = N'ALTER TABLE ' + QUOTENAME(@sch2) + '.' + QUOTENAME(@tbl2) +
                        N' ALTER COLUMN ' + QUOTENAME(@col2) + N' UNIQUEIDENTIFIER ' +
                        CASE WHEN @nullable=1 THEN N' NULL' ELSE N' NOT NULL' END;
            EXEC sp_executesql @sql2;

            -- Aplicar FK ahora que el tipo coincide
            SET @fk_name = 'FK_' + @tbl2 + '_' + @col2;
            IF LEN(@fk_name) > 128 SET @fk_name = LEFT(@fk_name,128);
            IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name=@fk_name)
            BEGIN
                -- parse target schema.table.column
                DECLARE @t_sch SYSNAME, @t_tbl SYSNAME;
                SET @t_sch = LEFT(@target, CHARINDEX('.', @target) - 1);
                SET @t_tbl = SUBSTRING(@target, CHARINDEX('.', @target)+1, CHARINDEX('.', @target, CHARINDEX('.', @target)+1) - CHARINDEX('.', @target) - 1);
                SET @sql2 = N'ALTER TABLE ' + QUOTENAME(@sch2) + '.' + QUOTENAME(@tbl2) +
                            N' WITH CHECK ADD CONSTRAINT ' + QUOTENAME(@fk_name) +
                            N' FOREIGN KEY (' + QUOTENAME(@col2) + N') REFERENCES ' +
                            QUOTENAME(@t_sch) + '.' + QUOTENAME(@t_tbl) + N'(id)';
                EXEC sp_executesql @sql2;
            END

            -- Quitar de la deuda
            DELETE FROM dbo.fk_exclusions_catalog
            WHERE schema_name=@sch2 AND table_name=@tbl2 AND column_name=@col2;

            SET @fixed = @fixed + 1;
            PRINT '  -> FIXED + FK applied';
        END TRY
        BEGIN CATCH
            PRINT '  -> ERR: ' + ERROR_MESSAGE();
        END CATCH
    END
    ELSE
    BEGIN
        PRINT 'HAS DATA (' + CAST(@rows AS VARCHAR) + ' rows): ' + @sch2 + '.' + @tbl2 + '.' + @col2 + ' - skipped (manual data migration required)';
    END

    FETCH NEXT FROM cur2 INTO @sch2, @tbl2, @col2, @target;
END
CLOSE cur2; DEALLOCATE cur2;

PRINT 'Type debt fixed: ' + CAST(@fixed AS VARCHAR);
GO

-- Resumen
DECLARE @prot INT, @desp INT, @debt INT;
SELECT @prot=COUNT(*) FROM dbo.rls_coverage_catalog WHERE rls_policy_active=1;
SELECT @desp=COUNT(*) FROM dbo.rls_coverage_catalog WHERE rls_policy_active=0 AND priority<>'EXEMPT';
SELECT @debt=COUNT(*) FROM dbo.fk_exclusions_catalog WHERE exclusion_type='TYPE_MISMATCH_DEBT';
PRINT '';
PRINT '=== V293 final ===';
PRINT '  RLS aplicadas:   ' + CAST(@prot AS VARCHAR);
PRINT '  RLS pendientes:  ' + CAST(@desp AS VARCHAR);
PRINT '  Type debt residual: ' + CAST(@debt AS VARCHAR);
GO
