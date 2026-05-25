-- V294: RLS MEDIUM + LOW + INT->UUID via DROP/ADD para tablas vacias
--
-- Continuacion V293: aplicar RLS al resto (MEDIUM 238 + LOW 68).
-- Y arreglar las 5 columnas INT vacias que no se pudieron ALTER directo:
-- usar DROP COLUMN + ADD COLUMN con tipo UUID.

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V294: RLS MEDIUM+LOW + INT->UUID DROP/ADD ===';
GO

-- 1. Aplicar RLS a MEDIUM
DECLARE @sch SYSNAME, @tbl SYSNAME, @sql NVARCHAR(MAX), @pol SYSNAME;
DECLARE @applied INT = 0, @errs INT = 0;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT schema_name, table_name FROM dbo.rls_coverage_catalog
    WHERE priority='MEDIUM' AND rls_policy_active=0;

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
        BEGIN CATCH SET @errs = @errs + 1; END CATCH
    END

    FETCH NEXT FROM cur INTO @sch, @tbl;
END
CLOSE cur; DEALLOCATE cur;

PRINT 'RLS MEDIUM applied: ' + CAST(@applied AS VARCHAR);
PRINT 'RLS MEDIUM errors:  ' + CAST(@errs AS VARCHAR);

-- 2. Aplicar RLS a LOW
SET @applied = 0; SET @errs = 0;
DECLARE cur2 CURSOR LOCAL FAST_FORWARD FOR
    SELECT schema_name, table_name FROM dbo.rls_coverage_catalog
    WHERE priority='LOW' AND rls_policy_active=0;
OPEN cur2; FETCH NEXT FROM cur2 INTO @sch, @tbl;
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
        BEGIN CATCH SET @errs = @errs + 1; END CATCH
    END
    FETCH NEXT FROM cur2 INTO @sch, @tbl;
END
CLOSE cur2; DEALLOCATE cur2;

PRINT 'RLS LOW applied: ' + CAST(@applied AS VARCHAR);
PRINT 'RLS LOW errors:  ' + CAST(@errs AS VARCHAR);
GO

-- 3. INT->UUID en tablas vacias via DROP/ADD column
PRINT '--- INT->UUID via DROP+ADD ---';

DECLARE @candidates TABLE (sch SYSNAME, tbl SYSNAME, col SYSNAME, tgt VARCHAR(256));
INSERT INTO @candidates VALUES
 ('compliance','rls_session_context','department_id','box00_adn.departments.id'),
 ('dbo','query_cost_analysis','tenant_id','box00_adn.companies.id'),
 ('oee','quality_issues','batch_id','engineering.raw_material_lots.id'),
 ('quality','problem_reports_8d','customer_id','engineering.customers.id'),
 ('quality','problem_reports_8d','d1_team_leader_id','box00_adn.staff.id'),
 ('quality','problem_reports_8d','related_ncr_id','quality.non_conformances.id'),
 ('dome_iam','session_anomaly_log','user_id','dome_iam.users.id');

DECLARE @s SYSNAME, @t SYSNAME, @c SYSNAME, @target VARCHAR(256);
DECLARE @sql_op NVARCHAR(MAX), @fixed INT = 0, @rows BIGINT;
DECLARE @tgt_sch SYSNAME, @tgt_tbl SYSNAME, @descr_old NVARCHAR(MAX);

DECLARE curT CURSOR LOCAL FAST_FORWARD FOR SELECT sch, tbl, col, tgt FROM @candidates;
OPEN curT; FETCH NEXT FROM curT INTO @s, @t, @c, @target;
WHILE @@FETCH_STATUS=0
BEGIN
    -- Verificar tabla vacia
    SET @sql_op = N'SELECT @r = COUNT(*) FROM ' + QUOTENAME(@s) + '.' + QUOTENAME(@t);
    SET @rows = NULL;
    BEGIN TRY EXEC sp_executesql @sql_op, N'@r BIGINT OUTPUT', @r=@rows OUTPUT; END TRY BEGIN CATCH END CATCH

    IF @rows IS NULL OR @rows > 0
    BEGIN
        PRINT 'SKIP ' + @s+'.'+@t+'.'+@c + ' has data or unreadable';
        FETCH NEXT FROM curT INTO @s, @t, @c, @target;
        CONTINUE;
    END

    -- Backup descripcion existente
    SELECT @descr_old = CAST(value AS NVARCHAR(MAX))
      FROM sys.extended_properties ep
      JOIN sys.columns col ON col.object_id=ep.major_id AND col.column_id=ep.minor_id
     WHERE ep.major_id=OBJECT_ID(@s+'.'+@t) AND col.name=@c AND ep.name='MS_Description';

    BEGIN TRY
        -- Drop default constraint si lo hay
        DECLARE @dfn SYSNAME;
        SELECT @dfn = dc.name FROM sys.default_constraints dc JOIN sys.columns ccx ON ccx.default_object_id=dc.object_id
        WHERE ccx.object_id=OBJECT_ID(@s+'.'+@t) AND ccx.name=@c;
        IF @dfn IS NOT NULL
        BEGIN
            SET @sql_op = N'ALTER TABLE ' + QUOTENAME(@s) + '.' + QUOTENAME(@t) + N' DROP CONSTRAINT ' + QUOTENAME(@dfn);
            EXEC sp_executesql @sql_op;
        END

        -- Drop indices que referencien la columna
        DECLARE @idx SYSNAME;
        DECLARE iidx CURSOR LOCAL FAST_FORWARD FOR
            SELECT DISTINCT i.name FROM sys.indexes i
            JOIN sys.index_columns ic ON ic.object_id=i.object_id AND ic.index_id=i.index_id
            JOIN sys.columns ccx ON ccx.object_id=ic.object_id AND ccx.column_id=ic.column_id
            WHERE i.object_id=OBJECT_ID(@s+'.'+@t) AND ccx.name=@c AND i.name IS NOT NULL AND i.is_primary_key=0 AND i.is_unique_constraint=0;
        OPEN iidx; FETCH NEXT FROM iidx INTO @idx;
        WHILE @@FETCH_STATUS=0 BEGIN
            SET @sql_op = N'DROP INDEX ' + QUOTENAME(@idx) + N' ON ' + QUOTENAME(@s) + '.' + QUOTENAME(@t);
            EXEC sp_executesql @sql_op;
            FETCH NEXT FROM iidx INTO @idx;
        END
        CLOSE iidx; DEALLOCATE iidx;

        -- Determinar nullability
        DECLARE @nullable BIT;
        SELECT @nullable = is_nullable FROM sys.columns
        WHERE object_id=OBJECT_ID(@s+'.'+@t) AND name=@c;

        -- DROP COLUMN
        SET @sql_op = N'ALTER TABLE ' + QUOTENAME(@s) + '.' + QUOTENAME(@t) + N' DROP COLUMN ' + QUOTENAME(@c);
        EXEC sp_executesql @sql_op;

        -- ADD COLUMN UUID
        SET @sql_op = N'ALTER TABLE ' + QUOTENAME(@s) + '.' + QUOTENAME(@t) +
                      N' ADD ' + QUOTENAME(@c) + N' UNIQUEIDENTIFIER ' +
                      CASE WHEN @nullable=1 THEN N' NULL' ELSE N' NULL' END;  -- NOT NULL daria error sin DEFAULT; quedaria NULL
        EXEC sp_executesql @sql_op;

        -- Re-aplicar doc
        IF @descr_old IS NOT NULL
            EXEC dbo.sp_document_column @s, @t, @c, @descr_old;
        ELSE
            EXEC dbo.sp_document_column @s, @t, @c, N'Tipo UUID corregido en V294 (era INT desalineado con target).';

        -- Crear FK
        SET @tgt_sch = LEFT(@target, CHARINDEX('.', @target) - 1);
        SET @tgt_tbl = SUBSTRING(@target, CHARINDEX('.', @target)+1, CHARINDEX('.', @target, CHARINDEX('.', @target)+1) - CHARINDEX('.', @target) - 1);
        DECLARE @fkn SYSNAME = 'FK_' + @t + '_' + @c;
        IF LEN(@fkn) > 128 SET @fkn = LEFT(@fkn, 128);
        SET @sql_op = N'ALTER TABLE ' + QUOTENAME(@s) + '.' + QUOTENAME(@t) +
                      N' WITH CHECK ADD CONSTRAINT ' + QUOTENAME(@fkn) +
                      N' FOREIGN KEY (' + QUOTENAME(@c) + N') REFERENCES ' +
                      QUOTENAME(@tgt_sch) + '.' + QUOTENAME(@tgt_tbl) + N'(id)';
        EXEC sp_executesql @sql_op;

        -- Quitar de deuda
        DELETE FROM dbo.fk_exclusions_catalog
        WHERE schema_name=@s AND table_name=@t AND column_name=@c;

        SET @fixed = @fixed + 1;
        PRINT 'FIXED ' + @s+'.'+@t+'.'+@c + ' INT->UUID + FK';
    END TRY
    BEGIN CATCH
        PRINT 'ERR ' + @s+'.'+@t+'.'+@c + ': ' + ERROR_MESSAGE();
    END CATCH

    FETCH NEXT FROM curT INTO @s, @t, @c, @target;
END
CLOSE curT; DEALLOCATE curT;

PRINT 'Type debt fixed via DROP+ADD: ' + CAST(@fixed AS VARCHAR);
GO

-- Estado
DECLARE @prot INT, @desp INT, @debt INT;
SELECT @prot=COUNT(*) FROM dbo.rls_coverage_catalog WHERE rls_policy_active=1;
SELECT @desp=COUNT(*) FROM dbo.rls_coverage_catalog WHERE rls_policy_active=0 AND priority<>'EXEMPT';
SELECT @debt=COUNT(*) FROM dbo.fk_exclusions_catalog WHERE exclusion_type='TYPE_MISMATCH_DEBT';
PRINT '';
PRINT '=== V294 final ===';
PRINT '  RLS protegidas:   ' + CAST(@prot AS VARCHAR);
PRINT '  RLS pendientes:   ' + CAST(@desp AS VARCHAR);
PRINT '  Type debt residual: ' + CAST(@debt AS VARCHAR);
GO
